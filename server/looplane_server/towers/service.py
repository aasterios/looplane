"""What the tower endpoints serve: towers with floor music as search hits, ready to play or download."""
from __future__ import annotations

import logging
import threading
import time
from typing import Callable

from ..db import Database
from ..search import SearchService
from ..urls import make_track_id, youtube_watch_url
from .history import HistoryJobs
from .parse import fold
from .refresh import TowerRefresher
from .store import TowerStore

log = logging.getLogger("looplane.towers")


PLACEHOLDERS = {"?", "??", "???", "tba", "tbd", "unknown", "none", "n/a", "na", "-", "main", "todo"}


def is_placeholder(text: str) -> bool:
    """Wiki cells like "?", "TBA" or a lone word too short to search for."""
    folded = text.strip().casefold()
    return folded in PLACEHOLDERS or sum(ch.isalnum() for ch in folded) < 3


class RowNotFound(Exception):
    pass


class NothingFound(Exception):
    pass


def ytmusic_video_details(video_ids: list[str]) -> list[dict]:
    """Title, channel, length and playability of each video, from YouTube Music."""
    from ytmusicapi import YTMusic

    yt = YTMusic()
    out = []
    for video_id in video_ids:
        try:
            data = yt.get_song(video_id)
        except Exception as exc:  # one bad id must not stop the rest
            log.info("video details of %s failed: %s", video_id, exc)
            continue
        details = data.get("videoDetails") or {}
        status = (data.get("playabilityStatus") or {}).get("status")
        length = details.get("lengthSeconds")
        out.append({
            "video_id": video_id,
            "title": details.get("title"),
            "artist": details.get("author"),
            "duration_s": int(length) if length and str(length).isdigit() else None,
            "playable": status == "OK",
        })
    return out


def _empty_hit(title: str | None, artist: str | None) -> dict:
    return {"source": "", "source_id": "", "url": "", "title": title or "", "artist": artist, "album": None,
            "duration_s": None, "thumbnail": None, "kind": "song", "track_id": "", "in_library": False,
            "online": False}


def _yt_hit(video_id: str, title: str | None, artist: str | None, duration_s: int | None) -> dict:
    return {"source": "yt", "source_id": video_id, "url": youtube_watch_url(video_id), "title": title or video_id,
            "artist": artist, "album": None, "duration_s": duration_s,
            "thumbnail": f"https://i.ytimg.com/vi/{video_id}/hqdefault.jpg", "kind": "video",
            "track_id": make_track_id("yt", video_id), "in_library": False, "online": False}


