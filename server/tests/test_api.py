import threading
import uuid

import pytest
from mutagen.mp4 import MP4

from conftest import FakeDownloader, FakeProvider, needs_ffmpeg, song, wait_for_job
from looplane_server.app import is_home_network
from looplane_server.downloader import DownloadError

YT = "https://youtu.be/jNQXAC9IVRw?si=x"


@pytest.fixture
def app(make_app):
    return make_app()


@pytest.fixture
def client(app):
    return app.test_client()


# -- access control -----------------------------------------------------------

def test_json_declares_utf8(client):
    assert client.get("/api/health").headers["Content-Type"] == "application/json; charset=utf-8"


def test_health_is_public_but_details_need_token(client, auth):
    body = client.get("/api/health").get_json()
    assert body["status"] == "ok" and body["authenticated"] is False and "seq" not in body
    body = client.get("/api/health", headers=auth).get_json()
    assert body["authenticated"] is True and body["seq"] == 0


@pytest.mark.parametrize("path", ["/api/changes", "/api/search?q=x", "/api/playlists", "/api/jobs"])
def test_api_requires_token(client, path):
    resp = client.get(path)
    assert resp.status_code == 401
    assert resp.get_json()["code"] == "unauthorized"
    assert client.get(path, headers={"X-Auth-Token": "wrong"}).status_code == 401


def test_query_token_only_for_file_and_cover(client, config):
    token = config.settings.token
    assert client.get(f"/api/changes?token={token}").status_code == 401
    assert client.get(f"/api/tracks/yt_jNQXAC9IVRw/cover?token={token}").status_code == 404  # authorised, no cover


@pytest.mark.parametrize(
    "address, allowed",
    [("127.0.0.1", True), ("::1", True), ("192.168.1.20", True), ("10.0.0.5", True), ("172.20.1.1", True),
     ("100.101.102.103", True), ("fd7a:115c:a1e0::1", True), ("::ffff:192.168.1.2", True),
     ("8.8.8.8", False), ("2001:4860:4860::8888", False), ("garbage", False)],
)
def test_home_network_filter(address, allowed):
    assert is_home_network(address) is allowed


def test_requests_from_internet_are_refused(client, auth):
    resp = client.get("/api/health", headers=auth, environ_base={"REMOTE_ADDR": "8.8.8.8"})
    assert resp.status_code == 403
    resp = client.get("/api/health", headers=auth, environ_base={"REMOTE_ADDR": "100.64.1.2"})
    assert resp.status_code == 200


def test_legacy_endpoints_need_token_off_this_pc(client, auth):
    lan = {"REMOTE_ADDR": "192.168.1.20"}
    assert client.post("/video_info", json={}, environ_base=lan).status_code == 401
    assert client.post("/video_info", json={}, headers=auth, environ_base=lan).status_code == 400


# -- adding tracks ------------------------------------------------------------

def test_add_track_rejects_bad_urls(client, auth):
    assert client.post("/api/tracks", json={}, headers=auth).get_json()["code"] == "missing_url"
    resp = client.post("/api/tracks", json={"url": "https://example.com/some/page"}, headers=auth)
    assert resp.status_code == 400 and resp.get_json()["code"] == "unsupported_url"


@needs_ffmpeg
def test_add_download_stream_and_dedupe(client, auth, config):
    config.settings.loudnorm = True
    resp = client.post("/api/tracks", json={"url": YT, "title": "Zoo", "artist": "Jawed"}, headers=auth)
    assert resp.status_code == 202
    job = resp.get_json()["job"]
    assert job["status"] == "queued" and job["title"] == "Zoo"

    done = wait_for_job(client, job["id"], auth)
    assert done["status"] == "done" and done["track_id"] == "yt_jNQXAC9IVRw" and done["progress"] == 1.0

    track = client.get("/api/tracks/yt_jNQXAC9IVRw", headers=auth).get_json()
    assert track["title"] == "Zoo" and track["artist"] == "Jawed" and track["deleted"] is False
    path = config.tracks_dir / "yt_jNQXAC9IVRw.m4a"
    assert path.exists() and track["size_bytes"] == path.stat().st_size
    assert track["format"] == "m4a" and isinstance(track["gain_db"], float)
    tags = MP4(path).tags
    assert tags["\xa9nam"] == ["Zoo"] and tags["\xa9ART"] == ["Jawed"]

    # Same song again, via another link form: no second download.
    again = client.post("/api/tracks", json={"url": "https://music.youtube.com/watch?v=jNQXAC9IVRw"}, headers=auth)
    assert again.status_code == 200 and again.get_json()["status"] == "exists"

    full = client.get("/api/tracks/yt_jNQXAC9IVRw/file", headers=auth)
    assert full.status_code == 200 and full.mimetype == "audio/mp4"
    assert len(full.data) == track["size_bytes"]

    part = client.get("/api/tracks/yt_jNQXAC9IVRw/file", headers={**auth, "Range": "bytes=10-109"})
    assert part.status_code == 206
    assert part.data == full.data[10:110]
    assert part.headers["Content-Range"] == f"bytes 10-109/{track['size_bytes']}"

    resumed = client.get("/api/tracks/yt_jNQXAC9IVRw/file", headers={**auth, "Range": "bytes=100-"})
    assert resumed.data == full.data[100:]

    import hashlib
    assert hashlib.sha256(full.data).hexdigest() == track["sha256"]


