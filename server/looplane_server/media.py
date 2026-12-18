"""ffmpeg conversion, loudness, tags, cover images and file hashing."""
from __future__ import annotations

import hashlib
import io
import json
import math
import re
import shutil
import subprocess
import sys
import urllib.parse
import urllib.request
from dataclasses import dataclass
from pathlib import Path
from typing import Callable

COVER_SIZE = 300
MAX_IMAGE_BYTES = 5 * 1024 * 1024
# Only fetch thumbnails from Google/YouTube image hosts (hints come from clients).
ALLOWED_IMAGE_HOSTS = (".ytimg.com", ".googleusercontent.com", ".ggpht.com", ".sndcdn.com", ".scdn.co",
                       ".spotifycdn.com")
NO_WINDOW = getattr(subprocess, "CREATE_NO_WINDOW", 0) if sys.platform == "win32" else 0
# Loudness every track is levelled to: the old MP3s were normalised to it in the file,
# new tracks get a gain the players apply.
TARGET_LUFS = -14.0


class MediaError(Exception):
    pass


@dataclass
class TrackMetadata:
    title: str
    artist: str | None = None
    album: str | None = None
    duration_s: int | None = None
    thumbnail_url: str | None = None


def find_ffmpeg() -> str:
    path = shutil.which("ffmpeg")
    if not path:
        raise MediaError("ffmpeg not found on PATH")
    return path


def convert_to_mp3(
    src: Path,
    dst: Path,
    *,
    bitrate: str = "192k",
    loudnorm: bool = False,
    duration_s: int | None = None,
    progress: Callable[[float], None] | None = None,
) -> None:
    """Re-encode any audio file to MP3, optionally levelling loudness to -14 LUFS."""
    cmd = [find_ffmpeg(), "-hide_banner", "-nostdin", "-y", "-loglevel", "error", "-i", str(src),
           "-vn", "-map_metadata", "-1"]
    if loudnorm:
        cmd += ["-af", f"loudnorm=I={TARGET_LUFS:g}:TP=-1.5:LRA=11"]
    cmd += ["-ar", "44100", "-codec:a", "libmp3lame", "-b:a", bitrate, "-f", "mp3"]
    _run_ffmpeg(cmd, dst, duration_s, progress)


def audio_codec(path: Path) -> str | None:
    """'aac' or 'mp3' for files whose audio can be kept as it is, otherwise None (Opus, Vorbis, ...)."""
    from mutagen import File as MutagenFile

    try:
        info = MutagenFile(str(path))
    except Exception:
        return None
    if info is None:
        return None
    kind = type(info).__name__
    if kind == "MP4" and str(getattr(info.info, "codec", "")).startswith("mp4a.40"):
        return "aac"
    if kind == "MP3":
        return "mp3"
    return None


def prepare_audio(
    src: Path,
    workdir: Path,
    *,
    bitrate: str = "192k",
    duration_s: int | None = None,
    progress: Callable[[float], None] | None = None,
) -> Path:
    """The file to store, without video, tags or a second lossy encoding where possible.

    AAC (YouTube's audio-only stream) is copied into an .m4a and MP3 (most podcasts) into
    an .mp3, both bit for bit. Anything else (Opus, Vorbis, ...) is encoded once to AAC.
    Loudness is not touched here: measure_gain() tells players how much to turn it down.
    """
    codec = audio_codec(src)
    cmd = [find_ffmpeg(), "-hide_banner", "-nostdin", "-y", "-loglevel", "error", "-i", str(src),
           "-map", "0:a:0", "-map_metadata", "-1"]
    if codec == "mp3":
        dst = workdir / "out.mp3"
        cmd += ["-codec:a", "copy", "-f", "mp3"]
    else:
        dst = workdir / "out.m4a"
        cmd += ["-codec:a", "copy"] if codec == "aac" else ["-codec:a", "aac", "-b:a", bitrate]
        cmd += ["-movflags", "+faststart", "-f", "mp4"]
    _run_ffmpeg(cmd, dst, duration_s, progress)
    return dst


def measure_gain(path: Path) -> float | None:
    """dB to add for the track to play at TARGET_LUFS (ReplayGain-style), or None for silence."""
    cmd = [find_ffmpeg(), "-hide_banner", "-nostdin", "-i", str(path), "-map", "0:a:0",
           "-af", f"loudnorm=I={TARGET_LUFS:g}:TP=-1.5:LRA=11:print_format=json", "-f", "null", "-"]
    proc = subprocess.run(
        cmd, capture_output=True, stdin=subprocess.DEVNULL, text=True, encoding="utf-8", errors="replace",
        creationflags=NO_WINDOW, timeout=900,
    )
    if proc.returncode != 0:
        raise MediaError(f"ffmpeg failed: {proc.stderr.strip()[-500:]}")
    found = re.search(r"\{[^{}]*\"input_i\"[^{}]*\}", proc.stderr)
    if not found:
        raise MediaError("ffmpeg gave no loudness reading")
    loudness = float(json.loads(found.group(0))["input_i"])
    if not math.isfinite(loudness) or loudness < -70:
        return None
    return round(TARGET_LUFS - loudness, 2)


