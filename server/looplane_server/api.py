"""JSON API under /api. Every endpoint except /api/health needs the X-Auth-Token header.

Error responses look like {"error": "<message for the user>", "code": "<machine code>"}; the message
follows Accept-Language (en, es, pl; English without it), see i18n.py.
"""
from __future__ import annotations

import hmac
import logging
import re
import threading
import uuid

from flask import Blueprint, current_app, jsonify, request, send_file

from . import __version__
from .app_update import file_sha256, latest_apk
from .backup import list_backups
from .db import PlaylistConflict, UnknownTracks, job_public, now_ms, track_public
from .i18n import localized, request_language, translate
from .library import cover_file, load_cover, remove_track_files, track_file
from .downloader import DownloadError, resolve_soundcloud, resolve_web, web_extractor
from .search import SEARCH_TYPES, SearchUnavailable
from .podcasts import PodcastError, search_directory
from .spotify import SpotifyError, fetch_collection, fetch_track, find_matches, spotify_collection, track_from_dict
from .urls import SourceRef, is_spotify_url, is_valid_track_id, needs_resolve, parse_source, youtube_watch_url

log = logging.getLogger("looplane.api")

api = Blueprint("api", __name__, url_prefix="/api")

# Players that can't send headers (e.g. some desktop audio backends) may pass ?token= on these.
QUERY_TOKEN_ENDPOINTS = {"api.track_file_route", "api.track_cover", "api.track_stream"}

#: How long a request waits for a track's audio to be fetched for listening online.
STREAM_WAIT_S = 90


def services():
    return current_app.extensions["looplane"]


def error(status: int, code: str, message: str, **extra):
    return jsonify({"error": translate(message, request_language()), "code": code, **extra}), status


def token_valid(provided: str | None) -> bool:
    expected = services().config.settings.token
    return bool(provided) and hmac.compare_digest(provided.encode(), expected.encode())


def request_token() -> str | None:
    token = request.headers.get("X-Auth-Token")
    if not token and request.endpoint in QUERY_TOKEN_ENDPOINTS:
        token = request.args.get("token")
    return token


@api.before_request
def require_token():
    if request.endpoint == "api.health":
        return None
    if not token_valid(request_token()):
        return error(401, "unauthorized", "Brak dostępu: nieprawidłowy token. Sparuj urządzenie ponownie.")
    return None


@api.errorhandler(404)
def not_found(_exc):
    return error(404, "not_found", "Nie znaleziono.")


@api.errorhandler(405)
def method_not_allowed(_exc):
    return error(405, "method_not_allowed", "Niedozwolona metoda.")


@api.errorhandler(500)
def server_error(_exc):
    return error(500, "server_error", "Błąd serwera. Szczegóły są w logach.")


def int_arg(name: str, default: int, low: int, high: int) -> int:
    try:
        value = int(request.args.get(name, default))
    except (TypeError, ValueError):
        value = default
    return max(low, min(high, value))


# -- health -----------------------------------------------------------------

@api.get("/health")
def health():
    body = {"status": "ok", "app": "looplane", "version": __version__, "server_time": now_ms(),
            "authenticated": token_valid(request_token())}
    if body["authenticated"]:
        db = services().db
        body["seq"] = db.current_seq()
        body["tracks"] = len(db.list_tracks())
        body["active_jobs"] = len(db.list_jobs(active_only=True))
    return jsonify(body)


# -- search -----------------------------------------------------------------

@api.get("/search")
def search():
    query = (request.args.get("q") or "").strip()
    search_type = request.args.get("type", "songs")
    if not query:
        return error(400, "missing_query", "Wpisz, czego szukasz.")
    if len(query) > 200:
        return error(400, "query_too_long", "Zapytanie jest za długie.")
    if search_type not in SEARCH_TYPES:
        return error(400, "bad_type", "Nieznany typ wyszukiwania. Użyj: " + ", ".join(SEARCH_TYPES) + ".")
    limit = int_arg("limit", 20, 1, 50)
    try:
        results = services().search.search(query, search_type, limit)
    except SearchUnavailable:
        return error(502, "search_failed", "Wyszukiwanie chwilowo nie działa. Spróbuj za chwilę.")
    return jsonify({"query": query, "type": search_type, "results": results})