@needs_ffmpeg
def test_parallel_submits_download_once(make_app, auth):
    downloader = FakeDownloader(delay=0.3)
    app = make_app(downloader)
    results = []

    def submit():
        with app.test_client() as c:
            results.append(c.post("/api/tracks", json={"url": YT}, headers=auth).get_json())

    threads = [threading.Thread(target=submit) for _ in range(5)]
    for t in threads:
        t.start()
    for t in threads:
        t.join()
    job_ids = {r["job"]["id"] for r in results if "job" in r}
    assert len(job_ids) == 1
    wait_for_job(app.test_client(), job_ids.pop(), auth)
    assert downloader.calls == 1


@needs_ffmpeg
def test_transient_errors_are_retried(make_app, auth):
    downloader = FakeDownloader(fail_times=2)
    client = make_app(downloader).test_client()
    job = client.post("/api/tracks", json={"url": YT}, headers=auth).get_json()["job"]
    done = wait_for_job(client, job["id"], auth)
    assert done["status"] == "done" and done["attempts"] == 3 and downloader.calls == 3


def test_retries_stop_after_max_attempts(make_app, auth, config):
    config.settings.max_attempts = 2
    downloader = FakeDownloader(fail_times=99)
    client = make_app(downloader).test_client()
    job = client.post("/api/tracks", json={"url": YT}, headers=auth).get_json()["job"]
    done = wait_for_job(client, job["id"], auth)
    assert done["status"] == "error" and done["attempts"] == 2
    assert "internet connection" in done["error"]


def test_permanent_errors_fail_at_once(make_app, auth):
    downloader = FakeDownloader(fail_times=99, error=DownloadError("Ten film jest prywatny.", retryable=False))
    client = make_app(downloader).test_client()
    job = client.post("/api/tracks", json={"url": YT}, headers=auth).get_json()["job"]
    done = wait_for_job(client, job["id"], auth)
    assert done["status"] == "error" and done["attempts"] == 1 and done["error"] == "This video is private."


@needs_ffmpeg
def test_delete_track_tombstones_and_removes_file(client, auth, config):
    job = client.post("/api/tracks", json={"url": YT}, headers=auth).get_json()["job"]
    wait_for_job(client, job["id"], auth)
    seq_before = client.get("/api/changes", headers=auth).get_json()["seq"]

    resp = client.delete("/api/tracks/yt_jNQXAC9IVRw", headers=auth)
    assert resp.status_code == 200 and resp.get_json()["deleted"] is True
    assert not (config.tracks_dir / "yt_jNQXAC9IVRw.m4a").exists()
    assert client.get("/api/tracks/yt_jNQXAC9IVRw/file", headers=auth).status_code == 404

    changes = client.get(f"/api/changes?since={seq_before}", headers=auth).get_json()
    assert [(t["id"], t["deleted"]) for t in changes["tracks"]] == [("yt_jNQXAC9IVRw", True)]

    # Adding it again downloads it again.
    again = client.post("/api/tracks", json={"url": YT}, headers=auth)
    assert again.status_code == 202


def test_bad_track_ids_are_404(client, auth):
    assert client.get("/api/tracks/..%2F..%2Fconfig/file", headers=auth).status_code == 404
    assert client.delete("/api/tracks/yt_missing", headers=auth).status_code == 404


# -- search -------------------------------------------------------------------

def test_search_marks_tracks_already_in_library(make_app, auth):
    app = make_app()
    svc = app.extensions["looplane"]
    svc.search.providers["songs"] = FakeProvider([song("aaaaaaaaaaa"), song("bbbbbbbbbbb")])
    svc.db.upsert_track({"id": "yt_bbbbbbbbbbb", "source": "yt", "source_id": "bbbbbbbbbbb",
                         "source_url": "u", "title": "B"})
    body = app.test_client().get("/api/search?q=test&type=songs", headers=auth).get_json()
    assert [(r["track_id"], r["in_library"]) for r in body["results"]] == [
        ("yt_aaaaaaaaaaa", False), ("yt_bbbbbbbbbbb", True)]


