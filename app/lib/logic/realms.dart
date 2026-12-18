import 'dart:math' as math;
import 'dart:ui' show Color;

import '../net/towers_api.dart';
import '../l10n/l10n.dart';

/// The realms of each tower game (EToH's rings and zones, TEA's areas) as the game's select shows
/// them, with a drawn look for each (used when its picture is missing) and the name of its picture
/// in assets/realms.

enum RealmTheme { cloud, grass, sand, rock, lava, ice, sea, stars, moon, void_ }

class RealmLook {
  const RealmLook(this.skyTop, this.skyBottom, this.hills, this.ground, this.edge, this.theme);

  final Color skyTop, skyBottom, hills, ground, edge;
  final RealmTheme theme;
}

class Realm {
  const Realm({
    required this.game,
    required this.group,
    required this.title,
    this._tag,
    this.areaNumber,
    required this.world,
    required this.slug,
    required this.look,
    this.parent,
    this.wikiTitle,
  });

  /// The tower game: 'etoh', 'tea'.
  final String game;

  /// The group name the server uses ("Ring 1", "Forgotten Ridge").
  final String group;

  /// The realm's own name ("Limbo").
  final String title;

  /// What stands before "· N towers": "Ring 1", "Zone 3", "Area 2".
  String get tag => areaNumber == null ? _tag! : l10n.areaTag(areaNumber!);
  final String? _tag;

  /// TEA: the area's number.
  final int? areaNumber;

  /// The realm's wiki page when it is not named like its group ("The Eternal Abyss (Area)").
  final String? wikiTitle;

  String get wikiPage => wikiTitle ?? group;

  /// 1 or 2.
  final int world;

  /// The ring or zone a subrealm belongs to.
  final String? parent;

  /// File name in assets/realms: `<slug>.webp` and `<slug>-emblem.webp`.
  final String slug;
  final RealmLook look;

  bool get isSub => parent != null;
}

RealmLook _look(int top, int bottom, int hills, int ground, int edge, RealmTheme theme) =>
    RealmLook(Color(0xFF000000 | top), Color(0xFF000000 | bottom), Color(0xFF000000 | hills),
        Color(0xFF000000 | ground), Color(0xFF000000 | edge), theme);

Realm _main(String group, String title, int world, RealmLook look) => Realm(
    game: 'etoh',
    group: group,
    title: title,
    tag: group,
    world: world,
    slug: group.toLowerCase().replaceAll(' ', '-'),
    look: look);

Realm _sub(String group, String parent, int world, String slug, RealmLook look) =>
    Realm(game: 'etoh', group: group, title: group, tag: group, world: world, parent: parent, slug: slug, look: look);

Realm _area(int number, String group, RealmLook look, {String? wikiTitle}) => Realm(
    game: 'tea',
    group: group,
    title: group,
    areaNumber: number,
    world: 1,
    slug: 'tea-${group.toLowerCase().replaceAll(' ', '-')}',
    look: look,
    wikiTitle: wikiTitle);

