"""Music history of a tower, rebuilt from every revision of its wiki page."""
from __future__ import annotations

import logging
import threading

from .parse import fold, parse_music
from .store import TowerStore
from .wiki import WikiClient

log = logging.getLogger("looplane.towers")

FAILED_MESSAGE = "Could not load the history from the wiki. Try again later."
SPAN_FIELDS = ("text", "artist", "title", "url", "video_id")


def _key(span: dict) -> str:
    return span.get("video_id") or span.get("url") or fold(span.get("text") or "")


def _drop_reverts(spans: list[dict], window_ms: int) -> list[dict]:
    """Removes a short span when the song before it comes straight back, joining its neighbours."""
    changed = True
    while changed:
        changed = False
        for i in range(1, len(spans) - 1):
            before, middle, after = spans[i - 1], spans[i], spans[i + 1]
            if (middle["to"] is not None and middle["to"] - middle["from"] < window_ms
                    and before["to"] == middle["from"] and after["from"] == middle["to"]
                    and _key(before) == _key(after)):
                before["to"] = after["to"]
                del spans[i:i + 2]
                changed = True
                break
    return spans


def build_timeline(revisions: list[tuple[int, int, str]], *, now_ms: int,
                   revert_window_ms: int = 24 * 3600 * 1000) -> list[dict]:
    """[{"label", "spans": [{"from", "to" (None = still there), "text", "artist", "title", "url", "video_id"}]}],
    spans newest first. Only the "current" section of each revision counts."""
    order: list[str] = []
    by_label: dict[str, list[dict]] = {}
    for _revid, ts, text in sorted(revisions, key=lambda r: r[1]):
        present: dict[str, dict] = {}
        for row in parse_music(text):
            if row.section == "current" and row.label not in present:
                present[row.label] = {f: getattr(row, f) for f in SPAN_FIELDS}
        for label, spans in by_label.items():
            if spans[-1]["to"] is None and label not in present:
                spans[-1]["to"] = ts
        for label, data in present.items():
            spans = by_label.setdefault(label, [])
            if label not in order:
                order.append(label)
            last = spans[-1] if spans else None
            if last and last["to"] is None and _key(last) == _key(data):
                continue
            if last and last["to"] is None:
                last["to"] = ts
            spans.append({"from": ts, "to": None, **data})
    return [{"label": label, "spans": list(reversed(_drop_reverts(by_label[label], revert_window_ms)))}
            for label in order]


class HistoryJobs:
    """One background job per tower; the result is kept in the store until the page changes."""

    def __init__(self, store: TowerStore, clients: dict[str, WikiClient], *, clock=None):
        from ..db import now_ms

        self.store = store
        self.clients = clients
        self.clock = clock or now_ms
        self._lock = threading.Lock()
        self._jobs: dict[str, dict] = {}
        self._threads: dict[str, threading.Thread] = {}

    def _cached(self, tower_id: str) -> dict | None:
        tower = self.store.tower(tower_id)
        history = self.store.history(tower_id)
        if tower and history and history["lastrevid"] == tower["lastrevid"]:
            return {"status": "ready", "timeline": history["timeline"]}
        return None

    def start(self, tower_id: str) -> dict:
        cached = self._cached(tower_id)
        if cached:
            return cached
        with self._lock:
            job = self._jobs.get(tower_id)
            if job and job["status"] == "running":
                return dict(job)
            tower = self.store.tower(tower_id)
            if tower is None:
                return {"status": "failed", "message": "No such tower."}
            self._jobs[tower_id] = {"status": "running", "done": 0, "total": None}
            thread = threading.Thread(target=self._run, args=(tower_id, tower), name="looplane-tower-history",
                                      daemon=True)
            self._threads[tower_id] = thread
            thread.start()
            return dict(self._jobs[tower_id])

    def status(self, tower_id: str) -> dict:
        with self._lock:
            job = self._jobs.get(tower_id)
            if job and job["status"] != "ready":
                return dict(job)
        return self._cached(tower_id) or {"status": "missing"}

    def wait(self, tower_id: str, timeout: float | None = None) -> None:
        thread = self._threads.get(tower_id)
        if thread:
            thread.join(timeout)

    def _progress(self, tower_id: str, done: int) -> None:
        with self._lock:
            self._jobs[tower_id]["done"] = done

    def _run(self, tower_id: str, tower: dict) -> None:
        try:
            revisions = self.clients[tower["game"]].revisions(
                tower["title"], on_page=lambda n: self._progress(tower_id, n))
            timeline = build_timeline(revisions, now_ms=self.clock())
            self.store.save_history(tower_id, tower["lastrevid"], timeline)
            state = {"status": "ready"}
        except Exception as exc:
            log.warning("history of %s failed: %s", tower_id, exc)
            state = {"status": "failed", "message": FAILED_MESSAGE}
        with self._lock:
            self._jobs[tower_id] = state
