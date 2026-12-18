"""Podcast subscriptions from RSS feeds.

The server checks every feed once an hour. New episodes of podcasts with
"auto download" on are queued like any other track (source "pod"), so they end up
in the library and sync to the devices. Subscriptions live only on the server.
"""
from __future__ import annotations

import calendar
import hashlib
import json
import logging
import re
import threading
import urllib.parse
import urllib.request
import uuid
from dataclasses import dataclass
from typing import Callable

from .db import Database, now_ms
from .urls import SourceRef, make_track_id

log = logging.getLogger("looplane.podcasts")

USER_AGENT = "Mozilla/5.0 (compatible; Looplane/0.1; podcast client)"

SCHEMA = """
CREATE TABLE IF NOT EXISTS podcasts (
    id            TEXT PRIMARY KEY,
    feed_url      TEXT NOT NULL UNIQUE,
    title         TEXT NOT NULL,
    author        TEXT,
    image_url     TEXT,
    description   TEXT,
    auto_download INTEGER NOT NULL DEFAULT 1,
    added_at      INTEGER NOT NULL,
    checked_at    INTEGER,
    last_error    TEXT
);
CREATE TABLE IF NOT EXISTS podcast_episodes (
    podcast_id    TEXT NOT NULL REFERENCES podcasts (id) ON DELETE CASCADE,
    episode_id    TEXT NOT NULL,
    title         TEXT NOT NULL,
    published_at  INTEGER,
    duration_s    INTEGER,
    audio_url     TEXT NOT NULL,
    image_url     TEXT,
    first_seen_at INTEGER NOT NULL,
    PRIMARY KEY (podcast_id, episode_id)
);
CREATE INDEX IF NOT EXISTS podcast_episodes_by_date ON podcast_episodes (podcast_id, published_at);
"""


class PodcastError(Exception):
    """Message for the user (Polish)."""


@dataclass
class Episode:
    episode_id: str
    title: str
    audio_url: str
    published_at: int | None
    duration_s: int | None
    image_url: str | None


@dataclass
class Feed:
    title: str
    author: str | None
    image_url: str | None
    description: str | None
    episodes: list[Episode]


def parse_duration(value) -> int | None:
    """itunes:duration: '3600', '1:02:03' or '45:10'."""
    if value is None:
        return None
    text = str(value).strip()
    if text.isdigit():
        return int(text)
    parts = text.split(":")
    try:
        seconds = 0
        for part in parts:
            seconds = seconds * 60 + int(float(part))
        return seconds
    except ValueError:
        return None


def episode_id(feed_url: str, guid: str) -> str:
    return hashlib.sha1(f"{feed_url}\n{guid}".encode("utf-8")).hexdigest()[:16]


def parse_feed(data: bytes | str, feed_url: str) -> Feed:
    import feedparser

    parsed = feedparser.parse(data)
    if not parsed.get("feed") or (parsed.get("bozo") and not parsed.get("entries")):
        raise PodcastError("To nie jest kanał RSS podcastu.")
    info = parsed["feed"]
    image = (info.get("image") or {}).get("href") or (info.get("itunes_image") or {}).get("href")
    episodes = []
    for entry in parsed.get("entries", []):
        audio = next(
            (link.get("href") for link in entry.get("links", [])
             if link.get("rel") == "enclosure" and (link.get("type") or "audio").startswith(("audio", "video/mp4"))
             and link.get("href")),
            None,
        )
        if not audio:
            continue
        guid = entry.get("id") or entry.get("guid") or audio
        published = entry.get("published_parsed") or entry.get("updated_parsed")
        entry_image = (entry.get("image") or {}).get("href") if isinstance(entry.get("image"), dict) else None
        episodes.append(Episode(
            episode_id=episode_id(feed_url, guid),
            title=(entry.get("title") or "Odcinek").strip()[:300],
            audio_url=audio,
            published_at=calendar.timegm(published) * 1000 if published else None,
            duration_s=parse_duration(entry.get("itunes_duration")),
            image_url=entry_image,
        ))
    title = (info.get("title") or "").strip()
    if not title and not episodes:
        raise PodcastError("To nie jest kanał RSS podcastu.")
    description = re.sub(r"<[^>]+>", "", info.get("summary") or info.get("subtitle") or "").strip()[:1000] or None
    return Feed(
        title=title or feed_url,
        author=(info.get("author") or info.get("itunes_author") or "").strip() or None,
        image_url=image,
        description=description,
        episodes=episodes,
    )


def fetch_feed(url: str) -> Feed:
    if not re.match(r"^https?://", url, re.I):
        raise PodcastError("Podaj adres kanału RSS zaczynający się od http:// albo https://.")
    request = urllib.request.Request(url, headers={"User-Agent": USER_AGENT})
    try:
        with urllib.request.urlopen(request, timeout=30) as response:
            data = response.read(20_000_000)
    except urllib.error.HTTPError as exc:
        raise PodcastError(f"Serwer podcastu odpowiedział błędem {exc.code}.") from exc
    except Exception as exc:
        raise PodcastError("Nie udało się pobrać kanału RSS. Sprawdź adres i połączenie.") from exc
    return parse_feed(data, url)


