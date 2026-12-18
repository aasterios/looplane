"""Spotify links without the Spotify API and without DRM.

Only public metadata is read from the track's web page (title, artist, album,
duration, cover). The audio itself always comes from a matching YouTube Music
song, which the user confirms in the app before anything is downloaded.
"""
from __future__ import annotations

import difflib
import html
import json
import re
import unicodedata
import urllib.error
import urllib.request
from dataclasses import asdict, dataclass

from .urls import spotify_track_id

# A full browser user agent gets the script-only page without metadata.
USER_AGENT = "Mozilla/5.0 (compatible; Looplane/0.1)"


class SpotifyError(Exception):
    """Message for the user (Polish)."""


@dataclass
class SpotifyTrack:
    id: str
    url: str
    title: str
    artist: str | None
    album: str | None
    duration_s: int | None
    thumbnail: str | None


def _meta(page: str, attr: str, name: str) -> list[str]:
    pattern = rf'<meta\s+{attr}="{re.escape(name)}"\s+content="([^"]*)"'
    return [html.unescape(v) for v in re.findall(pattern, page)]


def parse_track_page(track_id: str, page: str) -> SpotifyTrack:
    title = next(iter(_meta(page, "property", "og:title")), None)
    if not title:
        raise SpotifyError("Nie udało się odczytać danych utworu ze Spotify.")
    artists = _meta(page, "name", "music:musician_description")
    description = next(iter(_meta(page, "property", "og:description")), "")
    # og:description: "Artist · Album · Song · 1987"
    parts = [p.strip() for p in description.split("·")]
    if not artists and parts and parts[0]:
        artists = [parts[0]]
    album = parts[1] if len(parts) >= 4 else None
    duration = next(iter(_meta(page, "name", "music:duration")), None)
    return SpotifyTrack(
        id=track_id,
        url=f"https://open.spotify.com/track/{track_id}",
        title=title,
        artist=", ".join(artists) or None,
        album=album,
        duration_s=int(duration) if duration and duration.isdigit() else None,
        thumbnail=next(iter(_meta(page, "property", "og:image")), None),
    )


def fetch_track(url: str, timeout: float = 15) -> SpotifyTrack:
    track_id = spotify_track_id(url)
    if not track_id:
        raise SpotifyError("Na razie obsługuję tylko linki do pojedynczych utworów ze Spotify.")
    request = urllib.request.Request(
        f"https://open.spotify.com/track/{track_id}",
        headers={"User-Agent": USER_AGENT},
    )
    try:
        with urllib.request.urlopen(request, timeout=timeout) as response:
            page = response.read(2_000_000).decode("utf-8", "replace")
    except Exception as exc:
        raise SpotifyError("Nie udało się połączyć ze Spotify. Spróbuj za chwilę.") from exc
    return parse_track_page(track_id, page)


def fold(text: str | None) -> str:
    text = unicodedata.normalize("NFKD", (text or "").lower().replace("ł", "l"))
    text = "".join(c for c in text if not unicodedata.combining(c))
    # Drop "(feat. X)", "- Remastered 2011" style decorations before comparing.
    text = re.sub(r"\((?:feat|ft|with)\.?[^)]*\)|\[[^\]]*\]|-\s*remaster(?:ed)?.*$", " ", text)
    return " ".join(re.findall(r"\w+", text))


def match_score(track: SpotifyTrack, candidate: dict) -> float:
    """0..1: how sure we are the candidate is the same recording."""
    title = difflib.SequenceMatcher(None, fold(track.title), fold(candidate.get("title"))).ratio()
    wanted = set(fold(track.artist).split())
    got = set(fold(candidate.get("artist")).split())
    artist = len(wanted & got) / len(wanted) if wanted else 0.5
    duration = 0.5
    if track.duration_s and candidate.get("duration_s"):
        diff = abs(track.duration_s - candidate["duration_s"])
        duration = 1.0 if diff <= 2 else 0.7 if diff <= 6 else 0.3 if diff <= 20 else 0.0
    return round(0.45 * title + 0.3 * artist + 0.25 * duration, 3)


