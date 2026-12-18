import 'dart:convert';
import 'dart:ui' as ui;
import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:material_ui/material_ui.dart';

import '../data/database.dart';
import '../l10n/l10n.dart';
import 'theme.dart';

/// How the app looks on this device: theme, background, accent, text size, density.
/// Kept in the settings table of this device; it does not sync.
class Appearance {
  const Appearance({
    this.theme = AppThemeChoice.night,
    this.gradient,
    this.strength = GradientStrength.balanced,
    this.accent = AccentChoice.green,
    this.textSize = TextSizeChoice.normal,
    this.compact = false,
    this.playerBar = PlayerBarLook.cover,
    this.tiles = defaultTiles,
    this.playerTint = defaultTiles,
    this.font = FontChoice.looplane,
  });

  final AppThemeChoice theme;

  /// The id of one of [appGradients]; null: the plain background.
  final String? gradient;
  final GradientStrength strength;
  final AccentChoice accent;
  final TextSizeChoice textSize;

  /// Denser lists and buttons.
  final bool compact;

  /// What is behind the player bar (the mini player on a phone).
  final PlayerBarLook playerBar;

  /// How solid tiles, cards and fields are over a background gradient: [minTiles] (most
  /// see-through) to 1 (solid).
  final double tiles;
  static const defaultTiles = 0.55;
  static const minTiles = 0.2;

  /// How solid the see-through player bar ([PlayerBarLook.clear]) is: 0 to 1.
  final double playerTint;

  final FontChoice font;

  static const defaults = Appearance();

  /// The chosen gradient; glass always has one (the app's own when none is chosen).
  AppGradient? get background =>
      appGradients.where((g) => g.id == gradient).firstOrNull ??
      (theme == AppThemeChoice.glass ? appGradients.first : null);

  bool get glass => theme == AppThemeChoice.glass;

  bool get isDefault => toJson() == defaults.toJson();

  Appearance copyWith({
    AppThemeChoice? theme,
    String? Function()? gradient,
    GradientStrength? strength,
    AccentChoice? accent,
    TextSizeChoice? textSize,
    bool? compact,
    PlayerBarLook? playerBar,
    double? tiles,
    double? playerTint,
    FontChoice? font,
  }) =>
      Appearance(
        theme: theme ?? this.theme,
        gradient: gradient == null ? this.gradient : gradient(),
        strength: strength ?? this.strength,
        accent: accent ?? this.accent,
        textSize: textSize ?? this.textSize,
        compact: compact ?? this.compact,
        playerBar: playerBar ?? this.playerBar,
        tiles: tiles ?? this.tiles,
        playerTint: playerTint ?? this.playerTint,
        font: font ?? this.font,
      );

  String toJson() => jsonEncode({
        'theme': theme.name,
        'gradient': gradient,
        'strength': strength.name,
        'accent': accent.name,
        'text': textSize.name,
        'compact': compact,
        'player': playerBar.name,
        'tiles': tiles,
        'playerTint': playerTint,
        'font': font.name,
      });

  /// Unknown or missing values fall back to the defaults, so an older or newer app's
  /// choice never breaks the start.
  static Appearance fromJson(String? text) {
    if (text == null) return defaults;
    try {
      final map = jsonDecode(text) as Map<String, dynamic>;
      T pick<T extends Enum>(List<T> values, Object? name, T fallback) =>
          values.asNameMap()[name] ?? fallback;
      final gradient = map['gradient'];
      return Appearance(
        theme: pick(AppThemeChoice.values, map['theme'], defaults.theme),
        gradient: gradient is String && appGradients.any((g) => g.id == gradient) ? gradient : null,
        strength: pick(GradientStrength.values, map['strength'], defaults.strength),
        accent: pick(AccentChoice.values, map['accent'], defaults.accent),
        textSize: pick(TextSizeChoice.values, map['text'], defaults.textSize),
        compact: map['compact'] == true,
        playerBar: pick(PlayerBarLook.values, map['player'], defaults.playerBar),
        tiles: switch (map['tiles']) {
          final num n when n.isFinite => n.toDouble().clamp(minTiles, 1.0),
          _ => defaultTiles,
        },
        font: pick(FontChoice.values, map['font'], defaults.font),
        playerTint: switch (map['playerTint']) {
          final num n when n.isFinite => n.toDouble().clamp(0.0, 1.0),
          _ => defaultTiles,
        },
      );
    } on Object {
      return defaults;
    }
  }
}

/// Themes. Only the app's own dark one for now; more can be added here.
enum AppThemeChoice {
  night,

