import os
import shutil
import subprocess
import sys
import tempfile
import time
from pathlib import Path

import pytest

# `import main` builds the app at import time: point it at a throwaway folder,
# never at the real Desktop\music.
os.environ["LOOPLANE_DATA_DIR"] = tempfile.mkdtemp(prefix="looplane-test-")
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from looplane_server.app import create_app  # noqa: E402
from looplane_server.config import Config  # noqa: E402
from looplane_server.downloader import DownloadError, DownloadResult  # noqa: E402
from looplane_server.media import TrackMetadata  # noqa: E402
from looplane_server.search import SearchResult, SearchService  # noqa: E402

needs_ffmpeg = pytest.mark.skipif(shutil.which("ffmpeg") is None, reason="ffmpeg not installed")


def make_tone(path: Path, seconds: float = 1.0, codec: str = "aac") -> Path:
    """A short sine wave, standing in for a downloaded YouTube audio stream."""
    subprocess.run(
        ["ffmpeg", "-hide_banner", "-loglevel", "error", "-y", "-f", "lavfi",
         "-i", f"sine=frequency=440:duration={seconds}", "-c:a", codec, str(path)],
        check=True,
    )
    return path


class FakeDownloader:
    """Produces a 1 s tone instead of talking to YouTube. Can fail the first N attempts."""

    name = "fake"

    def __init__(self, fail_times=0, error=None, delay=0.0):
        self.fail_times = fail_times
        self.error = error or DownloadError("Problem z połączeniem internetowym. Spróbuję ponownie.")
        self.delay = delay
        self.calls = 0

    def supports(self, ref):
        return ref.source == "yt"

    def fetch(self, ref, workdir, progress):
        self.calls += 1
        if self.delay:
            time.sleep(self.delay)
        if self.calls <= self.fail_times:
            raise self.error
        progress(0.5)
        audio = make_tone(Path(workdir) / "source.m4a")
        progress(1.0)
        return DownloadResult(audio, TrackMetadata(title=f"Title {ref.source_id}", artist="Artist",
                                                   duration_s=1, thumbnail_url=None))


class FakeProvider:
    def __init__(self, results=None, exc=None, radio_results=None):
        self.name = "fake"
        self.results = results or []
        self.exc = exc
        self.radio_results = radio_results or []
        self.radio_seeds = []

    def radio(self, video_id, limit):
        if self.exc:
            raise self.exc
        self.radio_seeds.append(video_id)
        return self.radio_results[:limit]

    def search(self, query, limit):
        if self.exc:
            raise self.exc
        return self.results[:limit]


def song(video_id, title="Song"):
    return SearchResult("yt", video_id, f"https://www.youtube.com/watch?v={video_id}", title, "Artist",
                        "Album", 200, None, "song")


@pytest.fixture
def config(tmp_path):
    cfg = Config.load(tmp_path / "music")
    cfg.settings.covers = False
    cfg.settings.loudnorm = False
    return cfg


@pytest.fixture
def make_app(config):
    apps = []

    def factory(downloader=None, providers=None, retry_delays=(0,), start_workers=True):
        app = create_app(
            config,
            downloaders=[downloader or FakeDownloader()],
            start_workers=start_workers,
            retry_delays=retry_delays,
        )
        svc = app.extensions["looplane"]
        svc.search = SearchService(svc.db, providers or {"songs": FakeProvider(), "videos": FakeProvider()})
        app.config["TESTING"] = True
        apps.append(app)
        return app

    yield factory
    for app in apps:
        app.extensions["looplane"].queue.stop()


@pytest.fixture
def auth(config):
    return {"X-Auth-Token": config.settings.token}


def wait_for_job(client, job_id, auth, timeout=30):
    deadline = time.time() + timeout
    while time.time() < deadline:
        job = client.get(f"/api/jobs/{job_id}", headers=auth).get_json()
        if job["status"] in ("done", "error"):
            return job
        time.sleep(0.05)
    raise AssertionError(f"job {job_id} did not finish: {job}")
