"""Background download queue: N worker threads take jobs from SQLite, retry on failure."""
from __future__ import annotations

import json
import logging
import re
import shutil
import tempfile
import threading
from pathlib import Path
from typing import Sequence

from .config import Config
from .db import Database, now_ms
from .downloader import Downloader, DownloadError, DownloadResult, describe_error, is_youtube_blocked
from .library import load_cover, store_track, track_file
from .media import TrackMetadata, convert_to_mp3, measure_gain, prepare_audio
from .urls import SourceRef

log = logging.getLogger("looplane.jobs")

# Seconds to wait before attempt 2, 3, ... (the last value repeats).
DEFAULT_RETRY_DELAYS = (15, 60, 300)
HINT_FIELDS = {"title": str, "artist": str, "album": str, "thumbnail": str, "duration_s": int}


def clean_hints(raw: dict | None) -> dict:
    """Keep only well-typed, reasonably short metadata hints sent by a client."""
    hints = {}
    for key, kind in HINT_FIELDS.items():
        value = (raw or {}).get(key)
        if isinstance(value, kind) and not isinstance(value, bool):
            if isinstance(value, str):
                value = value.strip()[:300]
                if not value:
                    continue
            hints[key] = value
    return hints


def final_message(message: str, attempts: int) -> str:
    """A retryable error after the last attempt: drop the promise to try again."""
    text = re.sub(r"\s*(Spróbuję|aktualizuję)[^.]*(\.|…)", "", message).strip().rstrip(",")
    if not text.endswith((".", "…")):
        text += "."
    return f"{text} Próbowałem {attempts} razy; spróbuj ponownie później."


