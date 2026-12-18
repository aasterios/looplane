"""Search providers behind one interface, so each source can be swapped out.

- songs:  ytmusicapi (YouTube Music, filter "songs"), no key, clean artist/album data
- videos: yt-dlp "ytsearch" (videos and podcasts), or the official YouTube Data API v3
          when a key is configured and videos_search_provider == "youtube_api"
- soundcloud: SoundCloud's public search API via yt-dlp; Go+ previews (policy SNIP) are left out
"""
from __future__ import annotations

import json
import logging
import re
import threading
import urllib.error
import urllib.parse
import urllib.request
from dataclasses import asdict, dataclass
from typing import Protocol

from .config import Config
from .db import Database
from .urls import make_track_id, youtube_watch_url

log = logging.getLogger("looplane.search")

SEARCH_TYPES = ("songs", "videos", "soundcloud")


@dataclass
class SearchResult:
    source: str
    source_id: str
    url: str
    title: str
    artist: str | None
    album: str | None
    duration_s: int | None
    thumbnail: str | None
    kind: str  # "song" or "video"

    @property
    def track_id(self) -> str:
        return make_track_id(self.source, self.source_id)


class SearchProvider(Protocol):
    name: str

    def search(self, query: str, limit: int) -> list[SearchResult]: ...


class SearchUnavailable(Exception):
    pass


# -- YouTube Music (ytmusicapi) ---------------------------------------------

def song_from_ytmusic(item: dict) -> SearchResult | None:
    video_id = item.get("videoId")
    if not video_id:
        return None
    artists = ", ".join(a["name"] for a in item.get("artists") or [] if a.get("name")) or None
    thumbs = item.get("thumbnails") or []
    return SearchResult(
        source="yt",
        source_id=video_id,
        url=youtube_watch_url(video_id),
        title=item.get("title") or video_id,
        artist=artists,
        album=(item.get("album") or {}).get("name"),
        duration_s=item.get("duration_seconds"),
        thumbnail=thumbs[-1]["url"] if thumbs else None,
        kind="song",
    )


def parse_length(value: str | None) -> int | None:
    """'3:15' or '1:02:03' -> seconds."""
    if not value:
        return None
    try:
        seconds = 0
        for part in value.split(":"):
            seconds = seconds * 60 + int(part)
        return seconds
    except ValueError:
        return None


def song_from_watch(item: dict) -> SearchResult | None:
    """A track of a YouTube Music watch playlist (radio)."""
    video_id = item.get("videoId")
    if not video_id:
        return None
    artists = ", ".join(a["name"] for a in item.get("artists") or [] if a.get("name")) or None
    thumbs = item.get("thumbnail") or item.get("thumbnails") or []
    return SearchResult(
        source="yt",
        source_id=video_id,
        url=youtube_watch_url(video_id),
        title=item.get("title") or video_id,
        artist=artists,
        album=(item.get("album") or {}).get("name"),
        duration_s=parse_length(item.get("length")),
        thumbnail=thumbs[-1]["url"] if thumbs else None,
        kind="song",
    )


class YTMusicSongsProvider:
    name = "ytmusicapi"

    def __init__(self):
        self._client = None
        self._lock = threading.Lock()

    def search(self, query: str, limit: int) -> list[SearchResult]:
        from ytmusicapi import YTMusic

        with self._lock:  # the client keeps one requests session; serialize use
            if self._client is None:
                self._client = YTMusic()
            items = self._client.search(query, filter="songs", limit=limit)
        results = [song_from_ytmusic(item) for item in items]
        return [r for r in results if r is not None][:limit]

    def radio(self, video_id: str, limit: int) -> list[SearchResult]:
        """Songs YouTube Music would play after this one ("radio")."""
        from ytmusicapi import YTMusic

        with self._lock:
            if self._client is None:
                self._client = YTMusic()
            playlist = self._client.get_watch_playlist(video_id, radio=True, limit=limit)
        results = [song_from_watch(item) for item in playlist.get("tracks") or []]
        return [r for r in results if r is not None][:limit]


# -- yt-dlp ytsearch --------------------------------------------------------

