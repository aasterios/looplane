"""Hardening: database backups, plain error messages, quieter logs."""
import datetime as dt
import logging
import sqlite3

from looplane_server.backup import backup_now, list_backups, prune
from looplane_server.downloader import YOUTUBE_BLOCKED_MESSAGE, describe_error
from looplane_server.jobs import final_message


def make_db(path):
    conn = sqlite3.connect(path)
    conn.execute("CREATE TABLE t (x)")
    conn.execute("INSERT INTO t VALUES (1)")
    conn.commit()
    conn.close()


def test_daily_backup_once_a_day_and_keeps_the_newest(tmp_path):
    db = tmp_path / "library.db"
    make_db(db)
    backups = tmp_path / "backups"
    first = backup_now(db, backups, today=dt.date(2026, 12, 1))
    assert first.name == "library-2026-12-01.db"
    check = sqlite3.connect(first)
    assert check.execute("SELECT x FROM t").fetchone() == (1,)
    check.close()
    assert backup_now(db, backups, today=dt.date(2026, 12, 1)) is None, "one copy a day"
    for day in range(2, 20):
        backup_now(db, backups, today=dt.date(2026, 12, day), keep=5)
    names = [b["name"] for b in list_backups(backups)]
    assert names == [f"library-2026-12-{d}.db" for d in (19, 18, 17, 16, 15)]
    assert not list(backups.glob("*.part"))
    assert prune(backups, keep=2) and len(list_backups(backups)) == 2


def test_backups_endpoint(make_app, auth):
    body = make_app().test_client().get("/api/backups", headers=auth).get_json()
    assert body["backups"] == [] and body["folder"].endswith("backups")


def test_messages_are_plain_polish():
    class BotDetection(Exception):
        pass

    class MediaError(Exception):
        pass

    class WeirdError(Exception):
        pass

    assert describe_error(BotDetection("x")) == (YOUTUBE_BLOCKED_MESSAGE, True)
    assert "aktualizuję" in YOUTUBE_BLOCKED_MESSAGE
    message, _ = describe_error(MediaError("ffmpeg exited with 1: Invalid data found"))
    assert "ffmpeg" not in message and "MP3" in message
    message, retry = describe_error(WeirdError("Traceback garbage 0x1234"))
    assert message == "Nie udało się pobrać utworu. Spróbuję ponownie." and retry
    assert final_message(YOUTUBE_BLOCKED_MESSAGE, 3) == \
        "YouTube zablokował pobieranie. Próbowałem 3 razy; spróbuj ponownie później."
    assert final_message("Problem z połączeniem internetowym. Spróbuję ponownie.", 4) == \
        "Problem z połączeniem internetowym. Próbowałem 4 razy; spróbuj ponownie później."


def test_health_checks_are_not_logged(make_app, auth, caplog):
    client = make_app().test_client()
    with caplog.at_level(logging.INFO, logger="looplane.access"):
        client.get("/api/health")
        client.get("/api/tracks", headers=auth)
    lines = [r.getMessage() for r in caplog.records if r.name == "looplane.access"]
    assert not any("/api/health" in line for line in lines)
    assert any("/api/tracks" in line for line in lines)
