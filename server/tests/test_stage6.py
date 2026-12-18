"""More sources: engine fallback, other sites, podcasts, Spotify collections, tool updates."""
import http.server
import sys
import threading
import time
import types

import pytest

from conftest import FakeDownloader, FakeProvider, needs_ffmpeg, song, wait_for_job
from looplane_server import tools
from looplane_server.db import Database
from looplane_server.downloader import (BLOCKED_MESSAGE, DownloadError, PodcastDownloader, _safe_id, _source_code,
                                     is_youtube_blocked, web_extractor)
from looplane_server.jobs import JobQueue
from looplane_server.podcasts import Episode, Feed, PodcastError, PodcastService, parse_duration, parse_feed
from looplane_server.spotify import parse_embed_page, spotify_collection
from looplane_server.urls import SourceRef

# -- engines ------------------------------------------------------------------------


class Recorder:
    def __call__(self, status, progress):
        pass


@needs_ffmpeg
def test_youtube_falls_back_to_the_next_engine(config, tmp_path):
    first = FakeDownloader(fail_times=1, error=RuntimeError("BotDetection: sign in to confirm"))
    first.name = "pytubefix"
    second = FakeDownloader()
    second.name = "yt-dlp"
    queue = JobQueue(Database(tmp_path / "db.sqlite"), config, [first, second])
    asked = []
    queue.on_tools_trouble = asked.append
    work = tmp_path / "work"
    work.mkdir()
    result = queue._fetch(SourceRef("yt", "aaaaaaaaaaa", "u"), work, Recorder())
    assert result.audio_path.exists()
    assert (first.calls, second.calls) == (1, 1)
    assert asked and "pytubefix" in asked[0], "YouTube refusing asks for a tools update"


def test_a_permanent_error_does_not_try_other_engines(config, tmp_path):
    first = FakeDownloader(fail_times=5, error=DownloadError("Ten film jest prywatny.", retryable=False))
    second = FakeDownloader()
    queue = JobQueue(Database(tmp_path / "db.sqlite"), config, [first, second])
    with pytest.raises(DownloadError, match="prywatny"):
        queue._fetch(SourceRef("yt", "aaaaaaaaaaa", "u"), tmp_path, Recorder())
    assert second.calls == 0


def test_other_sites_through_ytdlp():
    assert _source_code("ArchiveOrg") == "archiveorg"
    assert _source_code("BandcampWeekly") == "bandcampwe"
    assert _source_code("X") == "web"
    assert _safe_id("12345") == "12345"
    assert _safe_id("a b/c") == "a-b-c"
    assert len(_safe_id("x" * 200)) == 20
    assert web_extractor("https://vimeo.com/76979871") == "Vimeo"
    assert web_extractor("https://example.com/some/page") is None, "arbitrary pages are not downloaded"
    assert web_extractor("https://open.spotify.com/track/4uLU6hMCjMI75M1A2tKUQC") is None
    assert web_extractor("ftp://vimeo.com/1") is None
    assert is_youtube_blocked("YouTube zablokował pobieranie. Spróbuję ponownie za chwilę.")
    assert not is_youtube_blocked("Ten film jest prywatny.")


def test_post_tracks_explains_blocked_sites(make_app, auth, monkeypatch):
    import looplane_server.api as api_module

    def blocked(url):
        raise DownloadError(BLOCKED_MESSAGE, retryable=False)

    monkeypatch.setattr(api_module, "resolve_web", blocked)
    resp = make_app().test_client().post("/api/tracks", json={"url": "https://www.newgrounds.com/audio/listen/1"},
                                         headers=auth)
    assert resp.status_code == 400
    assert resp.get_json()["code"] == "unresolved_url"
    assert "bot protection" in resp.get_json()["error"]


# -- podcasts -----------------------------------------------------------------------

