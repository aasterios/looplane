"""SQLite library: tracks, playlists, download jobs and the global change counter (seq).

The server is the only writer. Every change to a track or playlist takes the next
value of the global seq, so clients can ask for "everything since seq N".
Timestamps are integer milliseconds since the Unix epoch (UTC).
"""
from __future__ import annotations

import json
import sqlite3
import threading
import time
import uuid
from contextlib import contextmanager
from pathlib import Path
from typing import Callable, Iterator

from .urls import SourceRef

SCHEMA_VERSION = 4
PLAYS_PAGE_MAX = 5000

SCHEMA = """
CREATE TABLE IF NOT EXISTS seq_counter (
    id    INTEGER PRIMARY KEY CHECK (id = 1),
    value INTEGER NOT NULL
);
INSERT OR IGNORE INTO seq_counter (id, value) VALUES (1, 0);

CREATE TABLE IF NOT EXISTS tracks (
    id          TEXT PRIMARY KEY,
    source      TEXT NOT NULL,
    source_id   TEXT NOT NULL,
    source_url  TEXT NOT NULL,
    title       TEXT NOT NULL,
    artist      TEXT,
    album       TEXT,
    duration_s  INTEGER,
    file_path   TEXT,
    size_bytes  INTEGER,
    sha256      TEXT,
    has_cover   INTEGER NOT NULL DEFAULT 0,
    gain_db     REAL,
    added_at    INTEGER NOT NULL,
    updated_at  INTEGER NOT NULL,
    deleted     INTEGER NOT NULL DEFAULT 0,
    seq         INTEGER NOT NULL,
    UNIQUE (source, source_id)
);
CREATE INDEX IF NOT EXISTS tracks_seq ON tracks (seq);

CREATE TABLE IF NOT EXISTS playlists (
    id          TEXT PRIMARY KEY,
    name        TEXT NOT NULL,
    updated_at  INTEGER NOT NULL,
    deleted     INTEGER NOT NULL DEFAULT 0,
    seq         INTEGER NOT NULL
);
CREATE INDEX IF NOT EXISTS playlists_seq ON playlists (seq);

CREATE TABLE IF NOT EXISTS playlist_items (
    playlist_id TEXT NOT NULL REFERENCES playlists (id) ON DELETE CASCADE,
    track_id    TEXT NOT NULL REFERENCES tracks (id),
    position    INTEGER NOT NULL,
    added_at    INTEGER,
    PRIMARY KEY (playlist_id, position)
);

CREATE TABLE IF NOT EXISTS jobs (
    id              TEXT PRIMARY KEY,
    url             TEXT NOT NULL,
    source          TEXT NOT NULL,
    source_id       TEXT NOT NULL,
    status          TEXT NOT NULL,
    progress        REAL NOT NULL DEFAULT 0,
    error           TEXT,
    track_id        TEXT,
    attempts        INTEGER NOT NULL DEFAULT 0,
    hints           TEXT,
    created_at      INTEGER NOT NULL,
    updated_at      INTEGER NOT NULL,
    next_attempt_at INTEGER NOT NULL DEFAULT 0
);
-- Listening history from every device, for statistics. A row is one stretch of
-- listening to a track; `counted` marks the one that counts as a play. Devices
-- upload their rows and fetch everyone's by `num` (its own counter, so plays
-- don't disturb the library seq).
CREATE TABLE IF NOT EXISTS plays (
    id          TEXT PRIMARY KEY,
    track_id    TEXT NOT NULL,
    started_at  INTEGER NOT NULL,
    listened_ms INTEGER NOT NULL,
    counted     INTEGER NOT NULL DEFAULT 0,
    num         INTEGER NOT NULL
);
CREATE INDEX IF NOT EXISTS plays_num ON plays (num);
CREATE TABLE IF NOT EXISTS plays_counter (
    id    INTEGER PRIMARY KEY CHECK (id = 1),
    value INTEGER NOT NULL
);
INSERT OR IGNORE INTO plays_counter (id, value) VALUES (1, 0);
-- Title and artist of tracks listened to online without joining the library, kept after
-- their audio leaves the stream cache, so statistics can still name them.
CREATE TABLE IF NOT EXISTS online_names (
    track_id   TEXT PRIMARY KEY,
    title      TEXT NOT NULL,
    artist     TEXT,
    updated_at INTEGER NOT NULL
);

-- Version 4: music of tower obby games, copied from their wikis (towers/).
-- Reference data, not the user's: never in /changes.
CREATE TABLE IF NOT EXISTS tower_games (
    id           TEXT PRIMARY KEY,
    name         TEXT NOT NULL,
    refreshed_at INTEGER,
    last_error   TEXT
);
CREATE TABLE IF NOT EXISTS tower_groups (
    game     TEXT NOT NULL,
    name     TEXT NOT NULL,
    kind     TEXT NOT NULL,
    sort_key TEXT NOT NULL,
    PRIMARY KEY (game, name)
);
CREATE TABLE IF NOT EXISTS towers (
    id                TEXT PRIMARY KEY,
    game              TEXT NOT NULL,
    page_id           INTEGER NOT NULL,
    title             TEXT NOT NULL,
    acronym           TEXT,
    tower_type        TEXT,
    difficulty_name   TEXT,
    difficulty_num    REAL,
    difficulty_division TEXT,
    creators          TEXT,
    floors            INTEGER,
    scope             TEXT,
    lastrevid         INTEGER,
    has_music         INTEGER NOT NULL DEFAULT 0,
    removed_from_wiki INTEGER NOT NULL DEFAULT 0,
    search_key        TEXT NOT NULL,
    floor_colours     TEXT,
    descending        INTEGER NOT NULL DEFAULT 0,
    progression       TEXT NOT NULL DEFAULT 'ascending',
    wacky             INTEGER NOT NULL DEFAULT 0,
    featured          INTEGER NOT NULL DEFAULT 0
);
CREATE INDEX IF NOT EXISTS towers_game ON towers (game);
CREATE TABLE IF NOT EXISTS tower_group_members (
    tower_id   TEXT NOT NULL,
    game       TEXT NOT NULL,
    group_name TEXT NOT NULL,
    PRIMARY KEY (tower_id, group_name)
);
CREATE TABLE IF NOT EXISTS tower_music (
    tower_id   TEXT NOT NULL,
    section    TEXT NOT NULL,
    position   INTEGER NOT NULL,
    label      TEXT NOT NULL,
    text       TEXT NOT NULL,
    artist     TEXT,
    title      TEXT NOT NULL,
    url        TEXT,
    video_id   TEXT,
    search_key TEXT NOT NULL,
    PRIMARY KEY (tower_id, section, position)
);
CREATE INDEX IF NOT EXISTS tower_music_video ON tower_music (video_id);
CREATE TABLE IF NOT EXISTS tower_resolutions (
    tower_id TEXT NOT NULL,
    section  TEXT NOT NULL,
    position INTEGER NOT NULL,
    video_id TEXT NOT NULL,
    title    TEXT,
    artist   TEXT,
    reason   TEXT NOT NULL,
    PRIMARY KEY (tower_id, section, position)
);
CREATE TABLE IF NOT EXISTS tower_videos (
    video_id   TEXT PRIMARY KEY,
    title      TEXT,
    artist     TEXT,
    duration_s INTEGER,
    playable   INTEGER NOT NULL DEFAULT 1,
    checked_at INTEGER NOT NULL
);
CREATE TABLE IF NOT EXISTS tower_parsers (
    game              TEXT PRIMARY KEY,
    version           INTEGER NOT NULL      -- pages parsed by an older version are read again
);

CREATE TABLE IF NOT EXISTS tower_history (
    tower_id      TEXT PRIMARY KEY,
    lastrevid     INTEGER NOT NULL,
    timeline_json TEXT NOT NULL,
    built_at      INTEGER NOT NULL
);

CREATE INDEX IF NOT EXISTS jobs_status ON jobs (status, next_attempt_at);
CREATE INDEX IF NOT EXISTS jobs_source ON jobs (source, source_id);
"""

