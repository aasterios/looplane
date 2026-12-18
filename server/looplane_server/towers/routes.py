"""Tower endpoints on the /api blueprint (token checked by api.before_request)."""
from __future__ import annotations

import threading

from flask import jsonify, request

from ..api import api, error, services
from ..i18n import localized
from ..search import SearchUnavailable
from .refresh import FRESH_MESSAGE
from .service import NothingFound, RowNotFound

UNKNOWN_TOWER = "No such tower."


def towers():
    return services().towers


@api.get("/towers/games")
def tower_games():
    return jsonify({"games": towers().store.games()})


@api.get("/towers/games/<game>")
def tower_game(game: str):
    info = towers().store.game(game)
    if info is None:
        return error(404, "unknown_game", "No such game.")
    return jsonify({"game": info, "groups": towers().store.game_groups(game)})


@api.post("/towers/games/<game>/refresh")
def tower_game_refresh(game: str):
    service = towers()
    if service.store.game(game) is None:
        return error(404, "unknown_game", "No such game.")
    if service.refresher.is_fresh(game):
        return jsonify(localized({"status": "fresh", "message": FRESH_MESSAGE}))
    threading.Thread(target=service.refresher.refresh, args=(game,), kwargs={"force": True},
                     name="looplane-towers-manual", daemon=True).start()
    return jsonify({"status": "started"})


@api.get("/towers/search")
def tower_search():
    query = (request.args.get("q") or "").strip()
    if not query:
        return error(400, "missing_query", "Wpisz, czego szukasz.")
    return jsonify(towers().search(query[:200]))


@api.get("/towers/by-track/<track_id>")
def tower_places(track_id: str):
    return jsonify({"track_id": track_id, "places": towers().places_for_track(track_id)})


def _row_args():
    body = request.get_json(silent=True) or {}
    section, position = body.get("section"), body.get("position")
    if not isinstance(section, str) or not isinstance(position, int):
        return None
    return body, section, position


@api.post("/towers/<path:tower_id>/rows/resolve")
def tower_row_resolve(tower_id: str):
    """Suggests a song for a floor; nothing is saved (see /rows/resolution)."""
    args = _row_args()
    if args is None:
        return error(400, "bad_row", "Section and position are needed.")
    _, section, position = args
    try:
        return jsonify(towers().suggest(tower_id, section, position))
    except RowNotFound:
        return error(404, "unknown_row", "No such floor.")
    except NothingFound:
        return error(404, "not_found", "Could not find this song.")
    except SearchUnavailable:
        return error(502, "search_failed", "Search is not working right now. Try again in a moment.")


@api.post("/towers/<path:tower_id>/rows/resolution")
def tower_row_resolution(tower_id: str):
    """Keeps a suggested song for a floor."""
    args = _row_args()
    if args is None or not isinstance(args[0].get("video_id"), str):
        return error(400, "bad_row", "Section, position and video_id are needed.")
    body, section, position = args
    try:
        return jsonify(towers().confirm(tower_id, section, position, video_id=body["video_id"],
                                        title=body.get("title"), artist=body.get("artist")))
    except RowNotFound:
        return error(404, "unknown_row", "No such floor.")


@api.post("/towers/<path:tower_id>/history")
def tower_history_start(tower_id: str):
    if towers().store.tower(tower_id) is None:
        return error(404, "unknown_tower", UNKNOWN_TOWER)
    return jsonify(localized(towers().history.start(tower_id)))


@api.get("/towers/<path:tower_id>/history")
def tower_history(tower_id: str):
    if towers().store.tower(tower_id) is None:
        return error(404, "unknown_tower", UNKNOWN_TOWER)
    return jsonify(localized(towers().history.status(tower_id)))


@api.get("/towers/<path:tower_id>")
def tower(tower_id: str):
    payload = towers().tower_payload(tower_id)
    if payload is None:
        return error(404, "unknown_tower", UNKNOWN_TOWER)
    return jsonify(payload)
