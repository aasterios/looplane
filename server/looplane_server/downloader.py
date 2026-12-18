"""Download engines. Each one fetches the best audio stream for a SourceRef into a work dir.

- pytubefix: YouTube
- yt-dlp: SoundCloud (free tracks only; Go+ previews are refused), other sites yt-dlp
  knows, and YouTube when pytubefix fails. DRM and bot protection are never worked around.
- podcast: a podcast episode file from its RSS enclosure URL
"""
from __future__ import annotations

import hashlib
import logging
import re
import urllib.request
from dataclasses import dataclass
from pathlib import Path
from typing import Callable, Protocol

from .media import TrackMetadata
from .tools import TOOLS_LOCK
from .urls import SourceRef

LOGIN_MESSAGE = "Ten serwis wymaga zalogowania. Looplane nie loguje się na Twoje konta, więc stąd nie pobierze."

BLOCKED_MESSAGE = (
    "Ten serwis blokuje automatyczne pobieranie (zabezpieczenie przed botami). "
    "Looplane nie obchodzi takich zabezpieczeń, więc stąd nie pobierze."
)


class DownloadError(Exception):
    """A failure with a message meant for the user (Polish). `retryable` says whether trying again may help."""

    def __init__(self, message: str, *, retryable: bool = True):
        super().__init__(message)
        self.retryable = retryable


@dataclass
class DownloadResult:
    audio_path: Path
    metadata: TrackMetadata


class Downloader(Protocol):
    name: str

    def supports(self, ref: SourceRef) -> bool: ...

    def fetch(self, ref: SourceRef, workdir: Path, progress: Callable[[float], None]) -> DownloadResult: ...


def clean_artist(author: str | None) -> str | None:
    """YouTube Music auto-generated channels are called 'Artist - Topic'."""
    if not author:
        return None
    author = author.strip()
    if author.endswith(" - Topic"):
        author = author[: -len(" - Topic")]
    return author or None


class PytubefixDownloader:
    """The original yt-api engine: pytubefix picks the audio-only stream."""

    name = "pytubefix"

    def supports(self, ref: SourceRef) -> bool:
        return ref.source == "yt"

    def fetch(self, ref: SourceRef, workdir: Path, progress: Callable[[float], None]) -> DownloadResult:
        with TOOLS_LOCK.reading():
            return self._fetch(ref, workdir, progress)

    def _fetch(self, ref: SourceRef, workdir: Path, progress: Callable[[float], None]) -> DownloadResult:
        from pytubefix import YouTube

        def on_progress(stream, _chunk, bytes_remaining):
            total = getattr(stream, "filesize", 0) or 0
            if total:
                progress(max(0.0, min(1.0, 1 - bytes_remaining / total)))

        yt = YouTube(ref.url, on_progress_callback=on_progress)
        stream = yt.streams.get_audio_only()
        if stream is None:
            raise DownloadError("Ten film nie ma ścieżki dźwiękowej do pobrania.", retryable=False)
        path = stream.download(output_path=str(workdir), filename=f"source.{stream.subtype or 'audio'}")
        meta = TrackMetadata(
            title=yt.title or ref.source_id,
            artist=clean_artist(yt.author),
            duration_s=int(yt.length) if yt.length else None,
            thumbnail_url=f"https://i.ytimg.com/vi/{ref.source_id}/hqdefault.jpg",
        )
        return DownloadResult(Path(path), meta)


