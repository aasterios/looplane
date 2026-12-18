"""Putting a finished track into the library: tags, cover, final file name, database row."""
from __future__ import annotations

import logging
import os
import threading
from pathlib import Path

from .config import Config
from .db import Database
from .media import (
    TrackMetadata, fetch_image, file_sha256, make_cover, measure_gain, upscale_thumbnail_url, write_tags,
)
from .urls import SourceRef

log = logging.getLogger("looplane.library")


def load_cover(config: Config, *urls: str | None) -> bytes | None:
    """First thumbnail that downloads and decodes, as a small square JPEG."""
    if not config.settings.covers:
        return None
    for url in urls:
        if not url:
            continue
        try:
            data = fetch_image(upscale_thumbnail_url(url))
            if data:
                return make_cover(data)
        except Exception as exc:  # a missing cover never fails the download
            log.warning("cover %s failed: %s", url, exc)
    return None


def track_file(config: Config, track_row) -> Path | None:
    if not track_row or not track_row["file_path"]:
        return None
    return config.data_dir / track_row["file_path"]


def cover_file(config: Config, track_id: str) -> Path:
    return config.covers_dir / f"{track_id}.jpg"


def store_track(
    config: Config,
    db: Database,
    ref: SourceRef,
    audio_path: Path,
    meta: TrackMetadata,
    cover_jpeg: bytes | None,
    gain_db: float | None = None,
):
    """Tag `audio_path` (.m4a or .mp3), move it to tracks/<id>.<ext> (same volume) and record it.
    Returns the track row."""
    track_id = ref.track_id
    write_tags(audio_path, meta, cover_jpeg)

    final = config.tracks_dir / f"{track_id}{audio_path.suffix.lower()}"
    previous = track_file(config, db.get_track(track_id))
    os.replace(audio_path, final)
    if previous is not None and previous != final:  # downloaded again in the other format
        previous.unlink(missing_ok=True)

    cover_path = cover_file(config, track_id)
    if cover_jpeg:
        tmp = cover_path.with_suffix(".jpg.tmp")
        tmp.write_bytes(cover_jpeg)
        os.replace(tmp, cover_path)

    return db.upsert_track({
        "id": track_id,
        "source": ref.source,
        "source_id": ref.source_id,
        "source_url": ref.url,
        "title": meta.title,
        "artist": meta.artist,
        "album": meta.album,
        "duration_s": meta.duration_s,
        "file_path": final.relative_to(config.data_dir).as_posix(),
        "size_bytes": final.stat().st_size,
        "sha256": file_sha256(final),
        "has_cover": cover_path.exists(),
        "gain_db": gain_db,
    })


def measure_missing_gains(config: Config, db: Database, stop: threading.Event | None = None) -> int:
    """Measure the loudness of tracks that have no gain yet (the MP3s from before M4A).
    The files are not changed. Returns how many tracks got a gain."""
    done = 0
    for row in db.tracks_without_gain():
        if stop is not None and stop.is_set():
            break
        path = track_file(config, row)
        if path is None or not path.exists():
            continue
        try:
            gain = measure_gain(path)
        except Exception as exc:  # retried at the next start
            log.warning("loudness of %s failed: %s", row["id"], exc)
            continue
        if db.set_track_gain(row["id"], row["file_path"], gain if gain is not None else 0.0):
            done += 1
    if done:
        log.info("measured loudness of %d tracks", done)
    return done


def remove_track_files(config: Config, track_row) -> None:
    for path in (track_file(config, track_row), cover_file(config, track_row["id"])):
        if path is not None:
            try:
                path.unlink(missing_ok=True)
            except OSError as exc:
                log.warning("could not delete %s: %s", path, exc)
