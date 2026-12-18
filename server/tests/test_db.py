import threading
import uuid

import pytest

from looplane_server.db import Database, PlaylistConflict, UnknownTracks
from looplane_server.urls import SourceRef


@pytest.fixture
def db(tmp_path):
    return Database(tmp_path / "library.db")


def add_track(db, video_id, **extra):
    return db.upsert_track({
        "id": f"yt_{video_id}", "source": "yt", "source_id": video_id,
        "source_url": f"https://www.youtube.com/watch?v={video_id}", "title": f"T {video_id}",
        "file_path": f"tracks/yt_{video_id}.mp3", **extra,
    })


def test_every_change_gets_a_new_seq(db):
    assert db.current_seq() == 0
    a = add_track(db, "aaaaaaaaaaa")
    b = add_track(db, "bbbbbbbbbbb")
    a2 = add_track(db, "aaaaaaaaaaa", title="renamed")
    assert (a["seq"], b["seq"], a2["seq"]) == (1, 2, 3)
    assert a2["added_at"] == a["added_at"]
    assert db.current_seq() == 3


def test_seq_is_unique_under_concurrent_writes(db):
    def worker(n):
        for i in range(20):
            add_track(db, f"{n:02d}{i:09d}")

    threads = [threading.Thread(target=worker, args=(n,)) for n in range(5)]
    for t in threads:
        t.start()
    for t in threads:
        t.join()
    seqs = [row["seq"] for row in db.list_tracks()]
    assert len(seqs) == 100 == len(set(seqs))
    assert db.current_seq() == 100


def test_delete_is_a_tombstone_and_appears_in_changes(db):
    add_track(db, "aaaaaaaaaaa")
    before = db.current_seq()
    assert db.delete_track("yt_aaaaaaaaaaa")["deleted"] == 0
    assert db.delete_track("yt_aaaaaaaaaaa") is None  # already deleted
    assert db.list_tracks() == []
    changes = db.changes(before)
    assert [t["id"] for t in changes["tracks"]] == ["yt_aaaaaaaaaaa"]
    assert changes["tracks"][0]["deleted"] is True
    assert "file_path" not in changes["tracks"][0]


def test_re_adding_a_deleted_track_undeletes_it(db):
    add_track(db, "aaaaaaaaaaa")
    db.delete_track("yt_aaaaaaaaaaa")
    row = add_track(db, "aaaaaaaaaaa")
    assert row["deleted"] == 0
    assert db.library_ids(["yt_aaaaaaaaaaa"]) == {"yt_aaaaaaaaaaa"}


def test_changes_pagination_covers_everything_once(db):
    for i in range(7):
        add_track(db, f"{i:011d}")
    pid = str(uuid.uuid4())
    db.put_playlist(pid, "Mix", ["yt_00000000001"])
    seen, since, rounds = [], 0, 0
    while True:
        page = db.changes(since, limit=3)
        seen += [t["id"] for t in page["tracks"]] + [p["id"] for p in page["playlists"]]
        since = page["seq"]
        rounds += 1
        if not page["has_more"]:
            break
    assert rounds == 3
    assert len(seen) == 8 == len(set(seen))
    assert since == db.current_seq()
    assert db.changes(since) == {"tracks": [], "playlists": [], "seq": since, "has_more": False}


def test_changes_since_in_the_future_keeps_client_seq(db):
    add_track(db, "aaaaaaaaaaa")
    assert db.changes(50)["seq"] == 50


def test_playlist_put_get_and_order(db):
    add_track(db, "aaaaaaaaaaa")
    add_track(db, "bbbbbbbbbbb")
    pid = str(uuid.uuid4())
    ids = ["yt_bbbbbbbbbbb", "yt_aaaaaaaaaaa", "yt_bbbbbbbbbbb"]
    created = db.put_playlist(pid, "Mix", ids, updated_at=1000)
    assert created["track_ids"] == ids
    assert db.get_playlist(pid)["track_ids"] == ids
    assert [p["id"] for p in db.list_playlists()] == [pid]


