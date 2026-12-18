"""Keeps the copy of the tower wikis fresh: weekly, only pages that changed."""
from __future__ import annotations

import logging
import threading
from dataclasses import replace
from typing import Callable

from ..db import now_ms
from .games import GAMES, GameSpec, GroupContext, groups_for, parse_tea_areas
from .parse import TowerInfo, acronym_from_title, parse_featured, parse_floor_colours, parse_infobox, parse_music, parse_sc_winrooms
from .store import TowerStore, realm_music_id, winroom_id
from .wiki import WikiClient, WikiError

log = logging.getLogger("looplane.towers")

# Raise when parsing or grouping changes: every page is then read again on the next refresh.
PARSER_VERSION = 12
WEEK_MS = 7 * 24 * 3600 * 1000
CHECK_EVERY_S = 6 * 3600
FRESH_MESSAGE = "Fresh, checked a moment ago"
DOWN_MESSAGE = "The wiki is not responding. Showing the last copy."



def progression_of(cats) -> str:
    """How a tower is climbed, from its wiki categories (the same on both wikis): up, down, sideways,
    or mixed (up and down, or sideways too)."""
    if "Mixed Progression" in cats:
        return "mixed"
    if "Horizontal" in cats:
        return "horizontal"
    if "Descending" in cats:
        return "descending"
    return "ascending"

class TowerRefresher:
    def __init__(self, store: TowerStore, *, clients: dict[str, WikiClient] | None = None,
                 games: dict[str, GameSpec] = GAMES, max_age_ms: int = WEEK_MS, min_gap_ms: int = 10 * 60 * 1000,
                 clock: Callable[[], int] = now_ms):
        self.store = store
        self.games = games
        self.clients = clients or {gid: WikiClient(spec.api_url) for gid, spec in games.items()}
        self.max_age_ms = max_age_ms
        self.min_gap_ms = min_gap_ms
        self.clock = clock
        self._locks = {gid: threading.Lock() for gid in games}
        self._stop = threading.Event()
        store.ensure_games(games.values())

    def is_fresh(self, game_id: str) -> bool:
        game = self.store.game(game_id)
        at = game and game["refreshed_at"]
        return bool(at) and self.clock() - at < self.min_gap_ms

    def refresh(self, game_id: str, *, force: bool = False) -> dict:
        if force and self.is_fresh(game_id):
            return {"status": "fresh", "changed": 0, "message": FRESH_MESSAGE}
        lock = self._locks[game_id]
        if not lock.acquire(blocking=False):
            return {"status": "running", "changed": 0, "message": "Refreshing from the wiki…"}
        try:
            return self._refresh(game_id)
        finally:
            lock.release()

    def _context(self, spec: GameSpec, client: WikiClient) -> GroupContext:
        ctx = GroupContext()
        if "Subrealms" in spec.group_categories:
            ctx.subrealms = {title for _, title in client.category_members("Subrealms")}
        if "Realms" in spec.group_categories:
            ctx.realms = {title for _, title in client.category_members("Realms")}
        if spec.id == "tea":
            ctx.area_names = parse_tea_areas(client.page_wikitext("Template:Area"))
        return ctx

    def _featured(self, spec: GameSpec, client: WikiClient) -> None:
        """The towers the game's select page features; when it cannot be read, the old marks stay."""
        try:
            self.store.set_featured(spec.id, parse_featured(client.page_wikitext(spec.featured_page)))
        except WikiError as exc:
            log.warning("%s of %s not read: %s", spec.featured_page, spec.id, exc)

    def _music_pages(self, spec: GameSpec, client: WikiClient) -> None:
        """Music outside the towers: each realm's own page (lobby, winroom, special rooms and
        events) and the Winroom page's Soul Crushing winrooms. Kept like towers with page_id 0."""
        game_id, pages = spec.id, dict(spec.realm_pages)
        for realm in self.store.realm_names(game_id, spec.realm_kinds):
            try:
                rows = parse_music(client.page_wikitext(pages.get(realm, realm)))
            except WikiError as exc:
                log.warning("music of %s not read: %s", realm, exc)
                continue
            if rows:
                self.store.save_tower(game_id, 0, realm, TowerInfo(None, "Realm", None, None, None), None, [], rows, 0,
                                      tid=realm_music_id(game_id, realm))
        if not spec.winroom_page:
            return
        try:
            rooms = parse_sc_winrooms(client.page_wikitext(spec.winroom_page))
        except WikiError as exc:
            log.warning("Winroom page of %s not read: %s", game_id, exc)
            return
        page_ids = self.store.page_ids_by_title(game_id)
        for title, rows in rooms.items():
            if (page_id := page_ids.get(title)) is not None:
                self.store.save_tower(game_id, 0, title, TowerInfo(None, "Winroom", None, None, None), None, [], rows,
                                      0, tid=winroom_id(game_id, page_id))

    def _refresh(self, game_id: str) -> dict:
        spec, client = self.games[game_id], self.clients[game_id]
        previous = self.store.game(game_id)
        try:
            members: dict[int, str] = {}
            for category in spec.categories:
                for pid, title in client.category_members(category):
                    members[pid] = title
            revisions = client.page_info(sorted(members))
            known = self.store.known_revisions(game_id)
            reparse = self.store.parser_version(game_id) != PARSER_VERSION
            changed = sorted(pid for pid, rev in revisions.items() if reparse or known.get(pid) != rev)
            saved = 0
            if changed:
                ctx = self._context(spec, client)
                for i in range(0, len(changed), 50):
                    for pid, (title, text, cats) in client.page_contents(changed[i:i + 50]).items():
                        info = parse_infobox(text)
                        if info is None:
                            continue
                        if not info.acronym:  # the wiki gives none: from the title's initials
                            info = replace(info, acronym=acronym_from_title(title))
                        self.store.save_tower(game_id, pid, title, info, None,
                                              groups_for(spec, info, cats, ctx), parse_music(text), revisions[pid],
                                              floor_colours=parse_floor_colours(text, info.floors),
                                              progression=progression_of(cats), wacky="Wacky-Framed" in cats)
                        saved += 1
            self.store.mark_removed(game_id, set(known) - set(members))
            self.store.prune_groups(game_id)
            if spec.featured_page:
                self._featured(spec, client)
            if spec.realm_kinds or spec.winroom_page:
                self._music_pages(spec, client)
        except WikiError as exc:
            log.warning("tower refresh of %s failed: %s", game_id, exc)
            self.store.set_refreshed(game_id, previous["refreshed_at"] if previous else None, DOWN_MESSAGE)
            return {"status": "failed", "changed": 0, "message": DOWN_MESSAGE}
        self.store.set_refreshed(game_id, self.clock(), None)
        self.store.set_parser_version(game_id, PARSER_VERSION)
        log.info("tower refresh of %s: %d pages updated", game_id, saved)
        return {"status": "done", "changed": saved, "message": f"Towers updated: {saved}"}

    def refresh_due(self) -> None:
        for game_id in self.games:
            game = self.store.game(game_id)
            at = game["refreshed_at"] if game else None
            if not at or self.clock() - at >= self.max_age_ms or self.store.parser_version(game_id) != PARSER_VERSION:
                self.refresh(game_id)

    def start(self) -> None:
        threading.Thread(target=self._loop, name="looplane-towers", daemon=True).start()

    def stop(self) -> None:
        self._stop.set()

    def _loop(self) -> None:
        while not self._stop.is_set():
            try:
                self.refresh_due()
            except Exception:
                log.exception("tower refresh failed")
            self._stop.wait(CHECK_EVERY_S)
