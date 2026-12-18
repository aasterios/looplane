"""SoundCloud and Spotify: link parsing, search filtering, matching, API."""
import pytest

from looplane_server import api as api_module
from looplane_server.downloader import DownloadError
from looplane_server.search import SearchResult, track_from_soundcloud
from looplane_server.spotify import SpotifyTrack, fold, match_score, parse_track_page
from looplane_server.urls import SourceRef, is_spotify_url, needs_resolve, parse_source, spotify_track_id

from conftest import FakeDownloader, FakeProvider, needs_ffmpeg, wait_for_job


# -- links ----------------------------------------------------------------------

@pytest.mark.parametrize(
    "url, track_id, resolve",
    [
        ("https://api.soundcloud.com/tracks/soundcloud%3Atracks%3A1179218542", "sc_1179218542", False),
        ("https://api.soundcloud.com/tracks/42", "sc_42", False),
        ("https://soundcloud.com/billieeilish/bad-guy", None, True),
        ("https://m.soundcloud.com/a-b/c_d?in=x/sets/y", None, True),
        ("https://on.soundcloud.com/AbC12", None, True),
    ],
)
def test_soundcloud_links(url, track_id, resolve):
    ref = parse_source(url)
    assert ref is not None and ref.source == "sc"
    assert needs_resolve(ref) is resolve
    if track_id:
        assert ref.track_id == track_id


@pytest.mark.parametrize("url", [
    "https://soundcloud.com/artist/sets/album",
    "https://soundcloud.com/artist/likes",
    "https://soundcloud.com/artist",
])
def test_soundcloud_non_track_links(url):
    assert parse_source(url) is None


def test_spotify_links():
    assert spotify_track_id("https://open.spotify.com/intl-pl/track/4cOdK2wGLETKBW3PvgPWqT?si=x") == "4cOdK2wGLETKBW3PvgPWqT"
    assert spotify_track_id("spotify:track:4cOdK2wGLETKBW3PvgPWqT") == "4cOdK2wGLETKBW3PvgPWqT"
    assert spotify_track_id("https://open.spotify.com/album/4cOdK2wGLETKBW3PvgPWqT") is None
    assert is_spotify_url("https://open.spotify.com/playlist/37i9dQZF1DXcBWIGoYBM5M")
    assert parse_source("https://open.spotify.com/track/4cOdK2wGLETKBW3PvgPWqT") is None


# -- SoundCloud search ------------------------------------------------------------

def sc_track(track_id=123, policy="ALLOW", snipped=(False, False), **extra):
    return {
        "id": track_id,
        "kind": "track",
        "title": "Billie Eilish - Bad Guy",
        "user": {"username": "/", "avatar_url": "https://i1.sndcdn.com/avatars-x-large.jpg"},
        "duration": 210368,
        "policy": policy,
        "permalink_url": f"https://soundcloud.com/user/bad-guy-{track_id}",
        "artwork_url": "https://i1.sndcdn.com/artworks-abc-large.jpg",
        "media": {"transcodings": [{"snipped": s} for s in snipped]},
        **extra,
    }


def test_soundcloud_track_becomes_result():
    result = track_from_soundcloud(sc_track())
    assert result.track_id == "sc_123"
    assert (result.title, result.artist) == ("Bad Guy", "Billie Eilish")
    assert result.duration_s == 210
    assert result.thumbnail == "https://i1.sndcdn.com/artworks-abc-t500x500.jpg"
    assert result.url == "https://soundcloud.com/user/bad-guy-123"


def test_soundcloud_drops_repeated_artist_from_title():
    result = track_from_soundcloud(sc_track(publisher_metadata={"artist": "Billie Eilish"}))
    assert (result.title, result.artist) == ("Bad Guy", "Billie Eilish")


def test_soundcloud_publisher_artist_wins():
    result = track_from_soundcloud(sc_track(title="Halo", publisher_metadata={"artist": "Beyoncé"}))
    assert (result.title, result.artist) == ("Halo", "Beyoncé")


@pytest.mark.parametrize("track", [
    sc_track(policy="SNIP"),
    sc_track(policy="BLOCK"),
    sc_track(snipped=(True, True)),
    sc_track(snipped=()),
    sc_track(kind="playlist"),
])
def test_soundcloud_previews_and_unplayable_are_skipped(track):
    assert track_from_soundcloud(track) is None


# -- Spotify ----------------------------------------------------------------------

PAGE = """<html><head>
<meta property="og:title" content="Never Gonna Give You Up"/>
<meta property="og:description" content="Rick Astley · Whenever You Need Somebody · Song · 1987"/>
<meta property="og:image" content="https://i.scdn.co/image/abc"/>
<meta name="music:duration" content="214"/>
<meta name="music:musician_description" content="Rick Astley"/>
</head></html>"""


