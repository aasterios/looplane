import pytest

from looplane_server.db import Database
from looplane_server.towers.games import GAMES, GameSpec, GroupRef
from looplane_server.towers.parse import MusicRow, TowerInfo
from looplane_server.towers.store import TowerStore


@pytest.fixture
def store(tmp_path):
    s = TowerStore(Database(tmp_path / "lib.db"))
    s.ensure_games(GAMES.values())
    return s


def info(**kw):
    base = dict(acronym="ToH", tower_type="Tower", difficulty_name="Hard", difficulty_num=3.3, floors=10,
                found_in=["Ring 1"], has_music=True, difficulty_division="Low", creators=["Obren", "Someone"])
    base.update(kw)
    return TowerInfo(**base)


def row(position, label, text, video_id=None, section="current"):
    artist, _, title = text.partition(" - ")
    return MusicRow(section, position, label, text, artist or None, title or text,
                    f"https://youtu.be/{video_id}" if video_id else None, video_id)


RING1 = GroupRef("Ring 1", "ring", (0, 1, "Ring 1"))
RING0 = GroupRef("Ring 0", "ring", (0, 0, "Ring 0"))
LEGACY = GroupRef("Removed / Legacy", "legacy", (9, 0, "Removed / Legacy"))


def test_save_and_read_tower_round_trip(store):
    store.save_tower("etoh", 123, "Tower of Hecc", info(), None, [RING1],
                     [row(0, "Floor 1", "Eva Twin - Main Theme", "abc")], lastrevid=7)
    tower = store.tower("etoh:123")
    assert tower["title"] == "Tower of Hecc" and tower["acronym"] == "ToH" and tower["game"] == "etoh"
    assert tower["groups"] == ["Ring 1"]
    assert tower["difficulty_division"] == "Low" and tower["creators"] == ["Obren", "Someone"]
    assert tower["rows"][0]["label"] == "Floor 1" and tower["rows"][0]["video_id"] == "abc"
    assert store.known_revisions("etoh") == {123: 7}


def test_save_tower_replaces_old_rows(store):
    store.save_tower("etoh", 1, "T", info(), None, [RING1], [row(i, f"Floor {i}", f"A - {i}") for i in range(10)], 1)
    store.save_tower("etoh", 1, "T", info(), None, [RING1], [row(i, f"Floor {i}", f"A - {i}") for i in range(8)], 2)
    assert len(store.tower("etoh:1")["rows"]) == 8


def test_game_groups_order_and_counts(store):
    store.save_tower("etoh", 1, "B Tower", info(), None, [RING1, LEGACY], [], 1)
    store.save_tower("etoh", 2, "A Tower", info(), None, [RING0], [], 1)
    groups = store.game_groups("etoh")
    assert [g["name"] for g in groups] == ["Ring 0", "Ring 1", "Removed / Legacy"]
    assert groups[1]["towers"][0]["title"] == "B Tower"
    counts = {g["id"]: g["tower_count"] for g in store.games()}
    assert counts == {"etoh": 2, "tea": 0}


def test_search_folds_case_and_diacritics(store):
    store.save_tower("etoh", 1, "Tower of Łąka", info(), None, [RING1],
                     [row(0, "Floor 3", "Lena Raine - Resurrections (Celeste)", "x1")], 1)
    found = store.search("celeste")
    assert found["music"][0]["tower"]["title"] == "Tower of Łąka"
    assert found["music"][0]["rows"][0]["label"] == "Floor 3"
    assert [t["id"] for t in store.search("ŁĄKA")["towers"]] == [t["id"] for t in store.search("laka")["towers"]] == ["etoh:1"]


def test_by_video_lists_every_floor_and_section(store):
    store.save_tower("etoh", 1, "T", info(), None, [RING1],
                     [row(0, "Floor 2", "A - B", "vid"), row(0, "Floor 5", "A - B", "vid", section="previously")], 1)
    places = store.by_video("vid")
    assert sorted((p["label"], p["section"]) for p in places) == [("Floor 2", "current"), ("Floor 5", "previously")]
    assert places[0]["game"] == "etoh" and places[0]["tower_title"] == "T"