@api.get("/radio")
def radio():
    """Songs similar to a library track (YouTube Music radio), to add with one tap."""
    track_id = (request.args.get("track_id") or "").strip()
    row = services().db.get_track(track_id) if track_id else None
    if row is None or row["deleted"]:
        return error(404, "track_not_found", "Nie ma takiego utworu.")
    try:
        results = services().search.radio(row, int_arg("limit", 25, 1, 50))
    except SearchUnavailable:
        return error(502, "search_failed", "Nie udało się pobrać podobnych utworów. Spróbuj za chwilę.")
    return jsonify({"track_id": track_id, "results": results})


# -- Spotify (metadata only, audio comes from YouTube Music) -----------------

@api.get("/spotify/match")
def spotify_match():
    url = (request.args.get("url") or "").strip()
    if not is_spotify_url(url):
        return error(400, "not_spotify", "To nie jest link do Spotify.")
    try:
        track = fetch_track(url)
        return jsonify(find_matches(track, services().search, limit=int_arg("limit", 5, 1, 10)))
    except SpotifyError as exc:
        return error(400, "spotify_failed", str(exc))
    except SearchUnavailable:
        return error(502, "search_failed", "Wyszukiwanie chwilowo nie działa. Spróbuj za chwilę.")


@api.get("/spotify/collection")
def spotify_collection_route():
    """The track list of a public Spotify playlist or album (titles, artists, lengths only)."""
    url = (request.args.get("url") or "").strip()
    if not spotify_collection(url):
        return error(400, "not_spotify_collection", "To nie jest link do playlisty ani albumu ze Spotify.")
    try:
        return jsonify(fetch_collection(url))
    except SpotifyError as exc:
        return error(400, "spotify_failed", str(exc))


@api.post("/spotify/match")
def spotify_match_many():
    """YouTube Music candidates for up to 10 Spotify tracks at once (from /spotify/collection)."""
    body = request.get_json(silent=True) or {}
    items = body.get("tracks")
    if not isinstance(items, list) or not items or len(items) > 10 or not all(isinstance(t, dict) for t in items):
        return error(400, "bad_tracks", "Podaj od 1 do 10 utworów.")
    limit = int_arg("limit", 3, 1, 5)
    results = []
    try:
        for item in items:
            track = track_from_dict(item)
            if not track.title:
                results.append({"spotify": item, "candidates": []})
                continue
            results.append(find_matches(track, services().search, limit=limit))
    except SearchUnavailable:
        return error(502, "search_failed", "Wyszukiwanie chwilowo nie działa. Spróbuj za chwilę.")
    return jsonify({"results": results})


# -- podcasts ---------------------------------------------------------------

def podcast_or_404(podcast_id: str):
    try:
        uuid.UUID(podcast_id)
    except ValueError:
        return None
    return services().podcasts.get(podcast_id)


@api.get("/podcasts")
def list_podcasts():
    return jsonify({"podcasts": [localized(p) for p in services().podcasts.list()]})


@api.get("/podcasts/search")
def search_podcasts():
    query = (request.args.get("q") or "").strip()
    if not query:
        return error(400, "missing_query", "Wpisz nazwę podcastu.")
    try:
        return jsonify({"results": search_directory(query[:200], int_arg("limit", 20, 1, 50))})
    except Exception:
        log.exception("podcast search failed")
        return error(502, "search_failed", "Wyszukiwanie podcastów chwilowo nie działa. Spróbuj za chwilę.")


@api.post("/podcasts")
def subscribe_podcast():
    body = request.get_json(silent=True) or {}
    url = body.get("url")
    if not isinstance(url, str) or not url.strip():
        return error(400, "missing_url", "Podaj adres kanału RSS podcastu.")
    try:
        podcast = services().podcasts.subscribe(url, bool(body.get("auto_download", True)))
    except PodcastError as exc:
        return error(400, "bad_feed", str(exc))
    return jsonify(localized(podcast)), 201