/// EToH in screen order: each ring or zone, then its subrealms.
final List<Realm> _etoh = [
  _main('Ring 0', 'Purgatorio', 1, _look(0x7cc0f5, 0xd8efff, 0xb9d3ea, 0xe9e4da, 0xffffff, RealmTheme.cloud)),
  _main('Ring 1', 'Limbo', 1, _look(0x6fb3ec, 0xcfeaff, 0x7fb07a, 0x6bb556, 0x9be07f, RealmTheme.grass)),
  _sub('Forgotten Ridge', 'Ring 1', 1, 'forgotten-ridge',
      _look(0x8ab0c8, 0xd8e6ee, 0x7a8a70, 0x8a9874, 0xb9c8a0, RealmTheme.rock)),
  _main('Ring 2', 'Desire', 1, _look(0xe48ab8, 0xffd2e6, 0xb8789a, 0xc78aa8, 0xf0b6d2, RealmTheme.grass)),
  _sub('Garden of Eeshöl', 'Ring 2', 1, 'garden-of-eeshol',
      _look(0x7fc8f0, 0xe0f6ff, 0x5aa05a, 0x6aa05a, 0x9fe08a, RealmTheme.grass)),
  _main('Ring 3', 'Gluttony', 1, _look(0xc7b866, 0xf2e6b0, 0x8f8a4a, 0x9a9a48, 0xc9c870, RealmTheme.grass)),
  _main('Ring 4', 'Greed', 1, _look(0xe0a83a, 0xffe7a6, 0xb8873a, 0xc89a3e, 0xf5cf6a, RealmTheme.sand)),
  _sub('Silent Abyss', 'Ring 4', 1, 'silent-abyss',
      _look(0x05081a, 0x1a2a50, 0x151a30, 0x2f3a5f, 0x6a7ab8, RealmTheme.void_)),
  _main('Ring 5', 'Wrath', 1, _look(0xa0503a, 0xe8a07a, 0x6f3a2a, 0x7a5a45, 0xa88468, RealmTheme.rock)),
  _sub('Lost River', 'Ring 5', 1, 'lost-river',
      _look(0x7ab8d8, 0xd0eef8, 0x5f9a82, 0x5f9a82, 0x8fc7b0, RealmTheme.sea)),
  _main('Ring 6', 'Heresy', 1, _look(0x6a2a24, 0xb85a3e, 0x4a1a16, 0x5a2e26, 0x8a4a3a, RealmTheme.rock)),
  _sub('Ashen Towerworks', 'Ring 6', 1, 'ashen-towerworks',
      _look(0x3a3634, 0x7a7470, 0x2c2826, 0x57524e, 0xa09890, RealmTheme.rock)),
  _main('Ring 7', 'Violence', 1, _look(0x2a0c0a, 0x6a1e12, 0x1a0806, 0x3a1712, 0xff6a1a, RealmTheme.lava)),
  _main('Ring 8', 'Fraud', 1, _look(0x1a0606, 0x4a0e0a, 0x120404, 0x2a0e0c, 0xff4a12, RealmTheme.lava)),
  _sub('The Starlit Archives', 'Ring 8', 1, 'the-starlit-archives',
      _look(0x05040f, 0x26204a, 0x120f26, 0x26204a, 0x8a7ae0, RealmTheme.stars)),
  _main('Ring 9', 'Treachery', 1, _look(0x0e1a2a, 0x3a5a78, 0x1a2a3a, 0xa8c8de, 0xe8f6ff, RealmTheme.ice)),
  _main('Zone 1', 'Sea', 2, _look(0x5fb4ea, 0xc8ecff, 0x2f7fb0, 0xe8d49a, 0xfff0c0, RealmTheme.sea)),
  _sub('Steelspire Horizon', 'Zone 1', 2, 'steelspire-horizon',
      _look(0x8aa6c0, 0xdfe8f0, 0x5a6470, 0x8792a0, 0xc6ced8, RealmTheme.rock)),
  _main('Zone 2', 'Surface', 2, _look(0x6fb8f0, 0xd8f0ff, 0x5a9a5a, 0x5faa4f, 0x8fd877, RealmTheme.grass)),
  _sub('Arcane Area', 'Zone 2', 2, 'arcane-area',
      _look(0x3a1f5a, 0x9a6ac8, 0x3e2a58, 0x7f5aa8, 0xc8a8f0, RealmTheme.void_)),
  _main('Zone 3', 'Sky', 2, _look(0x4a9ae0, 0xa8d8ff, 0xe8f4ff, 0xffffff, 0xffffff, RealmTheme.cloud)),
  _sub('Paradise Atoll', 'Zone 3', 2, 'paradise-atoll',
      _look(0x4ab0e8, 0xc8f0ff, 0x2f8fb0, 0xf3e2a8, 0xfff4c8, RealmTheme.sea)),
  _main('Zone 4', 'Exosphere', 2, _look(0x0e1a48, 0x3a62b0, 0x28407a, 0x5a6a9a, 0x8a9ac8, RealmTheme.stars)),
  _main('Zone 5', 'The Moon', 2, _look(0x05060e, 0x1a1e30, 0x2a2e3a, 0x9a9ca6, 0xd4d6dc, RealmTheme.moon)),
  _sub('Dark Side of the Moon', 'Zone 5', 2, 'dark-side-of-the-moon',
      _look(0x020206, 0x0e0e16, 0x1c1c22, 0x3f4048, 0x6f7078, RealmTheme.moon)),
  _main('Zone 6', 'Mars', 2, _look(0x3a1410, 0xc0603a, 0x7a3018, 0xa8502c, 0xd77a4a, RealmTheme.rock)),
  _main('Zone 7', 'Asteroid Belt', 2, _look(0x06060c, 0x1c1a24, 0x3a332b, 0x665a4b, 0x8f7f6c, RealmTheme.stars)),
  _main('Zone 8', 'Pluto', 2, _look(0x05050c, 0x1a1e33, 0x5f6f88, 0xb4c4d8, 0xeef4fa, RealmTheme.ice)),
  _main('Zone 9', 'Singularity', 2, _look(0x05020c, 0x2a1250, 0x3a1f6a, 0x46288a, 0x9a6aff, RealmTheme.void_)),
  _main('Zone 10', 'Interstellar Shore', 2,
      _look(0x020108, 0x1a0e3a, 0x26184a, 0x3a2a6a, 0xc08aff, RealmTheme.void_)),
];

