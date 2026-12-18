from pathlib import Path

from looplane_server.towers.parse import fold, parse_featured, parse_floor_colours, parse_infobox, parse_music, split_artist_title

FIXTURES = Path(__file__).parent / "fixtures" / "towers"


def read(name: str) -> str:
    return (FIXTURES / name).read_text(encoding="utf-8")


def hecc(section: str):
    return [r for r in parse_music(read("etoh_tower_of_hecc.wiki")) if r.section == section]


def test_hecc_current_floor_1_and_10():
    rows = hecc("current")
    assert rows[0].label == "Floor 1" and rows[0].video_id == "_6QjyPHsLns"
    assert rows[0].artist == "Eva Twin" and rows[0].title.startswith("Main Theme")
    last = rows[-1]
    assert last.label == "Floor 10" and last.text == "Sonoton Music - Stadium Rave (A) [APM Library]"
    assert [r.position for r in rows] == list(range(len(rows)))


def test_hecc_unbanged_label_row_and_non_youtube_link():
    row = next(r for r in hecc("current") if r.label == "Room of Bad Inside Jokes (RoBIJ)")
    assert row.url.startswith("https://create.roblox.com/") and row.video_id is None
    assert row.text == "Dave Bronze - King of Funk [APM Library]"


def test_hecc_previously_row_belongs_to_label_above():
    prev = hecc("previously")
    assert prev[0].label == "Floor 1" and prev[0].video_id == "yyjUmv1gJEg"


def test_hecc_temporarily_row_is_kept_with_its_floor():
    temp = hecc("temporarily")
    assert temp[0].label == "Floor 3" and temp[0].video_id == "SH3asKln2s8"


def test_hecc_previous_tab_is_its_own_section():
    tab = hecc("Previous")
    assert tab[0].label == "Floor 5" and tab[0].video_id == "jeAx8pkloYk"
    assert tab[-1].label == "Floor 10"


def test_refs_and_bold_are_stripped():
    rows = parse_music(read("etoh_tower_of_hecc.wiki"))
    assert all("<ref" not in r.text and "'''" not in r.text and "nowiki" not in r.text for r in rows)


def test_tea_branch_labels_and_unlinked_row():
    rows = parse_music(read("tea_tower_of_the_final_moment.wiki"))
    assert [r.label for r in rows][:3] == ["Floor 1A", "Floor 2A-4A", "Floor 4B-1B"]
    brk = next(r for r in rows if r.label == "Break Area")
    assert brk.url is None and brk.video_id is None
    assert (brk.artist, brk.title) == ("Michael Jackson", "Beat It (Po-one Instrumental Rework)")


def test_cscd_floors_range_label():
    rows = parse_music(read("cscd_tower_of_thje_floor.wiki"))
    assert "Floors 4-5" in [r.label for r in rows]
    assert rows[1].video_id == "W-zhoqQD0CQ"


def test_infobox_fields_etoh():
    info = parse_infobox(read("etoh_tower_of_hecc.wiki"))
    assert (info.acronym, info.floors, info.difficulty_num, info.difficulty_name) == ("ToH", 10, 3.30, "Hard")
    assert info.difficulty_division == "Low" and info.creators == ["Obren"]
    assert info.tower_type == "Tower"
    assert info.found_in == ["Ring 1", "Legacy Ring 1", "April Fools 2019"]
    assert info.has_music


def test_infobox_fields_tea_and_cscd():
    tea = parse_infobox(read("tea_tower_of_the_final_moment.wiki"))
    assert (tea.found_in, tea.acronym, tea.tower_type, tea.difficulty_num) == (["Area 5"], "ToTFM", "Tower", 12.99)
    assert (tea.difficulty_name, tea.difficulty_division) == ("Horrific", "Peak")
    assert tea.creators == ["Nosav", "geb", "Zak"]
    cscd = parse_infobox(read("cscd_tower_of_thje_floor.wiki"))
    assert (cscd.found_in, cscd.difficulty_name, cscd.difficulty_num) == (["Mesa"], "Horrific", None)
    assert cscd.difficulty_division is None and cscd.creators == ["zyxztn", "Yellow78Dog"]