@api.patch("/podcasts/<podcast_id>")
def update_podcast(podcast_id):
    if podcast_or_404(podcast_id) is None:
        return error(404, "podcast_not_found", "Nie ma takiego podcastu.")
    body = request.get_json(silent=True) or {}
    if not isinstance(body.get("auto_download"), bool):
        return error(400, "bad_body", "Podaj auto_download: true albo false.")
    return jsonify(localized(services().podcasts.set_auto_download(podcast_id, body["auto_download"])))


@api.delete("/podcasts/<podcast_id>")
def unsubscribe_podcast(podcast_id):
    if podcast_or_404(podcast_id) is None:
        return error(404, "podcast_not_found", "Nie ma takiego podcastu.")
    services().podcasts.unsubscribe(podcast_id)
    return jsonify({"deleted": True})


@api.get("/podcasts/<podcast_id>/episodes")
def podcast_episodes(podcast_id):
    podcast = podcast_or_404(podcast_id)
    if podcast is None:
        return error(404, "podcast_not_found", "Nie ma takiego podcastu.")
    return jsonify({"podcast": localized(podcast), "episodes": services().podcasts.episodes(podcast_id, int_arg("limit", 200, 1, 1000))})


@api.post("/podcasts/<podcast_id>/refresh")
def refresh_podcast(podcast_id):
    if podcast_or_404(podcast_id) is None:
        return error(404, "podcast_not_found", "Nie ma takiego podcastu.")
    new = services().podcasts.refresh(podcast_id)
    return jsonify({"new": new, "podcast": localized(services().podcasts.get(podcast_id))})


@api.post("/podcasts/<podcast_id>/episodes/<episode_id>/download")
def download_episode(podcast_id, episode_id):
    result = services().podcasts.download(podcast_id, episode_id)
    if result is None:
        return error(404, "episode_not_found", "Nie ma takiego odcinka.")
    kind, row = result
    if kind == "track":
        return jsonify({"status": "exists", "track": track_public(row)}), 200
    return jsonify({"status": "queued", "job": localized(job_public(row))}), 202


# -- tools (yt-dlp, pytubefix) ----------------------------------------------

@api.get("/tools")
def tools_status():
    return jsonify(localized(services().tools.status()))


@api.get("/backups")
def backups():
    """Daily copies of library.db kept on the server (newest first)."""
    return jsonify({"folder": str(services().config.backups_dir), "backups": list_backups(services().config.backups_dir)})


@api.post("/tools/update")
def tools_update():
    """Update yt-dlp and pytubefix now (in the background, once nothing is downloading)."""
    threading.Thread(target=services().tools.update_now, name="looplane-tools-manual", daemon=True).start()
    return jsonify({"started": True}), 202


# -- app updates (Android) ----------------------------------------------------

NO_APK_MESSAGE = "Na serwerze nie ma jeszcze wersji do instalacji. Zbuduj ją na komputerze: tool/build_release.ps1."


@api.get("/app/android")
def android_release():
    """Version, size and sha256 of the newest Looplane-x.y.z.apk in the dist folder."""
    release = latest_apk(services().config.apk_dir)
    if release is None:
        return error(404, "no_apk", NO_APK_MESSAGE)
    return jsonify(release.public(file_sha256(release.path)))


@api.get("/app/android/apk")
def android_apk():
    release = latest_apk(services().config.apk_dir)
    if release is None:
        return error(404, "no_apk", NO_APK_MESSAGE)
    return send_file(release.path, mimetype="application/vnd.android.package-archive", conditional=True,
                     download_name=release.path.name, max_age=0)


# -- tracks -----------------------------------------------------------------