  /// Glassmorphism: frosted, see-through white panes with a light edge over a vivid
  /// gradient, blurring what scrolls under them.
  glass;

  String get label => switch (this) {
        night => l10n.themeNight,
        glass => l10n.themeGlass,
      };
}

/// How much of a gradient shows through. The colours are also kept dark enough for the
/// app's light text to stay easy to read on them ([maxLuminance]).
enum GradientStrength {
  subtle(0.16, 0.02),
  balanced(0.28, 0.04),
  vivid(0.45, 0.065);

  const GradientStrength(this.mix, this.maxLuminance);

  /// How far each colour goes from the background towards the gradient's colour.
  final double mix;

  /// The brightest any part of the background may get (relative luminance).
  final double maxLuminance;

  String get label => switch (this) {
        subtle => l10n.strengthSubtle,
        balanced => l10n.strengthBalanced,
        vivid => l10n.strengthVivid,
      };
}

/// The play colour: play buttons, the current song, progress, ticks.
enum AccentChoice {
  green(Color(0xFF18A957)),
  teal(Color(0xFF14B8A6)),
  lime(Color(0xFF84CC16)),
  blue(Color(0xFF3B82F6)),
  indigo(Color(0xFF818CF8)),
  violet(Color(0xFFA78BFA)),
  fuchsia(Color(0xFFD946EF)),
  pink(Color(0xFFEC4899)),
  rose(Color(0xFFF43F5E)),
  gold(Color(0xFFEAB308));

  const AccentChoice(this.color);

  final Color color;

  /// Text and icons on [color]: whichever of near-black or white stands out more.
  Color get onColor => contrast(color, _onDark) >= contrast(color, AppColors.text) ? _onDark : AppColors.text;

  static const _onDark = Color(0xFF060812);

  String get label => switch (this) {
        green => l10n.accentGreen,
        teal => l10n.accentTeal,
        lime => l10n.accentLime,
        blue => l10n.accentBlue,
        indigo => l10n.accentIndigo,
        violet => l10n.accentViolet,
        fuchsia => l10n.accentFuchsia,
        pink => l10n.accentPink,
        rose => l10n.accentRose,
        gold => l10n.accentGold,
      };
}

/// Text size, on top of the system's own setting.
/// The fonts for headings and for everything else, all bundled (no downloads).
enum FontChoice {
  looplane('Outfit', 'WorkSans', 'Outfit + Work Sans'),
  inter('Inter', 'Inter', 'Inter'),
  roboto('Roboto', 'Roboto', 'Roboto'),
  poppins('Poppins', 'Poppins', 'Poppins'),
  montserrat('Montserrat', 'Montserrat', 'Montserrat'),
  openSans('OpenSans', 'OpenSans', 'Open Sans'),
  lato('Lato', 'Lato', 'Lato'),
  nunito('Nunito', 'Nunito', 'Nunito'),

  /// Segoe UI on Windows, Roboto on Android.
  system(null, null, null);

  const FontChoice(this.heading, this.body, this._name);

  final String? heading;
  final String? body;
  final String? _name;

  String get label => _name ?? l10n.fontSystem;
}

/// What is behind the player bar.
enum PlayerBarLook {
  /// The playing track's cover, blurred.
  cover,

  /// See-through: the page shows through a light dark tint.
  clear,

  /// The page's own background (the gradient, when one is chosen).
  page,
  black,

  /// The accent colour, dark.
  accent;

  String get label => switch (this) {
        cover => l10n.playerBarCover,
        clear => l10n.playerBarClear,
        page => l10n.playerBarPage,
        black => l10n.playerBarBlack,
        accent => l10n.playerBarAccent,
      };
}

enum TextSizeChoice {
  small(0.9),
  normal(1),
  large(1.15),
  larger(1.3);

  const TextSizeChoice(this.factor);

  final double factor;

  String get label => switch (this) {
        small => l10n.textSmall,
        normal => l10n.textDefault,
        large => l10n.textLarge,
        larger => l10n.textLarger,
      };
}