def describe_error(exc: BaseException) -> tuple[str, bool]:
    """Turn any exception from a download into (Polish message for the user, retryable)."""
    if isinstance(exc, DownloadError):
        return str(exc), exc.retryable

    name = type(exc).__name__
    permanent = {
        "VideoUnavailable": "Ten film jest niedostępny.",
        "VideoPrivate": "Ten film jest prywatny.",
        "MembersOnly": "Ten film jest tylko dla członków kanału.",
        "AgeRestrictedError": "Ten film ma ograniczenie wiekowe i wymaga logowania.",
        "LiveStreamError": "Nie można pobrać transmisji na żywo.",
        "VideoRegionBlocked": "Ten film jest zablokowany w Twoim kraju.",
        "RecordingUnavailable": "Nagranie transmisji jest niedostępne.",
    }
    if name in permanent:
        return permanent[name], False
    if name in ("BotDetection", "LoginRequired", "PoTokenRequired"):
        return YOUTUBE_BLOCKED_MESSAGE, True
    if name in ("URLError", "TimeoutError", "ConnectionError", "RemoteDisconnected", "IncompleteRead"):
        return "Problem z połączeniem internetowym. Spróbuję ponownie.", True
    if name == "MediaError":
        return "Nie udało się przerobić pobranego pliku na MP3. Plik może być uszkodzony.", False
    if name in ("OSError", "PermissionError") and "space" in str(exc).lower():
        return "Na dysku serwera brakuje miejsca.", False
    # Details go to the server log; the user gets a plain sentence.
    return "Nie udało się pobrać utworu. Spróbuję ponownie.", True


# -- yt-dlp (SoundCloud, later more sites) ------------------------------------

YOUTUBE_BLOCKED_MESSAGE = "YouTube zablokował pobieranie, aktualizuję narzędzie… Spróbuję ponownie za kilka minut."

SC_PREVIEW_MESSAGE = (
    "Ten utwór jest na SoundCloud dostępny tylko jako 30-sekundowy fragment (SoundCloud Go+). "
    "Pełnej wersji nie da się pobrać."
)


def _ytdlp_options(**extra) -> dict:
    return {
        "quiet": True,
        "no_warnings": True,
        "noplaylist": True,
        "logger": logging.getLogger("looplane.ytdlp"),
        **extra,
    }


def is_preview_format(fmt: dict) -> bool:
    return "preview" in (fmt.get("format_id") or "") or "/preview/" in (fmt.get("url") or "")


def best_thumbnail(info: dict) -> str | None:
    thumbs = info.get("thumbnails") or []
    for thumb in thumbs:
        if thumb.get("id") == "t500x500":
            return thumb.get("url")
    sized = [t for t in thumbs if t.get("width")]
    if sized:
        return max(sized, key=lambda t: t["width"]).get("url")
    return info.get("thumbnail") or (thumbs[-1].get("url") if thumbs else None)


def _is_blocked(text: str) -> bool:
    text = text.lower()
    return ("impersonat" in text or "http error 403" in text or "cloudflare" in text
            or "client challenge" in text or "captcha" in text)


def resolve_soundcloud(ref: SourceRef) -> SourceRef:
    """Fill in the numeric id of a SoundCloud page link (one API call, no download)."""
    import yt_dlp

    try:
        with TOOLS_LOCK.reading(), yt_dlp.YoutubeDL(_ytdlp_options(skip_download=True)) as ydl:
            info = ydl.extract_info(ref.url, download=False, process=False)
    except Exception as exc:
        raise DownloadError("Nie znalazłem tego utworu na SoundCloud.", retryable=False) from exc
    if not info or info.get("_type") == "playlist" or not str(info.get("id") or "").isdigit():
        raise DownloadError("To nie jest link do pojedynczego utworu na SoundCloud.", retryable=False)
    return SourceRef("sc", str(info["id"]), info.get("webpage_url") or ref.url)


# -- other sites through yt-dlp ----------------------------------------------

# Sites yt-dlp knows that Looplane must not use: DRM-protected music services.
EXCLUDED_EXTRACTORS = {
    "generic", "knowndrm", "knownpiracy", "spotify", "applemusic", "deezer", "tidal", "amazonmusic", "youtube",
    "soundcloud",
}


def _source_code(extractor_key: str) -> str:
    """'ArchiveOrg' -> 'archiveorg': the track id prefix for a site (2-10 letters)."""
    code = re.sub(r"[^a-z]", "", (extractor_key or "").lower())[:10]
    return code if len(code) >= 2 else "web"


