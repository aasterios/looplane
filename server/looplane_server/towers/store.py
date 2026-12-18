"""Towers, their groups and floor music in library.db (tables in db.SCHEMA, version 4)."""
from __future__ import annotations

import json
from typing import Iterable

from ..db import Database, now_ms
from .games import GameSpec, GroupRef
from .parse import DIFFICULTY_NAMES, DIVISIONS, MusicRow, TowerInfo, fold

TOWER_FIELDS = ("id", "game", "title", "acronym", "tower_type", "difficulty_name", "difficulty_num",
                "difficulty_division", "floors",
                "scope", "has_music", "removed_from_wiki")


def _like(key: str) -> str:
    """A LIKE pattern matching key anywhere, with % and _ taken literally."""
    return "%" + key.replace("\\", "\\\\").replace("%", "\\%").replace("_", "\\_") + "%"


def tower_id(game: str, page_id: int) -> str:
    return f"{game}:{page_id}"


def realm_music_id(game: str, realm: str) -> str:
    """The music of a realm's own wiki page (lobby, winroom, special rooms), kept like a tower."""
    return f"{game}:realm:{realm}"


def winroom_id(game: str, page_id: int) -> str:
    """The music of a Soul Crushing tower's own winroom, kept like a tower."""
    return f"{game}:winroom:{page_id}"


def _summary(row) -> dict:
    data = {key: row[key] for key in TOWER_FIELDS}
    data["has_music"] = bool(data["has_music"])
    data["removed_from_wiki"] = bool(data["removed_from_wiki"])
    data["creators"] = json.loads(row["creators"] or "[]")
    data["floor_colours"] = json.loads(row["floor_colours"]) if row["floor_colours"] else None
    data["featured"] = bool(row["featured"])
    data["descending"] = bool(row["descending"])
    data["progression"] = row["progression"]
    data["wacky"] = bool(row["wacky"])
    return data


def _music(row) -> dict:
    return {key: row[key] for key in ("section", "position", "label", "text", "artist", "title", "url", "video_id")}


def difficulty_value(tower: dict) -> float | None:
    """A number on the wiki scale for sorting: the exact one, else the level plus its division."""
    if tower.get("difficulty_num") is not None:
        return float(tower["difficulty_num"])
    name = tower.get("difficulty_name")
    if name not in DIFFICULTY_NAMES:
        return None
    division = tower.get("difficulty_division")
    step = DIVISIONS.index(division) * 0.11 if division in DIVISIONS else 0.5
    return DIFFICULTY_NAMES.index(name) + step


def by_difficulty(tower: dict) -> tuple:
    value = difficulty_value(tower)
    return (value is None, value or 0.0, tower["title"].casefold())


def _sort_key(order: tuple) -> str:
    rank, number, name = order
    return f"{rank:02d}|{number + 1000:06d}|{name.casefold()}"


