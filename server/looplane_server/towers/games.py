"""The tower games Looplane knows, and how each one groups its towers."""
from __future__ import annotations

import re
from dataclasses import dataclass, field

from .parse import TowerInfo

LEGACY = "Removed / Legacy"
OTHER = "Other"
MONTHLY = "Monthly towers"
MONTHLY_CATEGORIES = {"Monthly Challenge Towers", "Monthly Challenge Steeples", "Time-Lost Monthly Towers",
                      "Removed Monthly Towers"}
KIND_RANK = {"ring": 0, "zone": 1, "area": 2, "subrealm": 3, "realm": 4, "event": 5, "monthly": 6, "other": 7,
             "legacy": 9}


@dataclass(frozen=True)
class GameSpec:
    id: str
    name: str
    api_url: str
    categories: tuple[str, ...]        # tower pages = members of any of these
    group_categories: tuple[str, ...] = ()
    featured_page: str | None = None          # page listing the towers a realm's select features
    winroom_page: str | None = None           # page with each Soul Crushing tower's winroom music
    realm_kinds: tuple[str, ...] = ()         # groups whose own wiki pages carry lobby / winroom music
    realm_pages: tuple[tuple[str, str], ...] = ()  # group -> its wiki page, where the names differ


GAMES: dict[str, GameSpec] = {
    "etoh": GameSpec(
        "etoh", "EToH", "https://jtoh.fandom.com/api.php",
        ("Towers", "Steeples", "Citadels", "Mini Towers", "Obelisks", "Event Towers", "Monthly Challenge Towers",
         "Monthly Challenge Steeples", "Time-Lost Monthly Towers", "Removed Monthly Towers", "Removed"),
        ("Subrealms", "Realms"),
        featured_page="Ring Select",
        winroom_page="Winroom",
        realm_kinds=("ring", "zone", "subrealm"),
    ),
    "tea": GameSpec(
        "tea", "TEA", "https://pom2.fandom.com/api.php",
        ("Ascending", "Descending", "Horizontal", "Mixed Progression", "Steeples", "Citadels", "Great Citadels",
         "Mini Towers", "Obelisks", "Removed"),
        realm_kinds=("area",),
        realm_pages=(("The Eternal Abyss", "The Eternal Abyss (Area)"),),
    ),
}


@dataclass(frozen=True)
class GroupRef:
    name: str
    kind: str      # ring | zone | area | subrealm | realm | event | monthly | other | legacy
    order: tuple


@dataclass
class GroupContext:
    subrealms: set[str] = field(default_factory=set)
    realms: set[str] = field(default_factory=set)
    area_names: dict[str, str] = field(default_factory=dict)  # TEA: "5" / "TFH" -> "The Final Horizon"


def parse_tea_areas(template_wikitext: str) -> dict[str, str]:
    """Template:Area on the TEA wiki: `|TFB|TFH|nil|5={{Emblem|TFH}} [[The Final Horizon]]`."""
    areas: dict[str, str] = {}
    for line in template_wikitext.splitlines():
        found = re.match(r"^\|([^=]+)=.*?\[\[(?:[^\]|]*\|)?([^\]]+)\]\]", line.strip())
        if not found:
            continue
        for key in found.group(1).split("|"):
            if key.strip():
                areas[key.strip()] = found.group(2).strip()
    return areas


def _number(name: str) -> int:
    found = re.search(r"-?\d+", name)
    return int(found.group(0)) if found else 0


def _group(name: str, kind: str) -> GroupRef:
    return GroupRef(name, kind, (KIND_RANK[kind], _number(name) if kind in ("ring", "zone") else 0, name))


def groups_for(game: GameSpec, info: TowerInfo, page_categories: set[str], context: GroupContext) -> list[GroupRef]:
    groups: list[GroupRef] = []
    legacy = "Removed" in page_categories
    for place in info.found_in:
        if "Event" in place or place.startswith("April Fools"):
            groups.append(_group(place, "event"))
            continue
        if place.startswith("Legacy"):
            legacy = True
            continue
        if place.startswith("Area "):
            key = place[5:].strip()
            area = context.area_names.get(key) or context.area_names.get(key.lower())
            groups.append(_group(area or f"Area {key}", "area"))
        elif re.fullmatch(r"Ring -?\d+", place):
            groups.append(_group(place, "ring"))
        elif re.fullmatch(r"Zone \d+", place):
            groups.append(_group(place, "zone"))
        elif place in context.subrealms:
            groups.append(_group(place, "subrealm"))
        elif place in context.realms:
            groups.append(_group(place, "realm"))
        else:
            groups.append(_group(place, "other" if game.id == "etoh" else "area"))
    if page_categories & MONTHLY_CATEGORIES:
        # a monthly tower stands in a ring or zone in the game, but it is not one of that ring's towers
        groups = [g for g in groups if g.kind not in ("ring", "zone", "subrealm")]
        groups.append(_group(MONTHLY, "monthly"))
    if legacy:
        groups.append(_group(LEGACY, "legacy"))
    if not groups:
        groups.append(_group(OTHER, "other"))
    unique: dict[str, GroupRef] = {}
    for group in groups:
        unique.setdefault(group.name, group)
    return sorted(unique.values(), key=lambda g: g.order)
