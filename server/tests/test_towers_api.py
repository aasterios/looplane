import pytest

from conftest import FakeProvider, song
from looplane_server.towers.parse import MusicRow, TowerInfo

VID = "_6QjyPHsLns"


def row(position, label, video_id=None, text=None):
    text = text or f"Band - Song {position}"
    url = f"https://youtu.be/{video_id}" if video_id else None
    return MusicRow("current", position, label, text, "Band", f"Song {position}", url, video_id)


@pytest.fixture
def app(make_app):
    app = make_app(providers={"songs": FakeProvider([song("abcabcabcab")]), "videos": FakeProvider()},
                   start_workers=False)
    towers = app.extensions["looplane"].towers
    towers.video_details = lambda ids: []
    info = TowerInfo(acronym="ToH", tower_type="Tower", difficulty_name="Hard", difficulty_num=3.3, floors=10,
                     found_in=["Ring 1"], has_music=True, difficulty_division="Low", creators=["Obren"])
    from looplane_server.towers.games import GroupRef
    towers.store.save_tower("etoh", 42, "Tower of Hecc", info, None, [GroupRef("Ring 1", "ring", (0, 1, "Ring 1"))],
                            [row(1, "Floor 1", VID), row(2, "Floor 2"), row(3, "Floor 3", "deaddeaddea")], 99)
    towers.store.save_tower("tea", 7, "Tower of Hecc Too", info, None, [],
                            [row(1, "Floor 4", VID)], 5)
    return app


@pytest.fixture
def client(app):
    return app.test_client()


def test_games_list_has_both_games_and_counts(client, auth):
    games = {g["id"]: g for g in client.get("/api/towers/games", headers=auth).get_json()["games"]}
    assert set(games) == {"etoh", "tea"}
    assert games["etoh"]["tower_count"] == 1


def test_game_groups(client, auth):
    body = client.get("/api/towers/games/etoh", headers=auth).get_json()
    assert body["groups"][0]["name"] == "Ring 1" and body["groups"][0]["towers"][0]["title"] == "Tower of Hecc"
    assert client.get("/api/towers/games/nope", headers=auth).status_code == 404


def test_tower_rows_are_search_hits(client, auth):
    body = client.get("/api/towers/etoh:42", headers=auth).get_json()
    first = body["rows"][0]
    assert first["track_id"] == "yt__6QjyPHsLns" and first["match"] == "wiki" and first["label"] == "Floor 1"
    assert first["url"] == f"https://www.youtube.com/watch?v={VID}" and first["in_library"] is False
    assert body["rows"][1]["match"] == "none" and body["rows"][1]["track_id"] == ""
    assert body["creators"] == ["Obren"] and body["difficulty_division"] == "Low"


def test_dead_video_is_marked(app, client, auth):
    app.extensions["looplane"].towers.store.save_videos(
        [{"video_id": "deaddeaddea", "title": None, "artist": None, "duration_s": None, "playable": False}])
    rows = client.get("/api/towers/etoh:42", headers=auth).get_json()["rows"]
    assert rows[2]["match"] == "dead"


def test_resolve_dead_row_is_replaced(app, client, auth):
    app.extensions["looplane"].towers.store.save_videos(
        [{"video_id": "deaddeaddea", "title": None, "artist": None, "duration_s": None, "playable": False}])
    resp = client.post("/api/towers/etoh:42/rows/resolve", headers=auth, json={"section": "current", "position": 3})
    assert resp.get_json()["match"] == "replaced"


def test_resolve_nothing_found_404(app, client, auth):
    app.extensions["looplane"].search.providers["songs"].results = []
    resp = client.post("/api/towers/etoh:42/rows/resolve", headers=auth, json={"section": "current", "position": 2})
    assert resp.status_code == 404 and resp.get_json()["error"] == "Could not find this song."


def test_by_track_finds_every_floor(client, auth):
    places = client.get(f"/api/towers/by-track/yt_{VID}", headers=auth).get_json()["places"]
    assert {(p["game"], p["tower_title"], p["label"]) for p in places} == {
        ("etoh", "Tower of Hecc", "Floor 1"), ("tea", "Tower of Hecc Too", "Floor 4")}


