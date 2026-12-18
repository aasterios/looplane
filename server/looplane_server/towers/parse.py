"""Read tower pages of the EToH / TEA wikis: the infobox and the music table.

All three wikis write floor music the same way:

    {{Header|Music}}            (or == Music ==)
    <tabber>|-|Current= {| ... |} |-|Previous= {| ... |}</tabber>   (tabber optional)
    |-
    !rowspan="2"|Floor 1
    |[https://youtu.be/ID Artist - Title]
    |-
    |'''Previously:''' [https://youtu.be/ID Old track]
"""
from __future__ import annotations

import re
import unicodedata
from dataclasses import dataclass, field

from ..urls import youtube_video_id


@dataclass(frozen=True)
class MusicRow:
    section: str        # "current", a tabber tab name ("Previous"), or a note word ("previously")
    position: int       # order within its section, from 0
    label: str          # "Floor 1", "Floors 4-5", "Floor 2A-4A", "Break Area"
    text: str           # the track as the wiki writes it, cleaned
    artist: str | None
    title: str
    url: str | None     # first external link in the cell
    video_id: str | None


@dataclass(frozen=True)
class TowerInfo:
    acronym: str | None
    tower_type: str | None
    difficulty_name: str | None
    difficulty_num: float | None
    floors: int | None
    found_in: list[str] = field(default_factory=list)
    has_music: bool = False
    difficulty_division: str | None = None   # Baseline, Bottom, ... Peak
    creators: list[str] = field(default_factory=list)


# The wikis' own scale (Module:MainDifficulty): the whole number picks the name,
# the hundredths the division.
DIFFICULTY_NAMES = ["Effortless", "Easy", "Medium", "Hard", "Difficult", "Challenging", "Intense", "Remorseless",
                    "Insane", "Extreme", "Terrifying", "Catastrophic", "Horrific", "Unreal", "nil"]
DIVISIONS = ["Baseline", "Bottom", "Bottom-Low", "Low", "Low-Mid", "Mid", "Mid-High", "High", "High-Peak", "Peak"]
DIVISION_ALIASES = {
    "ba": 0, "baseline": 0, "b": 1, "bottom": 1, "bl": 2, "bottom-low": 2, "l": 3, "low": 3, "lm": 4, "low-mid": 4,
    "m": 5, "mid": 5, "mh": 6, "mid-high": 6, "h": 7, "high": 7, "hp": 8, "high-peak": 8, "p": 9, "peak": 9,
}

_MUSIC_HEADER = re.compile(r"\{\{\s*Header\s*\|\s*Music\s*\}\}|^==+\s*Music\s*==+\s*$", re.I | re.M)
_NEXT_HEADER = re.compile(r"\{\{\s*Header\s*\||^==+[^=\n]+==+\s*$", re.I | re.M)
# A tab title: after "|-|" (maybe on the next line) or right after "<tabber>" for the first tab.
_TAB = re.compile(r"(?:^\|-\||<tabber>)[ \t]*\n?[ \t]*([^=\n|{}<>]+?)[ \t]*=[ \t]*$", re.M | re.I)
_LINK = re.compile(r"\[(https?://[^\s\]]+)\s+((?:<nowiki>.*?</nowiki>|[^\]])*)\]", re.S)
_NOTE = re.compile(r"^\s*'''\s*(?:(Floors?\s+[^':]+?)\s+)?([A-Za-z ]+?)\s*:\s*'''\s*")


def fold(text: str) -> str:
    """Lower case without diacritics (Polish ł included), whitespace collapsed: for searching."""
    text = (text or "").replace("ł", "l").replace("Ł", "L")
    text = unicodedata.normalize("NFKD", text)
    text = "".join(c for c in text if not unicodedata.combining(c))
    return " ".join(text.lower().split())


def split_artist_title(text: str) -> tuple[str | None, str]:
    if " - " in text:
        artist, title = text.split(" - ", 1)
        if artist.strip() and title.strip():
            return artist.strip(), title.strip()
    return None, text.strip()


