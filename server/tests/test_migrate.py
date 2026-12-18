from pathlib import Path

from conftest import make_tone, needs_ffmpeg
from looplane_server.db import Database
from looplane_server.migrate_legacy import Candidate, choose, plan_migration
from looplane_server.urls import SourceRef


def test_choose_takes_first_result_when_title_and_length_fit():
    cands = [Candidate("orig0000000", "Me at the zoo", 19), Candidate("copy0000000", "Me at the zoo", 19)]
    status, cand, _ = choose("Me at the zoo", 19.1, cands)
    assert status == "match" and cand.video_id == "orig0000000"


def test_choose_uses_safe_name_of_title():
    status, cand, _ = choose("ACDC Back in Black", 255, [Candidate("a" * 11, 'AC/DC: "Back in Black"', 255)])
    assert status == "match"


def test_choose_rejects_wrong_length_and_flags_ambiguity():
    assert choose("Song", 200, [Candidate("a" * 11, "Song", 320)])[0] == "not_found"
    cands = [Candidate("x" * 11, "Other", 200), Candidate("a" * 11, "Song", 200), Candidate("b" * 11, "Song", 201)]
    assert choose("Song", 200, cands)[0] == "ambiguous"
    status, cand, _ = choose("Song", 200, [Candidate("x" * 11, "Other", 200), Candidate("a" * 11, "Song", 200)])
    assert status == "match" and cand.video_id == "a" * 11


@needs_ffmpeg
def test_plan_marks_existing_and_assigned(config):
    db = Database(config.db_path)
    make_tone(config.data_dir / "Known.mp3", 2, codec="libmp3lame")
    make_tone(config.data_dir / "Mine.mp3", 2, codec="libmp3lame")
    make_tone(config.data_dir / "Mystery.mp3", 2, codec="libmp3lame")
    db.upsert_track({"id": "yt_kkkkkkkkkkk", "source": "yt", "source_id": "kkkkkkkkkkk", "source_url": "u",
                     "title": "Known", "file_path": "tracks/yt_kkkkkkkkkkk.mp3"})

    def resolver(title):
        return {"Known": [Candidate("kkkkkkkkkkk", "Known", 2)], "Mystery": []}.get(title, [])

    assigned = {"Mine.mp3": SourceRef("yt", "mmmmmmmmmmm", "https://www.youtube.com/watch?v=mmmmmmmmmmm")}
    plans = {Path(p.file).name: p for p in plan_migration(config, db, resolver, assigned)}
    assert plans["Known.mp3"].status == "exists"
    assert plans["Mine.mp3"].status == "assigned"
    assert plans["Mystery.mp3"].status == "not_found"