def video_from_ytdlp(entry: dict) -> SearchResult | None:
    video_id = entry.get("id")
    if not video_id or entry.get("live_status") in ("is_live", "is_upcoming"):
        return None
    duration = entry.get("duration")
    return SearchResult(
        source="yt",
        source_id=video_id,
        url=youtube_watch_url(video_id),
        title=entry.get("title") or video_id,
        artist=entry.get("channel") or entry.get("uploader"),
        album=None,
        duration_s=int(duration) if duration else None,
        thumbnail=f"https://i.ytimg.com/vi/{video_id}/mqdefault.jpg",
        kind="video",
    )


class YtDlpVideosProvider:
    name = "yt-dlp"

    def search(self, query: str, limit: int) -> list[SearchResult]:
        import yt_dlp

        options = {
            "extract_flat": "in_playlist",
            "skip_download": True,
            "quiet": True,
            "no_warnings": True,
            "logger": logging.getLogger("looplane.ytdlp"),
        }
        with yt_dlp.YoutubeDL(options) as ydl:
            info = ydl.extract_info(f"ytsearch{limit + 5}:{query}", download=False)
        results = [video_from_ytdlp(e) for e in (info or {}).get("entries") or []]
        return [r for r in results if r is not None][:limit]


# -- SoundCloud (its public API, through yt-dlp's client id handling) ---------------

def split_artist_title(title: str, uploader: str | None) -> tuple[str, str | None]:
    """Many uploads are titled "Artist - Title"; the uploader is often a re-upload account."""
    if " - " in title:
        artist, rest = title.split(" - ", 1)
        if artist.strip() and rest.strip():
            return rest.strip(), artist.strip()
    return title, uploader


def track_from_soundcloud(track: dict) -> SearchResult | None:
    """A track from api-v2 search, or None when only a Go+ preview (SNIP) or nothing is playable."""
    track_id = str(track.get("id") or "")
    if not track_id.isdigit() or track.get("kind", "track") != "track":
        return None
    if track.get("policy") in ("SNIP", "BLOCK"):
        return None
    transcodings = ((track.get("media") or {}).get("transcodings")) or []
    if not transcodings or all(t.get("snipped") for t in transcodings):
        return None
    uploader = (track.get("user") or {}).get("username")
    meta_artist = (track.get("publisher_metadata") or {}).get("artist")
    title = (track.get("title") or track_id).strip()
    if meta_artist:
        artist = meta_artist
        if title.lower().startswith(meta_artist.lower() + " - "):
            title = title[len(meta_artist) + 3:].strip()
    else:
        title, artist = split_artist_title(title, uploader)
    artwork = track.get("artwork_url") or (track.get("user") or {}).get("avatar_url")
    duration_ms = track.get("full_duration") or track.get("duration")
    return SearchResult(
        source="sc",
        source_id=track_id,
        url=track.get("permalink_url") or f"https://api.soundcloud.com/tracks/{track_id}",
        title=title,
        artist=artist,
        album=None,
        duration_s=round(duration_ms / 1000) if duration_ms else None,
        thumbnail=artwork.replace("-large.", "-t500x500.") if artwork else None,
        kind="song",
    )


class SoundCloudProvider:
    name = "soundcloud"
    API = "https://api-v2.soundcloud.com/search/tracks"

    def __init__(self):
        self._lock = threading.Lock()
        self._ie = None

    def _client_id(self, refresh: bool = False) -> str:
        """SoundCloud's public web client id; yt-dlp knows how to find and cache it."""
        import yt_dlp

        with self._lock:
            if self._ie is None:
                ydl = yt_dlp.YoutubeDL({"quiet": True, "no_warnings": True,
                                        "logger": logging.getLogger("looplane.ytdlp")})
                self._ie = ydl.get_info_extractor("SoundcloudSearch")
                self._ie.initialize()
            if refresh:
                self._ie._store_client_id(None)
                self._ie._update_client_id()
            return self._ie._CLIENT_ID

    def search(self, query: str, limit: int) -> list[SearchResult]:
        params = {"q": query, "limit": min(limit + 10, 50)}
        for refresh in (False, True):
            url = self.API + "?" + urllib.parse.urlencode({**params, "client_id": self._client_id(refresh)})
            try:
                with urllib.request.urlopen(urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0"}),
                                            timeout=15) as response:
                    data = json.loads(response.read())  # bytes: always decoded as UTF-8
                break
            except urllib.error.HTTPError as exc:
                if refresh or exc.code not in (401, 403):
                    raise
        results = [track_from_soundcloud(t) for t in data.get("collection") or []]
        return [r for r in results if r is not None][:limit]