class JobQueue:
    def __init__(
        self,
        db: Database,
        config: Config,
        downloaders: Sequence[Downloader],
        *,
        workers: int | None = None,
        retry_delays: Sequence[float] = DEFAULT_RETRY_DELAYS,
    ):
        self.db = db
        self.config = config
        self.downloaders = list(downloaders)
        self.workers = max(1, workers or config.settings.download_workers)
        self.retry_delays = list(retry_delays) or [0]
        self._wake = threading.Event()
        self._stop = threading.Event()
        self._threads: list[threading.Thread] = []
        self._lock = threading.Lock()

    # -- lifecycle ---------------------------------------------------------

    def start(self) -> None:
        with self._lock:
            if self._threads:
                return
            resumed = self.db.reset_interrupted_jobs()
            if resumed:
                log.info("resumed %d interrupted job(s)", resumed)
            shutil.rmtree(self.config.tmp_dir, ignore_errors=True)
            self.config.tmp_dir.mkdir(parents=True, exist_ok=True)
            self._stop.clear()
            for i in range(self.workers):
                thread = threading.Thread(target=self._worker, name=f"looplane-worker-{i}", daemon=True)
                thread.start()
                self._threads.append(thread)

    def stop(self, timeout: float = 5) -> None:
        self._stop.set()
        self._wake.set()
        for thread in self._threads:
            thread.join(timeout)
        self._threads.clear()

    # -- public API --------------------------------------------------------

    def submit(self, ref: SourceRef, hints: dict | None = None):
        """Returns ("track", row) if already downloaded, else ("job", row)."""
        kind, row = self.db.enqueue(ref, clean_hints(hints), self._track_ready)
        if kind == "job":
            self.start()
            self._wake.set()
        return kind, row

    def _track_ready(self, track_row) -> bool:
        path = track_file(self.config, track_row)
        return path is not None and path.exists()

    # -- worker ------------------------------------------------------------

    def _worker(self) -> None:
        while not self._stop.is_set():
            try:
                job = self.db.claim_next_job()
            except Exception:
                log.exception("claiming a job failed")
                job = None
            if job is None:
                self._wake.wait(timeout=1.0)
                self._wake.clear()
                continue
            self._run(job)

    def _run(self, job) -> None:
        job_id = job["id"]
        ref = SourceRef(job["source"], job["source_id"], job["url"])
        hints = json.loads(job["hints"] or "{}")
        log.info("job %s: %s (attempt %d)", job_id, ref.url, job["attempts"])
        reporter = _ProgressReporter(self.db, job_id)
        try:
            track = self.process(ref, hints, reporter)
        except Exception as exc:
            message, retryable = describe_error(exc)
            attempts = job["attempts"]
            if retryable and attempts < self.config.settings.max_attempts:
                delay = self.retry_delays[min(attempts - 1, len(self.retry_delays) - 1)]
                log.warning("job %s failed (attempt %d), retry in %ss: %r", job_id, attempts, delay, exc)
                self.db.update_job(job_id, status="queued", error=message, progress=0,
                                   next_attempt_at=now_ms() + int(delay * 1000))
            else:
                log.error("job %s failed for good: %r", job_id, exc, exc_info=not isinstance(exc, DownloadError))
                self.db.update_job(job_id, status="error", error=final_message(message, attempts) if retryable else message)
            return
        self.db.update_job(job_id, status="done", progress=1.0, error=None, track_id=track["id"])
        log.info("job %s done: %s", job_id, track["id"])

    #: Set by the app: asked to update yt-dlp / pytubefix when YouTube starts refusing.
    on_tools_trouble = None

    #: Set by the app: audio already fetched for listening online (StreamCache).
    stream_cache = None

    def _fetch(self, ref: SourceRef, workdir: Path, reporter: "_ProgressReporter") -> DownloadResult:
        """Try each engine that supports the source in order (YouTube: pytubefix, then yt-dlp)."""
        engines = [d for d in self.downloaders if d.supports(ref)]
        if not engines:
            raise DownloadError("Ten serwis nie jest obsługiwany.", retryable=False)
        last: Exception | None = None
        for i, engine in enumerate(engines):
            for leftover in workdir.glob("source.*"):  # what a failed engine left behind
                leftover.unlink()
            try:
                return engine.fetch(ref, workdir, lambda f: reporter("downloading", 0.02 + 0.68 * f))
            except Exception as exc:
                message, retryable = describe_error(exc)
                if not retryable and isinstance(exc, DownloadError):
                    raise  # e.g. private video, Go+ preview: another engine won't help
                blocked = is_youtube_blocked(message) or is_youtube_blocked(f"{type(exc).__name__} {exc}")
                if ref.source == "yt" and blocked and self.on_tools_trouble:
                    self.on_tools_trouble(f"{engine.name}: {message}")
                last = exc
                if i + 1 < len(engines):
                    log.warning("%s failed for %s (%r), trying %s", engine.name, ref.url, exc, engines[i + 1].name)
        assert last is not None
        raise last

    def process(self, ref: SourceRef, hints: dict, reporter: "_ProgressReporter") -> dict:
        self.config.tmp_dir.mkdir(parents=True, exist_ok=True)
        with tempfile.TemporaryDirectory(dir=self.config.tmp_dir) as work:
            workdir = Path(work)
            reporter("downloading", 0.02)
            cached = self.stream_cache.take(ref.track_id, workdir) if self.stream_cache else None
            result = cached or self._fetch(ref, workdir, reporter)

            found = result.metadata
            meta = TrackMetadata(
                title=hints.get("title") or found.title,
                artist=hints.get("artist") or found.artist,
                album=hints.get("album") or found.album,
                duration_s=found.duration_s or hints.get("duration_s"),
                thumbnail_url=found.thumbnail_url,
            )

            settings = self.config.settings
            reporter("converting", 0.70)
            convert_progress = lambda f: reporter("converting", 0.70 + 0.20 * f)  # noqa: E731
            if settings.audio_format == "mp3":
                audio = workdir / "out.mp3"
                convert_to_mp3(result.audio_path, audio, bitrate=settings.bitrate, loudnorm=settings.loudnorm,
                               duration_s=meta.duration_s, progress=convert_progress)
            else:
                audio = prepare_audio(result.audio_path, workdir, bitrate=settings.bitrate,
                                      duration_s=meta.duration_s, progress=convert_progress)
            reporter("converting", 0.91)
            gain = None
            if settings.loudnorm:
                try:
                    gain = measure_gain(audio)
                except Exception as exc:  # measured again at the next server start
                    log.warning("loudness of %s failed: %s", ref.track_id, exc)
            reporter("converting", 0.96)
            cover = load_cover(self.config, hints.get("thumbnail"), meta.thumbnail_url)
            return store_track(self.config, self.db, ref, audio, meta, cover, gain_db=gain)


class _ProgressReporter:
    """Writes status/progress to the job row, at most every 2% to spare the database."""

    def __init__(self, db: Database, job_id: str):
        self.db = db
        self.job_id = job_id
        self.status: str | None = None
        self.progress = -1.0

    def __call__(self, status: str, progress: float) -> None:
        if status == self.status and progress - self.progress < 0.02:
            return
        self.status, self.progress = status, progress
        self.db.update_job(self.job_id, status=status, progress=round(progress, 3))
