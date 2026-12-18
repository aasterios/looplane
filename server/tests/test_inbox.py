"""Files dropped into Desktop\\music\\do-dodania become library tracks."""
import shutil
from pathlib import Path

import pytest

from conftest import make_tone, needs_ffmpeg
from looplane_server.db import Database
from looplane_server.inbox import InboxError, file_track_id, import_file

pytestmark = needs_ffmpeg


def tagged_mp3(path: Path, title: str, artist: str) -> Path:
    from mutagen.easyid3 import EasyID3
    from mutagen.id3 import ID3NoHeaderError

    make_tone(path, codec="libmp3lame")
    try:
        tags = EasyID3(path)
    except ID3NoHeaderError:
        tags = EasyID3()
    tags["title"] = title
    tags["artist"] = artist
    tags.save(path)
    return path


def test_mp3_with_tags_becomes_a_library_track(config, tmp_path):
    path = tagged_mp3(tmp_path / "x.mp3", "Song", "Band")
    expected_id = file_track_id(path)
    row = import_file(config, Database(config.db_path), path)
    assert row["id"] == expected_id
    assert row["id"].startswith("file_") and len(row["id"]) == 5 + 16
    assert (row["title"], row["artist"], row["source"]) == ("Song", "Band", "file")
    assert (config.tracks_dir / f'{row["id"]}.mp3').exists()
    assert not path.exists()


def test_untagged_name_with_dash_splits_artist_and_title(config, tmp_path):
    path = make_tone(tmp_path / "Żółć - Łąka.m4a")
    row = import_file(config, Database(config.db_path), path)
    assert (row["artist"], row["title"]) == ("Żółć", "Łąka")


def test_untagged_name_without_dash_is_the_title(config, tmp_path):
    path = make_tone(tmp_path / "nagranie.m4a")
    row = import_file(config, Database(config.db_path), path)
    assert (row["artist"], row["title"]) == (None, "nagranie")


def test_flac_is_stored_as_m4a(config, tmp_path):
    path = make_tone(tmp_path / "a.flac", codec="flac")
    row = import_file(config, Database(config.db_path), path)
    assert (config.tracks_dir / f'{row["id"]}.m4a').exists()


def test_same_file_twice_raises_already_in_library(config, tmp_path):
    first = make_tone(tmp_path / "raz.m4a")
    copy = tmp_path / "dwa.m4a"
    shutil.copy(first, copy)
    db = Database(config.db_path)
    import_file(config, db, first)
    with pytest.raises(InboxError) as err:
        import_file(config, db, copy)
    assert str(err.value).startswith("Ten utwór już jest w bibliotece")
    assert copy.exists()


def test_broken_file_raises_inbox_error(config, tmp_path):
    path = tmp_path / "zly.mp3"
    path.write_bytes(b"nie audio" * 100)
    with pytest.raises(InboxError):
        import_file(config, Database(config.db_path), path)
    assert path.exists()


from looplane_server.inbox import InboxWatcher  # noqa: E402


def test_file_is_taken_on_the_second_scan_when_unchanged(config):
    db = Database(config.db_path)
    watcher = InboxWatcher(config, db)
    config.inbox_dir.mkdir(parents=True, exist_ok=True)
    make_tone(config.inbox_dir / "piosenka.m4a")
    assert watcher.scan_once() == []
    added = watcher.scan_once()
    assert len(added) == 1 and db.get_track(added[0])["title"] == "piosenka"
    assert not (config.inbox_dir / "piosenka.m4a").exists()


def test_growing_file_waits(config):
    watcher = InboxWatcher(config, Database(config.db_path))
    config.inbox_dir.mkdir(parents=True, exist_ok=True)
    path = make_tone(config.inbox_dir / "kopiowany.m4a")
    watcher.scan_once()
    with path.open("ab") as f:
        f.write(b"\0" * 1000)
    assert watcher.scan_once() == []
    assert path.exists()


def test_failure_goes_to_nieudane_with_reason(config):
    watcher = InboxWatcher(config, Database(config.db_path))
    failed = config.inbox_dir / "nieudane"
    failed.mkdir(parents=True, exist_ok=True)
    (failed / "zly.mp3").write_bytes(b"stary")
    (config.inbox_dir / "zly.mp3").write_bytes(b"nie audio" * 100)
    watcher.scan_once()
    watcher.scan_once()
    assert not (config.inbox_dir / "zly.mp3").exists()
    moved = failed / "zly (2).mp3"
    assert moved.exists()
    note = (failed / "zly (2).mp3.txt").read_text(encoding="utf-8")
    assert "Nie udało się odczytać pliku jako muzyki." in note


def test_other_extensions_are_left_alone(config):
    watcher = InboxWatcher(config, Database(config.db_path))
    config.inbox_dir.mkdir(parents=True, exist_ok=True)
    (config.inbox_dir / "notatka.txt").write_text("x")
    watcher.scan_once()
    watcher.scan_once()
    assert (config.inbox_dir / "notatka.txt").exists()
    assert not (config.inbox_dir / "nieudane").exists()


def test_scan_creates_missing_folder(config):
    shutil.rmtree(config.inbox_dir, ignore_errors=True)
    assert InboxWatcher(config, Database(config.db_path)).scan_once() == []
    assert config.inbox_dir.is_dir()


def test_file_still_locked_waits_and_others_still_import(config, monkeypatch):
    import looplane_server.inbox as inbox

    db = Database(config.db_path)
    watcher = InboxWatcher(config, db)
    config.inbox_dir.mkdir(parents=True, exist_ok=True)
    locked = make_tone(config.inbox_dir / "a.m4a", seconds=2.0)
    make_tone(config.inbox_dir / "b.m4a")
    real_rename = inbox.os.rename

    def rename(src, dst):
        if Path(src).name == "a.m4a":
            raise PermissionError("in use")
        return real_rename(src, dst)

    monkeypatch.setattr(inbox.os, "rename", rename)
    watcher.scan_once()
    added = watcher.scan_once()
    assert [db.get_track(i)["title"] for i in added] == ["b"]
    assert locked.exists() and not (config.inbox_dir / "nieudane").exists()
    monkeypatch.setattr(inbox.os, "rename", real_rename)
    assert len(watcher.scan_once()) == 1