def _run_ffmpeg(
    cmd: list[str], dst: Path, duration_s: int | None, progress: Callable[[float], None] | None
) -> None:
    cmd = [*cmd, "-progress", "pipe:1", "-nostats", str(dst)]
    proc = subprocess.Popen(
        cmd, stdout=subprocess.PIPE, stderr=subprocess.PIPE, stdin=subprocess.DEVNULL,
        text=True, encoding="utf-8", errors="replace", creationflags=NO_WINDOW,
    )
    assert proc.stdout is not None
    for line in proc.stdout:
        if progress and duration_s and line.startswith("out_time_us="):
            value = line.split("=", 1)[1].strip()
            if value.isdigit():
                progress(min(1.0, int(value) / 1_000_000 / duration_s))
    stderr = proc.stderr.read() if proc.stderr else ""
    if proc.wait() != 0:
        raise MediaError(f"ffmpeg failed: {stderr.strip()[-500:]}")


def media_duration(path: Path) -> float | None:
    from mutagen import File as MutagenFile

    info = MutagenFile(str(path))
    return float(info.info.length) if info is not None and info.info else None


def upscale_thumbnail_url(url: str) -> str:
    """YouTube Music album art URLs end in =w120-h120-...; ask for a larger square."""
    return re.sub(r"=w\d+-h\d+", "=w544-h544", url)


def is_allowed_image_url(url: str) -> bool:
    try:
        parts = urllib.parse.urlsplit(url)
    except ValueError:
        return False
    host = (parts.hostname or "").lower()
    return parts.scheme == "https" and any(host.endswith(suffix) for suffix in ALLOWED_IMAGE_HOSTS)


def fetch_image(url: str, timeout: float = 15) -> bytes | None:
    if not url or not is_allowed_image_url(url):
        return None
    request = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0"})
    with urllib.request.urlopen(request, timeout=timeout) as response:
        data = response.read(MAX_IMAGE_BYTES + 1)
    return data if len(data) <= MAX_IMAGE_BYTES else None


def make_cover(image_bytes: bytes, size: int = COVER_SIZE) -> bytes:
    """Centre-crop to a square (drops YouTube's letterbox) and shrink to a small JPEG."""
    from PIL import Image

    with Image.open(io.BytesIO(image_bytes)) as img:
        img = img.convert("RGB")
        side = min(img.size)
        left = (img.width - side) // 2
        top = (img.height - side) // 2
        img = img.crop((left, top, left + side, top + side)).resize((size, size), Image.Resampling.LANCZOS)
        out = io.BytesIO()
        img.save(out, "JPEG", quality=85, optimize=True)
        return out.getvalue()


def write_tags(path: Path, meta: TrackMetadata, cover_jpeg: bytes | None) -> None:
    """Title/artist/album/cover: MP4 atoms for .m4a, ID3 for .mp3."""
    if path.suffix.lower() == ".m4a":
        _write_mp4_tags(path, meta, cover_jpeg)
    else:
        _write_id3_tags(path, meta, cover_jpeg)


def _write_mp4_tags(path: Path, meta: TrackMetadata, cover_jpeg: bytes | None) -> None:
    from mutagen.mp4 import MP4, MP4Cover

    audio = MP4(str(path))
    if audio.tags is None:
        audio.add_tags()
    tags = audio.tags
    for key in ("\xa9nam", "\xa9ART", "\xa9alb", "covr"):
        tags.pop(key, None)
    tags["\xa9nam"] = [meta.title]
    if meta.artist:
        tags["\xa9ART"] = [meta.artist]
    if meta.album:
        tags["\xa9alb"] = [meta.album]
    if cover_jpeg:
        tags["covr"] = [MP4Cover(cover_jpeg, imageformat=MP4Cover.FORMAT_JPEG)]
    audio.save()


def _write_id3_tags(mp3_path: Path, meta: TrackMetadata, cover_jpeg: bytes | None) -> None:
    """ID3v2.3 (what Windows Explorer and most players read)."""
    from mutagen.id3 import APIC, ID3, TALB, TIT2, TPE1, ID3NoHeaderError

    try:
        tags = ID3(str(mp3_path))
    except ID3NoHeaderError:
        tags = ID3()
    for frame in ("TIT2", "TPE1", "TALB", "APIC"):
        tags.delall(frame)
    tags.add(TIT2(encoding=1, text=meta.title))
    if meta.artist:
        tags.add(TPE1(encoding=1, text=meta.artist))
    if meta.album:
        tags.add(TALB(encoding=1, text=meta.album))
    if cover_jpeg:
        tags.add(APIC(encoding=1, mime="image/jpeg", type=3, desc="Cover", data=cover_jpeg))
    tags.save(str(mp3_path), v2_version=3)


def file_sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with open(path, "rb") as fh:
        for chunk in iter(lambda: fh.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()
