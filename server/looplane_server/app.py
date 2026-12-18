"""Flask application factory, logging and the home-network guard."""
from __future__ import annotations

import ipaddress
import logging
import sys
from dataclasses import dataclass
from logging.handlers import RotatingFileHandler
from pathlib import Path
from typing import Sequence

from flask import Flask, jsonify, request

from .api import api
from .config import Config
from .db import Database
from .downloader import Downloader, PodcastDownloader, PytubefixDownloader, YtDlpDownloader
from .i18n import localized
from .jobs import JobQueue
from .legacy import legacy
from .podcasts import PodcastService
from .search import SearchService
from .streaming import StreamCache
from .tools import ToolsUpdater
from .towers.history import HistoryJobs
from .towers.refresh import TowerRefresher
from .towers.service import TowerService
from .towers.store import TowerStore

log = logging.getLogger("looplane")


@dataclass
class Services:
    config: Config
    db: Database
    queue: JobQueue
    search: SearchService
    podcasts: PodcastService
    tools: ToolsUpdater
    streams: StreamCache | None = None
    towers: TowerService | None = None


def setup_logging(logs_dir: Path) -> None:
    """Rotating log file logs/server.log (5 x 2 MB), plus the console when there is one."""
    root = logging.getLogger()
    if any(getattr(h, "_looplane", False) for h in root.handlers):
        return
    formatter = logging.Formatter("%(asctime)s %(levelname)s %(name)s: %(message)s")
    logs_dir.mkdir(parents=True, exist_ok=True)
    file_handler = RotatingFileHandler(logs_dir / "server.log", maxBytes=2_000_000, backupCount=5, encoding="utf-8")
    file_handler.setFormatter(formatter)
    file_handler._looplane = True  # type: ignore[attr-defined]
    root.addHandler(file_handler)
    if sys.stderr is not None:  # pythonw.exe (autostart) has no console
        console = logging.StreamHandler()
        console.setFormatter(formatter)
        console._looplane = True  # type: ignore[attr-defined]
        root.addHandler(console)
    root.setLevel(logging.INFO)


def is_home_network(address: str | None) -> bool:
    """Loopback, private LAN ranges, link-local and Tailscale (100.64.0.0/10) are allowed; the internet is not."""
    try:
        ip = ipaddress.ip_address((address or "").split("%")[0])
    except ValueError:
        return False
    if isinstance(ip, ipaddress.IPv6Address) and ip.ipv4_mapped:
        ip = ip.ipv4_mapped
    return not ip.is_global


def create_app(
    config: Config | None = None,
    *,
    downloaders: Sequence[Downloader] | None = None,
    search: SearchService | None = None,
    start_workers: bool = False,
    retry_delays: Sequence[float] | None = None,
) -> Flask:
    config = config or Config.load()
    setup_logging(config.logs_dir)
    db = Database(config.db_path)
    queue_kwargs = {"retry_delays": retry_delays} if retry_delays is not None else {}
    queue = JobQueue(
        db, config, downloaders or [PytubefixDownloader(), YtDlpDownloader(), PodcastDownloader()], **queue_kwargs
    )
    tools = ToolsUpdater(config.db_path.parent / "tools_update.json")
    queue.on_tools_trouble = tools.request_soon
    podcasts = PodcastService(db, queue.submit)
    streams = StreamCache(config, lambda ref, workdir: queue._fetch(ref, workdir, lambda *_: None))
    queue.stream_cache = streams
    streams.on_cached = lambda track_id, meta: db.save_online_name(track_id, meta.title, meta.artist)
    for meta_file in streams.dir.glob("*.json") if streams.dir.exists() else []:
        # Tracks cached before names were kept: save theirs before the cache forgets them.
        meta = streams.metadata(meta_file.stem)
        if meta is not None and meta.title:
            db.save_online_name(meta_file.stem, meta.title, meta.artist)
    streams.prune()

    app = Flask(__name__)
    app.json.ensure_ascii = False  # Polish titles stay readable in responses
    # Say the charset explicitly: Windows PowerShell 5.1 otherwise decodes JSON as Latin-1.
    app.json.mimetype = "application/json; charset=utf-8"
    app.extensions["looplane"] = Services(
        config, db, queue, search or SearchService.from_config(config, db), podcasts, tools, streams
    )
    tower_store = TowerStore(db)
    refresher = TowerRefresher(tower_store)
    app.extensions["looplane"].towers = TowerService(
        tower_store, refresher, HistoryJobs(tower_store, refresher.clients),
        lambda: app.extensions["looplane"].search, db,
    )

    @app.before_request
    def home_network_only():
        if not is_home_network(request.remote_addr):
            log.warning("refused request from %s", request.remote_addr)
            return jsonify(localized({"error": "Dostęp tylko z sieci domowej lub Tailscale.", "code": "forbidden"})), 403
        return None

    @app.after_request
    def access_log(response):
        # request.path never includes the query string, so ?token= is not logged.
        # Devices check /api/health every 30 s: only failures of it are worth a line.
        if request.path == "/api/health" and response.status_code < 400:
            return response
        logging.getLogger("looplane.access").info(
            "%s %s %s %s", request.remote_addr, request.method, request.path, response.status_code
        )
        return response

    app.register_blueprint(legacy)
    import looplane_server.towers.routes  # noqa: F401  (adds the tower endpoints to api)

    app.register_blueprint(api)

    if start_workers:
        queue.start()
    return app
