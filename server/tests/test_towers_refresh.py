import pytest

from looplane_server.db import Database
from looplane_server.towers.games import GAMES
from looplane_server.towers.refresh import TowerRefresher
from looplane_server.towers.store import TowerStore
from looplane_server.towers.wiki import WikiClient, WikiError


def tower_page(found_in="[[Ring 1]]", floor1="https://youtu.be/aaaaaaaaaaa Band - Song"):
    return ("{{TowerInfobox\n|type_of_tower=[[Tower]]\n|number_of_floors=10\n|found_in=" + found_in +
            "\n|difficulty={{MainDifficulty|3.30}}\n}}\n'''Tower X''' ('''TX''') is a tower.\n"
            "{{Header|Music}}\n{|\n|-\n!Floor\n!Music\n|-\n!Floor 1\n|[" + floor1 + "]\n|}\n")


class FakeWiki:
    """Same methods as WikiClient, pages kept in memory."""

    def __init__(self, pages, categories=None, extra=None):
        self.pages = pages                    # pageid -> dict(title, revid, text, cats)
        self.categories = categories or {}    # category -> [pageid]
        self.extra = extra or {}              # title -> wikitext
        self.contents_calls = []
        self.wikitext_calls = []
        self.down = False

    def _check(self):
        if self.down:
            raise WikiError("down")

    def category_members(self, category):
        self._check()
        return [(pid, self.pages[pid]["title"]) for pid in self.categories.get(category, [])]

    def page_info(self, page_ids):
        self._check()
        return {pid: self.pages[pid]["revid"] for pid in page_ids if pid in self.pages}

    def page_contents(self, page_ids):
        self._check()
        self.contents_calls.append(sorted(page_ids))
        return {pid: (self.pages[pid]["title"], self.pages[pid]["text"], set(self.pages[pid].get("cats", ())))
                for pid in page_ids}

    def page_wikitext(self, title):
        self._check()
        self.wikitext_calls.append(title)
        return self.extra.get(title, "")


@pytest.fixture
def store(tmp_path):
    s = TowerStore(Database(tmp_path / "lib.db"))
    s.ensure_games(GAMES.values())
    return s


def etoh_wiki():
    return FakeWiki(
        {1: {"title": "Tower of A", "revid": 10, "text": tower_page()},
         2: {"title": "Tower of B", "revid": 20, "text": tower_page("[[Zone 1]]")},
         3: {"title": "Not a tower", "revid": 30, "text": "just a page"}},
        {"Towers": [1, 2, 3]},
    )


class Clock:
    def __init__(self):
        self.now = 1_000_000_000

    def __call__(self):
        return self.now


def make(store, wiki, clock=None):
    return TowerRefresher(store, clients={"etoh": wiki, "tea": FakeWiki({})},
                          clock=clock or Clock())


def test_first_refresh_saves_towers_with_groups(store):
    result = make(store, etoh_wiki()).refresh("etoh")
    assert result["status"] == "done" and result["changed"] == 2
    assert {g["id"]: g["tower_count"] for g in store.games()}["etoh"] == 2
    assert [g["name"] for g in store.game_groups("etoh")] == ["Ring 1", "Zone 1"]
    assert store.tower("etoh:1")["rows"][0]["video_id"] == "aaaaaaaaaaa"


def test_second_refresh_fetches_only_changed_pages(store):
    wiki, clock = etoh_wiki(), Clock()
    refresher = make(store, wiki, clock)
    refresher.refresh("etoh")
    wiki.pages[2]["revid"] = 21
    wiki.pages[2]["text"] = tower_page("[[Zone 2]]")
    wiki.contents_calls.clear()
    clock.now += 8 * 24 * 3600 * 1000
    refresher.refresh("etoh")
    assert wiki.contents_calls == [[2, 3]]  # page 3 is not a tower, so it is never stored
    assert store.tower("etoh:2")["groups"] == ["Zone 2"]


def test_page_gone_from_category_is_marked_removed(store):
    wiki, clock = etoh_wiki(), Clock()
    refresher = make(store, wiki, clock)
    refresher.refresh("etoh")
    wiki.categories["Towers"] = [2, 3]
    clock.now += 8 * 24 * 3600 * 1000
    refresher.refresh("etoh")
    assert store.tower("etoh:1")["removed_from_wiki"] is True


def test_wiki_down_keeps_old_copy_and_records_error(store):
    wiki, clock = etoh_wiki(), Clock()
    refresher = make(store, wiki, clock)
    refresher.refresh("etoh")
    before = store.game("etoh")["refreshed_at"]
    wiki.down = True
    clock.now += 8 * 24 * 3600 * 1000
    result = refresher.refresh("etoh")
    game = store.game("etoh")
    assert result["status"] == "failed"
    assert game["tower_count"] == 2 and game["refreshed_at"] == before and game["last_error"]