class TowerService:
    def __init__(self, store: TowerStore, refresher: TowerRefresher, history: HistoryJobs,
                 search: Callable[[], SearchService], db: Database, *,
                 video_details: Callable[[list[str]], list[dict]] | None = None):
        self.store = store
        self.refresher = refresher
        self.history = history
        self._search = search
        self.db = db
        self.video_details = video_details or ytmusic_video_details
        self._fetching: set[str] = set()
        self._fetch_lock = threading.Lock()
        self._fetch_threads: list[threading.Thread] = []

    # -- rows as hits ----------------------------------------------------------

    def _hits(self, tower_id: str, rows: list[dict]) -> list[dict]:
        resolutions = self.store.resolutions(tower_id)
        videos = self.store.videos([r["video_id"] for r in rows if r["video_id"]]
                                   + [r["video_id"] for r in resolutions.values() if r["video_id"]])
        hits = []
        for row in rows:
            resolved = resolutions.get((row["section"], row["position"]))
            video = videos.get(row["video_id"]) if row["video_id"] else None
            if resolved:
                found = videos.get(resolved["video_id"]) or {}
                hit = _yt_hit(resolved["video_id"], resolved["title"], resolved["artist"], found.get("duration_s"))
                match = resolved["reason"]
            elif row["video_id"]:
                hit = _yt_hit(row["video_id"], (video or {}).get("title") or row["title"] or row["text"],
                              (video or {}).get("artist") or row["artist"], (video or {}).get("duration_s"))
                match = "dead" if video and not video["playable"] else "wiki"
            else:
                hit = _empty_hit(row["title"] or row["text"], row["artist"])
                match = "none"
            hit.update(label=row["label"], section=row["section"], position=row["position"], match=match,
                       wiki_text=row["text"])
            hits.append(hit)
        ids = [h["track_id"] for h in hits if h["track_id"]]
        in_library, online = self.db.library_ids(ids), self.db.online_ids(ids)
        for hit in hits:
            hit["in_library"] = hit["track_id"] in in_library
            hit["online"] = hit["track_id"] in online
        return hits

    def tower_payload(self, tower_id: str) -> dict | None:
        tower = self.store.tower(tower_id)
        if tower is None:
            return None
        self._fill_videos([r["video_id"] for r in tower["rows"] if r["video_id"]]
                          + [r["video_id"] for r in self.store.resolutions(tower_id).values() if r["video_id"]])
        game = self.store.game(tower["game"]) or {}
        tower["game_name"] = game.get("name", tower["game"])
        tower["rows"] = self._hits(tower_id, tower["rows"])
        return tower

    def search(self, query: str) -> dict:
        found = self.store.search(query)
        for entry in found["music"]:
            entry["rows"] = self._hits(entry["tower"]["id"], entry["rows"])
        return found

    def places_for_track(self, track_id: str) -> list[dict]:
        """Every floor whose song is this track: the same YouTube video, or (for a track in
        the library) the same artist and title, which also finds other uploads of it."""
        places = self.store.by_video(track_id[3:]) if track_id.startswith("yt_") else []
        track = self.db.get_track(track_id)
        if track is not None:
            places += self.store.by_key(fold(" ".join(x for x in (track["artist"], track["title"]) if x)))
        seen: set[tuple] = set()
        unique = []
        for place in places:
            key = (place["tower_id"], place["section"], place["label"])
            if key not in seen:
                seen.add(key)
                unique.append(place)
        return unique

    # -- finding a song for a floor ---------------------------------------------

    def _row(self, tower_id: str, section: str, position: int) -> dict:
        tower = self.store.tower(tower_id)
        row = next((r for r in (tower or {}).get("rows", [])
                    if r["section"] == section and r["position"] == position), None)
        if row is None:
            raise RowNotFound()
        return row

    def suggest(self, tower_id: str, section: str, position: int) -> dict:
        """The best search match for a floor without a working link. Nothing is saved until confirm()."""
        row = self._row(tower_id, section, position)
        query = " ".join(x for x in (row["artist"], row["title"]) if x) or row["text"]
        if is_placeholder(query):
            raise NothingFound()
        search = self._search()
        found = search.search(query, "songs", 1) or search.search(query, "videos", 1)
        found = [f for f in found if f["source"] == "yt"]
        if not found:
            raise NothingFound()
        best = found[0]
        hit = _yt_hit(best["source_id"], best["title"], best["artist"], best.get("duration_s"))
        hit.update(label=row["label"], section=section, position=position,
                   match="replaced" if row["video_id"] else "search", wiki_text=row["text"])
        ids = [hit["track_id"]]
        hit["in_library"] = bool(self.db.library_ids(ids))
        hit["online"] = bool(self.db.online_ids(ids))
        return hit

    def confirm(self, tower_id: str, section: str, position: int, *, video_id: str, title: str | None,
                artist: str | None) -> dict:
        row = self._row(tower_id, section, position)
        self.store.save_resolution(tower_id, section, position, video_id=video_id, title=title, artist=artist,
                                   reason="replaced" if row["video_id"] else "search")
        return self._hits(tower_id, [row])[0]

    # -- video details in the background -----------------------------------------

    def _fill_videos(self, video_ids: list[str]) -> None:
        with self._fetch_lock:
            missing = [v for v in self.store.videos_missing(video_ids) if v not in self._fetching]
            if not missing:
                return
            self._fetching.update(missing)
        thread = threading.Thread(target=self._fetch_videos, args=(missing,), name="looplane-tower-videos", daemon=True)
        self._fetch_threads.append(thread)
        thread.start()

    def _fetch_videos(self, video_ids: list[str]) -> None:
        try:
            details = self.video_details(video_ids)
            if details:
                self.store.save_videos(details)
        except Exception:
            log.exception("video details failed")
        finally:
            with self._fetch_lock:
                self._fetching.difference_update(video_ids)

    def fill_all_videos(self, *, batch: int = 25, pause_s: float = 0.5) -> None:
        """Fetches length and playability of every tower video not known yet, a batch at a time, so a
        tower page shows song lengths the first time it is opened. Videos that fail are tried again on
        the next run (the next server start)."""
        todo = self.store.videos_without_details()
        if todo:
            log.info("tower videos: fetching details of %d videos", len(todo))
        for start in range(0, len(todo), batch):
            with self._fetch_lock:
                chunk = [v for v in todo[start:start + batch] if v not in self._fetching]
                self._fetching.update(chunk)
            if chunk:
                self._fetch_videos(chunk)
            time.sleep(pause_s)

    def start_video_sweep(self) -> None:
        threading.Thread(target=self.fill_all_videos, name="looplane-tower-video-sweep", daemon=True).start()

    def wait_videos(self, timeout: float | None = 10) -> None:
        for thread in list(self._fetch_threads):
            thread.join(timeout)
