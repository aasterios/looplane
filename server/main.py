"""Looplane home server.

    venv\\Scripts\\python main.py          production server (waitress), settings from Desktop\\music\\config.json
    venv\\Scripts\\python main.py --dev    Flask development server with debug pages (localhost only)
"""
import argparse
import logging
import threading

from looplane_server.app import create_app
from looplane_server.backup import BackupScheduler
from looplane_server.inbox import InboxWatcher
from looplane_server.library import measure_missing_gains
# Re-exported so code written against the original yt-api main.py keeps working.
from looplane_server.legacy import download_mp3, get_video_info, normalize_youtube_url, safe_name  # noqa: F401

app = create_app()


def main() -> None:
    parser = argparse.ArgumentParser(description="Looplane home server")
    parser.add_argument("--dev", action="store_true", help="run the Flask debug server on 127.0.0.1")
    parser.add_argument("--port", type=int, help="override the port from config.json")
    parser.add_argument("--host", help="override the listen address from config.json (e.g. 127.0.0.1)")
    args = parser.parse_args()

    services = app.extensions["looplane"]
    settings = services.config.settings
    port = args.port or settings.port
    host = args.host or settings.host
    log = logging.getLogger("looplane")
    log.info("data folder: %s", services.config.data_dir)
    services.queue.start()
    if settings.loudnorm:  # tracks from before M4A: measure their loudness once, files untouched
        threading.Thread(target=measure_missing_gains, args=(services.config, services.db),
                         name="looplane-loudness", daemon=True).start()
    if not args.dev:
        services.podcasts.start()  # checks feeds every hour
        services.tools.start()  # updates yt-dlp / pytubefix weekly, or sooner when YouTube blocks
        BackupScheduler(services.config.db_path, services.config.backups_dir).start()  # daily copy of library.db
        InboxWatcher(services.config, services.db).start()  # imports files dropped into Desktop\music\do-dodania
        services.towers.refresher.start()  # copies tower music from the EToH, TEA and CSCD wikis weekly
        services.towers.start_video_sweep()  # lengths of all tower songs, once, in the background

    if args.dev:
        app.run(host="127.0.0.1", port=port, debug=True, use_reloader=False)
        return

    from waitress import serve

    log.info("listening on %s:%s", host, port)
    serve(app, host=host, port=port, threads=12, ident="looplane", channel_timeout=300)


if __name__ == "__main__":
    main()
