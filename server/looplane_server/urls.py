"""Recognise links to supported sources and turn them into stable track ids."""
from __future__ import annotations

import re
from dataclasses import dataclass

YOUTUBE_ID_PATTERNS = [
    # youtube.com/watch?v=ID (www., m., music. subdomains; v= anywhere in the query)
    r"^(?:https?://)?(?:www\.|m\.|music\.)?youtube\.com/watch\?(?:\S*&)?v=([\w-]{11})(?![\w-])",
    # youtu.be/ID?si=...
    r"^(?:https?://)?youtu\.be/([\w-]{11})(?![\w-])",
    # youtube.com/shorts/ID, /live/ID, /embed/ID
    r"^(?:https?://)?(?:www\.|m\.|music\.)?youtube\.com/(?:shorts|live|embed)/([\w-]{11})(?![\w-])",
]

TRACK_ID_RE = re.compile(r"^[a-z]{2,10}_[\w-]{1,64}$")


@dataclass(frozen=True)
class SourceRef:
    source: str
    source_id: str
    url: str

    @property
    def track_id(self) -> str:
        return make_track_id(self.source, self.source_id)


def make_track_id(source: str, source_id: str) -> str:
    return f"{source}_{source_id}"


def youtube_video_id(url: str) -> str | None:
    url = (url or "").strip()
    for pattern in YOUTUBE_ID_PATTERNS:
        match = re.match(pattern, url)
        if match:
            return match.group(1)
    return None


def normalize_youtube_url(url: str) -> str | None:
    """Return the standard https://www.youtube.com/watch?v=ID form, or None if the link isn't a YouTube video."""
    video_id = youtube_video_id(url)
    return youtube_watch_url(video_id) if video_id else None


def youtube_watch_url(video_id: str) -> str:
    return f"https://www.youtube.com/watch?v={video_id}"


SOUNDCLOUD_API_TRACK_RE = re.compile(
    r"^(?:https?://)?api(?:-v2)?\.soundcloud\.com/tracks/(?:soundcloud(?:%3A|:)tracks(?:%3A|:))?(\d{1,20})(?:[/?#]|$)"
)
# soundcloud.com/<artist>/<track>; not sets (playlists), likes, reposts, albums etc.
SOUNDCLOUD_PAGE_RE = re.compile(
    r"^(?:https?://)?(?:www\.|m\.)?soundcloud\.com/([\w-]+)/(?!sets(?:[/?#]|$)|likes|reposts|albums|tracks|"
    r"followers|following|comments|popular-tracks|spotlight)([\w-]+)/?(?:[?#].*)?$"
)
SOUNDCLOUD_SHORT_RE = re.compile(r"^(?:https?://)?on\.soundcloud\.com/\w+/?(?:[?#].*)?$")

SPOTIFY_TRACK_RE = re.compile(
    r"^(?:https?://)?open\.spotify\.com/(?:intl-[a-z]{2}(?:-[a-z]{2})?/)?track/([A-Za-z0-9]{22})(?:[/?#]|$)"
    r"|^spotify:track:([A-Za-z0-9]{22})$"
)
SPOTIFY_OTHER_RE = re.compile(
    r"^(?:https?://)?open\.spotify\.com/(?:intl-[a-z]{2}(?:-[a-z]{2})?/)?(album|playlist|artist|episode|show)/"
    r"|^spotify:(album|playlist|artist|episode|show):"
)


def soundcloud_ref(url: str) -> SourceRef | None:
    """A SoundCloud track link. The numeric id (part of the track id) is known only for
    API links; for page links it is empty and must be resolved before downloading."""
    url = (url or "").strip()
    match = SOUNDCLOUD_API_TRACK_RE.match(url)
    if match:
        return SourceRef("sc", match.group(1), f"https://api.soundcloud.com/tracks/{match.group(1)}")
    match = SOUNDCLOUD_PAGE_RE.match(url)
    if match:
        return SourceRef("sc", "", f"https://soundcloud.com/{match.group(1)}/{match.group(2)}")
    if SOUNDCLOUD_SHORT_RE.match(url):
        return SourceRef("sc", "", url if url.startswith("http") else "https://" + url)
    return None


def spotify_track_id(url: str) -> str | None:
    match = SPOTIFY_TRACK_RE.match((url or "").strip())
    if not match:
        return None
    return match.group(1) or match.group(2)


def is_spotify_url(url: str) -> bool:
    url = (url or "").strip()
    return bool(SPOTIFY_TRACK_RE.match(url) or SPOTIFY_OTHER_RE.match(url))


def parse_source(url: str) -> SourceRef | None:
    """Map a pasted link to (source, id, canonical url): YouTube or SoundCloud.

    A SoundCloud page link comes back with an empty source_id: see needs_resolve()."""
    video_id = youtube_video_id(url)
    if video_id:
        return SourceRef("yt", video_id, youtube_watch_url(video_id))
    return soundcloud_ref(url)


def needs_resolve(ref: SourceRef) -> bool:
    return not ref.source_id


def is_valid_track_id(track_id: str) -> bool:
    return bool(TRACK_ID_RE.match(track_id or ""))
