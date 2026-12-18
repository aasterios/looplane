"""Tests for the original yt-api helpers and the request validation of its endpoints.

These run offline: no request here reaches YouTube.
"""
import pytest

import main

CANONICAL = "https://www.youtube.com/watch?v=jNQXAC9IVRw"


@pytest.mark.parametrize(
    "url",
    [
        "https://www.youtube.com/watch?v=jNQXAC9IVRw",
        "http://youtube.com/watch?v=jNQXAC9IVRw",
        "youtube.com/watch?v=jNQXAC9IVRw",
        "https://m.youtube.com/watch?v=jNQXAC9IVRw",
        "https://music.youtube.com/watch?v=jNQXAC9IVRw&si=abc",
        "https://www.youtube.com/watch?feature=share&v=jNQXAC9IVRw&t=10",
        "https://youtu.be/jNQXAC9IVRw",
        "https://youtu.be/jNQXAC9IVRw?si=XyZ123",
        "https://www.youtube.com/shorts/jNQXAC9IVRw",
        "https://youtube.com/live/jNQXAC9IVRw?feature=share",
        "https://www.youtube.com/embed/jNQXAC9IVRw",
        "  https://youtu.be/jNQXAC9IVRw  ",
    ],
)
def test_normalize_accepts_youtube_links(url):
    assert main.normalize_youtube_url(url) == CANONICAL


@pytest.mark.parametrize(
    "url",
    [
        "",
        "not a url",
        "https://vimeo.com/123456",
        "https://soundcloud.com/artist/track",
        "https://www.youtube.com/watch?v=short",
        "https://www.youtube.com/playlist?list=PL123",
        "https://evil.com/?u=https://youtu.be/jNQXAC9IVRw",
    ],
)
def test_normalize_rejects_other_links(url):
    assert main.normalize_youtube_url(url) is None


@pytest.mark.parametrize(
    "raw, expected",
    [
        ("Me at the zoo", "Me at the zoo"),
        ('AC/DC: "Back in Black"?', "ACDC Back in Black"),
        ("a<b>c|d*e", "abcde"),
        ("trailing dots...", "trailing dots"),
        ("   ", "audio"),
        ("???", "audio"),
        ("tab\there", "tabhere"),
    ],
)
def test_safe_name(raw, expected):
    assert main.safe_name(raw) == expected


@pytest.fixture
def client():
    main.app.config["TESTING"] = True
    with main.app.test_client() as c:
        yield c


@pytest.mark.parametrize(
    "path", ["/download_mp3", "/video_info", "/available_resolutions", "/download/360p"]
)
def test_endpoints_require_url(client, path):
    resp = client.post(path, json={})
    assert resp.status_code == 400
    assert "url" in resp.get_json()["error"]


@pytest.mark.parametrize(
    "path", ["/download_mp3", "/video_info", "/available_resolutions", "/download/360p"]
)
def test_endpoints_reject_non_youtube(client, path):
    resp = client.post(path, json={"url": "https://vimeo.com/1"})
    assert resp.status_code == 400
    assert resp.get_json()["error"] == "Invalid YouTube URL."
