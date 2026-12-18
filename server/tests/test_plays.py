"""Listening history shared by devices, and when tracks were put on playlists."""
import sqlite3
import uuid

import pytest

from looplane_server.db import Database

T0 = 1_765_000_000_000  # Dec 2025


@pytest.fixture
def client(make_app):
    return make_app(start_workers=False).test_client()


def play(pid, track="yt_a", started=T0, listened=60_000, counted=True):
    return {"id": pid, "track_id": track, "started_at": started, "listened_ms": listened, "counted": counted}


def test_plays_from_devices_are_shared(client, auth):
    assert client.post("/api/plays", json={"plays": [play("phone-0001"), play("pc-000001", track="yt_b")]},
                       headers=auth).get_json() == {"saved": 2}
    page = client.get("/api/plays?since=0", headers=auth).get_json()
    assert [p["id"] for p in page["plays"]] == ["phone-0001", "pc-000001"]
    assert page["plays"][0] == play("phone-0001") and page["has_more"] is False

    # Nothing new: nothing comes back.
    assert client.get(f"/api/plays?since={page['num']}", headers=auth).get_json()["plays"] == []


def test_a_stretch_that_grew_is_sent_again(client, auth):
    client.post("/api/plays", json={"plays": [play("phone-0001", listened=10_000, counted=False)]}, headers=auth)
    num = client.get("/api/plays", headers=auth).get_json()["num"]
    # Same data again changes nothing.
    assert client.post("/api/plays", json={"plays": [play("phone-0001", listened=10_000, counted=False)]},
                       headers=auth).get_json() == {"saved": 0}
    client.post("/api/plays", json={"plays": [play("phone-0001", listened=95_000)]}, headers=auth)
    newer = client.get(f"/api/plays?since={num}", headers=auth).get_json()["plays"]
    assert newer == [play("phone-0001", listened=95_000)]


def test_plays_come_in_pages(client, auth):
    client.post("/api/plays", json={"plays": [play(f"device-{i:04d}") for i in range(5)]}, headers=auth)
    first = client.get("/api/plays?limit=3", headers=auth).get_json()
    assert len(first["plays"]) == 3 and first["has_more"] is True
    rest = client.get(f"/api/plays?since={first['num']}&limit=3", headers=auth).get_json()
    assert len(rest["plays"]) == 2 and rest["has_more"] is False


@pytest.mark.parametrize("bad", [
    play("short"), play("phone-0001", started=5), play("phone-0001", listened=-1),
    {**play("phone-0001"), "counted": "yes"}, play("phone 0001!"), "not a dict",
])
def test_bad_plays_are_refused(client, auth, bad):
    resp = client.post("/api/plays", json={"plays": [bad]}, headers=auth)
    assert resp.status_code == 400 and resp.get_json()["code"] == "bad_plays"


def test_plays_need_the_token(client):
    assert client.get("/api/plays").status_code == 401


def add_track(db, track_id, added_at=T0):
    db.upsert_track({"id": track_id, "source": "yt", "source_id": track_id[3:], "source_url": "u", "title": track_id})
    db.conn().execute("UPDATE tracks SET added_at = ? WHERE id = ?", (added_at, track_id))


def test_playlist_items_keep_the_date_they_were_added(config):
    db = Database(config.db_path)
    for tid in ("yt_a", "yt_b", "yt_c"):
        add_track(db, tid)
    pid = str(uuid.uuid4())
    first = db.put_playlist(pid, "P", ["yt_a"], added_at={"yt_a": T0 + 5})
    assert first["added_at"] == {"yt_a": T0 + 5}

    second = db.put_playlist(pid, "P", ["yt_b", "yt_a"], added_at={"yt_a": T0 + 999})
    assert second["added_at"]["yt_a"] == T0 + 5  # kept, not overwritten
    assert second["added_at"]["yt_b"] > T0 + 5  # new: now

    db.delete_track("yt_b")
    assert db.get_playlist(pid)["added_at"] == {"yt_a": T0 + 5}


def test_older_playlist_items_get_their_tracks_library_date(tmp_path):
    path = tmp_path / "library.db"
    Database(path)  # current schema, then make it look like version 2
    conn = sqlite3.connect(path)
    conn.executescript("""
        DROP TABLE playlist_items;
        CREATE TABLE playlist_items (playlist_id TEXT NOT NULL, track_id TEXT NOT NULL,
                                     position INTEGER NOT NULL, PRIMARY KEY (playlist_id, position));
        INSERT INTO tracks (id, source, source_id, source_url, title, added_at, updated_at, seq)
            VALUES ('yt_a', 'yt', 'a', 'u', 'A', 1700000000000, 1, 1);
        INSERT INTO playlists VALUES ('p', 'P', 1, 0, 2);
        INSERT INTO playlist_items VALUES ('p', 'yt_a', 0);
    """)
    conn.commit()
    conn.close()
    assert Database(path).get_playlist("p")["added_at"] == {"yt_a": 1700000000000}


def test_playlist_put_accepts_dates_from_an_offline_device(client, auth, config):
    add_track(Database(config.db_path), "yt_a")
    pid = str(uuid.uuid4())
    body = {"name": "P", "track_ids": ["yt_a"], "added_at": {"yt_a": T0 + 7, "yt_x": "bad"}}
    resp = client.put(f"/api/playlists/{pid}", json=body, headers=auth)
    assert resp.status_code == 200 and resp.get_json()["added_at"] == {"yt_a": T0 + 7}
