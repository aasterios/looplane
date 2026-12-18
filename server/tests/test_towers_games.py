from pathlib import Path

from looplane_server.towers.games import GAMES, GroupContext, GroupRef, groups_for, parse_tea_areas
from looplane_server.towers.parse import TowerInfo

FIXTURES = Path(__file__).parent / "fixtures" / "towers"


def info(found_in):
    return TowerInfo(acronym=None, tower_type="Tower", difficulty_name=None, difficulty_num=None,
                     floors=10, found_in=found_in, has_music=True)


def names(groups):
    return [(g.name, g.kind) for g in groups]


def test_two_games_with_display_names():
    assert {k: g.name for k, g in GAMES.items()} == {"etoh": "EToH", "tea": "TEA"}


def test_etoh_ring_and_legacy():
    groups = groups_for(GAMES["etoh"], info(["Ring 1", "Legacy Ring 1", "April Fools 2019"]), set(), GroupContext())
    assert names(groups) == [("Ring 1", "ring"), ("April Fools 2019", "event"), ("Removed / Legacy", "legacy")]


def test_etoh_subrealm_and_realm_from_context():
    ctx = GroupContext(subrealms={"Forgotten Ridge"}, realms={"Windswept Peak"})
    groups = groups_for(GAMES["etoh"], info(["Forgotten Ridge", "Windswept Peak", "Zone 3"]), set(), ctx)
    assert names(groups) == [("Zone 3", "zone"), ("Forgotten Ridge", "subrealm"), ("Windswept Peak", "realm")]


def test_removed_category_goes_to_legacy():
    ctx = GroupContext(area_names=parse_tea_areas((FIXTURES / "tea_template_area.wiki").read_text(encoding="utf-8")))
    groups = groups_for(GAMES["tea"], info(["Area 2"]), {"Removed"}, ctx)
    assert names(groups) == [("Pit of Misery", "area"), ("Removed / Legacy", "legacy")]


def test_tea_area_numbers_and_aliases():
    areas = parse_tea_areas((FIXTURES / "tea_template_area.wiki").read_text(encoding="utf-8"))
    assert areas["5"] == "The Final Horizon" and areas["TFH"] == "The Final Horizon"
    assert areas["1"] == "The Eternal Abyss" and areas["pom"] == "Pit of Misery"
    ctx = GroupContext(area_names=areas)
    assert names(groups_for(GAMES["tea"], info(["Area 5"]), set(), ctx)) == [("The Final Horizon", "area")]
    assert names(groups_for(GAMES["tea"], info(["Area 9"]), set(), GroupContext())) == [("Area 9", "area")]




def test_tower_without_place_lands_in_other():
    assert names(groups_for(GAMES["etoh"], info([]), set(), GroupContext())) == [("Other", "other")]


def test_order_rings_numeric_then_zones_subrealms_realms_legacy_last():
    ctx = GroupContext(subrealms={"A Sub"}, realms={"B Realm"})
    found = ["Removed place", "Ring 10", "Zone 1", "Ring 0", "A Sub", "B Realm", "Ring 1", "Legacy Ring 2",
             "Christmas Event 2021"]
    groups = groups_for(GAMES["etoh"], info(found), set(), ctx)
    ordered = [g.name for g in sorted(groups, key=lambda g: g.order)]
    assert ordered == ["Ring 0", "Ring 1", "Ring 10", "Zone 1", "A Sub", "B Realm", "Christmas Event 2021",
                       "Removed place", "Removed / Legacy"]


def test_monthly_tower_stays_out_of_rings_zones_and_subrealms():
    # a monthly tower's page names the ring it stands in, but it is listed with the monthly towers only
    ctx = GroupContext(subrealms={"A Sub"}, realms={"Time-Lost Nexus"})
    found = ["Ring 7", "Zone 3", "A Sub", "Time-Lost Nexus"]
    groups = groups_for(GAMES["etoh"], info(found), {"Monthly Challenge Towers"}, ctx)
    assert names(groups) == [("Time-Lost Nexus", "realm"), ("Monthly towers", "monthly")]


def test_event_and_monthly_towers():
    assert names(groups_for(GAMES["etoh"], info(["Halloween Event 2026"]), {"Event Towers"}, GroupContext())) == [
        ("Halloween Event 2026", "event")]
    assert names(groups_for(GAMES["etoh"], info(["Legacy Event 2024"]), set(), GroupContext())) == [
        ("Legacy Event 2024", "event")]
    assert names(groups_for(GAMES["etoh"], info([]), {"Time-Lost Monthly Towers"}, GroupContext())) == [
        ("Monthly towers", "monthly")]
    assert {"Event Towers", "Monthly Challenge Towers", "Time-Lost Monthly Towers"} <= set(GAMES["etoh"].categories)