def resolve_ref(body: dict):
    """The source of the link in a request body: (ref, None) or (None, error response)."""
    url = body.get("url")
    if not isinstance(url, str) or not url.strip():
        return None, error(400, "missing_url", "Podaj link do utworu.")
    if is_spotify_url(url):
        return None, error(400, "spotify_needs_match",
                           "Utwory ze Spotify najpierw dopasowuję do YouTube Music: użyj /api/spotify/match.")
    ref = parse_source(url)
    if ref is None and web_extractor(url):
        try:
            ref = resolve_web(url.strip())
        except DownloadError as exc:
            return None, error(400, "unresolved_url", str(exc))
    if ref is None:
        return None, error(400, "unsupported_url",
                           "Tego linku nie obsługuję. Działają linki do YouTube, SoundCloud, Spotify "
                           "i innych serwisów, które obsługuje yt-dlp (bez zabezpieczeń przed botami).")
    if needs_resolve(ref):
        known_id = str(body.get("source_id") or "")
        if body.get("source") == ref.source and known_id.isdigit():
            ref = SourceRef(ref.source, known_id, ref.url)
        else:
            try:
                ref = resolve_soundcloud(ref)
            except DownloadError as exc:
                return None, error(400, "unresolved_url", str(exc))
    return ref, None


@api.post("/tracks")
def add_track():
    body = request.get_json(silent=True) or {}
    ref, failed = resolve_ref(body)
    if failed:
        return failed
    kind, row = services().queue.submit(ref, body)
    if kind == "track":
        return jsonify({"status": "exists", "track": track_public(row)}), 200
    return jsonify({"status": "queued", "job": localized(job_public(row))}), 202


def clean_text(value, limit: int = 300) -> str | None:
    return value.strip()[:limit] or None if isinstance(value, str) else None


@api.post("/tracks/names")
def track_names():
    """Title and artist of tracks that are not in the library (listened to online), for statistics:
    kept from the stream cache, or from the tower wiki copy for tower songs. Unknown ids are left out."""
    ids = (request.get_json(silent=True) or {}).get("ids")
    if not isinstance(ids, list) or len(ids) > 2000 or not all(isinstance(i, str) and 0 < len(i) <= 100 for i in ids):
        return error(400, "bad_ids", "Lista utworów jest nieprawidłowa.")
    svc = services()
    names = svc.db.online_names(ids)
    for track_id in ids:
        if track_id in names:
            continue
        meta = svc.streams.metadata(track_id)
        if meta is not None and meta.title:
            names[track_id] = {"title": meta.title, "artist": meta.artist}
    tower_ids = {i[3:]: i for i in ids if i.startswith("yt_") and i not in names}
    if tower_ids and svc.towers is not None:
        for video_id, video in svc.towers.store.videos(list(tower_ids)).items():
            if video.get("title"):
                names[tower_ids[video_id]] = {"title": video["title"], "artist": video.get("artist")}
    return jsonify({"names": names})


@api.post("/tracks/online")
def add_online_track():
    """Add a track to the library without downloading it: it is listened to online."""
    svc = services()
    body = request.get_json(silent=True) or {}
    ref, failed = resolve_ref(body)
    if failed:
        return failed
    row = svc.db.get_track(ref.track_id)
    if row is not None and not row["deleted"]:
        return jsonify({"status": "exists", "track": track_public(row)}), 200
    found = svc.streams.metadata(ref.track_id) if svc.streams else None
    duration = body.get("duration_s")
    track = {
        "id": ref.track_id,
        "source": ref.source,
        "source_id": ref.source_id,
        "source_url": ref.url,
        "title": clean_text(body.get("title")) or (found.title if found else None) or ref.source_id,
        "artist": clean_text(body.get("artist")) or (found.artist if found else None),
        "album": clean_text(body.get("album")) or (found.album if found else None),
        "duration_s": int(duration) if isinstance(duration, (int, float)) and duration > 0
        else (found.duration_s if found else None),
    }
    thumbnail = clean_text(body.get("thumbnail"), 2000)
    cover = load_cover(svc.config, thumbnail, found.thumbnail_url if found else None)
    if cover:
        path = cover_file(svc.config, ref.track_id)
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(cover)
    row = svc.db.upsert_track({**track, "has_cover": bool(cover)})
    log.info("track %s added for listening online", ref.track_id)
    if svc.streams:
        svc.streams.start(ref)  # so the first play starts at once
    return jsonify({"status": "added", "track": track_public(row)}), 201