ACTIVE_JOB_STATUSES = ("queued", "downloading", "converting")

TRACK_PUBLIC_FIELDS = (
    "id", "source", "source_id", "source_url", "title", "artist", "album", "duration_s",
    "size_bytes", "sha256", "has_cover", "gain_db", "added_at", "updated_at", "deleted", "seq",
)
AUDIO_FORMATS = {".m4a": "m4a", ".mp3": "mp3"}


def now_ms() -> int:
    return int(time.time() * 1000)


def track_public(row) -> dict:
    """Track as sent to clients (no server-side file path)."""
    data = {key: row[key] for key in TRACK_PUBLIC_FIELDS}
    data["has_cover"] = bool(data["has_cover"])
    data["deleted"] = bool(data["deleted"])
    # File type, so clients save tracks/<id>.m4a or .mp3; None while there is no file.
    data["format"] = AUDIO_FORMATS.get(Path(row["file_path"]).suffix.lower()) if row["file_path"] else None
    # In the library for listening online: no file on the server, played from the stream cache.
    data["online"] = not row["file_path"] and not data["deleted"]
    return data


def job_public(row) -> dict:
    hints = json.loads(row["hints"] or "{}")
    return {
        "id": row["id"],
        "url": row["url"],
        "source": row["source"],
        "source_id": row["source_id"],
        "status": row["status"],
        "progress": round(row["progress"], 3),
        "error": row["error"],
        "track_id": row["track_id"],
        "attempts": row["attempts"],
        "title": hints.get("title"),
        "created_at": row["created_at"],
        "updated_at": row["updated_at"],
    }


