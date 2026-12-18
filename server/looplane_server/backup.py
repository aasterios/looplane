"""Daily copy of library.db, so a broken disk write or a mistake can be undone.

Copies go to <data>/backups/library-YYYY-MM-DD.db (SQLite's online backup, safe
while the server runs). The newest KEEP copies are kept.
"""
from __future__ import annotations

import datetime as dt
import logging
import sqlite3
import threading
from pathlib import Path

log = logging.getLogger("looplane.backup")

KEEP = 14
PREFIX = "library-"


def backup_now(db_path: Path, backups_dir: Path, today: dt.date | None = None, keep: int = KEEP) -> Path | None:
    """Make today's copy unless it exists. Returns the new file, or None."""
    backups_dir.mkdir(parents=True, exist_ok=True)
    today = today or dt.date.today()
    target = backups_dir / f"{PREFIX}{today.isoformat()}.db"
    if target.exists():
        return None
    partial = target.with_suffix(".part")
    source = sqlite3.connect(str(db_path), timeout=30)
    try:
        copy = sqlite3.connect(str(partial))
        try:
            source.backup(copy)
            ok = copy.execute("PRAGMA integrity_check").fetchone()[0]
        finally:
            copy.close()
    finally:
        source.close()
    if ok != "ok":
        partial.unlink(missing_ok=True)
        raise RuntimeError(f"backup failed the integrity check: {ok}")
    partial.replace(target)
    prune(backups_dir, keep)
    log.info("database backed up to %s", target.name)
    return target


def prune(backups_dir: Path, keep: int = KEEP) -> list[Path]:
    copies = sorted(backups_dir.glob(f"{PREFIX}*.db"))
    old = copies[:-keep] if keep > 0 else copies
    for path in old:
        path.unlink(missing_ok=True)
    return old


def list_backups(backups_dir: Path) -> list[dict]:
    return [
        {"name": p.name, "size_bytes": p.stat().st_size}
        for p in sorted(backups_dir.glob(f"{PREFIX}*.db"), reverse=True)
    ]


class BackupScheduler:
    def __init__(self, db_path: Path, backups_dir: Path):
        self.db_path = db_path
        self.backups_dir = backups_dir
        self._stop = threading.Event()

    def start(self) -> None:
        def loop():
            self._stop.wait(20)  # let the server start first
            while not self._stop.is_set():
                try:
                    backup_now(self.db_path, self.backups_dir)
                except Exception:
                    log.exception("database backup failed")
                self._stop.wait(3600)  # a new day is noticed within an hour

        threading.Thread(target=loop, name="looplane-backup", daemon=True).start()

    def stop(self) -> None:
        self._stop.set()