/// WCAG contrast ratio of two colours (1–21).
double contrast(Color a, Color b) {
  final la = a.computeLuminance(), lb = b.computeLuminance();
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

/// A named gradient. [id] is what the settings keep (so "instagram" stays, though it is shown as
/// "Festival"); [label] is the name in the chosen language.
class AppGradient {
  const AppGradient(this.id, this.name, this.colors);

  final String id;

  /// The English name.
  final String name;
  final List<Color> colors;

  String get label => switch (id) {
        'looplane' => l10n.gradNameLooplane,
        'instagram' => l10n.gradNameInstagram,
        'sunset' => l10n.gradNameSunset,
        'ocean' => l10n.gradNameOcean,
        'purple-love' => l10n.gradNamePurpleLove,
        'cool-blues' => l10n.gradNameCoolBlues,
        'mojito' => l10n.gradNameMojito,
        'cosmic-fusion' => l10n.gradNameCosmicFusion,
        'frost' => l10n.gradNameFrost,
        'flare' => l10n.gradNameFlare,
        'sweet-morning' => l10n.gradNameSweetMorning,
        'celestial' => l10n.gradNameCelestial,
        'amethyst' => l10n.gradNameAmethyst,
        'kashmir' => l10n.gradNameKashmir,
        'witching-hour' => l10n.gradNameWitchingHour,
        'neon-life' => l10n.gradNameNeonLife,
        'blurry-beach' => l10n.gradNameBlurryBeach,
        'bloody-mary' => l10n.gradNameBloodyMary,
        'moonlit-asteroid' => l10n.gradNameMoonlitAsteroid,
        _ => name,
      };

  /// The gradient as the app's background: each colour mixed into the dark background by
  /// [strength], and darkened further if it would still be too bright for the text.
  List<Color> backgroundColors(GradientStrength strength) => [
        for (final c in colors) _darkEnough(Color.lerp(AppColors.background, c, strength.mix)!, strength.maxLuminance),
      ];

  static Color _darkEnough(Color color, double maxLuminance) {
    var low = 0.0, high = 1.0;
    if (color.computeLuminance() <= maxLuminance) return color;
    // The furthest point from the background towards [color] that is still dark enough.
    for (var i = 0; i < 20; i++) {
      final mid = (low + high) / 2;
      if (Color.lerp(AppColors.background, color, mid)!.computeLuminance() <= maxLuminance) {
        low = mid;
      } else {
        high = mid;
      }
    }
    return Color.lerp(AppColors.background, color, low)!;
  }

  LinearGradient get swatch =>
      LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: colors);
}

/// The backgrounds to pick from, the best known first.
const appGradients = [
  AppGradient('looplane', 'Looplane', [Color(0xFF18A957), Color(0xFF818CF8)]),
  AppGradient('instagram', 'Festival', [Color(0xFF833AB4), Color(0xFFFD1D1D), Color(0xFFFCB045)]),
  AppGradient('sunset', 'Sunset', [Color(0xFFFF7E5F), Color(0xFFFEB47B)]),
  AppGradient('ocean', 'Ocean', [Color(0xFF2E3192), Color(0xFF1BFFFF)]),
  AppGradient('purple-love', 'Purple Love', [Color(0xFFCC2B5E), Color(0xFF753A88)]),
  AppGradient('cool-blues', 'Cool Blues', [Color(0xFF2193B0), Color(0xFF6DD5ED)]),
  AppGradient('mojito', 'Mojito', [Color(0xFF1D976C), Color(0xFF93F9B9)]),
  AppGradient('cosmic-fusion', 'Cosmic Fusion', [Color(0xFFFF00CC), Color(0xFF333399)]),
  AppGradient('frost', 'Frost', [Color(0xFF000428), Color(0xFF004E92)]),
  AppGradient('flare', 'Flare', [Color(0xFFF12711), Color(0xFFF5AF19)]),
  AppGradient('sweet-morning', 'Sweet Morning', [Color(0xFFFF5F6D), Color(0xFFFFC371)]),
  AppGradient('celestial', 'Celestial', [Color(0xFFC33764), Color(0xFF1D2671)]),
  AppGradient('amethyst', 'Amethyst', [Color(0xFF9D50BB), Color(0xFF6E48AA)]),
  AppGradient('kashmir', 'Kashmir', [Color(0xFF614385), Color(0xFF516395)]),
  AppGradient('witching-hour', 'Witching Hour', [Color(0xFFC31432), Color(0xFF240B36)]),
  AppGradient('neon-life', 'Neon Life', [Color(0xFFB3FFAB), Color(0xFF12FFF7)]),
  AppGradient('blurry-beach', 'Blurry Beach', [Color(0xFFD53369), Color(0xFFCBAD6D)]),
  AppGradient('bloody-mary', 'Bloody Mary', [Color(0xFFFF512F), Color(0xFFDD2476)]),
  AppGradient('moonlit-asteroid', 'Moonlit Asteroid', [Color(0xFF0F2027), Color(0xFF203A43), Color(0xFF2C5364)]),
];

/// The key of the choice in the settings table.
const kAppearanceSetting = 'appearance';

/// The look on screen.
final appAppearance = ValueNotifier(Appearance.defaults);

