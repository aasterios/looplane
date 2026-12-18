"""M4A without re-encoding, loudness gain for players, and the old MP3s."""
import sqlite3
import subprocess

import pytest
from mutagen.id3 import ID3

from conftest import needs_ffmpeg, wait_for_job
from looplane_server.db import SCHEMA_VERSION, Database, track_public
from looplane_server.library import measure_missing_gains, store_track
from looplane_server.media import TrackMetadata, audio_codec, file_sha256, measure_gain, prepare_audio
from looplane_server.urls import SourceRef

pytestmark = needs_ffmpeg

YT_TONE_ID = "jNQXAC9IVRw"

REF = SourceRef("yt", YT_TONE_ID, f"https://www.youtube.com/watch?v={YT_TONE_ID}")


def tone(path, *, volume=1.0, seconds=3.0, codec="aac"):
    subprocess.run(
        ["ffmpeg", "-hide_banner", "-loglevel", "error", "-y", "-f", "lavfi",
         "-i", f"sine=frequency=440:duration={seconds}", "-af", f"volume={volume}", "-c:a", codec, str(path)],
        check=True,
    )
    return path


def audio_packets(path):
    """The encoded audio frames, to tell a copy from a re-encode."""
    return subprocess.run(
        ["ffmpeg", "-hide_banner", "-loglevel", "error", "-i", str(path), "-map", "0:a:0", "-c", "copy",
         "-f", "data", "-"],
        check=True, capture_output=True,
    ).stdout


def test_aac_is_copied_into_m4a(tmp_path):
    src = tone(tmp_path / "source.m4a")
    out = prepare_audio(src, tmp_path)
    assert out.name == "out.m4a" and audio_codec(out) == "aac"
    assert audio_packets(out) == audio_packets(src)


def test_mp3_stays_mp3(tmp_path):
    src = tone(tmp_path / "source.mp3", codec="libmp3lame")
    out = prepare_audio(src, tmp_path)
    assert out.name == "out.mp3" and audio_codec(out) == "mp3"
    assert audio_packets(out) == audio_packets(src)


def test_opus_is_encoded_to_aac(tmp_path):
    src = tone(tmp_path / "source.webm", codec="libopus")
    assert audio_codec(src) is None
    out = prepare_audio(src, tmp_path)
    assert out.name == "out.m4a" and audio_codec(out) == "aac"


def test_gain_turns_loud_tracks_down_more(tmp_path):
    loud = measure_gain(tone(tmp_path / "loud.m4a", volume=1.0))
    quiet = measure_gain(tone(tmp_path / "quiet.m4a", volume=0.25))
    assert loud is not None and quiet is not None
    assert quiet - loud == pytest.approx(12.0, abs=0.5)  # a quarter of the amplitude is 12 dB


def test_silence_has_no_gain(tmp_path):
    assert measure_gain(tone(tmp_path / "silent.m4a", volume=0.0)) is None


def test_download_in_mp3_mode_like_before(make_app, auth, config):
    config.settings.audio_format = "mp3"
    client = make_app().test_client()
    job = client.post("/api/tracks", json={"url": f"https://youtu.be/{YT_TONE_ID}"}, headers=auth).get_json()["job"]
    assert wait_for_job(client, job["id"], auth)["status"] == "done"
    track = client.get(f"/api/tracks/yt_{YT_TONE_ID}", headers=auth).get_json()
    assert track["format"] == "mp3" and (config.tracks_dir / f"yt_{YT_TONE_ID}.mp3").exists()
    file = client.get(f"/api/tracks/yt_{YT_TONE_ID}/file", headers=auth)
    assert file.mimetype == "audio/mpeg"


def test_downloading_again_in_another_format_removes_the_old_file(config, tmp_path):
    db = Database(config.db_path)
    meta = TrackMetadata(title="Tone")
    store_track(config, db, REF, tone(tmp_path / "a.mp3", codec="libmp3lame"), meta, None)
    assert (config.tracks_dir / f"{REF.track_id}.mp3").exists()
    row = store_track(config, db, REF, tone(tmp_path / "b.m4a"), meta, None, gain_db=-3.5)
    assert not (config.tracks_dir / f"{REF.track_id}.mp3").exists()
    assert row["file_path"] == f"tracks/{REF.track_id}.m4a"
    assert track_public(row)["gain_db"] == -3.5 and track_public(row)["format"] == "m4a"


def test_old_mp3s_get_a_gain_and_stay_untouched(config, tmp_path):
    db = Database(config.db_path)
    row = store_track(config, db, REF, tone(tmp_path / "old.mp3", codec="libmp3lame"), TrackMetadata("Old"), None)
    path = config.tracks_dir / f"{REF.track_id}.mp3"
    before = file_sha256(path)
    assert [r["id"] for r in db.tracks_without_gain()] == [REF.track_id]

    assert measure_missing_gains(config, db) == 1
    after = db.get_track(REF.track_id)
    assert after["gain_db"] is not None and after["seq"] > row["seq"]
    assert file_sha256(path) == before and after["sha256"] == row["sha256"]
    assert ID3(path)["TIT2"].text == ["Old"]
    assert db.tracks_without_gain() == [] and measure_missing_gains(config, db) == 0


def test_gain_is_not_written_over_a_newer_file(config, tmp_path):
    db = Database(config.db_path)
    store_track(config, db, REF, tone(tmp_path / "x.m4a"), TrackMetadata("X"), None)
    assert db.set_track_gain(REF.track_id, "tracks/other.mp3", -2.0) is False
    assert db.get_track(REF.track_id)["gain_db"] is None


def test_libraries_from_version_1_get_the_gain_column(tmp_path):
    path = tmp_path / "library.db"
    conn = sqlite3.connect(path)
    conn.executescript("""
        CREATE TABLE tracks (
            id TEXT PRIMARY KEY, source TEXT NOT NULL, source_id TEXT NOT NULL, source_url TEXT NOT NULL,
            title TEXT NOT NULL, artist TEXT, album TEXT, duration_s INTEGER, file_path TEXT,
            size_bytes INTEGER, sha256 TEXT, has_cover INTEGER NOT NULL DEFAULT 0,
            added_at INTEGER NOT NULL, updated_at INTEGER NOT NULL, deleted INTEGER NOT NULL DEFAULT 0,
            seq INTEGER NOT NULL, UNIQUE (source, source_id));
        INSERT INTO tracks VALUES ('yt_a', 'yt', 'a', 'u', 'Old', NULL, NULL, 3, 'tracks/yt_a.mp3',
                                   10, 'h', 0, 1, 1, 0, 1);
    """)
    conn.commit()
    conn.close()

    db = Database(path)
    row = db.get_track("yt_a")
    assert row["gain_db"] is None and track_public(row)["format"] == "mp3"
    assert db.conn().execute("PRAGMA user_version").fetchone()[0] == SCHEMA_VERSION