def test_no_music_table():
    assert parse_music("{{TowerInfobox|number_of_floors=10}}") == []
    assert parse_infobox("{{TowerInfobox|number_of_floors=10}}").has_music is False
    assert parse_infobox("no infobox here") is None


def test_split_artist_title():
    assert split_artist_title("A - B - C") == ("A", "B - C")
    assert split_artist_title("Only title") == (None, "Only title")


def test_fold_polish():
    assert fold("Żółć  ŁĄKA") == "zolc laka"


def test_difficulty_scale_and_divisions():
    from looplane_server.towers.parse import difficulty_of
    assert difficulty_of("{{MainDifficulty|13.00}}") == ("Unreal", "Baseline", 13.0)
    assert difficulty_of("{{MainDifficulty|8.01}}") == ("Insane", "Bottom", 8.01)
    assert difficulty_of("{{MainDifficulty|8.12}}") == ("Insane", "Bottom-Low", 8.12)
    assert difficulty_of("{{MainDifficulty|8.89}}") == ("Insane", "Peak", 8.89)
    assert difficulty_of("{{MainDifficulty|8|b}}") == ("Insane", "Bottom", None)
    assert difficulty_of("{{MainDifficulty|0.50}}") == ("Effortless", "Mid", 0.5)
    assert difficulty_of("{{DifficultyName|7|lm}}") == ("Remorseless", "Low-Mid", None)
    assert difficulty_of("") == (None, None, None)


def test_floor_split_into_sides_keeps_the_floor_number():
    text = """{{Header|Music}}
{|class="wikitable"
!colspan="31"|Soundtrack
|-
!style="width:20%"|Floor
!style="width:10%"|Side
!Music
|-
!colspan="2"|Floor 9
|[https://youtu.be/QxnKWin59D4 Waterflame - Monsterbreaks]
|-
!rowspan="2"|Floor 10
!Sides A, B, and C
|[https://youtu.be/NA6jtdZZgUM Droptek - Poltergeist]
|-
!Side D
|[https://youtu.be/bBqUVcbBZxs relaxdaily - N°046]
|}
"""
    rows = parse_music(text)
    assert [(r.label, r.title, r.video_id) for r in rows] == [
        ("Floor 9", "Monsterbreaks", "QxnKWin59D4"),
        ("Floor 10 · Sides A, B, and C", "Poltergeist", "NA6jtdZZgUM"),
        ("Floor 10 · Side D", "N°046", "bBqUVcbBZxs"),
    ]


def test_plain_cell_before_the_link_joins_the_label():
    text = """{{Header|Music}}
{|
|-
!Side
!Floor
!Music
|-
!A Side
|Floor 25A
|[https://youtu.be/QxnKWin59D4 Kirby Super Star - Time To Learn]
|}
"""
    assert [(r.label, r.title) for r in parse_music(text)] == [("A Side · Floor 25A", "Time To Learn")]


def test_first_tab_right_after_tabber_is_the_current_music():
    text = """{{Header|Music}}
<tabber>
Current=
{|class="wikitable"
|-
!Floor
!Music
|-
!Floor 2
|[https://youtu.be/B4FZCzZRjqI Razorrekker - Another World]
|}
|-|
Old=
{|class="wikitable"
|-
!Floor
!Music
|-
!Floor 1
|[https://youtu.be/ysBWFTxxoak DM DOKURO - Raw, Unfiltered Calamity]
|}
</tabber>
"""
    rows = parse_music(text)
    assert [(r.section, r.label, r.title) for r in rows] == [
        ("current", "Floor 2", "Another World"),
        ("Old", "Floor 1", "Raw, Unfiltered Calamity"),
    ]


def test_table_opened_just_before_the_music_header_is_read():
    text = """It was made by someone.
{| class="wikitable mw-collapsible" style="text-align:center;"
{{Header|Music}}
! colspan="3" |{{PAGENAME}} Soundtrack
|-
!Floor
!Music
|-
!Floor 1
|[https://youtu.be/_DfU7AoLpIc nelward - thrifty Pete's]
|}
"""
    assert [(r.label, r.video_id) for r in parse_music(text)] == [("Floor 1", "_DfU7AoLpIc")]