def test_by_key_matches_folded_artist_and_title(store):
    store.save_tower("etoh", 1, "T", info(), None, [RING1], [row(0, "Floor 1", "Żółć - Łąka")], 1)
    assert store.by_key("zolc laka")[0]["label"] == "Floor 1"


def test_mark_removed_keeps_the_tower(store):
    store.save_tower("etoh", 1, "T", info(), None, [RING1], [], 1)
    store.mark_removed("etoh", {1})
    assert store.tower("etoh:1")["removed_from_wiki"] is True


def test_resolution_videos_and_history(store):
    store.save_tower("etoh", 1, "T", info(), None, [RING1], [row(0, "Break Area", "A - B")], 1)
    store.save_resolution("etoh:1", "current", 0, video_id="res", title="B", artist="A", reason="search")
    assert store.resolution("etoh:1", "current", 0)["video_id"] == "res"
    store.save_videos([{"video_id": "res", "title": "B!", "artist": "A", "duration_s": 120, "playable": True}])
    assert store.videos_missing(["res", "new"]) == ["new"]
    store.save_history("etoh:1", 1, [{"label": "Floor 1", "spans": []}])
    assert store.history("etoh:1")["lastrevid"] == 1


def test_refreshed_and_error(store):
    store.set_refreshed("tea", 1000, "The wiki is not responding")
    game = next(g for g in store.games() if g["id"] == "tea")
    assert (game["refreshed_at"], game["last_error"], game["name"]) == (1000, "The wiki is not responding", "TEA")


def test_schema_version_is_4(tmp_path):
    assert Database(tmp_path / "x.db").conn().execute("PRAGMA user_version").fetchone()[0] == 4


def test_towers_in_a_group_go_from_easiest_to_hardest(store):
    store.save_tower("etoh", 1, "A Hardest", info(difficulty_name="Terrifying", difficulty_num=11.99), None, [RING1], [], 1)
    store.save_tower("etoh", 2, "B Easy", info(difficulty_name="Easy", difficulty_num=1.5), None, [RING1], [], 1)
    store.save_tower("etoh", 3, "C Mid Insane", info(difficulty_name="Insane", difficulty_num=None,
                                                    difficulty_division="Mid"), None, [RING1], [], 1)
    store.save_tower("etoh", 4, "D Unknown", info(difficulty_name=None, difficulty_num=None,
                                                  difficulty_division=None), None, [RING1], [], 1)
    store.save_tower("etoh", 5, "E Insane", info(difficulty_name="Insane", difficulty_num=8.10), None, [RING1], [], 1)
    titles = [t["title"] for t in store.game_groups("etoh")[0]["towers"]]
    assert titles == ["B Easy", "E Insane", "C Mid Insane", "A Hardest", "D Unknown"]


def test_resolution_is_dropped_when_its_row_changes(store):
    store.save_tower("etoh", 1, "T", info(), None, [RING1], [row(1, "Floor 1", "A - One"), row(2, "Floor 2", "B - Two")], 1)
    store.save_resolution("etoh:1", "current", 1, video_id="x1", title="One", artist="A", reason="search")
    store.save_resolution("etoh:1", "current", 2, video_id="x2", title="Two", artist="B", reason="search")
    # a floor was added at the top: every song moved down one position
    store.save_tower("etoh", 1, "T", info(), None, [RING1],
                     [row(1, "Floor 1", "New - Song"), row(2, "Floor 2", "A - One"), row(3, "Floor 3", "B - Two")], 2)
    assert store.resolution("etoh:1", "current", 1) is None
    assert store.resolution("etoh:1", "current", 2) is None


def test_search_treats_percent_and_underscore_literally(store):
    store.save_tower("etoh", 1, "Tower of Hecc", info(), None, [RING1], [], 1)
    assert store.search("_")["towers"] == [] and store.search("%")["towers"] == []


def test_store_keeps_floor_colours_and_featured(store):
    colours = ["#ff0000", ["#0a0a0a", "#141414"]]
    store.save_tower("etoh", 5, "Tower of Hecc", info(), None, [RING1], [], 1, floor_colours=colours)
    store.set_featured("etoh", {"Tower of Hecc"})
    assert store.game_groups("etoh")[0]["towers"][0]["floor_colours"] == colours
    tower = store.tower("etoh:5")
    assert tower["floor_colours"] == colours and tower["featured"] is True
    store.set_featured("etoh", set())
    assert store.tower("etoh:5")["featured"] is False


