"""Paths of the music folder and settings stored in its config.json."""
from __future__ import annotations

import json
import os
import secrets
from dataclasses import asdict, dataclass, fields
from pathlib import Path


def default_data_dir() -> Path:
    """Desktop\\music, unless LOOPLANE_DATA_DIR (or the older LOOPLANE_DATA_DIR or MUSIC_BASE_DIR) says otherwise."""
    explicit = os.environ.get("LOOPLANE_DATA_DIR") or os.environ.get("LOOPLANE_DATA_DIR")
    if explicit:
        return Path(explicit)
    base = os.environ.get("MUSIC_BASE_DIR")
    return (Path(base) if base else Path.home() / "Desktop") / "music"


@dataclass
class Settings:
    token: str = ""
    host: str = "0.0.0.0"
    port: int = 5000
    download_workers: int = 2
    max_attempts: int = 3
    # "m4a": keep YouTube's AAC (and podcasts' MP3) as they are, encode the rest to AAC once;
    # "mp3": re-encode everything to MP3 like before.
    audio_format: str = "m4a"
    # Bitrate when encoding is needed (MP3, or AAC from Opus/Vorbis).
    bitrate: str = "192k"
    # Level loudness: measure each track and send players a gain (MP3 mode also levels the file).
    loudnorm: bool = True
    covers: bool = True
    # A track added for listening online is downloaded after this many counted plays (0: never).
    auto_download_plays: int = 3
    # "ytdlp" (no key needed) or "youtube_api" (needs youtube_api_key).
    videos_search_provider: str = "ytdlp"
    youtube_api_key: str | None = None
    # Folder with Looplane-x.y.z.apk (or the older Looplane-x.y.z.apk) for phone updates; empty means the project's dist folder.
    apk_dir: str | None = None


@dataclass
class Config:
    data_dir: Path
    settings: Settings

    @property
    def tracks_dir(self) -> Path:
        return self.data_dir / "tracks"

    @property
    def covers_dir(self) -> Path:
        return self.data_dir / "covers"

    @property
    def logs_dir(self) -> Path:
        return self.data_dir / "logs"

    @property
    def backups_dir(self) -> Path:
        return self.data_dir / "backups"

    @property
    def inbox_dir(self) -> Path:
        """Audio files dropped here are added to the library (see inbox.py)."""
        return self.data_dir / "do-dodania"

    @property
    def tmp_dir(self) -> Path:
        return self.data_dir / "tmp"

    @property
    def apk_dir(self) -> Path:
        from .app_update import default_apk_dir

        return Path(self.settings.apk_dir) if self.settings.apk_dir else default_apk_dir()

    @property
    def db_path(self) -> Path:
        return self.data_dir / "library.db"

    @property
    def config_path(self) -> Path:
        return self.data_dir / "config.json"

    @classmethod
    def load(cls, data_dir: Path | str | None = None) -> "Config":
        """Read config.json, filling in defaults and generating the token on first run."""
        data_dir = Path(data_dir) if data_dir else default_data_dir()
        for sub in ("tracks", "covers", "logs", "tmp"):
            (data_dir / sub).mkdir(parents=True, exist_ok=True)

        path = data_dir / "config.json"
        raw: dict = {}
        if path.exists():
            raw = json.loads(path.read_text(encoding="utf-8"))

        known = {f.name for f in fields(Settings)}
        settings = Settings(**{k: v for k, v in raw.items() if k in known})
        changed = not known.issubset(raw)
        if not settings.token:
            settings.token = secrets.token_urlsafe(32)
            changed = True

        config = cls(data_dir, settings)
        if changed:
            config.save(extra=raw)
        return config

    def save(self, extra: dict | None = None) -> None:
        data = dict(extra or {})
        data.update(asdict(self.settings))
        tmp = self.config_path.with_suffix(".json.tmp")
        tmp.write_text(json.dumps(data, indent=2, ensure_ascii=False), encoding="utf-8")
        os.replace(tmp, self.config_path)
