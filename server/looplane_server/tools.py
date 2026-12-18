"""Keeping yt-dlp and pytubefix up to date without restarting the server.

YouTube and other sites change often, and only fresh versions of these two keep
working. Once a week (sooner if YouTube starts refusing downloads) the updater
waits until nothing uses them, runs pip, and drops the old modules from
sys.modules so the next `import` loads the new code.
"""
from __future__ import annotations

import json
import logging
import subprocess
import sys
import threading
import time
from contextlib import contextmanager
from importlib import metadata
from pathlib import Path

log = logging.getLogger("looplane.tools")

PACKAGES = ("yt-dlp", "pytubefix")
MODULES = ("yt_dlp", "pytubefix")
WEEK_S = 7 * 24 * 3600


class ReadWriteLock:
    """Many users of the tools at once, or the updater alone."""

    def __init__(self):
        self._cond = threading.Condition()
        self._readers = 0
        self._writer = False

    @contextmanager
    def reading(self):
        with self._cond:
            while self._writer:
                self._cond.wait()
            self._readers += 1
        try:
            yield
        finally:
            with self._cond:
                self._readers -= 1
                self._cond.notify_all()

    @contextmanager
    def writing(self, timeout: float | None = None):
        deadline = None if timeout is None else time.monotonic() + timeout
        with self._cond:
            while self._writer or self._readers:
                left = None if deadline is None else deadline - time.monotonic()
                if left is not None and left <= 0:
                    raise TimeoutError("tools are busy")
                self._cond.wait(left)
            self._writer = True
        try:
            yield
        finally:
            with self._cond:
                self._writer = False
                self._cond.notify_all()


TOOLS_LOCK = ReadWriteLock()


def versions() -> dict[str, str | None]:
    out = {}
    for name in PACKAGES:
        try:
            out[name] = metadata.version(name)
        except metadata.PackageNotFoundError:
            out[name] = None
    return out


def _undo_yt_dlp_urllib3_patch() -> None:
    """yt-dlp wraps urllib3's _PERCENT_RE in Urllib3PercentREOverride when imported.
    Importing it again would wrap the wrapper, which loses .sub: from then on every
    request (yt-dlp's and ytmusicapi's search) failed with AttributeError. Unwrap first."""
    url_module = sys.modules.get("urllib3.util.url")
    pattern = getattr(url_module, "_PERCENT_RE", None)
    if pattern is None:
        return
    while type(pattern).__name__ == "Urllib3PercentREOverride":
        pattern = pattern.re
    url_module._PERCENT_RE = pattern


def unload_modules() -> None:
    _undo_yt_dlp_urllib3_patch()
    for name in list(sys.modules):
        if any(name == m or name.startswith(m + ".") for m in MODULES):
            del sys.modules[name]


class ToolsUpdater:
    """Weekly update of yt-dlp and pytubefix; request_soon() asks for one at the next chance."""

    def __init__(self, state_path: Path, *, run_pip=None, interval_s: float = 600):
        self.state_path = state_path
        self.interval_s = interval_s
        self._run_pip = run_pip or self._pip
        self._soon = threading.Event()
        self._stop = threading.Event()
        self._thread: threading.Thread | None = None
        self.last_result: str | None = None

    # -- state ------------------------------------------------------------------

    def _state(self) -> dict:
        try:
            return json.loads(self.state_path.read_text(encoding="utf-8"))
        except (OSError, ValueError):
            return {}

    def _save_state(self, state: dict) -> None:
        self.state_path.parent.mkdir(parents=True, exist_ok=True)
        self.state_path.write_text(json.dumps(state, ensure_ascii=False, indent=1), encoding="utf-8")

    def status(self) -> dict:
        state = self._state()
        return {"versions": versions(), "last_check": state.get("last_check"), "last_result": state.get("last_result")}

    def due(self, now: float | None = None) -> bool:
        now = now if now is not None else time.time()
        last = self._state().get("last_check") or 0
        return self._soon.is_set() or now - last / 1000 >= WEEK_S

    def request_soon(self, reason: str) -> None:
        """Called when downloads fail in a way that newer tools usually fix."""
        state = self._state()
        last = (state.get("last_check") or 0) / 1000
        if time.time() - last < 6 * 3600:
            return  # updated recently: an update won't help right now
        if not self._soon.is_set():
            log.info("tools update requested: %s", reason)
        self._soon.set()

    # -- the update ---------------------------------------------------------------

    @staticmethod
    def _pip() -> subprocess.CompletedProcess:
        return subprocess.run(
            [sys.executable, "-m", "pip", "install", "--upgrade", "--disable-pip-version-check", "-q", *PACKAGES],
            capture_output=True, text=True, timeout=600,
            creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0),
        )

    def update_now(self, wait_s: float = 1800) -> str:
        """Update while nothing uses the tools. Returns a short Polish summary."""
        before = versions()
        try:
            with TOOLS_LOCK.writing(timeout=wait_s):
                result = self._run_pip()
                if result.returncode == 0:
                    unload_modules()
        except TimeoutError:
            return "Narzędzia są zajęte, aktualizacja później."
        after = versions()
        self._soon.clear()
        if result.returncode != 0:
            summary = "Aktualizacja się nie udała: " + (result.stderr or result.stdout or "").strip()[-300:]
            log.warning("tools update failed: %s", summary)
        else:
            changed = [f"{n} {before[n]} → {after[n]}" for n in PACKAGES if before[n] != after[n]]
            summary = "Zaktualizowano: " + ", ".join(changed) if changed else "Narzędzia są aktualne."
            log.info("tools update: %s", summary)
        self._save_state({"last_check": int(time.time() * 1000), "last_result": summary, "versions": after})
        self.last_result = summary
        return summary

    # -- background thread --------------------------------------------------------

    def start(self) -> None:
        if self._thread is not None:
            return
        self._thread = threading.Thread(target=self._loop, name="looplane-tools-updater", daemon=True)
        self._thread.start()

    def stop(self) -> None:
        self._stop.set()

    def _loop(self) -> None:
        self._stop.wait(60)  # let the server settle first
        while not self._stop.is_set():
            try:
                if self.due():
                    self.update_now()
            except Exception:
                log.exception("tools update crashed")
            self._soon.wait(self.interval_s)
