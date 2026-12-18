"""Listening online: a track's audio is fetched on demand into a cache and served from there.

An online track is a library row without a file (file_path NULL). Its audio, like that of a
search result played without adding it, is fetched by the same engines as downloads into
cache/<track id>.m4a (or .mp3) and kept for a few days, so playing it again, seeking and a
later "Pobierz" don't fetch it a second time.
"""
from __future__ import annotations

import json
import logging
import os
import shutil
import tempfile
import threading
import time
from dataclasses import asdict
from pathlib import Path
from typing import Callable

from .config import Config
from .downloader import DownloadError, DownloadResult, describe_error
from .media import TrackMetadata, prepare_audio
from .urls import SourceRef

log = logging.getLogger("looplane.streaming")

KEEP_DAYS = 3
AUDIO_SUFFIXES = (".m4a", ".mp3")

#: Fetches the best audio of a source into a work dir (JobQueue._fetch with a no-op reporter).
Fetcher = Callable[[SourceRef, Path], DownloadResult]


class StreamCache:
    def __init__(self, config: Config, fetch: Fetcher, *, keep_days: float = KEEP_DAYS, workers: int = 2):
        self.dir = config.data_dir / "cache"
        self._fetch = fetch
        self.keep_seconds = keep_days * 86400
        self._lock = threading.Lock()
        self._running: dict[str, threading.Event] = {}
        self._errors: dict[str, str] = {}
        self._slots = threading.BoundedSemaphore(max(1, workers))
        # Told the metadata of each track it caches (the app keeps its name for statistics).
        self.on_cached: Callable[[str, TrackMetadata], None] | None = None

    # -- lookups -------------------------------------------------------------

    def path(self, track_id: str) -> Path | None:
        """The cached audio of a track, or None."""
        for suffix in AUDIO_SUFFIXES:
            path = self.dir / f"{track_id}{suffix}"
            if path.exists():
                return path
        return None

    def metadata(self, track_id: str) -> TrackMetadata | None:
        """What the engine found out about a cached track (title, artist, ...)."""
        try:
            data = json.loads((self.dir / f"{track_id}.json").read_text(encoding="utf-8"))
            return TrackMetadata(**data)
        except (OSError, ValueError, TypeError):
            return None

    def touch(self, path: Path) -> None:
        """Played again: keep it for another few days."""
        try:
            os.utime(path)
        except OSError:
            pass

    # -- fetching ------------------------------------------------------------

    def start(self, ref: SourceRef) -> threading.Event | None:
        """Fetch in the background unless cached or already on its way. The event is set when
        the attempt ends (see error()); None when it is already cached."""
        track_id = ref.track_id
        with self._lock:
            if self.path(track_id) is not None:
                return None
            event = self._running.get(track_id)
            if event is None:
                event = threading.Event()
                self._running[track_id] = event
                self._errors.pop(track_id, None)
                threading.Thread(target=self._run, args=(ref, event), name=f"looplane-stream-{track_id}",
                                 daemon=True).start()
            return event

    def wait(self, ref: SourceRef, timeout: float) -> Path | None:
        """The cached file, fetching it first if needed. None on timeout; DownloadError when
        fetching failed."""
        event = self.start(ref)
        if event is not None and not event.wait(timeout):
            return None
        path = self.path(ref.track_id)
        if path is None:
            raise DownloadError(self._errors.get(ref.track_id) or "Nie udało się wczytać utworu.")
        return path

    def error(self, track_id: str) -> str | None:
        return self._errors.get(track_id)

    def _run(self, ref: SourceRef, event: threading.Event) -> None:
        try:
            with self._slots:
                self._store(ref)
        except Exception as exc:
            message, _ = describe_error(exc)
            log.warning("streaming %s failed: %r", ref.track_id, exc)
            self._errors[ref.track_id] = message
        finally:
            with self._lock:
                self._running.pop(ref.track_id, None)
            event.set()

    def _store(self, ref: SourceRef) -> None:
        work_root = self.dir / "work"
        work_root.mkdir(parents=True, exist_ok=True)
        started = time.monotonic()
        with tempfile.TemporaryDirectory(dir=work_root) as work:
            workdir = Path(work)
            result = self._fetch(ref, workdir)
            # Copied as is where possible (YouTube's AAC); other codecs are encoded once to AAC,
            # which every player of Looplane can play.
            audio = prepare_audio(result.audio_path, workdir, duration_s=result.metadata.duration_s)
            final = self.dir / f"{ref.track_id}{audio.suffix.lower()}"
            meta = self.dir / f"{ref.track_id}.json"
            meta.write_text(json.dumps(asdict(result.metadata), ensure_ascii=False), encoding="utf-8")
            if self.on_cached is not None:
                try:
                    self.on_cached(ref.track_id, result.metadata)
                except Exception:  # a name that is not kept must not lose the audio
                    log.exception("keeping the name of %s failed", ref.track_id)
            os.replace(audio, final)
        log.info("cached %s for streaming in %.1fs", ref.track_id, time.monotonic() - started)
        self.prune()

    # -- clean-up ------------------------------------------------------------

    def prune(self, now: float | None = None) -> int:
        """Delete cached tracks not played for KEEP_DAYS. Returns how many went."""
        now = now if now is not None else time.time()
        removed = 0
        if not self.dir.exists():
            return 0
        for path in self.dir.iterdir():
            if path.suffix.lower() not in AUDIO_SUFFIXES:
                continue
            try:
                if now - path.stat().st_mtime > self.keep_seconds:
                    path.unlink()
                    path.with_suffix(".json").unlink(missing_ok=True)
                    removed += 1
            except OSError as exc:
                log.warning("could not delete %s: %s", path, exc)
        return removed

    def take(self, track_id: str, workdir: Path) -> DownloadResult | None:
        """A copy of the cached audio for a download job, so "Pobierz" after listening online
        doesn't fetch it again."""
        path = self.path(track_id)
        if path is None:
            return None
        copy = workdir / f"source{path.suffix.lower()}"
        try:
            shutil.copyfile(path, copy)
        except OSError:
            return None
        return DownloadResult(copy, self.metadata(track_id) or TrackMetadata(title=track_id))