def test_by_track_also_matches_a_different_upload_by_artist_and_title(app, client, auth):
    app.extensions["looplane"].db.upsert_track({"id": "yt_zzzzzzzzzzz", "source": "yt", "source_id": "zzzzzzzzzzz",
                                             "source_url": "u", "title": "Song 2", "artist": "Band"})
    places = client.get("/api/towers/by-track/yt_zzzzzzzzzzz", headers=auth).get_json()["places"]
    assert [(p["tower_title"], p["label"]) for p in places] == [("Tower of Hecc", "Floor 2")]


def test_by_track_lists_a_floor_once(app, client, auth):
    app.extensions["looplane"].db.upsert_track({"id": f"yt_{VID}", "source": "yt", "source_id": VID,
                                             "source_url": "u", "title": "Song 1", "artist": "Band"})
    places = client.get(f"/api/towers/by-track/yt_{VID}", headers=auth).get_json()["places"]
    assert sorted((p["tower_title"], p["label"]) for p in places) == [
        ("Tower of Hecc", "Floor 1"), ("Tower of Hecc Too", "Floor 4")]


def test_search(client, auth):
    body = client.get("/api/towers/search?q=hecc", headers=auth).get_json()
    assert {t["title"] for t in body["towers"]} == {"Tower of Hecc", "Tower of Hecc Too"}
    body = client.get("/api/towers/search?q=song 2", headers=auth).get_json()
    assert body["music"][0]["rows"][0]["label"] == "Floor 2" and body["music"][0]["rows"][0]["match"] == "none"


def test_search_requires_query(client, auth):
    assert client.get("/api/towers/search?q=", headers=auth).status_code == 400


def test_unknown_tower_404(client, auth):
    resp = client.get("/api/towers/etoh:1", headers=auth)
    assert resp.status_code == 404 and resp.get_json()["error"] == "No such tower."


def test_endpoints_need_token(client):
    assert client.get("/api/towers/games").status_code == 401


def test_games_on_empty_db_report_error(app, client, auth):
    app.extensions["looplane"].towers.store.set_refreshed("tea", None, "The wiki is not responding. Showing the last copy.")
    games = {g["id"]: g for g in client.get("/api/towers/games", headers=auth).get_json()["games"]}
    assert games["tea"]["last_error"].startswith("The wiki is not responding")


def test_refresh_fresh_game_says_so(app, client, auth):
    from looplane_server.db import now_ms
    app.extensions["looplane"].towers.store.set_refreshed("etoh", now_ms(), None)
    body = client.post("/api/towers/games/etoh/refresh", headers=auth).get_json()
    assert body["status"] == "fresh"


def test_history_starts_job(app, client, auth):
    class Wiki:
        def revisions(self, title, on_page=None):
            return [(99, 1000, "{{Header|Music}}\n{|\n|-\n!Floor 1\n|[https://youtu.be/" + VID + " A - B]\n|}\n")]

    towers = app.extensions["looplane"].towers
    towers.history.clients["etoh"] = Wiki()
    assert client.post("/api/towers/etoh:42/history", headers=auth).get_json()["status"] == "running"
    towers.history.wait("etoh:42")
    body = client.get("/api/towers/etoh:42/history", headers=auth).get_json()
    assert body["status"] == "ready" and body["timeline"][0]["label"] == "Floor 1"


def test_missing_video_details_are_fetched_in_background(app, client, auth):
    towers = app.extensions["looplane"].towers
    asked = []
    towers.video_details = lambda ids: asked.extend(ids) or [
        {"video_id": VID, "title": "Real", "artist": "Real Artist", "duration_s": 120, "playable": True}]
    client.get("/api/towers/etoh:42", headers=auth)
    towers.wait_videos()
    assert set(asked) == {VID, "deaddeaddea"}
    first = client.get("/api/towers/etoh:42", headers=auth).get_json()["rows"][0]
    assert (first["title"], first["artist"], first["duration_s"]) == ("Real", "Real Artist", 120)