/// TEA's areas in the order of the wiki's Template:Area: the hub first.
final List<Realm> _tea = [
  _area(1, 'The Eternal Abyss', _look(0x1a0606, 0x5a1a10, 0x2a0c08, 0x3a1712, 0xff6a1a, RealmTheme.lava),
      wikiTitle: 'The Eternal Abyss (Area)'),
  _area(2, 'Pit of Misery', _look(0x2a1410, 0x7a3a2a, 0x3a1a14, 0x5a2e26, 0xc08060, RealmTheme.rock)),
  _area(3, 'Timeless Manor', _look(0x0a0814, 0x2a2240, 0x1c1830, 0x3a3450, 0x8a80b0, RealmTheme.moon)),
  _area(4, 'Starry Night', _look(0x06103a, 0x2a4aa0, 0x10204a, 0x1a2a5a, 0xf0d060, RealmTheme.stars)),
  _area(5, 'The Final Horizon', _look(0x020108, 0x2a0a3a, 0x1a0a2a, 0x3a1a4a, 0xe05aff, RealmTheme.void_)),
];

/// The realms of one game and how its screens show them.
class RealmSet {
  RealmSet({
    required this.game,
    required this.realms,
    required this.noun,
    required this.onStrip,
    this.hint,
    this.terraces = false,
  }) : _byGroup = {for (final r in realms) r.group: r};

  final String game;

  /// In screen order.
  final List<Realm> realms;

  /// 'realm' or 'area', for the words on screen.
  final String noun;

  /// The towers that stand on a realm's strip (the others are only counted).
  final bool Function(TowerSummary) onStrip;

  /// Towers stand on one ground line per difficulty, easiest at the front.
  final bool terraces;

  /// The line under the select's toggle, worded when shown.
  final String Function()? hint;
  String get hintText => hint?.call() ?? '';

  final Map<String, Realm> _byGroup;

  bool get isEmpty => realms.isEmpty;

  int get worlds => realms.map((r) => r.world).fold(0, math.max);

  Realm? of(String group) => _byGroup[group];

  List<Realm> ofWorld(int world) => [for (final r in realms) if (r.world == world) r];

  /// Where a realm's page can go next: the realm before and after it in its world, its subrealms,
  /// and for a subrealm its parent. A subrealm steps to its parent's neighbours. Only realms in
  /// [present] (the groups that have towers) count.
  ({Realm? previous, Realm? next, List<Realm> subrealms, Realm? parent}) links(Realm realm, Set<String> present) {
    final parent = realm.isSub ? of(realm.parent!) : null;
    final base = parent ?? realm;
    final mains = [
      for (final r in ofWorld(base.world))
        if (!r.isSub && (present.contains(r.group) || r == base)) r,
    ];
    final i = mains.indexOf(base);
    return (
      previous: i > 0 ? mains[i - 1] : null,
      next: i >= 0 && i < mains.length - 1 ? mains[i + 1] : null,
      subrealms: realm.isSub
          ? const []
          : [
              for (final r in realms)
                if (r.parent == realm.group && present.contains(r.group)) r,
            ],
      parent: parent,
    );
  }
}

