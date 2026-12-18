"""Listening online: tracks in the library without a file, streamed from a cache."""
import os
import time

from conftest import FakeDownloader, needs_ffmpeg, wait_for_job

T0 = 1_765_000_000_000
URL = "https://www.youtube.com/watch?v=abcdefghijk"
TRACK = "yt_abcdefghijk"


def add_online(client, auth, **extra):
    return client.post("/api/tracks/online", json={"url": URL, "title": "Piosenka", "artist": "Ktoś",
                                                   "duration_s": 200, **extra}, headers=auth)


def test_added_online_without_a_file(make_app, auth):
    client = make_app(start_workers=False).test_client()
    response = add_online(client, auth)
    assert response.status_code == 201
    track = response.get_json()["track"]
    assert track["id"] == TRACK and track["online"] is True and track["format"] is None
    assert (track["title"], track["artist"], track["duration_s"]) == ("Piosenka", "Ktoś", 200)
    # Devices learn about it like about any track.
    changed = client.get("/api/changes?since=0", headers=auth).get_json()["tracks"]
    assert [t["id"] for t in changed] == [TRACK] and changed[0]["online"] is True
    # Adding it again changes nothing.
    again = add_online(client, auth, title="Inny tytuł")
    assert again.status_code == 200 and again.get_json()["track"]["title"] == "Piosenka"


def test_search_marks_online_tracks(make_app, auth):
    from conftest import FakeProvider, song

    app = make_app(providers={"songs": FakeProvider([song("abcdefghijk"), song("zzzzzzzzzzz")]),
                              "videos": FakeProvider()}, start_workers=False)
    client = app.test_client()
    add_online(client, auth)
    hits = client.get("/api/search?q=x&type=songs", headers=auth).get_json()["results"]
    assert [(h["in_library"], h["online"]) for h in hits] == [(True, True), (False, False)]


@needs_ffmpeg
def test_stream_fetches_once_and_serves_ranges(make_app, auth, config):
    downloader = FakeDownloader()
    client = make_app(downloader=downloader, start_workers=False).test_client()
    add_online(client, auth)
    ready = client.post(f"/api/tracks/{TRACK}/prepare?wait=1", headers=auth)
    assert ready.status_code == 200 and ready.get_json() == {"ready": True}

    token = config.settings.token
    whole = client.get(f"/api/tracks/{TRACK}/stream?token={token}")
    assert whole.status_code == 200 and whole.mimetype == "audio/mp4" and len(whole.data) > 100
    part = client.get(f"/api/tracks/{TRACK}/stream?token={token}", headers={"Range": "bytes=0-9"})
    assert part.status_code == 206 and len(part.data) == 10
    assert downloader.calls == 1
    # The library file endpoint still has nothing: the phone doesn't download online tracks.
    assert client.get(f"/api/tracks/{TRACK}/file", headers=auth).status_code == 404


@needs_ffmpeg
def test_search_result_plays_without_adding(make_app, auth, config):
    downloader = FakeDownloader()
    client = make_app(downloader=downloader, start_workers=False).test_client()
    response = client.post("/api/tracks/yt_zzzzzzzzzzz/prepare?wait=1",
                           json={"url": "https://www.youtube.com/watch?v=zzzzzzzzzzz"}, headers=auth)
    assert response.status_code == 200
    stream = client.get(f"/api/tracks/yt_zzzzzzzzzzz/stream?token={config.settings.token}")
    assert stream.status_code == 200
    assert client.get("/api/tracks/yt_zzzzzzzzzzz", headers=auth).status_code == 404  # not in the library
    # A link to another track doesn't pass for this one.
    wrong = client.post("/api/tracks/sc_123/prepare", json={"url": URL}, headers=auth)
    assert wrong.status_code == 404


def test_failed_fetch_is_reported(make_app, auth):
    from looplane_server.downloader import DownloadError

    downloader = FakeDownloader(fail_times=5, error=DownloadError("Ten film jest prywatny.", retryable=False))
    client = make_app(downloader=downloader, start_workers=False).test_client()
    add_online(client, auth)
    response = client.post(f"/api/tracks/{TRACK}/prepare?wait=1", headers=auth)
    assert response.status_code == 502 and response.get_json()["error"] == "This video is private."