def _strip_templates(text: str) -> str:
    out, depth, i = [], 0, 0
    while i < len(text):
        if text.startswith("{{", i):
            depth += 1
            i += 2
        elif text.startswith("}}", i) and depth:
            depth -= 1
            i += 2
        else:
            if not depth:
                out.append(text[i])
            i += 1
    return "".join(out)


def clean(text: str) -> str:
    text = re.sub(r"<ref[^>]*/>", "", text)
    text = re.sub(r"<ref[^>]*>.*?</ref>", "", text, flags=re.S)
    text = re.sub(r"</?nowiki>", "", text)
    text = re.sub(r"<br\s*/?>", " ", text, flags=re.I)
    text = re.sub(r"<[^>]+>", "", text)
    text = re.sub(r"\{\{\s*PlayerName\s*\|\s*([^|}]+?)\s*(?:\|[^}]*)?\}\}", r"\1", text)
    text = _strip_templates(text)
    text = re.sub(r"\[\[(?:[^\]|]*\|)?([^\]]*)\]\]", r"\1", text)
    text = text.replace("'''", "").replace("''", "")
    return " ".join(text.split())


def _split_top(text: str, sep: str) -> list[str]:
    """Split on `sep` outside {{ }} and [[ ]]."""
    parts, depth, start, i = [], 0, 0, 0
    while i < len(text):
        two = text[i:i + 2]
        if two in ("{{", "[["):
            depth += 1
            i += 2
            continue
        if two in ("}}", "]]") and depth:
            depth -= 1
            i += 2
            continue
        if not depth and text.startswith(sep, i):
            parts.append(text[start:i])
            i += len(sep)
            start = i
            continue
        i += 1
    parts.append(text[start:])
    return parts


def _cell_content(cell: str) -> str:
    """Drop cell attributes: `rowspan="2"|Floor 1` -> `Floor 1`."""
    parts = _split_top(cell, "|")
    if len(parts) > 1 and "=" in parts[0] and "[" not in parts[0]:
        return "|".join(parts[1:])
    return cell


def _section_text(wikitext: str) -> str | None:
    found = _MUSIC_HEADER.search(wikitext)
    if not found:
        return None
    rest = wikitext[found.end():]
    nxt = _NEXT_HEADER.search(rest)
    rest = rest[:nxt.start()] if nxt else rest
    # Some pages open the table one line too early: "{| class=..." and then the header.
    before = wikitext[:found.start()].rstrip().rsplit("\n", 1)[-1]
    if before.lstrip().startswith("{|") and "|}" not in before:
        rest = before + "\n" + rest
    return rest


def _tables(block: str) -> list[str]:
    tables, start = [], block.find("{|")
    while start != -1:
        end = block.find("\n|}", start)
        tables.append(block[start:end if end != -1 else len(block)])
        start = block.find("{|", end if end != -1 else len(block))
    return tables


def _row_cells(row: str) -> list[tuple[bool, str, int, int]]:
    """(is header, content, rowspan, colspan) for each cell of a table row."""
    cells: list[tuple[bool, str, int, int]] = []
    for line in row.split("\n"):
        line = line.rstrip()
        if not line or line[0] not in "!|":
            if cells and line:
                header, content, rows, cols = cells[-1]
                cells[-1] = (header, content + " " + line, rows, cols)
            continue
        header = line[0] == "!"
        for part in _split_top(line[1:], "!!" if header else "||"):
            pieces = _split_top(part, "|")
            attrs = pieces[0] if len(pieces) > 1 and "=" in pieces[0] and "[" not in pieces[0] else ""
            rows = re.search(r'rowspan\s*=\s*"?(\d+)', attrs)
            cols = re.search(r'colspan\s*=\s*"?(\d+)', attrs)
            cells.append((header, _cell_content(part), int(rows.group(1)) if rows else 1,
                          min(int(cols.group(1)), 40) if cols else 1))
    return cells


def _track(cell: str) -> tuple[str, str | None, str | None]:
    link = _LINK.search(cell)
    if link:
        url = link.group(1)
        return clean(link.group(2)), url, youtube_video_id(url)
    return clean(cell), None, None


_HEADER_WORDS = {"floor", "floors", "side", "sides", "location", "area", "section", "part", "music", "song",
                 "soundtrack", "track", "notes"}