def stream_ref(track_id: str, row, url: str | None) -> SourceRef | None:
    """Where to fetch a track's audio from: its library row, the link the app sent, or
    (YouTube) its id."""
    if row is not None and not row["deleted"]:
        return SourceRef(row["source"], row["source_id"], row["source_url"])
    if url:
        ref = parse_source(url)
        if ref is not None and ref.track_id == track_id:
            return ref
    if track_id.startswith("yt_"):
        video = track_id[3:]
        return SourceRef("yt", video, youtube_watch_url(video))
    return None


def library_file(row):
    path = track_file(services().config, row) if row is not None and not row["deleted"] else None
    return path if path is not None and path.exists() else None


@api.post("/tracks/<track_id>/prepare")
def prepare_stream(track_id):
    """Get a track ready for listening online. wait=1 answers once it is (or failed)."""
    svc = services()
    if not is_valid_track_id(track_id):
        return error(404, "track_not_found", "Nie ma takiego utworu.")
    row = svc.db.get_track(track_id)
    if library_file(row) is not None:
        return jsonify({"ready": True})
    body = request.get_json(silent=True) or {}
    ref = stream_ref(track_id, row, clean_text(body.get("url"), 2000))
    if ref is None:
        return error(404, "track_not_found", "Nie wiem, skąd wczytać ten utwór.")
    if request.args.get("wait") not in ("1", "true", "yes"):
        return jsonify({"ready": svc.streams.start(ref) is None})
    try:
        path = svc.streams.wait(ref, STREAM_WAIT_S)
    except DownloadError as exc:
        return error(502, "stream_failed", str(exc))
    if path is None:
        return error(504, "stream_timeout", "Wczytywanie utworu trwa za długo. Spróbuj za chwilę.")
    return jsonify({"ready": True})


@api.get("/tracks/<track_id>/stream")
def track_stream(track_id):
    """The audio for playing: the library file, else the online cache (fetched first if needed)."""
    svc = services()
    if not is_valid_track_id(track_id):
        return error(404, "track_not_found", "Nie ma takiego utworu.")
    row = svc.db.get_track(track_id)
    path = library_file(row)
    if path is None:
        path = svc.streams.path(track_id)
        if path is None:
            ref = stream_ref(track_id, row, None)
            if ref is None:
                return error(404, "track_not_found", "Nie wiem, skąd wczytać ten utwór.")
            try:
                path = svc.streams.wait(ref, STREAM_WAIT_S)
            except DownloadError as exc:
                return error(502, "stream_failed", str(exc))
            if path is None:
                return error(504, "stream_timeout", "Wczytywanie utworu trwa za długo. Spróbuj za chwilę.")
        if request.headers.get("Range") in (None, "bytes=0-"):
            svc.streams.touch(path)
    mimetype = "audio/mp4" if path.suffix.lower() == ".m4a" else "audio/mpeg"
    return send_file(path, mimetype=mimetype, conditional=True, download_name=path.name, max_age=0)


@api.post("/tracks/<track_id>/download")
def download_online_track(track_id):
    """Download a track that was added for listening online."""
    row = get_track_or_404(track_id)
    if row is None or row["deleted"]:
        return error(404, "track_not_found", "Nie ma takiego utworu.")
    kind, result = services().queue.submit(
        SourceRef(row["source"], row["source_id"], row["source_url"]),
        {"title": row["title"], "artist": row["artist"], "album": row["album"], "duration_s": row["duration_s"]},
    )
    if kind == "track":
        return jsonify({"status": "exists", "track": track_public(result)}), 200
    return jsonify({"status": "queued", "job": localized(job_public(result))}), 202