def test_wiki_down_on_empty_db_reports_zero_towers_and_error(store):
    wiki = etoh_wiki()
    wiki.down = True
    make(store, wiki).refresh("etoh")
    game = store.game("etoh")
    assert game["tower_count"] == 0 and game["last_error"].startswith("The wiki is not responding")


def test_manual_refresh_within_10_minutes_says_fresh(store):
    clock = Clock()
    refresher = make(store, etoh_wiki(), clock)
    refresher.refresh("etoh")
    clock.now += 5 * 60 * 1000
    result = refresher.refresh("etoh", force=True)
    assert result == {"status": "fresh", "changed": 0, "message": "Fresh, checked a moment ago"}


def test_refresh_due_skips_fresh_games(store):
    wiki, clock = etoh_wiki(), Clock()
    refresher = make(store, wiki, clock)
    refresher.refresh_due()
    wiki.contents_calls.clear()
    clock.now += 24 * 3600 * 1000
    refresher.refresh_due()
    assert wiki.contents_calls == []


def test_tea_areas_come_from_template(store):
    tea = FakeWiki({5: {"title": "Tower of TFM", "revid": 1, "text": tower_page("{{Area|5}}")}},
                   {"Ascending": [5]},
                   {"Template:Area": "{{#switch:{{{1|}}}\n|TFB|TFH|nil|5={{Emblem|TFH}} [[The Final Horizon]]\n}}"})
    TowerRefresher(store, clients={"etoh": FakeWiki({}), "tea": tea},
                   clock=Clock()).refresh("tea")
    assert store.tower("tea:5")["groups"] == ["The Final Horizon"]


def test_client_retries_then_raises():
    calls, sleeps = [], []

    def failing(url):
        calls.append(url)
        raise OSError("boom")

    client = WikiClient("https://w/api.php", fetch=failing, pause_s=0, sleep=sleeps.append)
    with pytest.raises(WikiError):
        client.page_wikitext("X")
    assert len(calls) == 3 and sleeps == [2, 4]


def test_client_pages_through_category_members():
    responses = [
        {"query": {"categorymembers": [{"pageid": 1, "title": "A"}]}, "continue": {"cmcontinue": "n"}},
        {"query": {"categorymembers": [{"pageid": 2, "title": "B"}]}},
    ]
    urls = []

    def fetch(url):
        urls.append(url)
        return responses[len(urls) - 1]

    client = WikiClient("https://w/api.php", fetch=fetch, pause_s=0, sleep=lambda s: None)
    assert client.category_members("Towers") == [(1, "A"), (2, "B")]
    assert "cmcontinue=n" in urls[1]


def test_new_parser_version_rereads_every_page(store):
    wiki, clock = etoh_wiki(), Clock()
    make(store, wiki, clock).refresh("etoh")
    wiki.contents_calls.clear()
    clock.now += 8 * 24 * 3600 * 1000
    import looplane_server.towers.refresh as refresh_module
    old = refresh_module.PARSER_VERSION
    refresh_module.PARSER_VERSION = old + 1
    try:
        make(store, wiki, clock).refresh("etoh")
    finally:
        refresh_module.PARSER_VERSION = old
    assert wiki.contents_calls == [[1, 2, 3]]


def test_refresh_due_runs_at_once_after_parser_change(store):
    wiki, clock = etoh_wiki(), Clock()
    make(store, wiki, clock).refresh_due()
    wiki.contents_calls.clear()
    store.set_parser_version("etoh", 1)
    make(store, wiki, clock).refresh_due()
    assert wiki.contents_calls == [[1, 2, 3]]


RING_SELECT = "<tabber>\n|-|Ring 1=\n*{{Difficulty|Hard}} ToA - [[Tower of A]]\n</tabber>"
COLOURS = "{{Header|Floor Colors}}\n{{ColorTableRow|255|0|0|name=Floor 1}}\n"


def test_refresh_marks_featured_from_ring_select(store):
    wiki = etoh_wiki()
    wiki.pages[1]["text"] = tower_page() + COLOURS
    wiki.extra["Ring Select"] = RING_SELECT
    assert make(store, wiki).refresh("etoh")["status"] == "done"
    assert store.tower("etoh:1")["featured"] is True and store.tower("etoh:2")["featured"] is False
    assert store.tower("etoh:1")["floor_colours"] == ["#ff0000"]


class RingSelectDown(FakeWiki):
    def page_wikitext(self, title):
        if title == "Ring Select":
            raise WikiError("down")
        return super().page_wikitext(title)


