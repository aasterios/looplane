import pytest

from looplane_server.urls import SourceRef, is_valid_track_id, parse_source

CANONICAL = "https://www.youtube.com/watch?v=jNQXAC9IVRw"


@pytest.mark.parametrize(
    "url",
    [
        "https://youtu.be/jNQXAC9IVRw?si=abc",
        "https://music.youtube.com/watch?v=jNQXAC9IVRw&list=RDAMVM",
        "https://m.youtube.com/shorts/jNQXAC9IVRw",
        "https://music.youtube.com/shorts/jNQXAC9IVRw",
        "www.youtube.com/live/jNQXAC9IVRw",
    ],
)
def test_parse_source_youtube(url):
    assert parse_source(url) == SourceRef("yt", "jNQXAC9IVRw", CANONICAL)
    assert parse_source(url).track_id == "yt_jNQXAC9IVRw"


@pytest.mark.parametrize(
    "url",
    [
        "https://www.youtube.com/watch?v=jNQXAC9IVRwEXTRA",  # 15 chars: not a video id
        "https://youtu.be/jNQXAC9IVR",                        # 10 chars
        "https://soundcloud.com/a/sets/b",                  # a playlist, not a track
        "https://open.spotify.com/track/123",
        "https://www.youtube.com/@channel",
    ],
)
def test_parse_source_rejects(url):
    assert parse_source(url) is None


@pytest.mark.parametrize(
    "track_id, ok",
    [("yt_jNQXAC9IVRw", True), ("yt_a-b_c", True), ("../etc", False), ("yt_", False),
     ("YT_abc", False), ("yt_abc/../../x", False), ("", False)],
)
def test_track_id_validation(track_id, ok):
    assert is_valid_track_id(track_id) is ok