Future<void> loadAppearance(AppDatabase db) async {
  appAppearance.value = Appearance.fromJson(await db.getSetting(kAppearanceSetting));
}

Future<void> chooseAppearance(AppDatabase db, Appearance appearance) async {
  appAppearance.value = appearance;
  await db.putSetting(kAppearanceSetting, appearance.toJson());
}

/// Rebuilds everything below when the look changes: colours are read through [AppColors],
/// so widgets (const ones too) would not notice by themselves; rebuilding keeps their state.
/// Text size is applied here too.
class AppearanceScope extends StatefulWidget {
  const AppearanceScope({super.key, required this.child});

  final Widget child;

  @override
  State<AppearanceScope> createState() => _AppearanceScopeState();
}

class _AppearanceScopeState extends State<AppearanceScope> {
  @override
  void initState() {
    super.initState();
    appAppearance.addListener(_rebuildAll);
  }

  @override
  void dispose() {
    appAppearance.removeListener(_rebuildAll);
    super.dispose();
  }

  void _rebuildAll() {
    void mark(Element element) {
      element.markNeedsBuild();
      element.visitChildren(mark);
    }

    (context as Element).visitChildren(mark);
  }

  @override
  Widget build(BuildContext context) {
    final factor = appAppearance.value.textSize.factor;
    if (factor == 1) return widget.child;
    final media = MediaQuery.of(context);
    return MediaQuery(
      data: media.copyWith(textScaler: TextScaler.linear(media.textScaler.scale(100) / 100 * factor)),
      child: widget.child,
    );
  }
}

/// The page background with the chosen gradient, laid out on the whole window: pages
/// side by side (the menu, a tab, a page opened in it) show one gradient, without seams.
/// Paints nothing when the background is plain.
class AppBackdrop extends StatelessWidget {
  const AppBackdrop({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final appearance = appAppearance.value;
    final gradient = appearance.background;
    return _WindowGradient(
      colors: gradient?.backgroundColors(appearance.strength),
      window: MediaQuery.sizeOf(context),
      child: child,
    );
  }
}

class _WindowGradient extends SingleChildRenderObjectWidget {
  const _WindowGradient({required this.colors, required this.window, super.child});

  final List<Color>? colors;
  final Size window;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderWindowGradient(colors, window);

  @override
  void updateRenderObject(BuildContext context, _RenderWindowGradient renderObject) => renderObject
    ..colors = colors
    ..window = window;
}

class _RenderWindowGradient extends RenderProxyBox {
  _RenderWindowGradient(this._colors, this._window);

  List<Color>? _colors;
  Size _window;

  set colors(List<Color>? value) {
    if (listEquals(value, _colors)) return;
    _colors = value;
    markNeedsPaint();
  }

  set window(Size value) {
    if (value == _window) return;
    _window = value;
    markNeedsPaint();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final colors = _colors;
    if (colors != null) {
      final origin = localToGlobal(Offset.zero);
      final window = (offset - origin) & _window;
      final paint = Paint()
        ..shader = LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: colors)
            .createShader(window);
      context.canvas.drawRect(offset & size, paint);
    }
    super.paint(context, offset);
  }
}

/// Wraps every page in [AppBackdrop], so each page brings its own (the same) background.
class BackdropPageTransitionsBuilder extends PageTransitionsBuilder {
  const BackdropPageTransitionsBuilder(this.inner);

  final PageTransitionsBuilder inner;

  @override
  DelegatedTransitionBuilder? get delegatedTransition => inner.delegatedTransition;

  @override
  Duration get transitionDuration => inner.transitionDuration;

  @override
  Duration get reverseTransitionDuration => inner.reverseTransitionDuration;

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) =>
      inner.buildTransitions(route, context, animation, secondaryAnimation, AppBackdrop(child: child));
}

/// In the glass theme, blurs what is behind [child] (15 px, as frosted glass does); in
/// other themes just [child]. For panes that things scroll under: the player bar, pinned
/// search fields. Not for every tile: over a smooth gradient blur shows nothing and costs.
class GlassBlur extends StatelessWidget {
  const GlassBlur({super.key, required this.child, this.borderRadius, this.always = false});

  final Widget child;
  final BorderRadius? borderRadius;

  /// Blur in every theme (a see-through player bar), not only in the glass one.
  final bool always;

  @override
  Widget build(BuildContext context) {
    if (!always && !appAppearance.value.glass) return child;
    final blurred = BackdropFilter(filter: ui.ImageFilter.blur(sigmaX: 15, sigmaY: 15), child: child);
    return borderRadius == null ? ClipRect(child: blurred) : ClipRRect(borderRadius: borderRadius!, child: blurred);
  }
}