def _rows_of_table(table: str, section: str, out: list[MusicRow], counters: dict[str, int]) -> None:
    label = None
    span_label, span_left = None, 0   # a header spanning several rows ("Floor 10" over sides A-D)
    for raw in table.split("\n|-")[1:]:
        raw = raw.lstrip("-")
        cells = _row_cells(raw)
        if not cells:
            continue
        row_label = None
        headers = [(clean(c), span) for is_header, c, span, _ in cells if is_header]
        data = [c for is_header, c, _, _ in cells if not is_header]
        carried = span_label if span_left > 0 else None
        span_left = max(span_left - 1, 0)
        if not data:
            continue  # the table's own header row, or a title row
        if headers:
            names = [h for h, _ in headers if h]
            for name, span in headers:
                if span > 1:
                    span_label, span_left = name, span - 1
                    carried = None
            if all(n.lower() in _HEADER_WORDS for n in names):
                continue
            music = next((d for d in data if _LINK.search(d)), data[0])
            # plain cells before the song name the part too ("Floor 25A", "Initial")
            extra = [clean(d) for d in data[:data.index(music)] if clean(d)]
            label = " · ".join(([carried] if carried else []) + names + extra) or label
            row_section = section
        elif len(data) >= 2:
            first = clean(data[0])
            if first.lower() in _HEADER_WORDS and clean(data[1]).lower() == "music":
                continue
            # the song is the cell with a link; cells between (e.g. {{FloorDiff|12}}) are not
            linked = next((d for d in data[1:] if _LINK.search(d)), None)
            label, music, row_section = first, linked or data[1], section
        else:
            music = data[0]
            note = _NOTE.match(music)
            if note and label is not None:
                row_section = note.group(2).strip().lower()
                row_label = note.group(1) or label
                music = music[note.end():]
            elif label is not None:
                row_section = section
            else:
                continue
        text, url, video_id = _track(music)
        if not text and not url:
            continue
        artist, title = split_artist_title(text)
        position = counters.get(row_section, 0)
        counters[row_section] = position + 1
        out.append(MusicRow(row_section, position, row_label or label, text, artist, title or text, url, video_id))


_MUSIC_COLUMN = {"music", "song", "songs"}


def _is_music_column(cell: tuple) -> bool:
    """A header cell "Music", "Song", or with a version: "Music (Standalone)"."""
    name = clean(cell[1]).lower()
    return bool(cell[0]) and (name in _MUSIC_COLUMN or any(name.startswith(m + " (") for m in _MUSIC_COLUMN))
_NOT_LABEL_COLUMN = {"difficulty", "diff", "file", "files", "notes", "note", "length", "audio"}


def _grid(table: str) -> list[list[tuple[int, tuple, bool]]]:
    """Rows of (column, cell, carried) with rowspan/colspan laid out; carried = from a row above."""
    pending: dict[int, list] = {}  # column -> [rows left, cell]
    grid = []
    for raw in table.split("\n|-")[1:]:
        cells = _row_cells(raw.lstrip("-"))
        row: list[tuple[int, tuple, bool]] = []
        col = 0
        while cells or any(k >= col for k in pending):
            if col in pending:
                entry = pending[col]
                row.append((col, entry[1], True))
                entry[0] -= 1
                if entry[0] <= 0:
                    del pending[col]
                col += 1
                continue
            if not cells:
                col += 1
                continue
            cell = cells.pop(0)
            for k in range(cell[3]):
                row.append((col + k, cell, False))
                if cell[2] > 1:
                    pending[col + k] = [cell[2] - 1, cell]
            col += cell[3]
        grid.append(row)
    return grid