def test_ring_select_down_keeps_featured(store):
    clock = Clock()
    wiki = etoh_wiki()
    wiki.extra["Ring Select"] = RING_SELECT
    make(store, wiki, clock).refresh("etoh")
    down = RingSelectDown(wiki.pages, wiki.categories)
    clock.now += 3600 * 1000
    assert make(store, down, clock).refresh("etoh")["status"] == "done"
    assert store.tower("etoh:1")["featured"] is True


RING_1_PAGE = """{{Header|Music}}
{| class="wikitable"
!colspan="2"|Music
|-
!Location
!Music
|-
!colspan="2"|Main
|-
!Regular Lobby
|[https://youtu.be/lobbylobby1 Band - Lobby Song]
|-
!rowspan="2"|Winroom
|[https://youtu.be/winwinwin11 Band - Win Song]
|-
|'''Previously:''' [https://youtu.be/oldoldold11 Band - Old Win]
|}
"""

WINROOM_PAGE = """Intro.
{{Header|Ring-specific Winrooms in The Great Inferno}}
<tabber>
Ring 1=
{|class="wikitable"
!colspan="31"|Music
|-
!Winroom
|[https://youtu.be/winwinwin11 Band - Win Song]
|}
</tabber>
{{Header|Winrooms for [[Soul Crushing]] Towers}}
<tabber>
ToA=
<div align=center><font size=5>{{Difficulty|8}} [[Tower of A]] {{Difficulty|8}}</font></div>
{{Header|Appearance|Sub2}}
A room.
{|class="wikitable mw-collapsible"
|-
!colspan="31"|Music
|-
!Winroom
|Some Composer - Victory Theme

|}
|-|
ToNope=
<div align=center><font size=5>[[Tower Not Here]]</font></div>
{|class="wikitable"
!colspan="31"|Music
|-
!Winroom
|[https://youtu.be/nopenopeno1 X - Y]
|}
</tabber>
{{Header|Removed Winrooms}}
old stuff
"""


def realm_wiki():
    wiki = etoh_wiki()
    wiki.extra = {"Ring 1": RING_1_PAGE, "Winroom": WINROOM_PAGE}
    return wiki


def test_realm_pages_bring_their_lobby_and_winroom_music(store):
    make(store, realm_wiki()).refresh("etoh")
    music = store.tower("etoh:realm:Ring 1")
    assert music["tower_type"] == "Realm" and music["title"] == "Ring 1"
    assert [(r["section"], r["label"], r["video_id"]) for r in music["rows"]] == [
        ("current", "Regular Lobby", "lobbylobby1"), ("current", "Winroom", "winwinwin11"),
        ("previously", "Winroom", "oldoldold11")]
    groups = {g["name"]: g for g in store.game_groups("etoh")}
    assert groups["Ring 1"]["music_id"] == "etoh:realm:Ring 1"
    assert groups["Zone 1"].get("music_id") is None  # its page has no music table here


def test_a_soul_crushing_tower_gets_its_own_winroom(store):
    make(store, realm_wiki()).refresh("etoh")
    winroom = store.tower("etoh:winroom:1")
    assert winroom["tower_type"] == "Winroom" and winroom["title"] == "Tower of A"
    assert [(r["label"], r["text"]) for r in winroom["rows"]] == [("Winroom", "Some Composer - Victory Theme")]
    assert store.tower("etoh:1")["winroom_id"] == "etoh:winroom:1"
    assert store.tower("etoh:2")["winroom_id"] is None


def test_music_pages_are_not_towers(store):
    refresher = make(store, realm_wiki())
    refresher.refresh("etoh")
    refresher.refresh("etoh", force=True)
    assert {g["id"]: g["tower_count"] for g in store.games()}["etoh"] == 2
    assert all(t["title"] != "Ring 1" for t in store.search("ring 1")["towers"])
    assert store.tower("etoh:realm:Ring 1")["removed_from_wiki"] is False


def test_refresh_removes_leftover_polish_groups(store):
    with store.db.write() as conn:
        conn.execute("INSERT INTO tower_groups VALUES ('etoh', 'Inne', 'other', '07|001000|inne')")
        conn.execute("INSERT INTO tower_groups VALUES ('etoh', 'Usunięte / Legacy', 'legacy', '09|001000|x')")
    make(store, etoh_wiki()).refresh("etoh")
    names = {r["name"] for r in store.db.conn().execute("SELECT name FROM tower_groups WHERE game = 'etoh'")}
    assert names == {"Ring 1", "Zone 1"}


AREA_MUSIC = ("{{Header|Music}}\n{| class=\"wikitable\"\n|-\n!Location\n!Music\n|-\n!Lobby\n"
              "|[https://youtu.be/lobbylobby1 Band - Lobby]\n|-\n!Winroom\n|[https://youtu.be/winwinwin11 Band - Win]\n|}\n")


