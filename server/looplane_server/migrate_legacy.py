"""Move MP3s saved by the old /download_mp3 (Desktop\\music\\<title>.mp3) into the library.

The old files are named after the video title, so each one is matched by searching
YouTube for that title and comparing title and length. Nothing moves without --apply.

    venv\\Scripts\\python -m looplane_server.migrate_legacy                 show the plan
    venv\\Scripts\\python -m looplane_server.migrate_legacy --apply         move the confident matches
    venv\\Scripts\\python -m looplane_server.migrate_legacy --apply --assign "Song.mp3=https://youtu.be/ID"
"""
from __future__ import annotations

import argparse
import logging
import sys
from dataclasses import dataclass
from pathlib import Path
from typing import Callable

from .config import Config
from .db import Database
from .downloader import clean_artist
from .legacy import safe_name
from .library import load_cover, store_track
from .media import TrackMetadata, media_duration
from .urls import SourceRef, parse_source, youtube_watch_url

DURATION_TOLERANCE_S = 2.5


@dataclass
class Candidate:
    video_id: str
    title: str
    duration_s: int | None


@dataclass
class Plan:
    file: Path
    status: str  # "match", "ambiguous", "not_found", "exists", "assigned"
    candidate: Candidate | None = None
    note: str = ""


def ytdlp_resolver(title: str) -> list[Candidate]:
    import yt_dlp

    options = {"extract_flat": "in_playlist", "skip_download": True, "quiet": True, "no_warnings": True}
    with yt_dlp.YoutubeDL(options) as ydl:
        info = ydl.extract_info(f"ytsearch8:{title}", download=False)
    return [
        Candidate(e["id"], e.get("title") or "", int(e["duration"]) if e.get("duration") else None)
        for e in (info or {}).get("entries") or [] if e.get("id")
    ]


def choose(stem: str, length: float | None, candidates: list[Candidate]) -> tuple[str, Candidate | None, str]:
    """Pick the video an old file came from. Confident only if title and length agree."""

    def fits(c: Candidate) -> bool:
        if safe_name(c.title) != stem:
            return False
        return length is None or c.duration_s is None or abs(c.duration_s - length) <= DURATION_TOLERANCE_S

    matching = [c for c in candidates if fits(c)]
    if not matching:
        return "not_found", None, "brak filmu o tym tytule i długości"
    if candidates and fits(candidates[0]):
        others = len(matching) - 1
        return "match", candidates[0], f"pierwszy wynik wyszukiwania{f'; inne kopie: {others}' if others else ''}"
    if len(matching) == 1:
        return "match", matching[0], "jedyny film o tym tytule i długości"
    return "ambiguous", None, f"{len(matching)} filmy pasują: " + ", ".join(c.video_id for c in matching)


def plan_migration(config: Config, db: Database, resolver: Callable[[str], list[Candidate]],
                   assigned: dict[str, SourceRef] | None = None) -> list[Plan]:
    plans = []
    for file in sorted(config.data_dir.glob("*.mp3")):
        if assigned and file.name in assigned:
            ref = assigned[file.name]
            plans.append(Plan(file, "assigned", Candidate(ref.source_id, file.stem, None), "wskazane ręcznie"))
            continue
        status, candidate, note = choose(file.stem, media_duration(file), resolver(file.stem))
        plans.append(Plan(file, status, candidate, note))

    for plan in plans:
        if plan.candidate is not None:
            existing = db.get_track(f"yt_{plan.candidate.video_id}")
            if existing is not None and not existing["deleted"]:
                plan.status, plan.note = "exists", "ten utwór już jest w bibliotece"
    return plans


def import_file(config: Config, db: Database, file: Path, video_id: str):
    """Re-tag the existing MP3 (no re-encoding), move it to tracks/ and record it."""
    from pytubefix import YouTube

    ref = SourceRef("yt", video_id, youtube_watch_url(video_id))
    yt = YouTube(ref.url)
    length = media_duration(file)
    meta = TrackMetadata(
        title=yt.title or file.stem,
        artist=clean_artist(yt.author),
        duration_s=int(round(length)) if length else (int(yt.length) if yt.length else None),
        thumbnail_url=f"https://i.ytimg.com/vi/{video_id}/hqdefault.jpg",
    )
    cover = load_cover(config, meta.thumbnail_url)
    return store_track(config, db, ref, file, meta, cover)


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Import old Desktop\\music\\*.mp3 files into the Looplane library")
    parser.add_argument("--apply", action="store_true", help="move matched files (default: only show the plan)")
    parser.add_argument("--assign", action="append", default=[], metavar="FILE=URL",
                        help="say which YouTube link a file came from (can repeat)")
    args = parser.parse_args(argv)
    logging.basicConfig(level=logging.WARNING)

    config = Config.load()
    db = Database(config.db_path)

    assigned = {}
    for item in args.assign:
        name, _, url = item.partition("=")
        ref = parse_source(url)
        if not name or ref is None:
            print(f"Nieprawidłowe --assign: {item}")
            return 2
        assigned[name] = ref

    plans = plan_migration(config, db, ytdlp_resolver, assigned)
    if not plans:
        print(f"Brak starych plików MP3 w {config.data_dir}.")
        return 0

    labels = {"match": "PASUJE", "assigned": "WSKAZANY", "ambiguous": "NIEPEWNE", "not_found": "NIE ZNALEZIONO",
              "exists": "JUŻ JEST"}
    for plan in plans:
        target = f"-> yt_{plan.candidate.video_id}" if plan.candidate else ""
        print(f"[{labels[plan.status]}] {plan.file.name} {target} ({plan.note})")

    to_move = [p for p in plans if p.status in ("match", "assigned")]
    if not args.apply:
        print(f"\nDo przeniesienia: {len(to_move)}. Uruchom z --apply, żeby przenieść.")
        return 0

    failures = 0
    for plan in to_move:
        try:
            track = import_file(config, db, plan.file, plan.candidate.video_id)
            print(f"Przeniesiono: {plan.file.name} -> {track['file_path']}")
        except Exception as exc:
            failures += 1
            print(f"Błąd przy {plan.file.name}: {exc}")
    left = [p for p in plans if p.status in ("ambiguous", "not_found")]
    if left:
        print("\nNiepewne pliki zostały na miejscu. Wskaż link: --assign \"nazwa.mp3=https://youtu.be/ID\"")
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