RSS = """<?xml version="1.0" encoding="UTF-8"?>
<rss version="2.0" xmlns:itunes="http://www.itunes.com/dtds/podcast-1.0.dtd">
<channel>
  <title>Rozmowy o muzyce</title>
  <itunes:author>Radio Looplane</itunes:author>
  <itunes:image href="https://example.com/cover.jpg"/>
  <description>Co tydzień nowy odcinek.</description>
  <item>
    <title>Odcinek 2: Żółć</title>
    <guid>ep-2</guid>
    <pubDate>Tue, 08 Dec 2026 10:00:00 GMT</pubDate>
    <itunes:duration>1:02:03</itunes:duration>
    <enclosure url="https://example.com/ep2.mp3" type="audio/mpeg" length="1000"/>
  </item>
  <item>
    <title>Odcinek 1</title>
    <guid>ep-1</guid>
    <pubDate>Tue, 01 Dec 2026 10:00:00 GMT</pubDate>
    <itunes:duration>3600</itunes:duration>
    <enclosure url="https://example.com/ep1.mp3" type="audio/mpeg" length="1000"/>
  </item>
  <item><title>Bez pliku</title><guid>text</guid></item>
</channel>
</rss>"""


def test_parse_feed():
    feed = parse_feed(RSS.encode("utf-8"), "https://example.com/feed.xml")
    assert feed.title == "Rozmowy o muzyce"
    assert feed.author == "Radio Looplane"
    assert feed.image_url == "https://example.com/cover.jpg"
    assert [e.title for e in feed.episodes] == ["Odcinek 2: Żółć", "Odcinek 1"], "items without audio are skipped"
    assert feed.episodes[0].duration_s == 3723
    assert feed.episodes[0].published_at > feed.episodes[1].published_at
    assert parse_duration("45:10") == 2710 and parse_duration(None) is None and parse_duration("x") is None
    with pytest.raises(PodcastError):
        parse_feed(b"<html><body>nope</body></html>", "https://example.com/")


def episode(n, day):
    return Episode(f"e{n}", f"Odcinek {n}", f"https://example.com/{n}.mp3", day * 86400000, 1800, None)


class FakeFeeds:
    def __init__(self):
        self.feeds = {}

    def __call__(self, url):
        if url not in self.feeds:
            raise PodcastError("To nie jest kanał RSS podcastu.")
        return self.feeds[url]


def test_subscribe_refresh_and_auto_download(tmp_path):
    db = Database(tmp_path / "db.sqlite")
    submitted = []

    def submit(ref, hints):
        submitted.append((ref, hints))
        return "job", None

    feeds = FakeFeeds()
    feeds.feeds["https://p/feed"] = Feed("Pod", "Autor", "https://p/img.jpg", None, [episode(1, 1), episode(2, 2)])
    service = PodcastService(db, submit, fetch=feeds)
    podcast = service.subscribe("https://p/feed")
    assert podcast["episodes"] == 2
    assert [r.source_id for r, _ in submitted] == ["e2"], "only the newest episode comes down by itself"
    assert submitted[0][0].source == "pod" and submitted[0][1]["album"] == "Pod"
    assert service.subscribe("https://p/feed")["id"] == podcast["id"], "subscribing twice keeps one"

    feeds.feeds["https://p/feed"] = Feed("Pod", "Autor", None, None, [episode(1, 1), episode(2, 2), episode(3, 3)])
    assert service.refresh(podcast["id"]) == 1
    assert [r.source_id for r, _ in submitted] == ["e2", "e3"]
    assert service.refresh(podcast["id"]) == 0

    service.set_auto_download(podcast["id"], False)
    feeds.feeds["https://p/feed"].episodes.append(episode(4, 4))
    assert service.refresh(podcast["id"]) == 1
    assert len(submitted) == 2, "auto download off: new episodes are only listed"
    assert [e["id"] for e in service.episodes(podcast["id"])] == ["e4", "e3", "e2", "e1"]

    with pytest.raises(PodcastError):
        service.subscribe("https://nope/feed")
    assert service.unsubscribe(podcast["id"])
    assert service.list() == []