def test_extra_difficulty_column_before_the_link_is_not_the_song():
    text = """{{Header|Music}}
{|
|-
!colspan="2"|Floor
!Difficulty
!Music
|-
|colspan="2"|Dropper 1
| rowspan="2" |{{FloorDiff|12}}
|[https://youtu.be/9elxxS4kwNI Savant - Black Magic]
|-
|colspan="2"|"Break"
|[https://youtu.be/DmxS4JvrIZo The Raven Autarchy - The Wretched Nocturne]
|}
"""
    assert [(r.label, r.title) for r in parse_music(text)] == [
        ("Dropper 1", "Black Magic"), ('"Break"', "The Wretched Nocturne")]


def test_html_comments_are_ignored_even_across_rows():
    text = """{{Header|Music}}
{|
|-
!Floor 6
<!--|colspan="2"|[new song]
|[file]
|-
'''Previously:'''-->|[https://www.youtube.com/watch?v=gIDhsLakkAU PowerPatch33 - salmiakki sometimes]
|}
"""
    assert [(r.label, r.video_id) for r in parse_music(text)] == [("Floor 6", "gIDhsLakkAU")]


def test_sides_under_a_floor_spanning_rows_without_links():
    text = """{{Header|Music}}
{| class="wikitable"
! colspan="3" |{{PAGENAME}} Soundtrack
|-
! colspan="2" |Floor
!Music
|-
! colspan="2" |Floor 3
|CDMusic - Signal Received
|-
! rowspan="2" |Floor 4
|Side A
|Kirara Magic - Checkmate
|-
|Side B
|Kirara Magic - Vampire
|}
"""
    assert [(r.label, r.text) for r in parse_music(text)] == [
        ("Floor 3", "CDMusic - Signal Received"),
        ("Floor 4 · Side A", "Kirara Magic - Checkmate"),
        ("Floor 4 · Side B", "Kirara Magic - Vampire"),
    ]


def test_music_column_is_found_with_extra_columns_around_it():
    text = """{{Header|Music}}
{| class="wikitable"
|-
! colspan="3"|Floor
!Music
!File
|-
|colspan="3"|Lobby
|Cacola - The Snowman
|Audio file
|-
!rowspan="2" colspan="2"|Client Object Floors 1-2
|Brave
|Frums - Pictured as Perfect
|
|-
|Hero
|
|
|}
"""
    assert [(r.label, r.text) for r in parse_music(text)] == [
        ("Lobby", "Cacola - The Snowman"),
        ("Client Object Floors 1-2 · Brave", "Frums - Pictured as Perfect"),
    ]


def test_difficulty_column_and_shared_song_across_rows():
    text = """{{Header|Music}}
{|class="wikitable"
|-
!Floor
!Difficulty<ref group="lower-alpha">Determined by the color.</ref>
!Music
|-
!Floor 1
|rowspan="3"|'''Horrific'''
|[https://youtu.be/Ia4VAHpWbYA Super Smash Bros. Ultimate - Galeem/Dharkon]
|-
!rowspan="2"|Floor 2
|[https://youtu.be/o_PcTYvBXtQ F-777 - Abyss 2]
|-
|'''Previously:''' [https://youtu.be/V3ASJZ2dsMg Nuclear Throne - Captain]
|-
!Floor 10
|'''Catastrophic'''
|rowspan="2"|[https://youtu.be/GZ27lgqmQMx Zelda - Beast Ganon]
|-
|Floor 10's Dropper (10B)
|'''Catastrophic'''
|}
"""
    assert [(r.section, r.label, r.video_id) for r in parse_music(text)] == [
        ("current", "Floor 1", "Ia4VAHpWbYA"),
        ("current", "Floor 2", "o_PcTYvBXtQ"),
        ("previously", "Floor 2", "V3ASJZ2dsMg"),
        ("current", "Floor 10", "GZ27lgqmQMx"),
    ]