final _sets = {
  'etoh': RealmSet(
    game: 'etoh',
    realms: _etoh,
    noun: 'realm',
    onStrip: (t) => !isCitadel(t),
    hint: () => l10n.hintEtoh,
  ),
  'tea': RealmSet(
    game: 'tea',
    realms: _tea,
    noun: 'area',
    terraces: true,
    onStrip: (t) => !isCitadel(t) && !isObelisk(t),
    hint: () => l10n.hintTea,
  ),
};

/// Whether [game]'s screen opens on its realm strips (EToH, TEA) instead of the plain list.
bool usesRealms(String game) => !realmsFor(game).isEmpty;

/// The realms of [game]; empty for a game without them.
RealmSet realmsFor(String game) =>
    _sets[game] ?? RealmSet(game: game, realms: const [], noun: 'realm', onStrip: (_) => true);

// -- difficulty and colours ------------------------------------------------------------

/// Difficulty colours of the wiki, easiest first.
const Map<String, Color> difficultyColours = {
  'effortless': Color(0xFFA0E8A0),
  'easy': Color(0xFF76F447),
  'medium': Color(0xFFFFFF00),
  'hard': Color(0xFFFE7C00),
  'difficult': Color(0xFFFF0C04),
  'challenging': Color(0xFFC10000),
  'intense': Color(0xFF19232D),
  'remorseless': Color(0xFFC900C8),
  'insane': Color(0xFF0000FF),
  'extreme': Color(0xFF0389FF),
  'terrifying': Color(0xFF00FFFF),
  'catastrophic': Color(0xFFFFFFFF),
  'horrific': Color(0xFF9695FF),
  'unreal': Color(0xFF5100CB),
  'nil': Color(0xFF65666D),
};

Color difficultyColour(TowerSummary t) =>
    difficultyColours[(t.difficultyName ?? '').toLowerCase()] ?? difficultyColours['effortless']!;

/// The glow under a tower: its difficulty colour, black for Intense and nil.
Color glowColour(TowerSummary t) => const {'intense', 'nil'}.contains((t.difficultyName ?? '').toLowerCase())
    ? const Color(0xFF000000)
    : difficultyColour(t);

double _luminance(Color c) => (0.299 * c.r + 0.587 * c.g + 0.114 * c.b);

/// Text colour that reads on [c].
Color inkOn(Color c) => _luminance(c) > 0.58 ? const Color(0xFF111118) : const Color(0xFFFFFFFF);

Color _shade(Color c, double k) {
  double f(double v) => (k >= 0 ? v + (1 - v) * k : v * (1 + k)).clamp(0.0, 1.0);
  int byte(double v) => (f(v) * 255).round();
  return Color.fromARGB(255, byte(c.r), byte(c.g), byte(c.b));
}

/// The colour of every floor, floor 1 first, as many as the tower has floors: the wiki's colours
/// stretched or trimmed, or without them shades of the difficulty colour, dark at the bottom.
List<List<Color>> towerFloorColours(TowerSummary t) {
  final known = t.floorColours;
  final want = t.floors ?? known?.length ?? 10;
  if (want <= 0) return const [];
  if (known != null && known.isNotEmpty) {
    if (known.length >= want) return known.sublist(0, want);
    return [for (var i = 0; i < want; i++) known[(i * known.length) ~/ want]];
  }
  final base = difficultyColour(t);
  return [for (var i = 0; i < want; i++) [_shade(base, -0.35 + 0.7 * i / math.max(1, want - 1))]];
}

/// Citadels of every kind (Citadel, Great Citadel, Mini Citadel).
bool isCitadel(TowerSummary t) => (t.towerType ?? '').toLowerCase().contains('citadel');

/// Obelisks: tall and thin, they stay off TEA's strips.
bool isObelisk(TowerSummary t) => (t.towerType ?? '').toLowerCase().contains('obelisk');

/// Mini towers, steeples, obelisks and citadels: drawn at three quarters.
bool isMiniTower(TowerSummary t) => (t.towerType ?? '').toLowerCase().startsWith('mini ');