@needs_ffmpeg
def test_podcast_api_and_download(make_app, auth, tmp_path):
    from conftest import make_tone

    audio = make_tone(tmp_path / "ep.m4a", seconds=1.0).read_bytes()

    class Handler(http.server.BaseHTTPRequestHandler):
        def do_GET(self):
            if self.path == "/feed.xml":
                body = RSS.replace("https://example.com/ep2.mp3", f"http://127.0.0.1:{port}/ep2.m4a").encode()
                kind = "application/rss+xml"
            elif self.path == "/ep2.m4a":
                body, kind = audio, "audio/mp4"
            else:
                self.send_error(404)
                return
            self.send_response(200)
            self.send_header("Content-Type", kind)
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            self.wfile.write(body)

        def log_message(self, *args):
            pass

    httpd = http.server.ThreadingHTTPServer(("127.0.0.1", 0), Handler)
    port = httpd.server_address[1]
    threading.Thread(target=httpd.serve_forever, daemon=True).start()
    try:
        app = make_app()
        services = app.extensions["looplane"]
        services.queue.downloaders = [PodcastDownloader()]
        client = app.test_client()
        resp = client.post("/api/podcasts", json={"url": f"http://127.0.0.1:{port}/feed.xml"}, headers=auth)
        assert resp.status_code == 201, resp.get_json()
        podcast = resp.get_json()
        assert podcast["title"] == "Rozmowy o muzyce" and podcast["auto_download"] is True

        episodes = client.get(f"/api/podcasts/{podcast['id']}/episodes", headers=auth).get_json()["episodes"]
        newest = episodes[0]
        assert newest["title"] == "Odcinek 2: Żółć"
        # The newest episode was queued on subscribe; wait for it like a client would.
        job = client.post(f"/api/podcasts/{podcast['id']}/episodes/{newest['id']}/download", headers=auth).get_json()
        if job["status"] == "queued":
            job = wait_for_job(client, job["job"]["id"], auth)
            track = client.get(f"/api/tracks/{job['track_id']}", headers=auth).get_json()
        else:
            track = job["track"]
        assert track["id"] == newest["track_id"] and track["id"].startswith("pod_")
        assert (track["title"], track["album"]) == ("Odcinek 2: Żółć", "Rozmowy o muzyce")
        listed = client.get(f"/api/podcasts/{podcast['id']}/episodes", headers=auth).get_json()["episodes"]
        assert listed[0]["in_library"] is True

        assert client.patch(f"/api/podcasts/{podcast['id']}", json={"auto_download": False},
                            headers=auth).get_json()["auto_download"] is False
        assert client.post("/api/podcasts", json={"url": f"http://127.0.0.1:{port}/missing"},
                           headers=auth).get_json()["code"] == "bad_feed"
        assert client.delete(f"/api/podcasts/{podcast['id']}", headers=auth).status_code == 200
        assert client.get(f"/api/podcasts/{podcast['id']}/episodes", headers=auth).status_code == 404
        assert client.get(f"/api/tracks/{track['id']}", headers=auth).get_json()["deleted"] is False, \
            "unsubscribing keeps downloaded episodes"
    finally:
        httpd.shutdown()


# -- Spotify ------------------------------------------------------------------------

EMBED = """<html><script id="__NEXT_DATA__" type="application/json">{"props":{"pageProps":{"state":{"data":{"entity":
{"type":"album","name":"Discovery","subtitle":"Daft Punk","coverArt":{"sources":[{"url":"small","width":64},
{"url":"big","width":640}]},"trackList":[
{"uri":"spotify:track:0DiWol3AO6WpXZgp0goxAV","title":"One More Time","subtitle":"Daft Punk","duration":320357},
{"uri":"spotify:episode:xyz","title":"Podcast","subtitle":"x","duration":1},
{"uri":"spotify:track:2VEZx7NWsZ1D0eJ4uv5Fym","title":"Aerodynamic","subtitle":"Daft Punk","duration":212546}
]}}}}}}</script></html>"""