def test_link_in_its_own_column_after_the_song_name():
    text = """{{Header|Music}}
{| class="wikitable"
|-
!Floor
!Music
!Link
|-
!Floors 1-7
|Detroit: Become Human - Connor Main Theme
|[https://www.youtube.com/watch?v=iM4uu4AcEqI YouTube]
|}
"""
    assert [(r.label, r.text, r.video_id) for r in parse_music(text)] == [
        ("Floors 1-7", "Detroit: Become Human - Connor Main Theme", "iM4uu4AcEqI")]


def test_two_floor_and_music_column_pairs_side_by_side():
    text = """{{Header|Music}}
{|class="wikitable"
|-
!Floor
!Music
!Floor
!Music
|-
!rowspan="2"|Floor 10A
|rowspan="2"|[https://youtu.be/POMNynMVTk0 OMORI - 122 WHITE SPACE]
!Floor 10B
|[https://youtu.be/ewvhlYh9wC0 OMORI - You Must Carry On.]
|-
|Opening The Door
|[https://youtu.be/Y_iFVNQ_gKo OMORI - Do You Remember?]
|}
"""
    assert [(r.label, r.video_id) for r in parse_music(text)] == [
        ("Floor 10A", "POMNynMVTk0"), ("Floor 10B", "ewvhlYh9wC0"), ("Opening The Door", "Y_iFVNQ_gKo")]


def test_player_name_template_keeps_the_name():
    text = """{{Header|Music}}
{|
|-
!Floor
!Music
|-
!Floor 5
|{{PlayerName|ciel_azulsky}} - i love you (Instrumental)
|}
"""
    assert [(r.artist, r.title) for r in parse_music(text)] == [("ciel_azulsky", "i love you (Instrumental)")]


def test_previously_note_naming_one_floor_of_a_range():
    text = """{{Header|Music}}
{|
|-
!Floor
!Music
|-
! rowspan="2" |Floors 7-8
|ULTRAKILL: ENCORES I - Dead Heat Pulse
|-
|'''Floor 8 Previously:''' ULTRAKILL - Glory
|}
"""
    assert [(r.section, r.label, r.text) for r in parse_music(text)] == [
        ("current", "Floors 7-8", "ULTRAKILL: ENCORES I - Dead Heat Pulse"),
        ("previously", "Floor 8", "ULTRAKILL - Glory"),
    ]


def test_music_columns_named_with_a_version():
    text = """{{Header|Music}}
{|
|-
!Floor
!Music (AF2021)
!Music (Standalone)
|-
!Floor 1
| rowspan="2" |Whatever is playing in the lobby
'''In-game:''' [https://youtu.be/npjF032TDDQ Parry Gripp - Raining Tacos]
|[https://youtu.be/fJQouypapn4 Plants Vs. Zombies - Cerebrawl]
|-
!Floor 2
|[https://youtu.be/8vclfw-raew toopshii - Cuts]
|}
"""
    assert [(r.label, r.video_id) for r in parse_music(text)] == [
        ("Floor 1", "npjF032TDDQ"), ("Floor 1", "fJQouypapn4"), ("Floor 2", "8vclfw-raew")]


def test_infobox_with_two_panels_reads_the_first_panel():
    # Citadel of Laptop Splitting uses {{TowerInfobox-2Panels}}: every field ends in 1
    text = """{{TowerInfobox-2Panels
|type_of_tower1=[[Citadel]]
|number_of_floors1=17
|found_in1={{Emblem|R1}} [[Ring 1]]
|difficulty1={{MainDifficulty|6.50}}
|creator(s)1={{PlayerName|Jukecallaa}}
|type_of_tower2=[[Tower]]
|found_in2=[[Ring 9]]
}}
[[{{PAGENAME}}]] ('''CoLS''') is a citadel."""
    info = parse_infobox(text)
    assert (info.acronym, info.tower_type, info.floors, info.found_in) == ("CoLS", "Citadel", 17, ["Ring 1"])
    assert (info.difficulty_name, info.difficulty_num, info.creators) == ("Intense", 6.50, ["Jukecallaa"])


# -- floor colours -------------------------------------------------------------