def tea_wiki(cls=FakeWiki):
    return cls({5: {"title": "Tower of Hub", "revid": 1, "text": tower_page("{{Area|1}}")},
                6: {"title": "Tower of Pit", "revid": 1, "text": tower_page("{{Area|2}}")}},
               {"Ascending": [5, 6]},
               {"Template:Area": "{{#switch:{{{1|}}}\n"
                                 "|TEA|tea|1={{Emblem|TEA}} [[The Eternal Abyss (Area)|The Eternal Abyss]]\n"
                                 "|PoM|pom|2={{Emblem|PoM}} [[Pit of Misery]]\n}}",
                "The Eternal Abyss (Area)": AREA_MUSIC, "Pit of Misery": AREA_MUSIC})


def make_tea(store, wiki):
    return TowerRefresher(store, clients={"etoh": FakeWiki({}), "tea": wiki}, clock=Clock())


def test_tea_area_pages_bring_their_music(store):
    make_tea(store, tea_wiki()).refresh("tea")
    music = store.tower("tea:realm:The Eternal Abyss")
    assert [(r["label"], r["video_id"]) for r in music["rows"]] == [("Lobby", "lobbylobby1"), ("Winroom", "winwinwin11")]
    groups = {g["name"]: g for g in store.game_groups("tea")}
    assert groups["The Eternal Abyss"]["music_id"] == "tea:realm:The Eternal Abyss"
    assert groups["Pit of Misery"]["music_id"] == "tea:realm:Pit of Misery"


def test_tea_reads_area_page_by_its_wiki_title(store):
    wiki = tea_wiki()
    make_tea(store, wiki).refresh("tea")
    assert "The Eternal Abyss (Area)" in wiki.wikitext_calls
    assert "The Eternal Abyss" not in wiki.wikitext_calls


def test_tea_has_no_ring_select_or_winroom_page(store):
    wiki = tea_wiki()
    make_tea(store, wiki).refresh("tea")
    assert "Ring Select" not in wiki.wikitext_calls and "Winroom" not in wiki.wikitext_calls


class PitDown(FakeWiki):
    def page_wikitext(self, title):
        if title == "Pit of Misery":
            raise WikiError("down")
        return super().page_wikitext(title)


def test_one_area_page_down_keeps_the_others(store):
    result = make_tea(store, tea_wiki(PitDown)).refresh("tea")
    assert result["status"] == "done"
    assert store.tower("tea:realm:The Eternal Abyss") is not None
    assert store.tower("tea:realm:Pit of Misery") is None


def test_a_descending_tower_is_marked(store):
    tea = FakeWiki({5: {"title": "Tower of Down", "revid": 1, "text": tower_page("{{Area|1}}"), "cats": ["Descending"]},
                    6: {"title": "Tower of Up", "revid": 1, "text": tower_page("{{Area|1}}"), "cats": ["Ascending"]}},
                   {"Descending": [5], "Ascending": [6]})
    TowerRefresher(store, clients={"etoh": FakeWiki({}), "tea": tea}, clock=Clock()).refresh("tea")
    assert store.tower("tea:5")["descending"] is True
    assert store.tower("tea:6")["descending"] is False
    assert {t["id"]: t["descending"] for g in store.game_groups("tea") for t in g["towers"]}["tea:5"] is True
    assert store.tower("tea:5")["progression"] == "descending"
    assert store.tower("tea:6")["progression"] == "ascending"


def test_horizontal_mixed_and_wacky_towers_are_marked(store):
    pages = {7: ("Tower of Sideways", ["Horizontal"]), 8: ("Tower of Both", ["Mixed Progression", "Ascending"]),
             9: ("Tower of Odd Frames", ["Ascending", "Wacky-Framed"])}
    tea = FakeWiki({pid: {"title": t, "revid": 1, "text": tower_page("{{Area|1}}"), "cats": cats}
                    for pid, (t, cats) in pages.items()},
                   {"Horizontal": [7], "Mixed Progression": [8], "Ascending": [8, 9]})
    TowerRefresher(store, clients={"etoh": FakeWiki({}), "tea": tea}, clock=Clock()).refresh("tea")
    assert store.tower("tea:7")["progression"] == "horizontal"
    assert store.tower("tea:8")["progression"] == "mixed"
    assert store.tower("tea:9")["progression"] == "ascending"
    assert store.tower("tea:9")["wacky"] is True
    assert store.tower("tea:7")["wacky"] is False
    assert store.tower("tea:7")["descending"] is False
    listed = {t["id"]: t for g in store.game_groups("tea") for t in g["towers"]}
    assert listed["tea:7"]["progression"] == "horizontal"
