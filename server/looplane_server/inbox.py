"""Audio files the user drops into Desktop\\music\\do-dodania become library tracks.

They go through the same steps as a download (audio kept or encoded once to AAC,
loudness measured, tags and cover written) and then sync to the phone like any track.
"""
from __future__ import annotations

import hashlib
import io
import logging
import os
import shutil
import sqlite3
import tempfile
import threading
from pathlib import Path

from .config import Config
from .db import Database
from .library import store_track
from .media import TrackMetadata, media_duration, measure_gain, prepare_audio
from .urls import SourceRef

log = logging.getLogger("looplane.inbox")

KEPT = {".mp3", ".m4a"}
ENCODED = {".flac", ".wav", ".ogg", ".opus", ".webm"}
AUDIO_EXTENSIONS = KEPT | ENCODED


class InboxError(Exception):
    """A file that cannot be added; the message is shown to the user (Polish)."""


def file_track_id(path: Path) -> str:
    digest = hashlib.sha1()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            digest.update(chunk)
    return "file_" + digest.hexdigest()[:16]


def _first(tags, key: str) -> str | None:
    value = tags.get(key) if tags else None
    if isinstance(value, list):
        value = value[0] if value else None
    value = str(value).strip() if value is not None else None
    return value or None


def _embedded_cover(path: Path) -> bytes | None:
    from mutagen import File as MutagenFile

    try:
        audio = MutagenFile(str(path))
    except Exception:
        return None
    if audio is None:
        return None
    data = None
    tags = getattr(audio, "tags", None)
    if tags is not None:
        if hasattr(tags, "getall"):  # ID3
            pictures = tags.getall("APIC")
            data = pictures[0].data if pictures else None
        elif "covr" in tags:  # MP4
            data = bytes(tags["covr"][0])
    if data is None and getattr(audio, "pictures", None):  # FLAC
        data = audio.pictures[0].data
    if not data:
        return None
    try:  # covers are stored as JPEG
        from PIL import Image

        with Image.open(io.BytesIO(data)) as image:
            out = io.BytesIO()
            image.convert("RGB").save(out, "JPEG", quality=90)
            return out.getvalue()
    except Exception:
        return None


def read_file_meta(path: Path) -> tuple[TrackMetadata, bytes | None]:
    """Title, artist and album from the file's tags; without a title, from a
    "Artist - Title" file name, else the file name is the title."""
    from mutagen import File as MutagenFile

    try:
        audio = MutagenFile(str(path), easy=True)
    except Exception:
        audio = None
    tags = getattr(audio, "tags", None) if audio is not None else None
    title, artist, album = _first(tags, "title"), _first(tags, "artist"), _first(tags, "album")
    if not title:
        stem = path.stem.strip()
        if " - " in stem:
            name_artist, name_title = (part.strip() for part in stem.split(" - ", 1))
            title, artist = name_title or stem, artist or name_artist or None
        else:
            title = stem
    seconds = media_duration(path)
    duration = int(round(seconds)) if seconds else None
    return TrackMetadata(title=title, artist=artist, album=album, duration_s=duration), _embedded_cover(path)


def import_file(config: Config, db: Database, path: Path) -> sqlite3.Row:
    """Add one audio file to the library; the original is removed on success."""
    track_id = file_track_id(path)
    existing = db.get_track(track_id)
    if existing is not None and not existing["deleted"]:
        raise InboxError(f"Ten utwór już jest w bibliotece: {existing['title']}")
    try:
        meta, cover = read_file_meta(path)
        config.tmp_dir.mkdir(parents=True, exist_ok=True)
        with tempfile.TemporaryDirectory(dir=config.tmp_dir) as work:
            workdir = Path(work)
            source = workdir / f"source{path.suffix.lower()}"
            shutil.copyfile(path, source)
            audio = prepare_audio(source, workdir, bitrate=config.settings.bitrate, duration_s=meta.duration_s)
            gain = None
            if config.settings.loudnorm:
                try:
                    gain = measure_gain(audio)
                except Exception as exc:  # measured again at the next server start
                    log.warning("loudness of %s failed: %s", track_id, exc)
            row = store_track(config, db, SourceRef("file", track_id[5:], f"file:{path.name}"),
                              audio, meta, cover, gain_db=gain)
    except InboxError:
        raise
    except Exception as exc:
        log.warning("could not import %s: %s", path.name, exc)
        raise InboxError("Nie udało się odczytać pliku jako muzyki.") from exc
    try:
        path.unlink(missing_ok=True)
    except OSError as exc:
        log.warning("added %s but could not remove it from the inbox: %s", path.name, exc)
    log.info("added %s from the inbox as %s", path.name, track_id)
    return row


def _free_name(folder: Path, name: str) -> Path:
    """folder/name, or "name (2).ext", "name (3).ext"... when taken."""
    candidate = folder / name
    stem, suffix = Path(name).stem, Path(name).suffix
    n = 2
    while candidate.exists():
        candidate = folder / f"{stem} ({n}){suffix}"
        n += 1
    return candidate


class InboxWatcher:
    """Looks into the inbox folder every few seconds and imports files whose size has
    stopped changing (so a copy in progress is left alone)."""

    def __init__(self, config: Config, db: Database, *, interval_s: float = 10):
        self.config = config
        self.db = db
        self.interval_s = interval_s
        self._seen: dict[Path, tuple[int, int]] = {}
        self._stop = threading.Event()
        self._thread: threading.Thread | None = None

    def scan_once(self) -> list[str]:
        inbox = self.config.inbox_dir
        inbox.mkdir(parents=True, exist_ok=True)
        added: list[str] = []
        seen: dict[Path, tuple[int, int]] = {}
        for path in sorted(inbox.iterdir()):
            if not path.is_file() or path.suffix.lower() not in AUDIO_EXTENSIONS:
                continue
            try:
                stat = path.stat()
            except OSError:
                continue
            state = (stat.st_size, stat.st_mtime_ns)
            if self._seen.get(path) != state:
                seen[path] = state  # new or still being copied: look again next time
                continue
            try:
                os.rename(path, path)  # Windows refuses while another program still has the file open
            except OSError:
                seen[path] = state  # still being copied or played: try again next time
                continue
            try:
                added.append(import_file(self.config, self.db, path)["id"])
            except InboxError as exc:
                self._set_aside(path, str(exc))
            except OSError as exc:  # e.g. the file vanished or got locked mid-way; one file never stops the rest
                log.warning("inbox file %s: %s", path.name, exc)
                seen[path] = state
        self._seen = seen
        return added

    def _set_aside(self, path: Path, reason: str) -> None:
        failed = self.config.inbox_dir / "nieudane"
        failed.mkdir(parents=True, exist_ok=True)
        target = _free_name(failed, path.name)
        try:
            shutil.move(str(path), target)
            target.with_name(target.name + ".txt").write_text(reason + "\n", encoding="utf-8")
            log.info("inbox file %s set aside: %s", path.name, reason)
        except OSError as exc:
            log.warning("could not move %s aside: %s", path.name, exc)

    def start(self) -> None:
        self._thread = threading.Thread(target=self._loop, name="looplane-inbox", daemon=True)
        self._thread.start()

    def stop(self) -> None:
        self._stop.set()

    def _loop(self) -> None:
        while not self._stop.is_set():
            try:
                self.scan_once()
            except Exception:
                log.exception("inbox scan failed")
            self._stop.wait(self.interval_s)
