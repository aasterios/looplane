import io
import json

import pytest
from PIL import Image

from looplane_server.config import Config
from looplane_server.downloader import clean_artist, describe_error
from looplane_server.media import is_allowed_image_url, make_cover, upscale_thumbnail_url
from looplane_server.search import parse_iso8601_duration, song_from_ytmusic, video_from_ytdlp


def test_config_generates_token_once_and_keeps_unknown_keys(tmp_path):
    first = Config.load(tmp_path)
    assert len(first.settings.token) >= 40
    raw = json.loads(first.config_path.read_text(encoding="utf-8"))
    raw["my_note"] = "keep me"
    first.config_path.write_text(json.dumps(raw), encoding="utf-8")
    second = Config.load(tmp_path)
    assert second.settings.token == first.settings.token
    assert json.loads(second.config_path.read_text(encoding="utf-8"))["my_note"] == "keep me"
    for sub in ("tracks", "covers", "logs"):
        assert (tmp_path / sub).is_dir()


def test_song_from_ytmusic():
    item = {
        "videoId": "4D7u5KF7SP8", "title": "Get Lucky", "album": {"name": "Random Access Memories"},
        "artists": [{"name": "Daft Punk"}, {"name": "Pharrell Williams"}], "duration_seconds": 370,
        "thumbnails": [{"url": "https://lh3.googleusercontent.com/x=w60-h60-l90-rj"},
                       {"url": "https://lh3.googleusercontent.com/x=w120-h120-l90-rj"}],
    }
    result = song_from_ytmusic(item)
    assert result.track_id == "yt_4D7u5KF7SP8"
    assert result.artist == "Daft Punk, Pharrell Williams"
    assert result.album == "Random Access Memories" and result.duration_s == 370
    assert result.thumbnail.endswith("w120-h120-l90-rj")
    assert song_from_ytmusic({"title": "no id"}) is None


def test_video_from_ytdlp_skips_live():
    assert video_from_ytdlp({"id": "abcdefghijk", "title": "Pod", "channel": "Lex", "duration": 13202.0}).duration_s == 13202
    assert video_from_ytdlp({"id": "abcdefghijk", "live_status": "is_live"}) is None


@pytest.mark.parametrize("value, seconds", [("PT3M20S", 200), ("PT1H", 3600), ("P1DT1S", 86401), ("PT0S", 0),
                                            ("", None), ("garbage", None)])
def test_iso_duration(value, seconds):
    assert parse_iso8601_duration(value) == seconds


def test_thumbnail_rules():
    assert upscale_thumbnail_url("https://lh3.googleusercontent.com/x=w120-h120-l90-rj").endswith("=w544-h544-l90-rj")
    assert is_allowed_image_url("https://i.ytimg.com/vi/abc/hqdefault.jpg")
    assert is_allowed_image_url("https://lh3.googleusercontent.com/abc")
    assert not is_allowed_image_url("http://i.ytimg.com/vi/abc/hqdefault.jpg")
    assert not is_allowed_image_url("https://evil.com/i.ytimg.com.jpg")
    assert not is_allowed_image_url("https://192.168.1.1/x.jpg")
    assert not is_allowed_image_url("https://i.ytimg.com.evil.com/x.jpg")


def test_make_cover_crops_letterbox_to_square():
    img = Image.new("RGB", (480, 360), "black")
    img.paste(Image.new("RGB", (360, 360), "red"), (60, 0))
    buf = io.BytesIO()
    img.save(buf, "JPEG")
    cover = Image.open(io.BytesIO(make_cover(buf.getvalue())))
    assert cover.size == (300, 300)
    r, g, b = cover.getpixel((5, 150))
    assert r > 200 and g < 60  # edge is red, the black bars are gone


def test_clean_artist_and_errors():
    assert clean_artist("Daft Punk - Topic") == "Daft Punk"
    assert clean_artist("  ") is None

    class VideoPrivate(Exception):
        pass

    class BotDetection(Exception):
        pass

    assert describe_error(VideoPrivate("x")) == ("Ten film jest prywatny.", False)
    assert describe_error(BotDetection("x"))[1] is True