def test_playlist_last_write_wins(db):
    pid = str(uuid.uuid4())
    db.put_playlist(pid, "New", [], updated_at=2000)
    with pytest.raises(PlaylistConflict) as info:
        db.put_playlist(pid, "Old", [], updated_at=1000)
    assert info.value.current["name"] == "New"
    assert db.put_playlist(pid, "Newer", [], updated_at=3000)["name"] == "Newer"


def test_playlist_delete_and_resurrect(db):
    pid = str(uuid.uuid4())
    db.put_playlist(pid, "Mix", [], updated_at=1000)
    with pytest.raises(PlaylistConflict):
        db.delete_playlist(pid, updated_at=500)
    deleted = db.delete_playlist(pid, updated_at=2000)
    assert deleted["deleted"] is True
    assert db.list_playlists() == []
    assert db.delete_playlist(str(uuid.uuid4())) is None
    back = db.put_playlist(pid, "Back", [], updated_at=3000)
    assert back["deleted"] is False


def test_playlist_rejects_unknown_tracks(db):
    with pytest.raises(UnknownTracks) as info:
        db.put_playlist(str(uuid.uuid4()), "Mix", ["yt_nope"])
    assert info.value.track_ids == ["yt_nope"]


def test_enqueue_dedupes_active_jobs_and_finished_tracks(db):
    ref = SourceRef("yt", "aaaaaaaaaaa", "https://www.youtube.com/watch?v=aaaaaaaaaaa")
    kind1, job1 = db.enqueue(ref, {}, track_ready=lambda row: True)
    kind2, job2 = db.enqueue(ref, {}, track_ready=lambda row: True)
    assert kind1 == kind2 == "job" and job1["id"] == job2["id"]

    db.update_job(job1["id"], status="done")
    add_track(db, "aaaaaaaaaaa")
    kind3, row = db.enqueue(ref, {}, track_ready=lambda row: True)
    assert kind3 == "track" and row["id"] == "yt_aaaaaaaaaaa"

    # Track row exists but its file is gone: download again.
    kind4, job4 = db.enqueue(ref, {}, track_ready=lambda row: False)
    assert kind4 == "job" and job4["id"] != job1["id"]


def test_claim_and_reset_interrupted_jobs(db):
    ref = SourceRef("yt", "aaaaaaaaaaa", "u")
    _, job = db.enqueue(ref, {}, track_ready=lambda row: False)
    claimed = db.claim_next_job()
    assert claimed["id"] == job["id"] and claimed["status"] == "downloading" and claimed["attempts"] == 1
    assert db.claim_next_job() is None
    assert db.reset_interrupted_jobs() == 1
    assert db.get_job(job["id"])["status"] == "queued"


def test_retry_waits_for_next_attempt_time(db):
    _, job = db.enqueue(SourceRef("yt", "aaaaaaaaaaa", "u"), {}, track_ready=lambda row: False)
    db.claim_next_job()
    db.update_job(job["id"], status="queued", next_attempt_at=10_000)
    assert db.claim_next_job(now=9_999) is None
    assert db.claim_next_job(now=10_000)["attempts"] == 2


def test_deleting_a_track_removes_it_from_playlists(db):
    for vid in ("aaaaaaaaaaa", "bbbbbbbbbbb", "ccccccccccc"):
        add_track(db, vid)
    pid = str(uuid.uuid4())
    db.put_playlist(pid, "Mix", ["yt_aaaaaaaaaaa", "yt_bbbbbbbbbbb", "yt_ccccccccccc", "yt_bbbbbbbbbbb"], updated_at=1000)
    before = db.get_playlist(pid)["seq"]
    db.delete_track("yt_bbbbbbbbbbb")
    playlist = db.get_playlist(pid)
    assert playlist["track_ids"] == ["yt_aaaaaaaaaaa", "yt_ccccccccccc"]
    assert playlist["seq"] > before
    assert playlist["updated_at"] >= 1000
    assert any(p["id"] == pid for p in db.changes(before)["playlists"])
