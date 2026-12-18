"""yt-dlp patches urllib3 when imported, and ytmusicapi search goes through the same
urllib3. Reloading yt-dlp after a tools update must not break that patch."""
import importlib

import urllib3.util.url

from looplane_server.tools import unload_modules

URLS = (
    "https://music.youtube.com/youtubei/v1/search?alt=json&key=abc%2Fdef",
    "https://www.youtube.com/watch?v=jNQXAC9IVRw",
    "http://[fe80::1%25eth0]:8080/",
)


def parse_all():
    for url in URLS:
        assert urllib3.util.url.parse_url(url).host


def test_urllib3_still_works_after_yt_dlp_is_reloaded():
    importlib.import_module("yt_dlp.networking._requests")
    parse_all()
    for _ in range(3):  # three weekly updates without a server restart
        unload_modules()
        importlib.import_module("yt_dlp.networking._requests")
        parse_all()
    pattern = urllib3.util.url._PERCENT_RE
    assert type(pattern.re).__name__ == "Pattern", "wrapped once, not wrapper in wrapper"