def test_tower_without_colours_reads_none(store):
    store.save_tower("etoh", 6, "T", info(), None, [RING1], [], 1)
    assert store.tower("etoh:6")["floor_colours"] is None


def test_old_database_gets_new_tower_columns(tmp_path):
    import sqlite3
    path = tmp_path / "old.db"
    conn = sqlite3.connect(path)
    conn.execute("CREATE TABLE towers (id TEXT PRIMARY KEY, game TEXT NOT NULL, page_id INTEGER NOT NULL, "
                 "title TEXT NOT NULL, acronym TEXT, tower_type TEXT, difficulty_name TEXT, difficulty_num REAL, "
                 "difficulty_division TEXT, creators TEXT, floors INTEGER, scope TEXT, lastrevid INTEGER, "
                 "has_music INTEGER NOT NULL DEFAULT 0, removed_from_wiki INTEGER NOT NULL DEFAULT 0, "
                 "search_key TEXT NOT NULL)")
    conn.commit()
    conn.close()
    columns = {r["name"] for r in Database(path).conn().execute("PRAGMA table_info(towers)")}
    assert {"floor_colours", "featured"} <= columns


def _group_names(store, game):
    return [r["name"] for r in store.db.conn().execute(
        "SELECT name FROM tower_groups WHERE game = ? ORDER BY name", (game,))]


def test_prune_groups_drops_groups_without_towers(store):
    store.save_tower("etoh", 1, "Tower of A", info(), None, [RING1], [], 1)
    store.save_tower("etoh", 1, "Tower of A", info(), None, [GroupRef("Ring 2", "ring", (0, 2, "Ring 2"))], [], 2)
    with store.db.write() as conn:
        conn.execute("INSERT INTO tower_groups VALUES ('etoh', 'Inne', 'other', '07|001000|inne')")
    assert store.prune_groups("etoh") == 2
    assert _group_names(store, "etoh") == ["Ring 2"]


def test_prune_groups_leaves_other_games(store):
    with store.db.write() as conn:
        conn.execute("INSERT INTO tower_groups VALUES ('tea', 'Inne', 'other', '07|001000|inne')")
    store.prune_groups("etoh")
    assert _group_names(store, "tea") == ["Inne"]


def test_a_game_no_longer_known_is_dropped_with_all_its_data(store):
    old = GameSpec("old", "Old", "https://old.example/api.php", ("Towers",))
    store.ensure_games([*GAMES.values(), old])
    store.save_tower("old", 1, "T", info(), "Scope 1", [RING1], [row(0, "Floor 1", "A - B", "v1")], 1)
    store.save_resolution("old:1", "current", 0, video_id="res", title="B", artist="A", reason="search")
    store.save_history("old:1", 1, [{"label": "Floor 1", "spans": []}])
    store.set_parser_version("old", 8)
    store.save_tower("etoh", 1, "T", info(), None, [RING1], [row(0, "Floor 1", "A - B", "v1")], 1)
    store.save_videos([{"video_id": "v1", "title": "B", "artist": "A", "duration_s": 120, "playable": True}])

    store.ensure_games(GAMES.values())

    assert [g["id"] for g in store.games()] == list(GAMES)
    conn = store.db.conn()
    for table, where in [("towers", "game = 'old'"), ("tower_groups", "game = 'old'"),
                         ("tower_group_members", "game = 'old'"), ("tower_music", "tower_id LIKE 'old:%'"),
                         ("tower_resolutions", "tower_id LIKE 'old:%'"), ("tower_history", "tower_id LIKE 'old:%'"),
                         ("tower_parsers", "game = 'old'")]:
        assert conn.execute(f"SELECT COUNT(*) FROM {table} WHERE {where}").fetchone()[0] == 0, table
    # the other games and the shared video cache stay
    assert store.tower("etoh:1") is not None
    assert store.videos_missing(["v1"]) == []


def test_cscd_is_gone():
    assert "cscd" not in GAMES