def find_matches(track: SpotifyTrack, search, limit: int = 5) -> dict:
    """search: SearchService. Returns the Spotify data and YouTube Music candidates, best first."""
    query = f"{track.artist or ''} {track.title}".strip()
    candidates = search.search(query, "songs", limit)
    for candidate in candidates:
        candidate["score"] = match_score(track, candidate)
    candidates.sort(key=lambda c: c["score"], reverse=True)
    return {"spotify": asdict(track), "candidates": candidates}


# -- playlists and albums (metadata from the public embed page) ----------------

SPOTIFY_COLLECTION_RE = re.compile(
    r"^(?:https?://)?open\.spotify\.com/(?:intl-[a-z]{2}(?:-[a-z]{2})?/)?(?:embed/)?(album|playlist)/([A-Za-z0-9]{22})(?:[/?#]|$)"
    r"|^spotify:(album|playlist):([A-Za-z0-9]{22})$"
)


def spotify_collection(url: str) -> tuple[str, str] | None:
    """('playlist' | 'album', id) for a Spotify playlist or album link."""
    match = SPOTIFY_COLLECTION_RE.match((url or "").strip())
    if not match:
        return None
    return (match.group(1) or match.group(3), match.group(2) or match.group(4))


def _largest_image(cover: dict | None) -> str | None:
    sources = (cover or {}).get("sources") or []
    if not sources:
        return None
    return max(sources, key=lambda s: s.get("width") or 0).get("url")


def parse_embed_page(kind: str, collection_id: str, page: str) -> dict:
    match = re.search(r'<script id="__NEXT_DATA__" type="application/json">(.*?)</script>', page, re.S)
    try:
        entity = json.loads(match.group(1))["props"]["pageProps"]["state"]["data"]["entity"]
    except (AttributeError, KeyError, TypeError, ValueError) as exc:
        raise SpotifyError("Nie znalazłem tej playlisty ani albumu. Czy jest publiczna?") from exc
    image = _largest_image(entity.get("coverArt"))
    name = entity.get("name") or entity.get("title") or ""
    tracks = []
    for item in entity.get("trackList") or []:
        uri = item.get("uri") or ""
        track_id = uri.rsplit(":", 1)[-1] if uri.startswith("spotify:track:") else ""
        if not track_id or not item.get("title"):
            continue  # podcast episodes, local files
        duration = item.get("duration")
        tracks.append(SpotifyTrack(
            id=track_id,
            url=f"https://open.spotify.com/track/{track_id}",
            title=item["title"],
            artist=item.get("subtitle") or None,
            album=name if kind == "album" else None,
            duration_s=round(duration / 1000) if duration else None,
            thumbnail=image if kind == "album" else None,
        ))
    return {
        "type": kind,
        "id": collection_id,
        "name": name,
        "owner": entity.get("subtitle"),
        "image": image,
        "tracks": [asdict(t) for t in tracks],
    }


def fetch_collection(url: str, timeout: float = 15) -> dict:
    found = spotify_collection(url)
    if not found:
        raise SpotifyError("To nie jest link do playlisty ani albumu ze Spotify.")
    kind, collection_id = found
    request = urllib.request.Request(
        f"https://open.spotify.com/embed/{kind}/{collection_id}", headers={"User-Agent": USER_AGENT}
    )
    try:
        with urllib.request.urlopen(request, timeout=timeout) as response:
            page = response.read(5_000_000).decode("utf-8", "replace")
    except urllib.error.HTTPError as exc:
        if exc.code == 404:
            raise SpotifyError("Nie znalazłem tej playlisty ani albumu. Czy jest publiczna?") from exc
        raise SpotifyError("Nie udało się połączyć ze Spotify. Spróbuj za chwilę.") from exc
    except Exception as exc:
        raise SpotifyError("Nie udało się połączyć ze Spotify. Spróbuj za chwilę.") from exc
    return parse_embed_page(kind, collection_id, page)


def track_from_dict(data: dict) -> SpotifyTrack:
    duration = data.get("duration_s")
    return SpotifyTrack(
        id=str(data.get("id") or ""),
        url=str(data.get("url") or ""),
        title=str(data.get("title") or "").strip()[:300],
        artist=(str(data["artist"]).strip()[:300] or None) if data.get("artist") else None,
        album=(str(data["album"]).strip()[:300] or None) if data.get("album") else None,
        duration_s=int(duration) if isinstance(duration, (int, float)) and not isinstance(duration, bool) else None,
        thumbnail=str(data["thumbnail"]) if data.get("thumbnail") else None,
    )