def auto_download(track_ids: set[str]) -> None:
    """Tracks listened to online often enough are downloaded (settings: auto_download_plays)."""
    svc = services()
    needed = svc.config.settings.auto_download_plays
    if needed <= 0:
        return
    for track_id in svc.db.online_ids(sorted(track_ids)):
        if svc.db.counted_plays(track_id) >= needed:
            row = svc.db.get_track(track_id)
            log.info("track %s played %d times online: downloading", track_id, needed)
            svc.queue.submit(SourceRef(row["source"], row["source_id"], row["source_url"]),
                             {"title": row["title"], "artist": row["artist"], "album": row["album"],
                              "duration_s": row["duration_s"]})


def get_track_or_404(track_id: str):
    if not is_valid_track_id(track_id):
        return None
    return services().db.get_track(track_id)


@api.get("/tracks/<track_id>")
def get_track(track_id):
    row = get_track_or_404(track_id)
    if row is None:
        return error(404, "track_not_found", "Nie ma takiego utworu.")
    return jsonify(track_public(row))


@api.get("/tracks/<track_id>/file")
def track_file_route(track_id):
    row = get_track_or_404(track_id)
    path = track_file(services().config, row) if row is not None and not row["deleted"] else None
    if path is None or not path.exists():
        return error(404, "file_not_found", "Pliku tego utworu nie ma na serwerze.")
    # conditional=True gives HTTP Range (206), ETag and If-None-Match support.
    mimetype = "audio/mp4" if path.suffix.lower() == ".m4a" else "audio/mpeg"
    return send_file(path, mimetype=mimetype, conditional=True, download_name=path.name, max_age=0)


@api.get("/tracks/<track_id>/cover")
def track_cover(track_id):
    row = get_track_or_404(track_id)
    path = cover_file(services().config, track_id) if row is not None and not row["deleted"] else None
    if path is None or not path.exists():
        return error(404, "cover_not_found", "Ten utwór nie ma okładki.")
    return send_file(path, mimetype="image/jpeg", conditional=True, max_age=86400)


@api.delete("/tracks/<track_id>")
def delete_track(track_id):
    svc = services()
    row = get_track_or_404(track_id)
    if row is None:
        return error(404, "track_not_found", "Nie ma takiego utworu.")
    before = svc.db.delete_track(track_id)
    if before is not None:
        remove_track_files(svc.config, before)
        log.info("track %s deleted", track_id)
    return jsonify(track_public(svc.db.get_track(track_id)))


# -- jobs -------------------------------------------------------------------

@api.get("/jobs")
def list_jobs():
    active = request.args.get("active") in ("1", "true", "yes")
    rows = services().db.list_jobs(active_only=active, limit=int_arg("limit", 50, 1, 500))
    return jsonify({"jobs": [localized(job_public(r)) for r in rows]})


@api.get("/jobs/<job_id>")
def get_job(job_id):
    row = services().db.get_job(job_id)
    if row is None:
        return error(404, "job_not_found", "Nie ma takiego zadania.")
    return jsonify(localized(job_public(row)))


# -- sync -------------------------------------------------------------------

@api.get("/changes")
def changes():
    since = int_arg("since", 0, 0, 2**62)
    limit = int_arg("limit", 500, 1, 5000)
    return jsonify(services().db.changes(since, limit))


def is_millis(value) -> bool:
    """A plausible epoch time in ms (2000..2100)."""
    return isinstance(value, int) and not isinstance(value, bool) and 946_684_800_000 <= value <= 4_102_444_800_000


PLAY_ID = re.compile(r"^[A-Za-z0-9_-]{8,64}$")


@api.get("/plays")
def list_plays():
    """Listening history of all devices, for statistics: page through with since=num."""
    since = int_arg("since", 0, 0, 2**62)
    return jsonify(services().db.plays_since(since, int_arg("limit", 1000, 1, 5000)))


