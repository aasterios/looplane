import threading

from looplane_server.db import Database
from looplane_server.towers.games import GAMES
from looplane_server.towers.history import HistoryJobs, build_timeline
from looplane_server.towers.parse import TowerInfo
from looplane_server.towers.store import TowerStore

H = 3600 * 1000
DAY = 24 * H


def page(*floors):
    rows = "".join(f"|-\n!Floor {i}\n|[https://youtu.be/{vid} Artist - {vid}]\n" for i, vid in enumerate(floors, 1))
    return "{{Header|Music}}\n{|\n|-\n!Floor\n!Music\n" + rows + "|}\n"


def spans(timeline, label="Floor 1"):
    entry = next(e for e in timeline if e["label"] == label)
    return [(s["video_id"], s["from"], s["to"]) for s in entry["spans"]]


A, B, X = "aaaaaaaaaaa", "bbbbbbbbbbb", "xxxxxxxxxxx"


def test_single_swap_gives_two_spans():
    t1, t2 = 1000, 1000 + 365 * DAY
    timeline = build_timeline([(1, t1, page(A)), (2, t2, page(B))], now_ms=t2 + DAY)
    assert spans(timeline) == [(B, t2, None), (A, t1, t2)]


def test_vandalism_reverted_within_24h_is_dropped():
    t = 1000
    timeline = build_timeline([(1, t, page(A)), (2, t + H, page(X)), (3, t + 2 * H, page(A))], now_ms=t + 10 * DAY)
    assert spans(timeline) == [(A, t, None)]


def test_change_kept_longer_than_24h_stays():
    t = 1000
    timeline = build_timeline([(1, t, page(A)), (2, t + H, page(X)), (3, t + 3 * DAY, page(A))], now_ms=t + 10 * DAY)
    assert spans(timeline) == [(A, t + 3 * DAY, None), (X, t + H, t + 3 * DAY), (A, t, t + H)]


def test_label_disappearing_closes_its_span():
    t = 1000
    timeline = build_timeline([(1, t, page(A, B)), (2, t + 5 * DAY, page(A))], now_ms=t + 10 * DAY)
    assert spans(timeline, "Floor 2") == [(B, t, t + 5 * DAY)]
    assert spans(timeline, "Floor 1") == [(A, t, None)]


class Wiki:
    def __init__(self):
        self.calls = 0

    def revisions(self, title, on_page=None):
        self.calls += 1
        return [(7, 1000, page(A))]


def test_job_reuses_cached_history_for_same_lastrevid(tmp_path):
    store = TowerStore(Database(tmp_path / "lib.db"))
    store.ensure_games(GAMES.values())
    info = TowerInfo(acronym="ToA", tower_type="Tower", difficulty_name=None, difficulty_num=None, floors=1)
    store.save_tower("etoh", 1, "Tower of A", info, None, [], [], 7)
    wiki = Wiki()
    jobs = HistoryJobs(store, {"etoh": wiki})
    assert jobs.start("etoh:1")["status"] == "running"
    jobs.wait("etoh:1")
    assert jobs.status("etoh:1")["status"] == "ready"
    again = jobs.start("etoh:1")
    assert again["status"] == "ready" and again["timeline"][0]["label"] == "Floor 1"
    assert wiki.calls == 1


def test_job_failure_reports_message(tmp_path):
    from looplane_server.towers.wiki import WikiError

    class Down:
        def revisions(self, title, on_page=None):
            raise WikiError("down")

    store = TowerStore(Database(tmp_path / "lib.db"))
    store.ensure_games(GAMES.values())
    info = TowerInfo(acronym=None, tower_type=None, difficulty_name=None, difficulty_num=None, floors=None)
    store.save_tower("etoh", 1, "T", info, None, [], [], 7)
    jobs = HistoryJobs(store, {"etoh": Down()})
    jobs.start("etoh:1")
    jobs.wait("etoh:1")
    assert jobs.status("etoh:1") == {"status": "failed",
                                     "message": "Could not load the history from the wiki. Try again later."}