def web_extractor(url: str) -> str | None:
    """The yt-dlp extractor for a link to some other site, or None if yt-dlp has no
    dedicated support for it (arbitrary web pages are not downloaded)."""
    url = (url or "").strip()
    if not re.match(r"^https?://", url, re.I):
        return None
    with TOOLS_LOCK.reading():
        from yt_dlp.extractor import gen_extractor_classes

        for ie in gen_extractor_classes():
            key = ie.ie_key()
            if key.lower() in EXCLUDED_EXTRACTORS or not ie.working():
                continue
            try:
                if ie.suitable(url):
                    return key
            except Exception:
                continue
    return None


def _safe_id(raw: str) -> str:
    cleaned = re.sub(r"[^\w-]", "-", raw).strip("-")
    if 1 <= len(cleaned) <= 64:
        return cleaned
    return hashlib.sha1(raw.encode("utf-8")).hexdigest()[:20]


def resolve_web(url: str) -> SourceRef:
    """Look up a link to another site (no download): its id and canonical address."""
    import yt_dlp

    try:
        with TOOLS_LOCK.reading(), yt_dlp.YoutubeDL(_ytdlp_options(skip_download=True)) as ydl:
            info = ydl.extract_info(url, download=False, process=False)
    except Exception as exc:
        text = str(exc).lower()
        if "logged-in" in text or "--cookies" in text or "login required" in text:
            raise DownloadError(LOGIN_MESSAGE, retryable=False) from exc
        if _is_blocked(text):
            raise DownloadError(BLOCKED_MESSAGE, retryable=False) from exc
        raise DownloadError("Nie udało się odczytać tego linku.", retryable=False) from exc
    if not info:
        raise DownloadError("Nie udało się odczytać tego linku.", retryable=False)
    if info.get("_type") in ("playlist", "multi_video"):
        raise DownloadError("To lista utworów, a nie pojedynczy utwór. Wklej link do jednego utworu.", retryable=False)
    source = _source_code(info.get("extractor_key") or info.get("ie_key") or "")
    source_id = _safe_id(str(info.get("id") or url))
    return SourceRef(source, source_id, info.get("webpage_url") or info.get("url") or url)


class YtDlpDownloader:
    """yt-dlp: SoundCloud (no Go+ 30-second previews), other supported sites, and a
    second try for YouTube when pytubefix fails."""

    name = "yt-dlp"

    def supports(self, ref: SourceRef) -> bool:
        return ref.source != "pod"

    def fetch(self, ref: SourceRef, workdir: Path, progress: Callable[[float], None]) -> DownloadResult:
        with TOOLS_LOCK.reading():
            return self._fetch(ref, workdir, progress)

    def _fetch(self, ref: SourceRef, workdir: Path, progress: Callable[[float], None]) -> DownloadResult:
        import yt_dlp

        def hook(status: dict) -> None:
            total = status.get("total_bytes") or status.get("total_bytes_estimate")
            if status.get("status") == "downloading" and total:
                progress(max(0.0, min(1.0, status.get("downloaded_bytes", 0) / total)))
            elif status.get("status") == "downloading" and status.get("fragment_count"):
                progress(max(0.0, min(1.0, (status.get("fragment_index") or 0) / status["fragment_count"])))

        options = _ytdlp_options(
            format="bestaudio[format_id!*=preview]/best[format_id!*=preview]",
            outtmpl=str(workdir / "source.%(ext)s"),
            progress_hooks=[hook],
        )
        try:
            with yt_dlp.YoutubeDL(options) as ydl:
                info = ydl.extract_info(ref.url, download=True)
        except yt_dlp.utils.DownloadError as exc:
            text = str(exc)
            if ref.source == "sc" and ("Requested format is not available" in text or "preview" in text.lower()):
                raise DownloadError(SC_PREVIEW_MESSAGE, retryable=False) from exc
            if "404" in text or "not found" in text.lower():
                raise DownloadError("Ten utwór jest niedostępny.", retryable=False) from exc
            if "DRM" in text:
                raise DownloadError("Ten utwór jest chroniony DRM i nie da się go pobrać.", retryable=False) from exc
            if ref.source == "yt" and is_youtube_blocked(text):
                raise DownloadError(YOUTUBE_BLOCKED_MESSAGE, retryable=True) from exc
            if _is_blocked(text):
                raise DownloadError(BLOCKED_MESSAGE, retryable=False) from exc
            raise DownloadError("Nie udało się pobrać utworu. Spróbuję ponownie.", retryable=True) from exc
        if info.get("requested_downloads"):
            path = Path(info["requested_downloads"][0]["filepath"])
        else:
            candidates = sorted(workdir.glob("source.*"))
            if not candidates:
                raise DownloadError("Nie udało się pobrać utworu.", retryable=True)
            path = candidates[0]
        duration = info.get("duration")
        meta = TrackMetadata(
            title=info.get("track") or info.get("title") or ref.source_id,
            artist=info.get("artist") or info.get("uploader"),
            duration_s=int(duration) if duration else None,
            thumbnail_url=best_thumbnail(info),
        )
        return DownloadResult(path, meta)