@api.post("/plays")
def save_plays():
    body = request.get_json(silent=True) or {}
    plays = body.get("plays")
    if not isinstance(plays, list) or len(plays) > 1000:
        return error(400, "bad_plays", "Lista odsłuchań jest nieprawidłowa.")
    clean = []
    for play in plays:
        if not isinstance(play, dict):
            return error(400, "bad_plays", "Lista odsłuchań jest nieprawidłowa.")
        pid, track_id, listened = play.get("id"), play.get("track_id"), play.get("listened_ms")
        if (not isinstance(pid, str) or not PLAY_ID.match(pid)
                or not isinstance(track_id, str) or not 1 <= len(track_id) <= 100
                or not is_millis(play.get("started_at"))
                or not isinstance(listened, int) or isinstance(listened, bool) or not 0 <= listened <= 86_400_000
                or not isinstance(play.get("counted"), bool)):
            return error(400, "bad_plays", "Lista odsłuchań jest nieprawidłowa.")
        clean.append({"id": pid, "track_id": track_id, "started_at": play["started_at"],
                      "listened_ms": listened, "counted": play["counted"]})
    saved = services().db.save_plays(clean)
    auto_download({p["track_id"] for p in clean if p["counted"]})
    return jsonify({"saved": saved})


# -- playlists --------------------------------------------------------------

def valid_playlist_id(playlist_id: str) -> bool:
    try:
        uuid.UUID(playlist_id)
    except ValueError:
        return False
    return True


@api.get("/playlists")
def list_playlists():
    return jsonify({"playlists": services().db.list_playlists()})


@api.get("/playlists/<playlist_id>")
def get_playlist(playlist_id):
    playlist = services().db.get_playlist(playlist_id) if valid_playlist_id(playlist_id) else None
    if playlist is None:
        return error(404, "playlist_not_found", "Nie ma takiej playlisty.")
    return jsonify(playlist)


def conflict_response(exc: PlaylistConflict):
    log.warning("playlist conflict on %s: server copy is newer (updated_at=%s)",
                exc.current["id"], exc.current["updated_at"])
    return error(409, "conflict", "Na serwerze jest nowsza wersja tej playlisty.", playlist=exc.current)


@api.put("/playlists/<playlist_id>")
def put_playlist(playlist_id):
    if not valid_playlist_id(playlist_id):
        return error(400, "bad_playlist_id", "Identyfikator playlisty musi być UUID.")
    body = request.get_json(silent=True) or {}
    name = body.get("name")
    track_ids = body.get("track_ids", [])
    updated_at = body.get("updated_at")
    if not isinstance(name, str) or not name.strip() or len(name) > 200:
        return error(400, "bad_name", "Podaj nazwę playlisty (do 200 znaków).")
    if not isinstance(track_ids, list) or not all(isinstance(t, str) for t in track_ids) or len(track_ids) > 10000:
        return error(400, "bad_track_ids", "Lista utworów jest nieprawidłowa.")
    if updated_at is not None and (not isinstance(updated_at, int) or isinstance(updated_at, bool)):
        return error(400, "bad_updated_at", "updated_at musi być liczbą milisekund.")
    raw_added = body.get("added_at") or {}
    added_at = {k: v for k, v in raw_added.items() if isinstance(k, str) and is_millis(v)} \
        if isinstance(raw_added, dict) else {}
    try:
        playlist = services().db.put_playlist(playlist_id, name.strip(), track_ids, updated_at, added_at)
    except PlaylistConflict as exc:
        return conflict_response(exc)
    except UnknownTracks as exc:
        return error(400, "unknown_tracks", "Niektórych utworów nie ma w bibliotece.", track_ids=exc.track_ids)
    return jsonify(playlist)


@api.delete("/playlists/<playlist_id>")
def delete_playlist(playlist_id):
    if not valid_playlist_id(playlist_id):
        return error(404, "playlist_not_found", "Nie ma takiej playlisty.")
    updated_at = request.args.get("updated_at", type=int)
    try:
        playlist = services().db.delete_playlist(playlist_id, updated_at)
    except PlaylistConflict as exc:
        return conflict_response(exc)
    if playlist is None:
        return error(404, "playlist_not_found", "Nie ma takiej playlisty.")
    return jsonify(playlist)