class TowerStore:
    def __init__(self, db: Database):
        self.db = db

    # -- games ---------------------------------------------------------------

    def ensure_games(self, specs: Iterable[GameSpec]) -> None:
        """Adds the games of [specs] and drops every other one with all its towers, music and groups."""
        specs = list(specs)
        with self.db.write() as conn:
            for spec in specs:
                conn.execute("INSERT INTO tower_games (id, name) VALUES (?, ?) "
                             "ON CONFLICT(id) DO UPDATE SET name = excluded.name", (spec.id, spec.name))
            known = {spec.id for spec in specs}
            stored = {r[0] for r in conn.execute("SELECT id FROM tower_games")} | {
                r[0] for r in conn.execute("SELECT DISTINCT game FROM towers")}
            for game in stored - known:
                prefix = game.replace("\\", "\\\\").replace("%", "\\%").replace("_", "\\_") + ":%"
                for table in ("tower_music", "tower_resolutions", "tower_history"):
                    conn.execute(f"DELETE FROM {table} WHERE tower_id LIKE ? ESCAPE '\\'", (prefix,))
                for table in ("tower_group_members", "tower_groups", "towers", "tower_parsers"):
                    conn.execute(f"DELETE FROM {table} WHERE game = ?", (game,))
                conn.execute("DELETE FROM tower_games WHERE id = ?", (game,))

    def set_refreshed(self, game: str, at_ms: int | None, error: str | None) -> None:
        with self.db.write() as conn:
            conn.execute("UPDATE tower_games SET refreshed_at = ?, last_error = ? WHERE id = ?", (at_ms, error, game))

    def games(self) -> list[dict]:
        rows = self.db.conn().execute(
            "SELECT g.id, g.name, g.refreshed_at, g.last_error, "
            "(SELECT COUNT(*) FROM towers t WHERE t.game = g.id AND t.page_id > 0) AS tower_count FROM tower_games g ORDER BY g.rowid"
        ).fetchall()
        return [dict(row) for row in rows]

    def parser_version(self, game: str) -> int | None:
        row = self.db.conn().execute("SELECT version FROM tower_parsers WHERE game = ?", (game,)).fetchone()
        return row["version"] if row else None

    def set_parser_version(self, game: str, version: int) -> None:
        with self.db.write() as conn:
            conn.execute("INSERT INTO tower_parsers (game, version) VALUES (?, ?) "
                         "ON CONFLICT(game) DO UPDATE SET version = excluded.version", (game, version))

    def game(self, game: str) -> dict | None:
        return next((g for g in self.games() if g["id"] == game), None)

    # -- towers --------------------------------------------------------------

    def known_revisions(self, game: str) -> dict[int, int]:
        # Music pages (realms, winrooms) have page_id 0: they are no towers and never "removed".
        rows = self.db.conn().execute("SELECT page_id, lastrevid FROM towers WHERE game = ? AND page_id > 0",
                                      (game,)).fetchall()
        return {row["page_id"]: row["lastrevid"] for row in rows}

    def save_tower(self, game: str, page_id: int, title: str, info: TowerInfo, scope: str | None,
                   groups: list[GroupRef], rows: list[MusicRow], lastrevid: int,
                   floor_colours: list | None = None, tid: str | None = None, descending: bool = False,
                   progression: str | None = None, wacky: bool = False) -> None:
        progression = progression or ("descending" if descending else "ascending")
        descending = progression == "descending"
        tid = tid or tower_id(game, page_id)
        key = fold(" ".join(filter(None, [title, info.acronym])))
        with self.db.write() as conn:
            conn.execute(
                "INSERT INTO towers (id, game, page_id, title, acronym, tower_type, difficulty_name, difficulty_num, "
                "difficulty_division, creators, floors, scope, lastrevid, has_music, removed_from_wiki, search_key, "
                "floor_colours, descending, progression, wacky) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 0, ?, ?, ?, ?, ?) "
                "ON CONFLICT(id) DO UPDATE SET "
                "difficulty_division = excluded.difficulty_division, creators = excluded.creators, "
                "title = excluded.title, acronym = excluded.acronym, tower_type = excluded.tower_type, "
                "difficulty_name = excluded.difficulty_name, difficulty_num = excluded.difficulty_num, "
                "floors = excluded.floors, scope = excluded.scope, lastrevid = excluded.lastrevid, "
                "has_music = excluded.has_music, removed_from_wiki = 0, search_key = excluded.search_key, "
                "floor_colours = excluded.floor_colours, descending = excluded.descending, "
                "progression = excluded.progression, wacky = excluded.wacky",
                (tid, game, page_id, title, info.acronym, info.tower_type, info.difficulty_name, info.difficulty_num,
                 info.difficulty_division, json.dumps(info.creators, ensure_ascii=False), info.floors, scope, lastrevid, int(bool(rows)), key,
                 json.dumps(floor_colours) if floor_colours else None, int(descending), progression, int(wacky)),
            )
            conn.execute("DELETE FROM tower_group_members WHERE tower_id = ?", (tid,))
            for group in groups:
                conn.execute("INSERT INTO tower_groups (game, name, kind, sort_key) VALUES (?, ?, ?, ?) "
                             "ON CONFLICT(game, name) DO UPDATE SET kind = excluded.kind, sort_key = excluded.sort_key",
                             (game, group.name, group.kind, _sort_key(group.order)))
                conn.execute("INSERT OR IGNORE INTO tower_group_members (tower_id, game, group_name) VALUES (?, ?, ?)",
                             (tid, game, group.name))
            before = {(r["section"], r["position"]): (r["text"], r["url"]) for r in conn.execute(
                "SELECT section, position, text, url FROM tower_music WHERE tower_id = ?", (tid,))}
            after = {(r.section, r.position): (r.text, r.url) for r in rows}
            # A found song belongs to one floor's wiki text: when that row moved or changed, drop it.
            stale = [key for key, value in before.items() if after.get(key) != value]
            conn.executemany("DELETE FROM tower_resolutions WHERE tower_id = ? AND section = ? AND position = ?",
                             [(tid, section, position) for section, position in stale])
            conn.execute("DELETE FROM tower_music WHERE tower_id = ?", (tid,))
            conn.executemany(
                "INSERT INTO tower_music (tower_id, section, position, label, text, artist, title, url, video_id, "
                "search_key) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)",
                [(tid, r.section, r.position, r.label, r.text, r.artist, r.title, r.url, r.video_id,
                  fold(f"{r.artist or ''} {r.title} {r.text}")) for r in rows],
            )

    def set_featured(self, game: str, titles: set[str]) -> None:
        """Marks the towers the Ring Select features; every other tower of the game loses the mark."""
        with self.db.write() as conn:
            conn.execute("UPDATE towers SET featured = 0 WHERE game = ?", (game,))
            conn.executemany("UPDATE towers SET featured = 1 WHERE game = ? AND title = ?",
                             [(game, title) for title in titles])

    def page_ids_by_title(self, game: str) -> dict[str, int]:
        rows = self.db.conn().execute("SELECT title, page_id FROM towers WHERE game = ? AND page_id > 0", (game,))
        return {r["title"]: r["page_id"] for r in rows}

    def realm_names(self, game: str, kinds: tuple[str, ...]) -> list[str]:
        if not kinds:
            return []
        rows = self.db.conn().execute(
            f"SELECT name FROM tower_groups WHERE game = ? AND kind IN ({', '.join('?' * len(kinds))}) "
            "ORDER BY sort_key", (game, *kinds))
        return [r["name"] for r in rows]

    def prune_groups(self, game: str) -> int:
        """Drops the game's groups that no tower belongs to any more (old names, emptied groups)."""
        with self.db.write() as conn:
            return conn.execute(
                "DELETE FROM tower_groups WHERE game = ? AND name NOT IN "
                "(SELECT group_name FROM tower_group_members WHERE game = ?)", (game, game)).rowcount

    def mark_removed(self, game: str, page_ids: set[int]) -> None:
        if not page_ids:
            return
        with self.db.write() as conn:
            conn.executemany("UPDATE towers SET removed_from_wiki = 1 WHERE game = ? AND page_id = ?",
                             [(game, page_id) for page_id in page_ids])

    def game_groups(self, game: str) -> list[dict]:
        conn = self.db.conn()
        groups = conn.execute("SELECT name, kind FROM tower_groups WHERE game = ? ORDER BY sort_key", (game,)).fetchall()
        members = conn.execute(
            "SELECT m.group_name, t.* FROM tower_group_members m JOIN towers t ON t.id = m.tower_id "
            "WHERE m.game = ? ORDER BY t.title COLLATE NOCASE", (game,)
        ).fetchall()
        by_group: dict[str, list[dict]] = {}
        for row in members:
            by_group.setdefault(row["group_name"], []).append(_summary(row))
        for towers in by_group.values():
            towers.sort(key=by_difficulty)
        music = {r["id"] for r in conn.execute("SELECT id FROM towers WHERE game = ? AND tower_type = 'Realm'", (game,))}
        out = []
        for g in groups:
            if g["name"] not in by_group:
                continue
            group = {"name": g["name"], "kind": g["kind"], "towers": by_group[g["name"]]}
            if realm_music_id(game, g["name"]) in music:
                group["music_id"] = realm_music_id(game, g["name"])
            out.append(group)
        return out

    def tower(self, tid: str) -> dict | None:
        conn = self.db.conn()
        row = conn.execute("SELECT * FROM towers WHERE id = ?", (tid,)).fetchone()
        if row is None:
            return None
        data = _summary(row)
        data["lastrevid"] = row["lastrevid"]
        winroom = winroom_id(game=row["game"], page_id=row["page_id"]) if row["page_id"] else None
        data["winroom_id"] = winroom if winroom and conn.execute(
            "SELECT 1 FROM towers WHERE id = ?", (winroom,)).fetchone() else None
        data["groups"] = [g["group_name"] for g in conn.execute(
            "SELECT m.group_name FROM tower_group_members m JOIN tower_groups g "
            "ON g.game = m.game AND g.name = m.group_name WHERE m.tower_id = ? ORDER BY g.sort_key", (tid,))]
        data["rows"] = [_music(r) for r in conn.execute(
            "SELECT * FROM tower_music WHERE tower_id = ? ORDER BY CASE section WHEN 'current' THEN 0 ELSE 1 END, "
            "rowid", (tid,))]
        return data

    def search(self, query: str, limit: int = 50) -> dict:
        key = fold(query)
        conn = self.db.conn()
        towers = [_summary(r) for r in conn.execute(
            "SELECT * FROM towers WHERE search_key LIKE ? ESCAPE '\\' AND page_id > 0 ORDER BY title COLLATE NOCASE "
            "LIMIT ?",
            (_like(key), limit))]
        rows = conn.execute(
            "SELECT m.*, t.id AS t_id FROM tower_music m JOIN towers t ON t.id = m.tower_id "
            "WHERE m.search_key LIKE ? ESCAPE '\\' ORDER BY t.title COLLATE NOCASE, m.rowid LIMIT ?",
            (_like(key), limit * 5)).fetchall()
        music: dict[str, dict] = {}
        for r in rows:
            entry = music.get(r["t_id"])
            if entry is None:
                if len(music) >= limit:
                    continue
                tower_row = conn.execute("SELECT * FROM towers WHERE id = ?", (r["t_id"],)).fetchone()
                entry = music[r["t_id"]] = {"tower": _summary(tower_row), "rows": []}
            entry["rows"].append(_music(r))
        return {"towers": towers, "music": list(music.values())}

    def _places(self, where: str, *values: str) -> list[dict]:
        rows = self.db.conn().execute(
            "SELECT t.game, t.id AS tower_id, t.title AS tower_title, m.label, m.section FROM tower_music m "
            f"JOIN towers t ON t.id = m.tower_id WHERE {where} ORDER BY t.game, t.title COLLATE NOCASE, m.rowid",
            values).fetchall()
        return [dict(r) for r in rows]

    def by_video(self, video_id: str) -> list[dict]:
        return self._places(
            "m.video_id = ? OR EXISTS (SELECT 1 FROM tower_resolutions r WHERE r.tower_id = m.tower_id "
            "AND r.section = m.section AND r.position = m.position AND r.video_id = ?)", video_id, video_id)

    def by_key(self, artist_title_key: str) -> list[dict]:
        if not artist_title_key.strip():
            return []
        return self._places("m.search_key LIKE ? ESCAPE '\\'", _like(artist_title_key))

    # -- resolutions, video details, history ----------------------------------

    def save_resolution(self, tid: str, section: str, position: int, *, video_id: str, title: str | None,
                        artist: str | None, reason: str) -> None:
        with self.db.write() as conn:
            conn.execute(
                "INSERT INTO tower_resolutions (tower_id, section, position, video_id, title, artist, reason) "
                "VALUES (?, ?, ?, ?, ?, ?, ?) ON CONFLICT(tower_id, section, position) DO UPDATE SET "
                "video_id = excluded.video_id, title = excluded.title, artist = excluded.artist, reason = excluded.reason",
                (tid, section, position, video_id, title, artist, reason))

    def resolution(self, tid: str, section: str, position: int) -> dict | None:
        row = self.db.conn().execute(
            "SELECT video_id, title, artist, reason FROM tower_resolutions WHERE tower_id = ? AND section = ? "
            "AND position = ?", (tid, section, position)).fetchone()
        return dict(row) if row else None

    def resolutions(self, tid: str) -> dict[tuple[str, int], dict]:
        rows = self.db.conn().execute("SELECT * FROM tower_resolutions WHERE tower_id = ?", (tid,)).fetchall()
        return {(r["section"], r["position"]): dict(r) for r in rows}

    def save_videos(self, videos: list[dict]) -> None:
        with self.db.write() as conn:
            conn.executemany(
                "INSERT INTO tower_videos (video_id, title, artist, duration_s, playable, checked_at) "
                "VALUES (?, ?, ?, ?, ?, ?) ON CONFLICT(video_id) DO UPDATE SET title = excluded.title, "
                "artist = excluded.artist, duration_s = excluded.duration_s, playable = excluded.playable, "
                "checked_at = excluded.checked_at",
                [(v["video_id"], v.get("title"), v.get("artist"), v.get("duration_s"), int(bool(v.get("playable", True))),
                  now_ms()) for v in videos])

    def videos(self, video_ids: list[str]) -> dict[str, dict]:
        if not video_ids:
            return {}
        marks = ",".join("?" * len(video_ids))
        rows = self.db.conn().execute(f"SELECT * FROM tower_videos WHERE video_id IN ({marks})", video_ids).fetchall()
        return {r["video_id"]: dict(r) for r in rows}

    def videos_without_details(self) -> list[str]:
        """Every video linked from the wiki or found for a floor that has no stored details yet."""
        rows = self.db.conn().execute(
            "SELECT video_id FROM tower_music WHERE video_id IS NOT NULL AND video_id != '' "
            "UNION SELECT video_id FROM tower_resolutions WHERE video_id IS NOT NULL AND video_id != '' "
            "EXCEPT SELECT video_id FROM tower_videos").fetchall()
        return [r[0] for r in rows]

    def videos_missing(self, video_ids: list[str]) -> list[str]:
        known = self.videos(video_ids)
        return [v for v in dict.fromkeys(video_ids) if v not in known]

    def save_history(self, tid: str, lastrevid: int, timeline: list[dict]) -> None:
        with self.db.write() as conn:
            conn.execute(
                "INSERT INTO tower_history (tower_id, lastrevid, timeline_json, built_at) VALUES (?, ?, ?, ?) "
                "ON CONFLICT(tower_id) DO UPDATE SET lastrevid = excluded.lastrevid, "
                "timeline_json = excluded.timeline_json, built_at = excluded.built_at",
                (tid, lastrevid, json.dumps(timeline, ensure_ascii=False), now_ms()))

    def history(self, tid: str) -> dict | None:
        row = self.db.conn().execute("SELECT * FROM tower_history WHERE tower_id = ?", (tid,)).fetchone()
        if row is None:
            return None
        return {"lastrevid": row["lastrevid"], "timeline": json.loads(row["timeline_json"]), "built_at": row["built_at"]}