def test_search_validation_and_failures(make_app, auth):
    app = make_app()
    client = app.test_client()
    assert client.get("/api/search?q=", headers=auth).get_json()["code"] == "missing_query"
    assert client.get("/api/search?q=x&type=albums", headers=auth).get_json()["code"] == "bad_type"
    app.extensions["looplane"].search.providers["videos"] = FakeProvider(exc=RuntimeError("boom"))
    resp = client.get("/api/search?q=x&type=videos", headers=auth)
    assert resp.status_code == 502 and resp.get_json()["code"] == "search_failed"


# -- playlists ----------------------------------------------------------------

def test_playlist_endpoints(make_app, auth):
    app = make_app()
    db = app.extensions["looplane"].db
    db.upsert_track({"id": "yt_aaaaaaaaaaa", "source": "yt", "source_id": "aaaaaaaaaaa",
                     "source_url": "u", "title": "A"})
    client = app.test_client()
    pid = str(uuid.uuid4())

    resp = client.put(f"/api/playlists/{pid}", json={"name": "Do biegania", "track_ids": ["yt_aaaaaaaaaaa"],
                                                      "updated_at": 2000}, headers=auth)
    assert resp.status_code == 200 and resp.get_json()["name"] == "Do biegania"
    assert client.get(f"/api/playlists/{pid}", headers=auth).get_json()["track_ids"] == ["yt_aaaaaaaaaaa"]
    assert [p["id"] for p in client.get("/api/playlists", headers=auth).get_json()["playlists"]] == [pid]

    stale = client.put(f"/api/playlists/{pid}", json={"name": "Stara", "updated_at": 1000}, headers=auth)
    assert stale.status_code == 409 and stale.get_json()["playlist"]["name"] == "Do biegania"

    unknown = client.put(f"/api/playlists/{pid}", json={"name": "X", "track_ids": ["yt_nope"]}, headers=auth)
    assert unknown.status_code == 400 and unknown.get_json()["track_ids"] == ["yt_nope"]

    assert client.put("/api/playlists/not-a-uuid", json={"name": "X"}, headers=auth).status_code == 400
    assert client.put(f"/api/playlists/{pid}", json={"name": ""}, headers=auth).status_code == 400

    assert client.delete(f"/api/playlists/{pid}?updated_at=1500", headers=auth).status_code == 409
    gone = client.delete(f"/api/playlists/{pid}", headers=auth)
    assert gone.status_code == 200 and gone.get_json()["deleted"] is True
    assert client.get("/api/playlists", headers=auth).get_json()["playlists"] == []
    changes = client.get("/api/changes", headers=auth).get_json()
    assert changes["playlists"][0]["deleted"] is True


# -- radio --------------------------------------------------------------------

def test_radio_for_youtube_and_other_tracks(make_app, auth):
    from looplane_server.search import parse_length, song_from_watch
    assert parse_length("3:15") == 195 and parse_length("1:02:03") == 3723 and parse_length("x") is None
    hit = song_from_watch({"videoId": "ccccccccccc", "title": "T", "length": "2:00",
                           "artists": [{"name": "A"}], "thumbnail": [{"url": "s"}, {"url": "big"}]})
    assert (hit.duration_s, hit.artist, hit.thumbnail) == (120, "A", "big")

    app = make_app()
    svc = app.extensions["looplane"]
    provider = FakeProvider([song("ddddddddddd")], radio_results=[song("aaaaaaaaaaa"), song("bbbbbbbbbbb"), song("ccccccccccc")])
    svc.search.providers["songs"] = provider
    svc.db.upsert_track({"id": "yt_aaaaaaaaaaa", "source": "yt", "source_id": "aaaaaaaaaaa", "source_url": "u", "title": "A"})
    svc.db.upsert_track({"id": "yt_bbbbbbbbbbb", "source": "yt", "source_id": "bbbbbbbbbbb", "source_url": "u", "title": "B"})
    svc.db.upsert_track({"id": "sc_1", "source": "sc", "source_id": "1", "source_url": "u", "title": "Mori", "artist": "X"})
    client = app.test_client()

    body = client.get("/api/radio?track_id=yt_aaaaaaaaaaa", headers=auth).get_json()
    assert provider.radio_seeds == ["aaaaaaaaaaa"]
    assert [(r["track_id"], r["in_library"]) for r in body["results"]] == [
        ("yt_bbbbbbbbbbb", True), ("yt_ccccccccccc", False)], "the seed itself is left out"

    client.get("/api/radio?track_id=sc_1", headers=auth)
    assert provider.radio_seeds[-1] == "ddddddddddd", "SoundCloud track is matched on YouTube Music first"

    assert client.get("/api/radio?track_id=yt_zzzzzzzzzzz", headers=auth).status_code == 404
    provider.exc = RuntimeError("boom")
    assert client.get("/api/radio?track_id=yt_aaaaaaaaaaa", headers=auth).get_json()["code"] == "search_failed"