def colours(rows: str, floors: int | None = None):
    return parse_floor_colours("{{Header|Floor Colors}}\n" + rows + "\n{{Header|Trivia}}\n{{ColorTableRow|9|9|9|name=Floor 1}}", floors)


def test_floor_colours_by_name():
    assert colours("{{ColorTableRow|255|0|0|name=Floor 1}}\n{{ColorTableRow|0|255|0|name=Floor 2}}") == [
        "#ff0000", "#00ff00"]


def test_floor_colours_ranges_parts_and_head():
    got = colours("{{ColorTableRow|1|2|3|name=Floors 1-2}}\n"
                  "{{ColorTableRow|10|10|10|name=Floor 3A}}\n{{ColorTableRow|20|20|20|name=Floor 3B}}\n"
                  "{{ColorTableRow|5|5|5|head=Floor 4|name=Main}}\n{{ColorTableRow|6|6|6|name=Other}}")
    assert got == ["#010203", "#010203", ["#0a0a0a", "#141414"], "#050505"]


def test_floor_colours_tabber_without_leading_separator():
    got = colours("<tabber>\nFloors=\n{{ColorTableRow|1|1|1|name=Floor 1}}\n"
                  "|-|Misc.=\n{{ColorTableRow|0|0|0|name=Floor 1}}\n</tabber>")
    assert got == ["#010101"]


def test_floor_colours_trimmed_to_floor_count():
    rows = "\n".join(f"{{{{ColorTableRow|{i}|{i}|{i}|name=Floor {i}}}}}" for i in range(1, 13))
    assert len(colours(rows, 10)) == 10


COPE = """{{ColorTableHeader|table-name=Floor|progno=yes}}
{{ColorTableRow|196|40|28|name=The Finale|pn=25}}
""" + "\n".join(f"{{{{ColorTableRow|{i}|{i}|{i}|name=Floor {i}|pn={i}}}}}" for i in range(20, 25)) + """
{{ColorTableRow|121|65|39|name=Basement 2 (9 Floors)|pn=11-19}}
{{ColorTableRow|116|65|42|name=Basement 1|pn=10}}
""" + "\n".join(f"{{{{ColorTableRow|{i}|{i}|{i}|name=Floor {i}|pn={i}}}}}" for i in range(2, 10)) + """
{{ColorTableRow|170|138|62|name=The Entrance|pn=1}}
{{ColorTableRow|1|1|1|name=Unused|pn=N/A}}
{{ColorTableEnd}}"""


def test_floor_colours_from_play_order():
    got = colours(COPE, 25)
    assert len(got) == 25
    assert got[10] == "#794127"
    assert got[0] == "#aa8a3e"
    assert got[24] == "#c4281c"


def test_floor_colours_play_steps_fall_back_to_names():
    got = colours("{{ColorTableHeader|table-name=Floor|progno=yes}}\n{{ColorTableRow|1|1|1|name=Floor 1|pn=1}}\n"
                  "{{ColorTableRow|2|2|2|name=Floor 2|pn=41}}\n{{ColorTableEnd}}", 17)
    assert got == ["#010101", "#020202"]


def test_floor_colours_none_without_section():
    assert parse_floor_colours("{{Header|Music}}\nnothing here", 10) is None


# -- Ring Select -----------------------------------------------------------------

def test_featured_reads_realm_tabs():
    text = ("<tabber>\n|-|Ring 0=\n*{{Difficulty|Easy}} ToG - [[Tower of Genesis]]\n"
            "Ring 1=\n*{{Difficulty|Hard}} ToH - [[Tower of Hecc]]\n"
            "|-|Garden of Eeshöl=\n*{{Difficulty|Hard}} ToEI - [[Tower of Eeshöl Island|ToEI]]\n</tabber>")
    assert parse_featured(text) == {"Tower of Genesis", "Tower of Hecc", "Tower of Eeshöl Island"}