def test_parse_spotify_page():
    track = parse_track_page("4cOdK2wGLETKBW3PvgPWqT", PAGE)
    assert (track.title, track.artist, track.album, track.duration_s) == (
        "Never Gonna Give You Up", "Rick Astley", "Whenever You Need Somebody", 214)
    assert track.thumbnail == "https://i.scdn.co/image/abc"


def test_fold_ignores_case_accents_and_decorations():
    assert fold("Déjà Vu (feat. Jay-Z)") == "deja vu"
    assert fold("Song - Remastered 2011") == "song"


def test_match_score_prefers_the_same_recording():
    track = SpotifyTrack("x", "u", "Never Gonna Give You Up", "Rick Astley", None, 214, None)
    good = {"title": "Never Gonna Give You Up", "artist": "Rick Astley", "duration_s": 213}
    cover = {"title": "Never Gonna Give You Up (Cover)", "artist": "Someone Else", "duration_s": 250}
    assert match_score(track, good) > 0.9
    assert match_score(track, cover) < match_score(track, good) - 0.3


# -- API --------------------------------------------------------------------------

class SoundCloudFake(FakeDownloader):
    def supports(self, ref):
        return ref.source == "sc"


def test_add_spotify_link_asks_for_match(make_app, auth):
    client = make_app().test_client()
    response = client.post("/api/tracks", json={"url": "https://open.spotify.com/track/4cOdK2wGLETKBW3PvgPWqT"},
                           headers=auth)
    assert response.status_code == 400
    assert response.get_json()["code"] == "spotify_needs_match"


@needs_ffmpeg
def test_add_soundcloud_with_known_id(make_app, auth):
    client = make_app(downloader=SoundCloudFake()).test_client()
    response = client.post("/api/tracks", headers=auth, json={
        "url": "https://soundcloud.com/artist/song", "source": "sc", "source_id": "987", "title": "Piosenka"})
    assert response.status_code == 202
    job = wait_for_job(client, response.get_json()["job"]["id"], auth)
    assert job["status"] == "done"
    assert job["track_id"] == "sc_987"
    assert client.get("/api/tracks/sc_987", headers=auth).get_json()["title"] == "Piosenka"


def test_add_soundcloud_page_link_is_resolved(make_app, auth, monkeypatch):
    monkeypatch.setattr(api_module, "resolve_soundcloud",
                        lambda ref: SourceRef("sc", "555", "https://soundcloud.com/a/b"))
    client = make_app(downloader=SoundCloudFake(), start_workers=False).test_client()
    response = client.post("/api/tracks", json={"url": "https://soundcloud.com/a/b"}, headers=auth)
    assert response.status_code == 202
    assert response.get_json()["job"]["source_id"] == "555"


def test_add_soundcloud_unresolvable(make_app, auth, monkeypatch):
    def fail(ref):
        raise DownloadError("Nie znalazłem tego utworu na SoundCloud.", retryable=False)

    monkeypatch.setattr(api_module, "resolve_soundcloud", fail)
    client = make_app(start_workers=False).test_client()
    response = client.post("/api/tracks", json={"url": "https://soundcloud.com/a/b"}, headers=auth)
    assert response.status_code == 400
    assert response.get_json()["code"] == "unresolved_url"


def test_spotify_match_endpoint(make_app, auth, monkeypatch):
    monkeypatch.setattr(api_module, "fetch_track", lambda url: parse_track_page("4cOdK2wGLETKBW3PvgPWqT", PAGE))
    results = [
        SearchResult("yt", "cover000001", "https://www.youtube.com/watch?v=cover000001", "Never Gonna Give You Up (Cover)",
                     "Someone", None, 260, None, "song"),
        SearchResult("yt", "dQw4w9WgXcQ", "https://www.youtube.com/watch?v=dQw4w9WgXcQ", "Never Gonna Give You Up",
                     "Rick Astley", "Whenever You Need Somebody", 214, None, "song"),
    ]
    client = make_app(providers={"songs": FakeProvider(results), "videos": FakeProvider()}).test_client()
    response = client.get("/api/spotify/match?url=https://open.spotify.com/track/4cOdK2wGLETKBW3PvgPWqT", headers=auth)
    assert response.status_code == 200
    body = response.get_json()
    assert body["spotify"]["artist"] == "Rick Astley"
    assert body["candidates"][0]["source_id"] == "dQw4w9WgXcQ"
    assert body["candidates"][0]["score"] > body["candidates"][1]["score"]


def test_spotify_match_rejects_other_links(make_app, auth):
    client = make_app().test_client()
    response = client.get("/api/spotify/match?url=https://youtu.be/jNQXAC9IVRw", headers=auth)
    assert response.status_code == 400