@needs_ffmpeg
def test_download_reuses_the_stream(make_app, auth):
    downloader = FakeDownloader()
    client = make_app(downloader=downloader).test_client()
    add_online(client, auth)
    client.post(f"/api/tracks/{TRACK}/prepare?wait=1", headers=auth)
    response = client.post(f"/api/tracks/{TRACK}/download", headers=auth)
    assert response.status_code == 202
    job = wait_for_job(client, response.get_json()["job"]["id"], auth)
    assert job["status"] == "done"
    track = client.get(f"/api/tracks/{TRACK}", headers=auth).get_json()
    assert track["online"] is False and track["format"] == "m4a" and track["title"] == "Piosenka"
    assert downloader.calls == 1  # fetched once, for listening
    assert client.get(f"/api/tracks/{TRACK}/file", headers=auth).status_code == 200


@needs_ffmpeg
def test_third_play_downloads(make_app, auth):
    client = make_app().test_client()
    add_online(client, auth)

    def play(n, counted=True):
        return {"id": f"phone-000{n}", "track_id": TRACK, "started_at": T0 + n, "listened_ms": 60_000,
                "counted": counted}

    client.post("/api/plays", json={"plays": [play(1), play(2), play(3, counted=False)]}, headers=auth)
    assert client.get("/api/jobs?active=1", headers=auth).get_json()["jobs"] == []
    client.post("/api/plays", json={"plays": [play(4)]}, headers=auth)
    jobs = client.get("/api/jobs", headers=auth).get_json()["jobs"]
    assert len(jobs) == 1
    assert wait_for_job(client, jobs[0]["id"], auth)["status"] == "done"
    assert client.get(f"/api/tracks/{TRACK}", headers=auth).get_json()["online"] is False


def test_old_cache_is_pruned(make_app):
    app = make_app(start_workers=False)
    streams = app.extensions["looplane"].streams
    streams.dir.mkdir(parents=True, exist_ok=True)
    old, fresh = streams.dir / "yt_old.m4a", streams.dir / "yt_new.m4a"
    for path in (old, fresh, streams.dir / "yt_old.json"):
        path.write_bytes(b"x")
    week_ago = time.time() - 7 * 86400
    os.utime(old, (week_ago, week_ago))
    assert streams.prune() == 1
    assert not old.exists() and not (streams.dir / "yt_old.json").exists() and fresh.exists()


def test_names_of_tracks_played_online_outlive_the_cache(make_app, auth):
    app = make_app(downloader=FakeDownloader(), start_workers=False)
    client = app.test_client()
    client.post("/api/tracks/yt_zzzzzzzzzzz/prepare?wait=1",
                json={"url": "https://www.youtube.com/watch?v=zzzzzzzzzzz"}, headers=auth)
    streams = app.extensions["looplane"].streams
    for path in list(streams.dir.glob("yt_zzzzzzzzzzz*")):
        path.unlink()  # pruned from the cache days later
    body = client.post("/api/tracks/names", json={"ids": ["yt_zzzzzzzzzzz", "yt_nothing123"]}, headers=auth)
    assert body.status_code == 200
    names = body.get_json()["names"]
    assert names["yt_zzzzzzzzzzz"] == {"title": "Title zzzzzzzzzzz", "artist": "Artist"}
    assert "yt_nothing123" not in names


def test_names_of_tower_songs_come_from_the_wiki_copy(make_app, auth):
    app = make_app(start_workers=False)
    app.extensions["looplane"].towers.store.save_videos(
        [{"video_id": "abcdefghijk", "title": "Tower Song", "artist": "Band", "duration_s": 100, "playable": True}])
    names = app.test_client().post("/api/tracks/names", json={"ids": [TRACK]}, headers=auth).get_json()["names"]
    assert names[TRACK] == {"title": "Tower Song", "artist": "Band"}


def test_names_need_a_list(make_app, auth):
    client = make_app(start_workers=False).test_client()
    assert client.post("/api/tracks/names", json={"ids": "x"}, headers=auth).status_code == 400