# -- YouTube Data API v3 ----------------------------------------------------

def parse_iso8601_duration(value: str | None) -> int | None:
    match = re.fullmatch(r"P(?:(\d+)D)?T?(?:(\d+)H)?(?:(\d+)M)?(?:(\d+)S)?", value or "")
    if not match or not any(match.groups()):
        return None
    days, hours, minutes, seconds = (int(g) if g else 0 for g in match.groups())
    return ((days * 24 + hours) * 60 + minutes) * 60 + seconds


class YouTubeDataApiProvider:
    """Official API. Each search costs 100 of the 10,000 daily quota units (~100 searches a day)."""

    name = "youtube-data-api"
    BASE = "https://www.googleapis.com/youtube/v3/"

    def __init__(self, api_key: str):
        self.api_key = api_key

    def _get(self, endpoint: str, **params) -> dict:
        url = self.BASE + endpoint + "?" + urllib.parse.urlencode({**params, "key": self.api_key})
        with urllib.request.urlopen(url, timeout=15) as response:
            return json.load(response)

    def search(self, query: str, limit: int) -> list[SearchResult]:
        found = self._get("search", part="snippet", type="video", q=query, maxResults=min(limit, 50))
        ids = [item["id"]["videoId"] for item in found.get("items", []) if item.get("id", {}).get("videoId")]
        if not ids:
            return []
        details = self._get("videos", part="snippet,contentDetails", id=",".join(ids))
        by_id = {item["id"]: item for item in details.get("items", [])}
        results = []
        for video_id in ids:
            item = by_id.get(video_id)
            if not item or item["snippet"].get("liveBroadcastContent") in ("live", "upcoming"):
                continue
            results.append(SearchResult(
                source="yt",
                source_id=video_id,
                url=youtube_watch_url(video_id),
                title=item["snippet"].get("title") or video_id,
                artist=item["snippet"].get("channelTitle"),
                album=None,
                duration_s=parse_iso8601_duration(item.get("contentDetails", {}).get("duration")),
                thumbnail=f"https://i.ytimg.com/vi/{video_id}/mqdefault.jpg",
                kind="video",
            ))
        return results


# -- service ----------------------------------------------------------------

class SearchService:
    def __init__(self, db: Database, providers: dict[str, SearchProvider]):
        self.db = db
        self.providers = providers

    @classmethod
    def from_config(cls, config: Config, db: Database) -> "SearchService":
        settings = config.settings
        if settings.videos_search_provider == "youtube_api" and settings.youtube_api_key:
            videos: SearchProvider = YouTubeDataApiProvider(settings.youtube_api_key)
        else:
            videos = YtDlpVideosProvider()
        return cls(db, {"songs": YTMusicSongsProvider(), "videos": videos, "soundcloud": SoundCloudProvider()})

    def search(self, query: str, search_type: str = "songs", limit: int = 20) -> list[dict]:
        provider = self.providers[search_type]
        try:
            results = provider.search(query, limit)
        except Exception as exc:
            log.exception("search via %s failed", provider.name)
            raise SearchUnavailable(str(exc)) from exc
        return self._mark(results)

    def radio(self, track, limit: int = 25) -> list[dict]:
        """Similar songs for a library track. Non-YouTube tracks are first matched on YouTube Music."""
        provider = self.providers["songs"]
        try:
            if track["source"] == "yt":
                seed = track["source_id"]
            else:
                query = " ".join(x for x in (track["artist"], track["title"]) if x)
                found = provider.search(query, 1)
                if not found:
                    return []
                seed = found[0].source_id
            results = provider.radio(seed, limit + 1)
        except Exception as exc:
            log.exception("radio for %s failed", track["id"])
            raise SearchUnavailable(str(exc)) from exc
        results = [r for r in results if r.source_id != seed and r.track_id != track["id"]][:limit]
        return self._mark(results)

    def _mark(self, results: list[SearchResult]) -> list[dict]:
        in_library = self.db.library_ids([r.track_id for r in results])
        online = self.db.online_ids([r.track_id for r in results])
        return [
            {**asdict(r), "track_id": r.track_id, "in_library": r.track_id in in_library,
             "online": r.track_id in online}
            for r in results
        ]