def _rows_of_grid(table: str, section: str, out: list[MusicRow], counters: dict[str, int]) -> bool:
    """Reads a table by its columns: each song from a "Music" column, its floor name from the
    columns before it (back to the previous "Music" column). False when the table has no "Music"
    column (then the row reader is used)."""
    grid = _grid(table)
    head = next((i for i, row in enumerate(grid) if any(_is_music_column(c) for _, c, _ in row)), None)
    if head is None:
        return False
    music_cols = sorted({col for col, c, _ in grid[head] if _is_music_column(c)})
    skip_cols = {col for col, c, _ in grid[head] if clean(c[1]).lower() in _NOT_LABEL_COLUMN}
    labels: dict[int, str | None] = {col: None for col in music_cols}

    def add(label: str | None, music: str, link_cell: str | None) -> None:
        row_section = section
        note = _NOTE.match(music)
        if note:
            row_section = note.group(2).strip().lower()
            label = note.group(1) or label
            music = music[note.end():]
        text, url, video_id = _track(music)
        if url is None and link_cell is not None:  # "Song name" | "[link YouTube]"
            _, url, video_id = _track(link_cell)
        if not text and not url:
            return
        artist, title = split_artist_title(text)
        position = counters.get(row_section, 0)
        counters[row_section] = position + 1
        out.append(MusicRow(row_section, position, label, text, artist, title or text, url, video_id))

    for row in grid[head + 1:]:
        by_col = {col: (cell, carried) for col, cell, carried in row}
        own = [cell for _, cell, carried in row if not carried]
        if not own:
            continue
        if not any(col in by_col and not by_col[col][0][0] for col in music_cols):
            # a short row (one cell under the floor above, e.g. a Previously note) or a heading row
            plain = [c for c in own if not c[0]]
            first = music_cols[0]
            if len(plain) == 1 and labels[first] is not None and _LINK.search(plain[0][1]):
                add(labels[first], plain[0][1], None)
            continue
        start = 0
        row_label: str | None = None
        for music_col in music_cols:
            found = by_col.get(music_col)
            label_cols = range(start, music_col)
            start = music_col + 1
            names: list[str] = []
            seen: set[int] = set()
            for col in label_cols:
                if col in by_col and col not in skip_cols and id(by_col[col][0]) not in seen:
                    seen.add(id(by_col[col][0]))
                    name = clean(by_col[col][0][1])
                    if name:
                        names.append(name)
            labels[music_col] = " · ".join(names) or (row_label if not label_cols else None) or labels[music_col]
            row_label = labels[music_col]
            if found is None or found[0][0] or found[1]:
                continue  # empty, a heading, or the song above also plays here
            nxt = next((c for c in music_cols if c > music_col), 10**6)
            link_cell = next((by_col[c][0][1] for c in sorted(by_col)
                              if music_col < c < nxt and not by_col[c][1] and _LINK.search(by_col[c][0][1])), None)
            add(labels[music_col], found[0][1], link_cell)
    return True


_COMMENT = re.compile(r"<!--.*?(?:-->|$)|<ref[^>]*/>|<ref[^>]*>.*?</ref>", re.S | re.I)


def parse_music(wikitext: str) -> list[MusicRow]:
    wikitext = _COMMENT.sub("", wikitext.replace("\r\n", "\n"))
    section = _section_text(wikitext)
    if section is None:
        return []
    tabs = list(_TAB.finditer(section))
    blocks = ([(m.group(1).strip(), section[m.end():tabs[i + 1].start() if i + 1 < len(tabs) else len(section)])
               for i, m in enumerate(tabs)] if tabs else [("current", section)])
    out: list[MusicRow] = []
    counters: dict[str, int] = {}
    for index, (name, block) in enumerate(blocks):
        name = "current" if index == 0 else name
        for table in _tables(block):
            if not _rows_of_grid(table, name, out, counters):
                _rows_of_table(table, name, out, counters)
    return out


def _infobox_body(wikitext: str) -> str | None:
    start = wikitext.find("{{TowerInfobox")
    if start == -1:
        return None
    depth, i = 0, start
    while i < len(wikitext):
        if wikitext.startswith("{{", i):
            depth += 1
            i += 2
        elif wikitext.startswith("}}", i):
            depth -= 1
            i += 2
            if depth == 0:
                return wikitext[start + 2:i - 2]
        else:
            i += 1
    return wikitext[start + 2:]


def _fields(body: str) -> dict[str, str]:
    fields = {}
    for part in _split_top(body, "|")[1:]:
        if "=" in part:
            key, value = part.split("=", 1)
            fields[key.strip().lower()] = value.strip()
    return fields