def search_directory(query: str, limit: int = 20) -> list[dict]:
    """Find podcasts by name in the public Apple Podcasts directory (no key needed)."""
    params = urllib.parse.urlencode({"media": "podcast", "term": query, "limit": limit})
    request = urllib.request.Request(f"https://itunes.apple.com/search?{params}", headers={"User-Agent": USER_AGENT})
    with urllib.request.urlopen(request, timeout=20) as response:
        data = json.loads(response.read())
    results = []
    for item in data.get("results", []):
        if not item.get("feedUrl"):
            continue
        results.append({
            "title": item.get("collectionName") or item.get("trackName"),
            "author": item.get("artistName"),
            "feed_url": item["feedUrl"],
            "image_url": item.get("artworkUrl600") or item.get("artworkUrl100"),
            "episodes": item.get("trackCount"),
            "genre": item.get("primaryGenreName"),
        })
    return results


class PodcastService:
    def __init__(self, db: Database, submit: Callable[[SourceRef, dict], tuple[str, object]],
                 fetch: Callable[[str], Feed] = fetch_feed):
        self.db = db
        self.submit = submit
        self.fetch = fetch
        self._stop = threading.Event()
        self._refresh_lock = threading.Lock()
        with db._write_lock:  # executescript commits on its own
            db.conn().executescript(SCHEMA)

    # -- reading ----------------------------------------------------------------

    def _podcast_dict(self, conn, row) -> dict:
        counts = conn.execute(
            """
            SELECT COUNT(*) AS episodes,
                   SUM(EXISTS (SELECT 1 FROM tracks t WHERE t.source = 'pod' AND t.source_id = e.episode_id
                               AND t.deleted = 0)) AS downloaded,
                   MAX(published_at) AS latest
            FROM podcast_episodes e WHERE podcast_id = ?
            """,
            (row["id"],),
        ).fetchone()
        return {
            "id": row["id"],
            "feed_url": row["feed_url"],
            "title": row["title"],
            "author": row["author"],
            "image_url": row["image_url"],
            "description": row["description"],
            "auto_download": bool(row["auto_download"]),
            "added_at": row["added_at"],
            "checked_at": row["checked_at"],
            "last_error": row["last_error"],
            "episodes": counts["episodes"] or 0,
            "downloaded": counts["downloaded"] or 0,
            "latest_at": counts["latest"],
        }

    def list(self) -> list[dict]:
        with self.db.read() as conn:
            rows = conn.execute("SELECT * FROM podcasts ORDER BY title COLLATE NOCASE").fetchall()
            return [self._podcast_dict(conn, r) for r in rows]

    def get(self, podcast_id: str) -> dict | None:
        with self.db.read() as conn:
            row = conn.execute("SELECT * FROM podcasts WHERE id = ?", (podcast_id,)).fetchone()
            return self._podcast_dict(conn, row) if row else None

    def episodes(self, podcast_id: str, limit: int = 200) -> list[dict]:
        with self.db.read() as conn:
            rows = conn.execute(
                """
                SELECT e.*, t.id AS track_id, j.id AS job_id, j.status AS job_status, j.progress AS job_progress
                FROM podcast_episodes e
                LEFT JOIN tracks t ON t.source = 'pod' AND t.source_id = e.episode_id AND t.deleted = 0
                LEFT JOIN jobs j ON j.source = 'pod' AND j.source_id = e.episode_id
                     AND j.status IN ('queued', 'downloading', 'converting')
                WHERE e.podcast_id = ?
                ORDER BY COALESCE(e.published_at, e.first_seen_at) DESC LIMIT ?
                """,
                (podcast_id, limit),
            ).fetchall()
        return [{
            "id": r["episode_id"],
            "track_id": make_track_id("pod", r["episode_id"]),
            "title": r["title"],
            "published_at": r["published_at"],
            "duration_s": r["duration_s"],
            "image_url": r["image_url"],
            "in_library": r["track_id"] is not None,
            "job_id": r["job_id"],
        } for r in rows]

    # -- changing ---------------------------------------------------------------

    def subscribe(self, feed_url: str, auto_download: bool = True) -> dict:
        feed_url = feed_url.strip()
        with self.db.read() as conn:
            existing = conn.execute("SELECT id FROM podcasts WHERE feed_url = ?", (feed_url,)).fetchone()
        if existing:
            return self.get(existing["id"])
        feed = self.fetch(feed_url)
        podcast_id = str(uuid.uuid4())
        now = now_ms()
        with self.db.write() as conn:
            conn.execute(
                """INSERT INTO podcasts (id, feed_url, title, author, image_url, description, auto_download, added_at,
                                         checked_at) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)""",
                (podcast_id, feed_url, feed.title, feed.author, feed.image_url, feed.description,
                 int(auto_download), now, now),
            )
            self._store_episodes(conn, podcast_id, feed.episodes, now)
        log.info("subscribed to %s (%d episodes)", feed.title, len(feed.episodes))
        # Older episodes are there to pick from; only the newest one comes down by itself.
        if auto_download and feed.episodes:
            newest = max(feed.episodes, key=lambda e: e.published_at or 0)
            self.download(podcast_id, newest.episode_id)
        return self.get(podcast_id)

    def set_auto_download(self, podcast_id: str, on: bool) -> dict | None:
        with self.db.write() as conn:
            conn.execute("UPDATE podcasts SET auto_download = ? WHERE id = ?", (int(on), podcast_id))
        return self.get(podcast_id)

    def unsubscribe(self, podcast_id: str) -> bool:
        """Stop following a podcast. Episodes already downloaded stay in the library."""
        with self.db.write() as conn:
            conn.execute("DELETE FROM podcast_episodes WHERE podcast_id = ?", (podcast_id,))
            return conn.execute("DELETE FROM podcasts WHERE id = ?", (podcast_id,)).rowcount > 0

    def download(self, podcast_id: str, ep_id: str) -> tuple[str, object] | None:
        with self.db.read() as conn:
            podcast = conn.execute("SELECT * FROM podcasts WHERE id = ?", (podcast_id,)).fetchone()
            episode = conn.execute(
                "SELECT * FROM podcast_episodes WHERE podcast_id = ? AND episode_id = ?", (podcast_id, ep_id)
            ).fetchone()
        if podcast is None or episode is None:
            return None
        hints = {
            "title": episode["title"],
            "artist": podcast["author"] or podcast["title"],
            "album": podcast["title"],
            "thumbnail": episode["image_url"] or podcast["image_url"],
        }
        if episode["duration_s"]:
            hints["duration_s"] = episode["duration_s"]
        return self.submit(SourceRef("pod", ep_id, episode["audio_url"]), hints)

    def _store_episodes(self, conn, podcast_id: str, episodes: list[Episode], now: int) -> list[str]:
        """Insert episodes not seen before; return their ids."""
        known = {r["episode_id"] for r in conn.execute(
            "SELECT episode_id FROM podcast_episodes WHERE podcast_id = ?", (podcast_id,))}
        new = []
        for ep in episodes:
            if ep.episode_id in known:
                continue
            known.add(ep.episode_id)
            conn.execute(
                """INSERT INTO podcast_episodes (podcast_id, episode_id, title, published_at, duration_s, audio_url,
                                                 image_url, first_seen_at) VALUES (?, ?, ?, ?, ?, ?, ?, ?)""",
                (podcast_id, ep.episode_id, ep.title, ep.published_at, ep.duration_s, ep.audio_url, ep.image_url, now),
            )
            new.append(ep.episode_id)
        return new

    def refresh(self, podcast_id: str) -> int:
        """Check one feed. New episodes are queued if auto download is on. Returns how many are new."""
        with self.db.read() as conn:
            podcast = conn.execute("SELECT * FROM podcasts WHERE id = ?", (podcast_id,)).fetchone()
        if podcast is None:
            return 0
        now = now_ms()
        try:
            feed = self.fetch(podcast["feed_url"])
        except PodcastError as exc:
            with self.db.write() as conn:
                conn.execute("UPDATE podcasts SET checked_at = ?, last_error = ? WHERE id = ?", (now, str(exc), podcast_id))
            return 0
        with self.db.write() as conn:
            new = self._store_episodes(conn, podcast_id, feed.episodes, now)
            conn.execute(
                "UPDATE podcasts SET title = ?, author = ?, image_url = COALESCE(?, image_url), checked_at = ?, "
                "last_error = NULL WHERE id = ?",
                (feed.title, feed.author, feed.image_url, now, podcast_id),
            )
        if new:
            log.info("%s: %d new episode(s)", podcast["title"], len(new))
        if podcast["auto_download"]:
            for ep_id in new:
                self.download(podcast_id, ep_id)
        return len(new)

    def refresh_all(self) -> int:
        with self._refresh_lock:
            with self.db.read() as conn:
                ids = [r["id"] for r in conn.execute("SELECT id FROM podcasts")]
            total = 0
            for podcast_id in ids:
                try:
                    total += self.refresh(podcast_id)
                except Exception:
                    log.exception("refreshing podcast %s failed", podcast_id)
            return total

    # -- background -------------------------------------------------------------

    def start(self, interval_s: float = 3600) -> None:
        def loop():
            self._stop.wait(30)
            while not self._stop.is_set():
                self.refresh_all()
                self._stop.wait(interval_s)

        threading.Thread(target=loop, name="looplane-podcasts", daemon=True).start()

    def stop(self) -> None:
        self._stop.set()