def test_find_song_only_suggests_until_confirmed(client, auth):
    resp = client.post("/api/towers/etoh:42/rows/resolve", headers=auth, json={"section": "current", "position": 2})
    assert resp.status_code == 200 and resp.get_json()["track_id"] == "yt_abcabcabcab"
    rows = client.get("/api/towers/etoh:42", headers=auth).get_json()["rows"]
    assert rows[1]["match"] == "none"  # nothing saved yet
    hit = resp.get_json()
    saved = client.post("/api/towers/etoh:42/rows/resolution", headers=auth,
                        json={"section": "current", "position": 2, "video_id": hit["source_id"],
                              "title": hit["title"], "artist": hit["artist"], "match": hit["match"]})
    assert saved.status_code == 200 and saved.get_json()["match"] == "search"
    rows = client.get("/api/towers/etoh:42", headers=auth).get_json()["rows"]
    assert rows[1]["track_id"] == "yt_abcabcabcab" and rows[1]["match"] == "search"


def test_find_song_skips_placeholder_texts(app, client, auth):
    from looplane_server.towers.games import GroupRef
    from looplane_server.towers.parse import MusicRow
    towers = app.extensions["looplane"].towers
    info = TowerInfo(acronym=None, tower_type=None, difficulty_name=None, difficulty_num=None, floors=1)
    towers.store.save_tower("etoh", 50, "Q", info, None, [], [MusicRow("current", 1, "Floor 1", "?", None, "?", None, None)], 1)
    resp = client.post("/api/towers/etoh:50/rows/resolve", headers=auth, json={"section": "current", "position": 1})
    assert resp.status_code == 404


def test_find_song_works_for_sections_with_a_slash(app, client, auth):
    from looplane_server.towers.parse import MusicRow
    towers = app.extensions["looplane"].towers
    info = TowerInfo(acronym=None, tower_type=None, difficulty_name=None, difficulty_num=None, floors=1)
    towers.store.save_tower("etoh", 51, "S", info, None, [],
                            [MusicRow("old version/pre-revamp", 1, "Floor 1", "Band - Song", "Band", "Song", None, None)], 1)
    resp = client.post("/api/towers/etoh:51/rows/resolve", headers=auth,
                       json={"section": "old version/pre-revamp", "position": 1})
    assert resp.status_code == 200


def test_sweep_fetches_details_of_every_linked_video_once(app):
    towers = app.extensions["looplane"].towers
    towers.store.save_videos([{"video_id": VID, "title": "Known", "artist": None, "duration_s": 60, "playable": True}])
    asked = []
    towers.video_details = lambda ids: asked.extend(ids) or [
        {"video_id": v, "title": "T", "artist": "A", "duration_s": 99, "playable": True} for v in ids]
    towers.fill_all_videos(pause_s=0)
    assert asked == ["deaddeaddea"]  # VID was known already, and it is linked twice but asked once
    towers.fill_all_videos(pause_s=0)
    assert asked == ["deaddeaddea"]


def test_sweep_survives_a_failing_batch(app):
    towers = app.extensions["looplane"].towers

    def boom(ids):
        raise RuntimeError("YouTube Music is down")

    towers.video_details = boom
    towers.fill_all_videos(pause_s=0)  # must not raise


def test_song_found_for_a_floor_shows_its_length(app, client, auth):
    towers = app.extensions["looplane"].towers
    towers.store.save_resolution("etoh:42", "current", 2, video_id="abcabcabcab", title="Found", artist="X",
                                 reason="search")
    towers.store.save_videos([{"video_id": "abcabcabcab", "title": "Found", "artist": "X", "duration_s": 77,
                               "playable": True}])
    rows = client.get("/api/towers/etoh:42", headers=auth).get_json()["rows"]
    assert rows[1]["duration_s"] == 77


def test_api_tower_summary_has_colours_and_featured(client, auth):
    tower = client.get("/api/towers/games/etoh", headers=auth).get_json()["groups"][0]["towers"][0]
    assert "floor_colours" in tower and tower["featured"] is False
    detail = client.get(f"/api/towers/{tower['id']}", headers=auth).get_json()
    assert "floor_colours" in detail and "featured" in detail