def test_spotify_collections():
    assert spotify_collection("https://open.spotify.com/album/2noRn2Aes5aoNVsU6iWThc?si=x") == ("album", "2noRn2Aes5aoNVsU6iWThc")
    assert spotify_collection("https://open.spotify.com/intl-pl/playlist/37i9dQZF1DXcBWIGoYBM5M") == \
        ("playlist", "37i9dQZF1DXcBWIGoYBM5M")
    assert spotify_collection("spotify:playlist:37i9dQZF1DXcBWIGoYBM5M") == ("playlist", "37i9dQZF1DXcBWIGoYBM5M")
    assert spotify_collection("https://open.spotify.com/track/0DiWol3AO6WpXZgp0goxAV") is None

    album = parse_embed_page("album", "2noRn2Aes5aoNVsU6iWThc", EMBED)
    assert (album["name"], album["owner"], album["image"]) == ("Discovery", "Daft Punk", "big")
    assert [t["title"] for t in album["tracks"]] == ["One More Time", "Aerodynamic"]
    assert album["tracks"][0]["duration_s"] == 320 and album["tracks"][0]["album"] == "Discovery"


def test_spotify_match_many(make_app, auth):
    app = make_app()
    app.extensions["looplane"].search.providers["songs"] = FakeProvider([song("aaaaaaaaaaa", "One More Time")])
    client = app.test_client()
    body = client.post("/api/spotify/match", headers=auth, json={"tracks": [
        {"title": "One More Time", "artist": "Artist", "duration_s": 200}, {"title": ""}]}).get_json()
    assert len(body["results"]) == 2
    assert body["results"][0]["candidates"][0]["track_id"] == "yt_aaaaaaaaaaa"
    assert body["results"][0]["candidates"][0]["score"] > 0.8
    assert body["results"][1]["candidates"] == []
    assert client.post("/api/spotify/match", headers=auth, json={"tracks": [{}] * 11}).status_code == 400


# -- tools ----------------------------------------------------------------------------


def test_rw_lock_lets_the_writer_wait_for_readers():
    lock = tools.ReadWriteLock()
    order = []
    with lock.reading():
        def writer():
            with lock.writing():
                order.append("write")

        thread = threading.Thread(target=writer)
        thread.start()
        time.sleep(0.1)
        order.append("read done")
    thread.join(2)
    assert order == ["read done", "write"]
    with lock.reading():
        with pytest.raises(TimeoutError):
            with lock.writing(timeout=0.05):
                pass


def test_update_reloads_tools(tmp_path, monkeypatch):
    calls = []

    class Done:
        returncode = 0
        stdout = stderr = ""

    updater = tools.ToolsUpdater(tmp_path / "tools.json", run_pip=lambda: calls.append(1) or Done())
    assert updater.due()
    sys.modules["yt_dlp.looplane_test_dummy"] = types.ModuleType("yt_dlp.looplane_test_dummy")
    summary = updater.update_now(wait_s=1)
    assert calls == [1]
    assert "yt_dlp.looplane_test_dummy" not in sys.modules, "old modules are dropped so new code loads"
    assert summary == "Narzędzia są aktualne."
    assert not updater.due(), "next update in a week"
    assert updater.status()["last_result"] == summary

    updater.request_soon("test")
    assert not updater.due(), "just updated: asking again does not loop"
    monkeypatch.setattr(tools.time, "time", lambda: time.time_ns() / 1e9 + 7 * 3600)
    updater.request_soon("YouTube blocks")
    assert updater.due()


def test_tools_endpoint(make_app, auth):
    body = make_app().test_client().get("/api/tools", headers=auth).get_json()
    assert set(body["versions"]) == {"yt-dlp", "pytubefix"}