class PlaylistConflict(Exception):
    """The stored playlist is newer than the write being applied (last write wins)."""

    def __init__(self, current: dict):
        super().__init__("playlist conflict")
        self.current = current


class UnknownTracks(ValueError):
    def __init__(self, track_ids: list[str]):
        super().__init__(f"unknown tracks: {', '.join(track_ids)}")
        self.track_ids = track_ids


class Database:
    def __init__(self, path: Path | str):
        self.path = str(path)
        self._local = threading.local()
        self._write_lock = threading.RLock()
        with self._write_lock:
            conn = self.conn()
            conn.executescript(SCHEMA)
            columns = {row["name"] for row in conn.execute("PRAGMA table_info(tracks)")}
            if "gain_db" not in columns:  # libraries from before version 2
                conn.execute("ALTER TABLE tracks ADD COLUMN gain_db REAL")
            item_columns = {row["name"] for row in conn.execute("PRAGMA table_info(playlist_items)")}
            if "added_at" not in item_columns:  # version 3: when a track was put on a playlist
                conn.execute("ALTER TABLE playlist_items ADD COLUMN added_at INTEGER")
                # Best guess for older items: when the track came into the library.
                conn.execute("UPDATE playlist_items SET added_at = "
                             "(SELECT added_at FROM tracks WHERE tracks.id = playlist_items.track_id)")
            tower_columns = {row["name"] for row in conn.execute("PRAGMA table_info(towers)")}
            if "floor_colours" not in tower_columns:  # floor colours and the Ring Select flag came later
                conn.execute("ALTER TABLE towers ADD COLUMN floor_colours TEXT")
            if "featured" not in tower_columns:
                conn.execute("ALTER TABLE towers ADD COLUMN featured INTEGER NOT NULL DEFAULT 0")
            if "descending" not in tower_columns:  # floor 1 at the top: the tower is climbed downwards
                conn.execute("ALTER TABLE towers ADD COLUMN descending INTEGER NOT NULL DEFAULT 0")
            if "progression" not in tower_columns:  # how the tower is climbed, from the wiki's categories
                conn.execute("ALTER TABLE towers ADD COLUMN progression TEXT NOT NULL DEFAULT 'ascending'")
                conn.execute("UPDATE towers SET progression = 'descending' WHERE descending = 1")
            if "wacky" not in tower_columns:  # Wacky-Framed: its floors are not stacked as plain squares
                conn.execute("ALTER TABLE towers ADD COLUMN wacky INTEGER NOT NULL DEFAULT 0")
            conn.execute(f"PRAGMA user_version = {SCHEMA_VERSION}")

    # -- connections -------------------------------------------------------

    def conn(self) -> sqlite3.Connection:
        conn = getattr(self._local, "conn", None)
        if conn is None:
            conn = sqlite3.connect(self.path, timeout=30, isolation_level=None, check_same_thread=False)
            conn.row_factory = sqlite3.Row
            conn.execute("PRAGMA journal_mode = WAL")
            conn.execute("PRAGMA foreign_keys = ON")
            conn.execute("PRAGMA busy_timeout = 30000")
            self._local.conn = conn
        return conn

    @contextmanager
    def write(self) -> Iterator[sqlite3.Connection]:
        with self._write_lock:
            conn = self.conn()
            conn.execute("BEGIN IMMEDIATE")
            try:
                yield conn
            except BaseException:
                conn.execute("ROLLBACK")
                raise
            conn.execute("COMMIT")

    @contextmanager
    def read(self) -> Iterator[sqlite3.Connection]:
        """A read transaction, so several queries see one consistent snapshot."""
        conn = self.conn()
        conn.execute("BEGIN")
        try:
            yield conn
        finally:
            conn.execute("COMMIT")

    def close(self) -> None:
        conn = getattr(self._local, "conn", None)
        if conn is not None:
            conn.close()
            self._local.conn = None

    @staticmethod
    def _next_seq(conn: sqlite3.Connection) -> int:
        return conn.execute("UPDATE seq_counter SET value = value + 1 WHERE id = 1 RETURNING value").fetchone()[0]

    def current_seq(self) -> int:
        return self.conn().execute("SELECT value FROM seq_counter WHERE id = 1").fetchone()[0]

    # -- tracks ------------------------------------------------------------

    def get_track(self, track_id: str) -> sqlite3.Row | None:
        return self.conn().execute("SELECT * FROM tracks WHERE id = ?", (track_id,)).fetchone()

    def list_tracks(self, include_deleted: bool = False) -> list[sqlite3.Row]:
        sql = "SELECT * FROM tracks" + ("" if include_deleted else " WHERE deleted = 0") + " ORDER BY added_at"
        return self.conn().execute(sql).fetchall()

    def library_ids(self, track_ids: list[str]) -> set[str]:
        """Which of these ids are in the library (not deleted)."""
        if not track_ids:
            return set()
        marks = ",".join("?" * len(track_ids))
        rows = self.conn().execute(
            f"SELECT id FROM tracks WHERE deleted = 0 AND id IN ({marks})", track_ids
        ).fetchall()
        return {row["id"] for row in rows}

    def online_ids(self, track_ids: list[str]) -> set[str]:
        """Which of these ids are in the library for listening online (no file)."""
        if not track_ids:
            return set()
        marks = ",".join("?" * len(track_ids))
        rows = self.conn().execute(
            f"SELECT id FROM tracks WHERE deleted = 0 AND file_path IS NULL AND id IN ({marks})", track_ids
        ).fetchall()
        return {row["id"] for row in rows}

    def counted_plays(self, track_id: str) -> int:
        row = self.conn().execute(
            "SELECT COUNT(*) AS n FROM plays WHERE track_id = ? AND counted = 1", (track_id,)
        ).fetchone()
        return row["n"]

    def upsert_track(self, track: dict) -> sqlite3.Row:
        """Insert or replace a track's data; undeletes it and gives it a new seq."""
        now = now_ms()
        with self.write() as conn:
            seq = self._next_seq(conn)
            existing = conn.execute("SELECT added_at FROM tracks WHERE id = ?", (track["id"],)).fetchone()
            added_at = existing["added_at"] if existing else now
            conn.execute(
                """
                INSERT INTO tracks (id, source, source_id, source_url, title, artist, album, duration_s,
                                    file_path, size_bytes, sha256, has_cover, gain_db, added_at, updated_at,
                                    deleted, seq)
                VALUES (:id, :source, :source_id, :source_url, :title, :artist, :album, :duration_s,
                        :file_path, :size_bytes, :sha256, :has_cover, :gain_db, :added_at, :updated_at, 0, :seq)
                ON CONFLICT (id) DO UPDATE SET
                    source = excluded.source, source_id = excluded.source_id, source_url = excluded.source_url,
                    title = excluded.title, artist = excluded.artist, album = excluded.album,
                    duration_s = excluded.duration_s, file_path = excluded.file_path,
                    size_bytes = excluded.size_bytes, sha256 = excluded.sha256, has_cover = excluded.has_cover,
                    gain_db = excluded.gain_db, updated_at = excluded.updated_at, deleted = 0, seq = excluded.seq
                """,
                {
                    "artist": None, "album": None, "duration_s": None, "file_path": None,
                    "size_bytes": None, "sha256": None, "gain_db": None,
                    **track,
                    "has_cover": int(bool(track.get("has_cover"))),
                    "added_at": added_at, "updated_at": now, "seq": seq,
                },
            )
            return conn.execute("SELECT * FROM tracks WHERE id = ?", (track["id"],)).fetchone()

    def tracks_without_gain(self) -> list[sqlite3.Row]:
        """Tracks with a file whose loudness has not been measured yet (e.g. from before version 2)."""
        return self.conn().execute(
            "SELECT * FROM tracks WHERE deleted = 0 AND file_path IS NOT NULL AND gain_db IS NULL ORDER BY added_at"
        ).fetchall()

    def set_track_gain(self, track_id: str, file_path: str, gain_db: float) -> bool:
        """Record a measured gain, with a new seq so devices pick it up. Skipped (False) when the
        track has meanwhile been deleted or downloaded again into another file."""
        with self.write() as conn:
            current = conn.execute(
                "SELECT 1 FROM tracks WHERE id = ? AND file_path = ? AND deleted = 0", (track_id, file_path)
            ).fetchone()
            if current is None:
                return False
            conn.execute(
                "UPDATE tracks SET gain_db = ?, updated_at = ?, seq = ? WHERE id = ?",
                (gain_db, now_ms(), self._next_seq(conn), track_id),
            )
            return True

    def delete_track(self, track_id: str) -> sqlite3.Row | None:
        """Tombstone a track. Returns the row as it was before, or None if missing or already deleted."""
        with self.write() as conn:
            row = conn.execute("SELECT * FROM tracks WHERE id = ? AND deleted = 0", (track_id,)).fetchone()
            if row is None:
                return None
            now = now_ms()
            conn.execute(
                "UPDATE tracks SET deleted = 1, file_path = NULL, has_cover = 0, updated_at = ?, seq = ? WHERE id = ?",
                (now, self._next_seq(conn), track_id),
            )
            # A track deleted from the library leaves every playlist too; those playlists
            # get a new seq so other devices pick up the change.
            playlist_ids = [r["playlist_id"] for r in conn.execute(
                "SELECT DISTINCT playlist_id FROM playlist_items WHERE track_id = ?", (track_id,))]
            for playlist_id in playlist_ids:
                remaining = [(r["track_id"], r["added_at"]) for r in conn.execute(
                    "SELECT track_id, added_at FROM playlist_items WHERE playlist_id = ? AND track_id != ? "
                    "ORDER BY position", (playlist_id, track_id))]
                conn.execute("DELETE FROM playlist_items WHERE playlist_id = ?", (playlist_id,))
                conn.executemany(
                    "INSERT INTO playlist_items (playlist_id, position, track_id, added_at) VALUES (?, ?, ?, ?)",
                    [(playlist_id, i, tid, added) for i, (tid, added) in enumerate(remaining)],
                )
                conn.execute("UPDATE playlists SET updated_at = MAX(updated_at, ?), seq = ? WHERE id = ?",
                             (now, self._next_seq(conn), playlist_id))
            return row

    # -- playlists ---------------------------------------------------------

    @staticmethod
    def _playlist_dict(conn: sqlite3.Connection, row) -> dict:
        items = conn.execute(
            "SELECT track_id, added_at FROM playlist_items WHERE playlist_id = ? ORDER BY position", (row["id"],)
        ).fetchall()
        if row["deleted"]:
            items = []
        return {
            "id": row["id"],
            "name": row["name"],
            "track_ids": [item["track_id"] for item in items],
            # When each track was put on the playlist (first time, if it is there twice).
            "added_at": {item["track_id"]: item["added_at"] for item in reversed(items) if item["added_at"]},
            "updated_at": row["updated_at"],
            "deleted": bool(row["deleted"]),
            "seq": row["seq"],
        }

    def get_playlist(self, playlist_id: str) -> dict | None:
        with self.read() as conn:
            row = conn.execute("SELECT * FROM playlists WHERE id = ?", (playlist_id,)).fetchone()
            return self._playlist_dict(conn, row) if row else None

    def list_playlists(self, include_deleted: bool = False) -> list[dict]:
        with self.read() as conn:
            sql = "SELECT * FROM playlists" + ("" if include_deleted else " WHERE deleted = 0") + " ORDER BY name"
            return [self._playlist_dict(conn, row) for row in conn.execute(sql).fetchall()]

    def put_playlist(
        self,
        playlist_id: str,
        name: str,
        track_ids: list[str],
        updated_at: int | None = None,
        added_at: dict[str, int] | None = None,
    ) -> dict:
        """Create or replace a playlist. Raises PlaylistConflict if the stored copy is newer.

        Tracks already on it keep their date of adding; new ones get the date the device
        sent in `added_at` (it may have been added offline), else now."""
        updated_at = updated_at if updated_at is not None else now_ms()
        added_at = added_at or {}
        with self.write() as conn:
            existing = conn.execute("SELECT * FROM playlists WHERE id = ?", (playlist_id,)).fetchone()
            if existing is not None and existing["updated_at"] > updated_at:
                raise PlaylistConflict(self._playlist_dict(conn, existing))

            unique_ids = sorted(set(track_ids))
            if unique_ids:
                marks = ",".join("?" * len(unique_ids))
                found = {r["id"] for r in conn.execute(f"SELECT id FROM tracks WHERE id IN ({marks})", unique_ids)}
                missing = [tid for tid in unique_ids if tid not in found]
                if missing:
                    raise UnknownTracks(missing)

            seq = self._next_seq(conn)
            conn.execute(
                """
                INSERT INTO playlists (id, name, updated_at, deleted, seq) VALUES (?, ?, ?, 0, ?)
                ON CONFLICT (id) DO UPDATE SET name = excluded.name, updated_at = excluded.updated_at,
                                               deleted = 0, seq = excluded.seq
                """,
                (playlist_id, name, updated_at, seq),
            )
            known = {}
            for item in conn.execute("SELECT track_id, added_at FROM playlist_items WHERE playlist_id = ? "
                                     "ORDER BY position DESC", (playlist_id,)):
                if item["added_at"]:
                    known[item["track_id"]] = item["added_at"]
            now = now_ms()
            conn.execute("DELETE FROM playlist_items WHERE playlist_id = ?", (playlist_id,))
            conn.executemany(
                "INSERT INTO playlist_items (playlist_id, track_id, position, added_at) VALUES (?, ?, ?, ?)",
                [(playlist_id, tid, pos, known.get(tid) or added_at.get(tid) or now)
                 for pos, tid in enumerate(track_ids)],
            )
            row = conn.execute("SELECT * FROM playlists WHERE id = ?", (playlist_id,)).fetchone()
            return self._playlist_dict(conn, row)

    # -- listening history ---------------------------------------------------

    def save_online_name(self, track_id: str, title: str, artist: str | None) -> None:
        with self.write() as conn:
            conn.execute(
                "INSERT INTO online_names (track_id, title, artist, updated_at) VALUES (?, ?, ?, ?) "
                "ON CONFLICT(track_id) DO UPDATE SET title = excluded.title, artist = excluded.artist, "
                "updated_at = excluded.updated_at", (track_id, title, artist, now_ms()))

    def online_names(self, track_ids: list[str]) -> dict[str, dict]:
        if not track_ids:
            return {}
        marks = ",".join("?" * len(track_ids))
        rows = self.conn().execute(
            f"SELECT track_id, title, artist FROM online_names WHERE track_id IN ({marks})", track_ids).fetchall()
        return {r["track_id"]: {"title": r["title"], "artist": r["artist"]} for r in rows}

    def save_plays(self, plays: list[dict]) -> int:
        """Insert or update plays sent by a device (a stretch may have grown since its last
        upload). Each changed row gets a new num, so other devices fetch it again."""
        with self.write() as conn:
            changed = 0
            for play in plays:
                current = conn.execute("SELECT listened_ms, counted FROM plays WHERE id = ?",
                                       (play["id"],)).fetchone()
                if current is not None and (current["listened_ms"], current["counted"]) == (
                        play["listened_ms"], int(play["counted"])):
                    continue
                num = conn.execute(
                    "UPDATE plays_counter SET value = value + 1 WHERE id = 1 RETURNING value").fetchone()[0]
                conn.execute(
                    """
                    INSERT INTO plays (id, track_id, started_at, listened_ms, counted, num)
                    VALUES (:id, :track_id, :started_at, :listened_ms, :counted, :num)
                    ON CONFLICT (id) DO UPDATE SET listened_ms = excluded.listened_ms,
                                                   counted = excluded.counted, num = excluded.num
                    """,
                    {**play, "counted": int(play["counted"]), "num": num},
                )
                changed += 1
            return changed

    def plays_since(self, since: int, limit: int = 1000) -> dict:
        """Plays changed after num `since`, oldest first; call again with since=num while has_more."""
        limit = max(1, min(limit, PLAYS_PAGE_MAX))
        rows = self.conn().execute(
            "SELECT * FROM plays WHERE num > ? ORDER BY num LIMIT ?", (since, limit + 1)
        ).fetchall()
        has_more = len(rows) > limit
        rows = rows[:limit]
        current = self.conn().execute("SELECT value FROM plays_counter WHERE id = 1").fetchone()[0]
        return {
            "plays": [
                {"id": r["id"], "track_id": r["track_id"], "started_at": r["started_at"],
                 "listened_ms": r["listened_ms"], "counted": bool(r["counted"])}
                for r in rows
            ],
            "num": rows[-1]["num"] if has_more else max(current, since),
            "has_more": has_more,
        }

    def delete_playlist(self, playlist_id: str, updated_at: int | None = None) -> dict | None:
        """Tombstone a playlist. Returns None if it doesn't exist; raises PlaylistConflict if a newer edit exists."""
        updated_at = updated_at if updated_at is not None else now_ms()
        with self.write() as conn:
            existing = conn.execute("SELECT * FROM playlists WHERE id = ?", (playlist_id,)).fetchone()
            if existing is None:
                return None
            if existing["updated_at"] > updated_at:
                raise PlaylistConflict(self._playlist_dict(conn, existing))
            if existing["deleted"]:
                return self._playlist_dict(conn, existing)
            conn.execute("DELETE FROM playlist_items WHERE playlist_id = ?", (playlist_id,))
            conn.execute(
                "UPDATE playlists SET deleted = 1, updated_at = ?, seq = ? WHERE id = ?",
                (updated_at, self._next_seq(conn), playlist_id),
            )
            row = conn.execute("SELECT * FROM playlists WHERE id = ?", (playlist_id,)).fetchone()
            return self._playlist_dict(conn, row)

    # -- sync --------------------------------------------------------------

    def changes(self, since: int, limit: int = 500) -> dict:
        """Tracks and playlists changed after `since` (tombstones included), oldest change first.

        If more than `limit` changes are pending, `has_more` is true and `seq` is the last one
        returned: call again with since=seq to get the rest.
        """
        with self.read() as conn:
            current = conn.execute("SELECT value FROM seq_counter WHERE id = 1").fetchone()[0]
            refs = conn.execute(
                """
                SELECT 'track' AS kind, id, seq FROM tracks WHERE seq > :since
                UNION ALL
                SELECT 'playlist' AS kind, id, seq FROM playlists WHERE seq > :since
                ORDER BY seq LIMIT :limit
                """,
                {"since": since, "limit": limit + 1},
            ).fetchall()
            has_more = len(refs) > limit
            refs = refs[:limit]
            tracks, playlists = [], []
            for ref in refs:
                if ref["kind"] == "track":
                    tracks.append(track_public(conn.execute("SELECT * FROM tracks WHERE id = ?", (ref["id"],)).fetchone()))
                else:
                    row = conn.execute("SELECT * FROM playlists WHERE id = ?", (ref["id"],)).fetchone()
                    playlists.append(self._playlist_dict(conn, row))
            seq = refs[-1]["seq"] if has_more else max(current, since)
            return {"tracks": tracks, "playlists": playlists, "seq": seq, "has_more": has_more}

    # -- jobs --------------------------------------------------------------

    def get_job(self, job_id: str) -> sqlite3.Row | None:
        return self.conn().execute("SELECT * FROM jobs WHERE id = ?", (job_id,)).fetchone()

    def list_jobs(self, active_only: bool = False, limit: int = 100) -> list[sqlite3.Row]:
        where = f" WHERE status IN {ACTIVE_JOB_STATUSES}" if active_only else ""
        return self.conn().execute(
            f"SELECT * FROM jobs{where} ORDER BY created_at DESC LIMIT ?", (limit,)
        ).fetchall()

    def enqueue(self, ref: SourceRef, hints: dict, track_ready: Callable[[sqlite3.Row], bool]) -> tuple[str, sqlite3.Row]:
        """Return ("track", row) if the track is already in the library, ("job", row) for an
        active job for the same source id, or a newly queued job. Atomic, so a double click
        never downloads twice."""
        with self.write() as conn:
            track = conn.execute(
                "SELECT * FROM tracks WHERE source = ? AND source_id = ? AND deleted = 0", (ref.source, ref.source_id)
            ).fetchone()
            if track is not None and track_ready(track):
                return "track", track
            active = conn.execute(
                f"SELECT * FROM jobs WHERE source = ? AND source_id = ? AND status IN {ACTIVE_JOB_STATUSES} "
                "ORDER BY created_at LIMIT 1",
                (ref.source, ref.source_id),
            ).fetchone()
            if active is not None:
                return "job", active
            now = now_ms()
            job_id = uuid.uuid4().hex
            conn.execute(
                """
                INSERT INTO jobs (id, url, source, source_id, status, progress, hints, created_at, updated_at)
                VALUES (?, ?, ?, ?, 'queued', 0, ?, ?, ?)
                """,
                (job_id, ref.url, ref.source, ref.source_id, json.dumps(hints, ensure_ascii=False), now, now),
            )
            return "job", conn.execute("SELECT * FROM jobs WHERE id = ?", (job_id,)).fetchone()

    def claim_next_job(self, now: int | None = None) -> sqlite3.Row | None:
        now = now if now is not None else now_ms()
        with self.write() as conn:
            row = conn.execute(
                "SELECT id FROM jobs WHERE status = 'queued' AND next_attempt_at <= ? ORDER BY created_at LIMIT 1",
                (now,),
            ).fetchone()
            if row is None:
                return None
            conn.execute(
                "UPDATE jobs SET status = 'downloading', attempts = attempts + 1, progress = 0, updated_at = ? "
                "WHERE id = ?",
                (now, row["id"]),
            )
            return conn.execute("SELECT * FROM jobs WHERE id = ?", (row["id"],)).fetchone()

    def update_job(self, job_id: str, **fields) -> None:
        fields["updated_at"] = now_ms()
        assignments = ", ".join(f"{key} = :{key}" for key in fields)
        with self.write() as conn:
            conn.execute(f"UPDATE jobs SET {assignments} WHERE id = :id", {**fields, "id": job_id})

    def reset_interrupted_jobs(self) -> int:
        """After a restart, jobs that were mid-download go back to the queue."""
        with self.write() as conn:
            cur = conn.execute(
                "UPDATE jobs SET status = 'queued', progress = 0, next_attempt_at = 0, updated_at = ? "
                "WHERE status IN ('downloading', 'converting')",
                (now_ms(),),
            )
            return cur.rowcount