def _places(value: str) -> list[str]:
    places = []
    for found in re.finditer(r"\{\{\s*Area\s*\|\s*([^|}]+)|\[\[([^\]|]+)(?:\|[^\]]*)?\]\]", value):
        if found.group(1):
            place = f"Area {found.group(1).strip()}"
        else:
            target = found.group(2).strip().lstrip(":")
            if ":" in target:  # File:, Category:, interwiki
                continue
            place = target
        if place not in places:
            places.append(place)
    return places


def _name(level: int) -> str | None:
    return DIFFICULTY_NAMES[level] if 0 <= level < len(DIFFICULTY_NAMES) else None


def difficulty_of(value: str) -> tuple[str | None, str | None, float | None]:
    """(name, division, exact number) from an infobox difficulty field."""
    exact = re.search(r"\{\{\s*(?:MainDifficulty|DifficultyNum(?:NoLink)?)\s*\|\s*(\d+)\.(\d{1,2})\s*[|}]", value)
    if exact:
        whole, hundredths = int(exact.group(1)), int(exact.group(2).ljust(2, "0"))
        division = DIVISIONS[0] if hundredths == 0 else DIVISIONS[min((hundredths - 1) // 11 + 1, 9)]
        return _name(whole), division, round(whole + hundredths / 100, 2)
    level = re.search(r"\{\{\s*(?:MainDifficulty|DifficultyName(?:NoLink)?)\s*\|\s*(\d+)\s*(?:\|\s*([A-Za-z-]*))?",
                      value)
    if level:
        alias = (level.group(2) or "").lower()
        division = DIVISIONS[DIVISION_ALIASES[alias]] if alias in DIVISION_ALIASES else None
        return _name(int(level.group(1))), division, None
    named = re.search(r"\{\{\s*Diff\s*\|\s*([A-Za-z ]+?)\s*[|}]", value)
    if named:
        return named.group(1), None, None
    return None, None, None


def _creators(value: str) -> list[str]:
    """Builders from the creator(s) field: {{PlayerName|X}} and plain bullet lines."""
    names: list[str] = []
    for line in value.split("\n"):
        line = line.strip()
        players = re.findall(r"\{\{\s*PlayerName\s*\|\s*([^|}]+)", line)
        if players:
            candidates = players
        elif line.startswith("*"):
            candidates = [clean(line.lstrip("*"))]
        elif line and not line.startswith("'''") and not line.endswith(":"):
            candidates = [clean(line)]
        else:
            candidates = []
        for name in candidates:
            name = name.strip()
            if name and name not in names:
                names.append(name)
    return names



def clean_acronym(text: str) -> str:
    """The wiki's acronym as the game writes it: "ToG(M)", "TT(C)", "STONE_V"; dotted letters lose their
    dots ("S.T.O.N.E. Facility" -> "STONE Facility")."""
    text = re.sub(r"\s+", " ", text).strip()
    return re.sub(r"\b((?:[A-Z]\.){2,})", lambda m: m.group(1).replace(".", ""), text)


def acronym_from_title(title: str) -> str | None:
    """An acronym from a title when the wiki gives none, the way the game makes them: each word's first
    letter as the title writes it ("Citadel of Void" -> "CoV", "Tower of A Splitting Headache" -> "ToASH");
    a part in brackets keeps its first letter ("Thanos Tower (Classic)" -> "TT(C)")."""
    base, _, extra = title.partition(" (")
    words = re.findall(r"[A-Za-z0-9]+", base)
    if len(words) < 2:
        return None
    letters = "".join(w[0] if k > 0 else w[0].upper() for k, w in enumerate(words))
    if extra:
        letters += f"({extra.rstrip(')')[:1].upper()})"
    return letters

def parse_infobox(wikitext: str) -> TowerInfo | None:
    body = _infobox_body(wikitext)
    if body is None:
        return None
    fields = _fields(body)

    def field(*keys: str) -> str:
        # {{TowerInfobox-2Panels}} numbers every field; the first panel is the tower as it is now
        for key in keys:
            value = fields.get(key) or fields.get(key + "1")
            if value:
                return value
        return ""

    tower_type = field("type_of_tower", "tower_type")
    tower_type = clean(tower_type) if tower_type else None
    floors_match = re.search(r"\d+", field("number_of_floors"))
    name, division, num = difficulty_of(field("difficulty"))
    acronym = re.search(r"\(\s*'''([^'\n]{1,40}?)'''\s*\)", wikitext[wikitext.find(body) + len(body):])
    return TowerInfo(
        acronym=clean_acronym(acronym.group(1)) if acronym else None,
        tower_type=tower_type or None,
        difficulty_name=name,
        difficulty_num=num,
        floors=int(floors_match.group(0)) if floors_match else None,
        found_in=_places(field("found_in")),
        has_music=bool(parse_music(wikitext)),
        difficulty_division=division,
        creators=_creators(field("creator(s)", "creators", "creator")),
    )


# -- floor colours ---------------------------------------------------------------

_COLOUR_ROW = re.compile(r"\{\{ColorTableRow\|([^}]*)\}\}")
_FLOOR_NAME = re.compile(r"Floors? (\d+)(?:\s*(-|–|&|and)\s*(\d+))?([AB])?", re.I)
_PLAY_TABLE = re.compile(r"\{\{ColorTableHeader\|[^}]*progno=yes[^}]*\}\}(.*?)\{\{ColorTableEnd", re.S)


def _colour_row(body: str) -> tuple[str | None, dict[str, str]]:
    parts = body.split("|")
    rgb = [p.strip() for p in parts if re.fullmatch(r"\s*\d+\s*", p)][:3]
    fields = dict(p.split("=", 1) for p in parts if "=" in p)
    if len(rgb) < 3:
        return None, fields
    return "#%02x%02x%02x" % tuple(min(255, int(x)) for x in rgb), fields


def _play_numbers(value: str) -> list[int]:
    out: list[int] = []
    for piece in re.split(r"[,&]", value):
        span = re.match(r"\s*(\d+)\s*[-–]\s*(\d+)", piece)
        if span:
            out += range(int(span.group(1)), int(span.group(2)) + 1)
        elif re.fullmatch(r"\s*\d+\s*", piece):
            out.append(int(piece))
    return out


def parse_floor_colours(wikitext: str, floors: int | None) -> list[str | list[str] | dict] | None:
    """The colour of every floor from the page's Floor Colors section, floor 1 first. A floor split
    into parts A and B gets both colours; a tower coloured only by its frame and gameplay gets
    {"fill": frame, "edge": gameplay} on every floor, a floor flashing through the rainbow
    {"fill": colour, "rainbow": True}. None when the page has no colours to read."""
    start = wikitext.find("{{Header|Floor Colors}}")
    if start < 0:
        return None
    section = wikitext[start + 9:].split("{{Header|", 1)[0]
    by_floor: dict[int, object] = {}
    rainbow: set[int] = set()  # floors the wiki says flash through the colours of the rainbow
    # A table in play order: the row's pn says which floors it colours. When pn counts more steps than
    # the tower has floors, it is not a floor number, so the names are read instead.
    play = _PLAY_TABLE.search(section)
    if play:
        rows = [(colour, _play_numbers(fields.get("pn", ""))) for colour, fields in
                (_colour_row(m.group(1)) for m in _COLOUR_ROW.finditer(play.group(1))) if colour]
        if rows and not (floors and max((n for _, ns in rows for n in ns), default=0) > floors):
            for colour, numbers in rows:
                for n in numbers:
                    by_floor.setdefault(n, colour)
    if not by_floor:
        head = None
        for m in _COLOUR_ROW.finditer(section):
            colour, fields = _colour_row(m.group(1))
            if "head" in fields:
                head = fields["head"]
            label = fields.get("name", "")
            if "floor" not in label.lower():
                label = head or label
            found = _FLOOR_NAME.search(label or "")
            if colour is None or found is None:
                continue
            first, last = int(found.group(1)), int(found.group(3) or found.group(1))
            # "Floors 7 & 13" are two floors; "Floors 7-13" is a range
            numbers = (first, last) if (found.group(2) or "").lower() in ("&", "and") else range(first, last + 1)
            if "rainbow" in m.group(1).lower() and not found.group(4):
                rainbow.update(numbers)
            for n in numbers:
                if found.group(4):
                    parts = by_floor.get(n)
                    if not isinstance(parts, dict):
                        parts = {}
                    parts.setdefault(found.group(4).upper(), colour)
                    by_floor[n] = parts
                else:
                    by_floor.setdefault(n, colour)
    by_floor = {n: c for n, c in by_floor.items() if n >= 1 and not (floors and n > floors)}
    if not by_floor and floors:
        # no floor named, only the whole tower's frame (and gameplay) colours: every floor in them
        named = {}
        for m in _COLOUR_ROW.finditer(section):
            colour, fields = _colour_row(m.group(1))
            if colour is not None:
                named.setdefault(fields.get("name", "").strip().lower(), colour)
        if "frame" in named:
            # in the game the frame colours the walls and the gameplay the lines over them
            whole = {"fill": named["frame"], "edge": named["gameplay"]} if "gameplay" in named else named["frame"]
            return [whole] * floors
    if not by_floor:
        return None
    out: list[str | list[str]] = []
    for n in range(1, max(by_floor) + 1):
        value = by_floor.get(n)
        if value is None:  # a floor the table skips takes the colour below it (or above, for floor 1)
            value = out[-1] if out else by_floor[min(by_floor)]
        if isinstance(value, dict):
            value = [value[k] for k in sorted(value)]
            if len(value) == 1:
                value = value[0]
        if n in rainbow and isinstance(value, str):
            value = {"fill": value, "rainbow": True}
        out.append(value)
    return out


# -- Ring Select -----------------------------------------------------------------

SUBREALM_TABS = ("Forgotten Ridge", "Garden of Eeshöl", "Silent Abyss", "Lost River", "Ashen Towerworks",
                 "The Starlit Archives", "Steelspire Horizon", "Arcane Area", "Paradise Atoll", "Dark Side of the Moon")
_SELECT_TAB = re.compile(r"^(?:\|-\|)?\s*([^=|*{}\[\]<>]+?)\s*=\s*$")
_REALM_TAB = re.compile(r"(?:Ring|Zone) \d+")


def parse_featured(wikitext: str) -> set[str]:
    """Titles of the towers the Ring Select page features in a ring, zone or subrealm tab."""
    out: set[str] = set()
    in_realm = False
    for line in wikitext.splitlines():
        tab = _SELECT_TAB.match(line)
        if tab:
            name = tab.group(1)
            in_realm = bool(_REALM_TAB.fullmatch(name)) or name in SUBREALM_TABS
            continue
        if in_realm and line.startswith("*") and "<s>" not in line:
            link = re.search(r"\[\[([^\]|#]+)", line)
            if link:
                out.add(link.group(1).strip())
    return out


# -- Winroom page --------------------------------------------------------------------

_SC_WINROOMS = "{{Header|Winrooms for [[Soul Crushing]] Towers}}"
_TAB_SPLIT = re.compile(r"\n\|-\|[ \t]*\n")
_TOWER_LINK = re.compile(r"<font[^>]*>.*?\[\[([^\]|#]+)", re.S)


def parse_sc_winrooms(wikitext: str) -> dict[str, list[MusicRow]]:
    """The Winroom page's "Winrooms for Soul Crushing Towers" tabs: the music of each
    tower's own winroom, by the tower's page title, in page order."""
    start = wikitext.find(_SC_WINROOMS)
    if start < 0:
        return {}
    end = wikitext.find("{{Header|Removed", start)
    section = wikitext[start:end if end >= 0 else len(wikitext)]
    out: dict[str, list[MusicRow]] = {}
    for tab in _TAB_SPLIT.split(section):
        link = _TOWER_LINK.search(tab)
        table = tab.find("{|")
        if link is None or table < 0:
            continue
        rows = parse_music("{{Header|Music}}\n" + tab[table:])
        rows = [MusicRow(r.section, r.position, r.label or "Winroom", r.text, r.artist, r.title, r.url, r.video_id)
                for r in rows]
        if rows:
            out.setdefault(link.group(1).strip(), rows)
    return out