# -- podcasts -----------------------------------------------------------------

USER_AGENT = "Mozilla/5.0 (compatible; Looplane/0.1; podcast client)"


class PodcastDownloader:
    """A podcast episode: the audio file the RSS feed points to (no tools needed)."""

    name = "podcast"

    def supports(self, ref: SourceRef) -> bool:
        return ref.source == "pod"

    def fetch(self, ref: SourceRef, workdir: Path, progress: Callable[[float], None]) -> DownloadResult:
        if not re.match(r"^https?://", ref.url, re.I):
            raise DownloadError("Nieprawidłowy adres odcinka.", retryable=False)
        request = urllib.request.Request(ref.url, headers={"User-Agent": USER_AGENT})
        try:
            with urllib.request.urlopen(request, timeout=60) as response:
                total = int(response.headers.get("Content-Length") or 0)
                kind = (response.headers.get("Content-Type") or "").split(";")[0].strip().lower()
                ext = {"audio/mpeg": "mp3", "audio/mp4": "m4a", "audio/x-m4a": "m4a", "audio/aac": "aac",
                       "audio/ogg": "ogg", "audio/opus": "opus"}.get(kind, "audio")
                path = workdir / f"source.{ext}"
                done = 0
                with open(path, "wb") as out:
                    while True:
                        chunk = response.read(256 * 1024)
                        if not chunk:
                            break
                        out.write(chunk)
                        done += len(chunk)
                        if total:
                            progress(min(1.0, done / total))
        except urllib.error.HTTPError as exc:
            if exc.code in (404, 410):
                raise DownloadError("Tego odcinka nie ma już na serwerze podcastu.", retryable=False) from exc
            if exc.code == 403:
                raise DownloadError("Serwer podcastu odmówił pobrania odcinka.", retryable=False) from exc
            raise DownloadError("Nie udało się pobrać odcinka. Spróbuję ponownie.", retryable=True) from exc
        except (urllib.error.URLError, TimeoutError, ConnectionError) as exc:
            raise DownloadError("Problem z połączeniem internetowym. Spróbuję ponownie.", retryable=True) from exc
        if done == 0:
            raise DownloadError("Odcinek jest pusty.", retryable=False)
        return DownloadResult(path, TrackMetadata(title=ref.source_id))


def is_youtube_blocked(message: str) -> bool:
    """Download failures that a newer pytubefix / yt-dlp usually fixes."""
    text = message.lower()
    return any(k in text for k in ("youtube zablokował", "bot", "sign in", "signature", "nsig", "po token", "http error 403"))