def test_featured_skips_struck_and_non_realm_tabs():
    text = ("|-|Ring 0=\n*{{Difficulty|Nil}} <s>'''CoV'''</s> - '''<s>[[Citadel of Void]]</s>'''\n"
            "Event=\n*{{Difficulty|Hard}} ToE - [[Tower of Events]]\n"
            "|-|Halloween Event 2020=\n*{{Difficulty|Hard}} ToS - [[Tower of Spooks]]\n"
            "Removed=\n*{{Difficulty|Hard}} ToR - [[Tower of Removal]]\n"
            "|-|Pit of Misery=\n*{{Difficulty|Hard}} ToM - [[Tower of Misery]]\n")
    assert parse_featured(text) == set()


def test_soul_crushing_winrooms_by_tower():
    from test_towers_refresh import WINROOM_PAGE
    from looplane_server.towers.parse import parse_sc_winrooms
    rooms = parse_sc_winrooms(WINROOM_PAGE)
    assert list(rooms) == ["Tower of A", "Tower Not Here"]
    assert [(r.label, r.text, r.video_id) for r in rooms["Tower of A"]] == [
        ("Winroom", "Some Composer - Victory Theme", None)]
    assert rooms["Tower Not Here"][0].video_id == "nopenopeno1"


def test_floor_colours_with_and_name_two_floors_not_a_range():
    # Citadel of Void: floors 7 and 13 are black, 8 to 12 keep their own colours
    rows = [f"{{{{ColorTableRow|{n}|{n}|{n}|name=Floor {n}}}}}" for n in range(1, 13) if n != 7]
    rows.insert(6, "{{ColorTableRow|0|0|0|name=Floors 7 & 13}}")  # in the wiki's order, after floor 6
    got = colours("\n".join(rows), 13)
    assert got[6] == got[12] == "#000000"
    assert got[7:12] == [f"#{n:02x}{n:02x}{n:02x}" for n in range(8, 13)]


def test_floor_colours_frame_and_gameplay_colour_every_floor():
    # Ukraine Tower: the table names no floors, only the frame (blue) and the gameplay (yellow)
    got = colours("{{ColorTableRow|0|81|186|name=Frame}}\n{{ColorTableRow|255|218|26|name=Gameplay}}", 10)
    # blue floors with a yellow outline, as in the game
    assert got == [{"fill": "#0051ba", "edge": "#ffda1a"}] * 10
    assert colours("{{ColorTableRow|0|81|186|name=Frame}}", 3) == ["#0051ba"] * 3
    assert colours("{{ColorTableRow|0|81|186|name=Frame}}", None) is None


def test_floor_colours_a_rainbow_floor_is_marked():
    # CoIV floor 12 and CoV floor 22: the wiki says the floor flashes through the rainbow
    got = colours("{{ColorTableRow|1|1|1|name=Floor 1}}\n"
                  "{{ColorTableRow|99|95|98|name=Floor 2<ref group=\"lower-alpha\">Floor 2's frame flashes between "
                  "the colors of the rainbow, but the floor's default color is shown instead on the wiki.</ref>}}", 2)
    assert got == ["#010101", {"fill": "#635f62", "rainbow": True}]


def test_acronyms_with_brackets_underscores_and_dots():
    from looplane_server.towers.parse import clean_acronym
    for text, acronym in [("ToG(M)", "ToG(M)"), ("TT(C)", "TT(C)"), ("STONE_V", "STONE_V"),
                          ("S.T.O.N.E. Facility", "STONE Facility"), ("CoV", "CoV")]:
        page = ("{{TowerInfobox|type_of_tower=Tower|number_of_floors=10|difficulty={{Difficulty|Hard}}}}\n"
                "[[{{PAGENAME}}]] ('''" + text + "''') is a tower.")
        assert parse_infobox(page).acronym == acronym, text
    assert clean_acronym("S.T.O.N.E.") == "STONE"


def test_an_acronym_from_the_title_when_the_wiki_gives_none():
    from looplane_server.towers.parse import acronym_from_title
    assert acronym_from_title("Citadel of Void") == "CoV"
    assert acronym_from_title("Citadel of Monochrome and Vibrance") == "CoMaV"
    assert acronym_from_title("Tower of A Splitting Headache") == "ToASH"
    assert acronym_from_title("Thanos Tower (Classic)") == "TT(C)"
    assert acronym_from_title("Atone") is None
