"""The original yt-api endpoints, kept working as they were.

Without a token they only answer requests from this PC (127.0.0.1), as before;
from the home network or Tailscale they need the X-Auth-Token header like /api.
"""
from __future__ import annotations

import os
import re
import shutil
import subprocess
import tempfile
from pathlib import Path

from flask import Blueprint, current_app, jsonify, request
from pytubefix import YouTube

from .urls import normalize_youtube_url  # noqa: F401  (re-exported for main.py / old imports)

legacy = Blueprint("legacy", __name__)

# MP3 files go to <Desktop>/<folder>. Override the base folder with the MUSIC_BASE_DIR env var.
DESKTOP_DIR = Path(os.environ.get("MUSIC_BASE_DIR", Path.home() / "Desktop"))
DEFAULT_MUSIC_FOLDER = "music"


@legacy.before_request
def local_or_token():
    if request.remote_addr in ("127.0.0.1", "::1"):
        return None
    from .api import token_valid

    if token_valid(request.headers.get("X-Auth-Token")):
        return None
    return jsonify({"error": "Unauthorized."}), 401


def safe_name(name):
    """Strip characters Windows doesn't allow in file/folder names."""
    cleaned = re.sub(r'[<>:"/\\|?*\x00-\x1f]', "", name).strip().rstrip(".")
    return cleaned or "audio"


def download_mp3(url, folder=DEFAULT_MUSIC_FOLDER, bitrate="192k"):
    ffmpeg = shutil.which("ffmpeg")
    if not ffmpeg:
        return None, "ffmpeg not found on PATH; it is needed to convert audio to MP3."

    tmp_dir = tempfile.mkdtemp()
    try:
        yt = YouTube(url)
        stream = yt.streams.get_audio_only()
        if not stream:
            return None, "No audio stream available for this video."

        out_dir = DESKTOP_DIR / safe_name(folder)
        out_dir.mkdir(parents=True, exist_ok=True)
        out_file = out_dir / f"{safe_name(yt.title)}.mp3"

        source = stream.download(output_path=tmp_dir)
        result = subprocess.run(
            [ffmpeg, "-y", "-loglevel", "error", "-i", source,
             "-vn", "-codec:a", "libmp3lame", "-b:a", bitrate, str(out_file)],
            capture_output=True, text=True,
        )
        if result.returncode != 0:
            return None, f"ffmpeg failed: {result.stderr.strip()}"
        return str(out_file), None
    except Exception as e:
        return None, str(e)
    finally:
        shutil.rmtree(tmp_dir, ignore_errors=True)


def download_video(url, resolution):
    try:
        yt = YouTube(url)
        stream = yt.streams.filter(progressive=True, file_extension='mp4', resolution=resolution).first()
        if stream:
            out_dir = f"./downloads/{url.split('v=')[1].split('&')[0]}"
            os.makedirs(out_dir, exist_ok=True)
            stream.download(output_path=out_dir)
            return True, None
        return False, "Video with the specified resolution not found."
    except Exception as e:
        return False, str(e)


def get_video_info(url):
    try:
        yt = YouTube(url)
        video_info = {
            "title": yt.title,
            "author": yt.author,
            "length": yt.length,
            "views": yt.views,
            "description": yt.description,
            "publish_date": yt.publish_date,
        }
        return video_info, None
    except Exception as e:
        return None, str(e)


def _url_from_body():
    data = request.get_json(silent=True) or {}
    url = data.get('url')
    if not url:
        return None, data, (jsonify({"error": "Missing 'url' parameter in the request body."}), 400)
    url = normalize_youtube_url(url)
    if not url:
        return None, data, (jsonify({"error": "Invalid YouTube URL."}), 400)
    return url, data, None


@legacy.route('/download/<resolution>', methods=['POST'])
def download_by_resolution(resolution):
    url, _data, err = _url_from_body()
    if err:
        return err
    success, error_message = download_video(url, resolution)
    if success:
        return jsonify({"message": f"Video with resolution {resolution} downloaded successfully."}), 200
    return jsonify({"error": error_message}), 500


@legacy.route('/download_mp3', methods=['POST'])
def download_mp3_route():
    url, data, err = _url_from_body()
    if err:
        return err
    folder = data.get('folder') or DEFAULT_MUSIC_FOLDER
    path, error_message = download_mp3(url, folder)
    if path:
        current_app.logger.info("legacy download_mp3 saved %s", path)
        return jsonify({"message": "MP3 saved.", "file": path}), 200
    return jsonify({"error": error_message}), 500


@legacy.route('/video_info', methods=['POST'])
def video_info():
    url, _data, err = _url_from_body()
    if err:
        return err
    info, error_message = get_video_info(url)
    if info:
        return jsonify(info), 200
    return jsonify({"error": error_message}), 500


@legacy.route('/available_resolutions', methods=['POST'])
def available_resolutions():
    url, _data, err = _url_from_body()
    if err:
        return err
    try:
        yt = YouTube(url)
        progressive = {s.resolution for s in yt.streams.filter(progressive=True, file_extension='mp4') if s.resolution}
        everything = {s.resolution for s in yt.streams.filter(file_extension='mp4') if s.resolution}
        return jsonify({"progressive": sorted(progressive), "all": sorted(everything)}), 200
    except Exception as e:
        return jsonify({"error": str(e)}), 500
