"""The newest Android build of the app, served to phones so they can update without a cable.

tool/build_release.ps1 writes dist/Looplane-<major>.<minor>.<patch>.apk; the phone asks for the
newest one, compares versions and downloads it through the normal token-protected API.
"""
from __future__ import annotations

import hashlib
import re
import threading
from dataclasses import dataclass
from pathlib import Path

APK_NAME = re.compile(r"^Looplane-([0-9]+)[.]([0-9]+)[.]([0-9]+)[.]apk$")


def default_apk_dir() -> Path:
    """dist/ in the project folder (next to server/ and app/)."""
    return Path(__file__).resolve().parents[2] / "dist"


def version_code(major: int, minor: int, patch: int) -> int:
    """Android versionCode for a version name; build_release.ps1 uses the same formula."""
    return major * 10000 + minor * 100 + patch


@dataclass(frozen=True)
class ApkRelease:
    path: Path
    version: str
    version_code: int
    size: int

    def public(self, sha256: str) -> dict:
        return {"version": self.version, "version_code": self.version_code, "size": self.size,
                "sha256": sha256, "file": self.path.name}


def latest_apk(folder: Path) -> ApkRelease | None:
    """The APK with the highest version in [folder], or None when there is none."""
    best: ApkRelease | None = None
    if not folder.is_dir():
        return None
    for path in folder.iterdir():
        match = APK_NAME.match(path.name)
        if not match or not path.is_file():
            continue
        major, minor, patch = (int(g) for g in match.groups())
        release = ApkRelease(path, f"{major}.{minor}.{patch}", version_code(major, minor, patch), path.stat().st_size)
        if best is None or release.version_code > best.version_code:
            best = release
    return best


_hash_lock = threading.Lock()
_hash_cache: dict[tuple[str, int, int], str] = {}


def file_sha256(path: Path) -> str:
    """sha256 of a file, remembered until the file changes (an APK is ~80 MB)."""
    stat = path.stat()
    key = (str(path), stat.st_size, stat.st_mtime_ns)
    with _hash_lock:
        cached = _hash_cache.get(key)
    if cached:
        return cached
    digest = hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            digest.update(chunk)
    value = digest.hexdigest()
    with _hash_lock:
        _hash_cache.clear()  # only the newest APK matters
        _hash_cache[key] = value
    return value
