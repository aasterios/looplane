import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'appearance.dart';

// Design tokens of Looplane ("Nocny OLED"): a near-black indigo background, a green
// play accent and indigo for selection. Screens use these tokens instead of raw
// numbers so the look stays consistent and can change in one place.

/// Colours. Every text/background pair used here meets WCAG AA (most AAA).
abstract final class AppColors {
  /// Page background.
  static const background = Color(0xFF0A0A14);

  /// Raised layers: 1 = cards, bars and the rail; 2 = inputs, chips and
  /// placeholders; 3 = menus, messages and hover on layer 2.
  /// Over a background gradient they are see-through, so it shows in every tile (menus,
  /// dialogs and messages keep [glass] and [glassMenu]).
  static Color get surface1 => _see(_surface1, 0);
  static Color get surface2 => _see(_surface2, 0.05);
  static Color get surface3 => _see(_surface3, 0.15);
  // night blue
  static const _surface1 = Color(0xFF14142A);
  static const _surface2 = Color(0xFF1E1E3A);
  static const _surface3 = Color(0xFF282848);

  /// [color] over a gradient: as solid as the chosen tiles, [more] more solid.
  static Color _see(Color color, double more) {
    if (!_overGradient) return color;
    final look = appAppearance.value;
    if (look.glass) {
      // Frosted glass: white at 8 % (cards) to about 20 % (hover, fields), more or less with
      // the Tiles slider; selected things keep a hint of indigo.
      final alpha = ((0.08 + more * 0.35) * look.tiles / Appearance.defaultTiles).clamp(0.03, 0.45);
      return color == const Color(0xFF24264F)
          ? indigo.withValues(alpha: (alpha + 0.1).clamp(0.0, 0.5))
          : Colors.white.withValues(alpha: alpha);
    }
    return color.withValues(alpha: (look.tiles + more).clamp(0.0, 1.0));
  }

  /// Hairlines between layers and around inputs.
  static const outline = Color(0xFF2E2E52);
  static const outlineStrong = Color(0xFF3D3D66);

  /// Unfilled part of sliders and progress bars; translucent so it also
  /// works on cover-tinted backgrounds.
  static const track = Color(0x29F8FAFC);

  /// The play colour: play button, current track, progress. Chosen in Settings → Appearance
  /// (green by default), so it is read anew on every build.
  static Color get accent => appAppearance.value.accent.color;
  static Color get onAccent => appAppearance.value.accent.onColor;

  /// The faintest step of the accent (the lowest values in the statistics' grids): the
  /// accent sunk into the tiles, see-through over a background gradient like them.
  static Color get accentContainer => _see(Color.lerp(_surface1, accent, 0.22)!, 0.15);

  /// Cards and panels: see-through over a background gradient, so it shows in them too.
  static Color get panel => surface1;

  /// An empty square in a grid of values (statistics).
  static Color get emptyCell => _overGradient ? const Color(0x0FFFFFFF) : _surface2;

  /// The thin gap between such squares.
  static Color get cellGap => _overGradient ? Colors.transparent : _surface1;

  /// Chips over a background gradient: a light see-through tint with a hairline edge.
  // as see-through as the other tiles: follows the Tiles slider and frosted glass
  static Color get chip => surface2;

  /// Text fields: over a gradient only a little see-through, so what is typed stays easy to read.
  static Color get field => _see(_surface2, 0.35);
  static Color get fieldHover => _see(_surface3, 0.4);

  static bool get _overGradient => appAppearance.value.background != null;

  /// Thin dividing lines: beside the menu, under the window's caption and between list parts,
  /// all the same. A little stronger over a gradient, where a faint one is lost.
  static Color get edgeLine => _overGradient ? const Color(0x33FFFFFF) : const Color(0xFF2C2C4A);

  /// Listening online (☁): tracks without a file, actions that don't download.
  static const online = Color(0xFF38BDF8);

  /// Selection colour: navigation indicator, chosen chips, selected rows.
  static const indigo = Color(0xFF818CF8);
  static const onIndigo = Color(0xFF0A0A14);
  static Color get indigoContainer => _see(const Color(0xFF24264F), 0.15);
  static const onIndigoContainer = Color(0xFFC7CBFF);

  /// Background of selected rows (lighter than the selection app bar).
  static const indigoSelected = Color(0x29818CF8);

  static const text = Color(0xFFF8FAFC);
  static const textMuted = Color(0xFF9AA3BD);

  /// Disabled text and decorative icons only (not for reading).
  static const textFaint = Color(0xFF6B7394);

  /// Something needs attention (offline server, weak match).
  static const warning = Color(0xFFFB923C);

  /// A softer warning (a possible match).
  static const caution = Color(0xFFFBBF24);

  static const danger = Color(0xFFF87171);
  static const dangerContainer = Color(0xFF5C1A22);

  /// Behind dialogs and over camera previews.
  static const scrim = Color(0x99000000);

  /// Windows that appear over the page (dialogs, sheets, menus, messages) are see-through,
  /// like the tower floor panel: the page shows through, a thin light edge keeps their shape.
  static const glass = Color(0xB814142A); // surface1 at 72 %
  static const glassMenu = Color(0xD9282848); // surface3 at 85 %: no scrim behind menus
  static const glassEdge = Color(0x26FFFFFF);

  /// QR codes must stay black on white to scan.
  static const qrBackground = Color(0xFFFFFFFF);
}

/// Spacing scale (4-point grid).
abstract final class AppSpace {
  static const double xxxs = 2;
  static const double xxs = 4;
  static const double xs = 8;
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 24;
  static const double xl = 32;
  static const double xxl = 48;

  /// Empty space after the last row of a list, so floating buttons and
  /// messages never cover it (tall: lists with a bottom action bar).
  static const double listEnd = 96;

  /// Room at the end of a list: [base] plus what floats over the page's bottom (the phone's
  /// mini player), so the last row and buttons can be scrolled clear of it.
  static double endOf(BuildContext context, [double base = listEnd]) => base + MediaQuery.paddingOf(context).bottom;
  static const double listEndTall = 160;
}

/// Corner radii.
abstract final class AppRadius {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double pill = 999;

  static const BorderRadius smAll = BorderRadius.all(Radius.circular(sm));
  static const BorderRadius mdAll = BorderRadius.all(Radius.circular(md));
  static const BorderRadius lgAll = BorderRadius.all(Radius.circular(lg));
  static const BorderRadius xlAll = BorderRadius.all(Radius.circular(xl));
  static const BorderRadius pillAll = BorderRadius.all(Radius.circular(pill));

  /// Fully round ends for 56-px search fields (OutlineInputBorder needs a real radius).
  static const BorderRadius searchAll = BorderRadius.all(Radius.circular(28));
}

/// Fixed sizes shared by several screens.
abstract final class AppSize {
  /// Smallest tap target.
  static const double touch = 48;

  /// Cover art: list rows, the player bar, grid tiles.
  static const double coverSm = 44;
  static const double coverMd = 56;
  static const double coverLg = 72;

  static const double icon = 24;
  static const double iconSm = 20;

  /// Widest a list of rows gets on the PC before it is centred.
  static const double contentMax = 1040;

  /// Width of the navigation rail on the PC.
  static const double rail = 88;

  /// Snackbar width on the PC (a card instead of a full-width bar).
  static const double snackBarWide = 460;
}

/// Shadows. Dark UIs show depth mostly through layer colour; shadows are for
/// things that float over content (player bar, menus, messages).
abstract final class AppShadows {
  static const raised = [BoxShadow(color: Color(0x66000000), blurRadius: 8, offset: Offset(0, 2))];
  static const floating = [BoxShadow(color: Color(0x80000000), blurRadius: 24, offset: Offset(0, 8))];
}

/// Animation timing: short, so nothing feels slow (150–300 ms).
abstract final class AppMotion {
  static const fast = Duration(milliseconds: 150);
  static const medium = Duration(milliseconds: 220);
  static const slow = Duration(milliseconds: 300);

  static const Curve enter = Curves.easeOutCubic;
  static const Curve exit = Curves.easeInCubic;
  static const Curve standard = Curves.easeInOutCubic;

  /// [d], or no animation at all when the system asks for reduced motion.
  static Duration of(BuildContext context, Duration d) =>
      MediaQuery.disableAnimationsOf(context) ? Duration.zero : d;
}

/// Font families, bundled as assets (no downloads).
/// The pair chosen in Appearance (Outfit and Work Sans by default); null: the system's font.
abstract final class AppFonts {
  static String? get heading => appAppearance.value.font.heading;
  static String? get body => appAppearance.value.font.body;
}

/// Type scale: Outfit for headings, Work Sans for everything you read.
TextTheme _textTheme() {
  final h = AppFonts.heading;
  final b = AppFonts.body;
  const text = AppColors.text;
  const muted = AppColors.textMuted;
  return TextTheme(
    displayLarge: TextStyle(fontFamily: h, fontSize: 48, fontWeight: FontWeight.w700, height: 1.1, letterSpacing: -1, color: text),
    displayMedium: TextStyle(fontFamily: h, fontSize: 40, fontWeight: FontWeight.w700, height: 1.1, letterSpacing: -0.8, color: text),
    displaySmall: TextStyle(fontFamily: h, fontSize: 32, fontWeight: FontWeight.w700, height: 1.15, letterSpacing: -0.5, color: text),
    headlineLarge: TextStyle(fontFamily: h, fontSize: 30, fontWeight: FontWeight.w700, height: 1.2, letterSpacing: -0.4, color: text),
    headlineMedium: TextStyle(fontFamily: h, fontSize: 26, fontWeight: FontWeight.w700, height: 1.2, letterSpacing: -0.3, color: text),
    headlineSmall: TextStyle(fontFamily: h, fontSize: 22, fontWeight: FontWeight.w600, height: 1.25, letterSpacing: -0.2, color: text),
    titleLarge: TextStyle(fontFamily: h, fontSize: 20, fontWeight: FontWeight.w600, height: 1.3, color: text),
    titleMedium: TextStyle(fontFamily: b, fontSize: 16, fontWeight: FontWeight.w600, height: 1.4, color: text),
    titleSmall: TextStyle(fontFamily: b, fontSize: 14, fontWeight: FontWeight.w600, height: 1.4, color: text),
    bodyLarge: TextStyle(fontFamily: b, fontSize: 16, fontWeight: FontWeight.w400, height: 1.5, color: text),
    bodyMedium: TextStyle(fontFamily: b, fontSize: 14, fontWeight: FontWeight.w400, height: 1.45, color: text),
    bodySmall: TextStyle(fontFamily: b, fontSize: 12, fontWeight: FontWeight.w400, height: 1.4, color: muted),
    labelLarge: TextStyle(fontFamily: b, fontSize: 14, fontWeight: FontWeight.w600, height: 1.3, color: text),
    labelMedium: TextStyle(fontFamily: b, fontSize: 12, fontWeight: FontWeight.w500, height: 1.3, color: text),
    labelSmall: TextStyle(fontFamily: b, fontSize: 11, fontWeight: FontWeight.w500, height: 1.3, letterSpacing: 0.2, color: text),
  );
}

/// Shows the font licences on the licence page (the OFL asks for it).
void registerFontLicenses() {
  LicenseRegistry.addLicense(() async* {
    for (final (family, file) in [('Outfit', 'OFL-Outfit.txt'), ('Work Sans', 'OFL-WorkSans.txt')]) {
      final text = await rootBundle.loadString('assets/fonts/$file');
      yield LicenseEntryWithLineBreaks([family], text);
    }
  });
}

ThemeData buildTheme() {
  final appearance = appAppearance.value;
  // With a gradient, pages and the top bar are see-through over it (each page brings it
  // along, see [BackdropPageTransitionsBuilder]).
  final gradient = appearance.background != null;
  final pageColor = gradient ? Colors.transparent : AppColors.background;
  final scheme = ColorScheme.fromSeed(seedColor: AppColors.accent, brightness: Brightness.dark).copyWith(
    primary: AppColors.accent,
    onPrimary: AppColors.onAccent,
    primaryContainer: AppColors.accent.withValues(alpha: 0.18),
    onPrimaryContainer: AppColors.text,
    secondary: AppColors.indigo,
    onSecondary: AppColors.onIndigo,
    secondaryContainer: AppColors.indigoContainer,
    onSecondaryContainer: AppColors.onIndigoContainer,
    tertiary: AppColors.caution,
    error: AppColors.danger,
    onError: AppColors.onIndigo,
    errorContainer: AppColors.dangerContainer,
    onErrorContainer: AppColors.text,
    surface: AppColors.background,
    onSurface: AppColors.text,
    onSurfaceVariant: AppColors.textMuted,
    surfaceContainerLowest: AppColors.background,
    surfaceContainerLow: AppColors.surface1,
    surfaceContainer: AppColors.surface1,
    surfaceContainerHigh: AppColors.surface2,
    surfaceContainerHighest: AppColors.surface3,
    surfaceTint: Colors.transparent,
    outline: AppColors.outlineStrong,
    outlineVariant: AppColors.outline,
    inverseSurface: AppColors.text,
    onInverseSurface: AppColors.background,
    inversePrimary: AppColors.accent,
    scrim: AppColors.scrim,
    shadow: Colors.black,
  );
  final text = _textTheme();
  const focusOverlay = Color(0x3D818CF8); // indigo, visible keyboard focus
  const hoverOverlay = Color(0x14F8FAFC);

  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorScheme: scheme,
    fontFamily: AppFonts.body,
    textTheme: text,
    primaryTextTheme: text,
    scaffoldBackgroundColor: pageColor,
    canvasColor: AppColors.background,
    hoverColor: hoverOverlay,
    focusColor: focusOverlay,
    splashColor: AppColors.text.withValues(alpha: 0.06),
    highlightColor: Colors.transparent,
    dividerColor: AppColors.outline,
    visualDensity: appearance.compact ? VisualDensity.compact : VisualDensity.standard,
    materialTapTargetSize: MaterialTapTargetSize.padded,
    pageTransitionsTheme: PageTransitionsTheme(
      builders: {
        TargetPlatform.android: BackdropPageTransitionsBuilder(FadeForwardsPageTransitionsBuilder(backgroundColor: pageColor)),
        TargetPlatform.windows: BackdropPageTransitionsBuilder(FadeForwardsPageTransitionsBuilder(backgroundColor: pageColor)),
      },
    ),

    appBarTheme: AppBarThemeData(
      // Over a gradient the bar is see-through, the same when scrolled (lists end at its edge,
      // they never draw under it); [AppTopBar] puts its parts in see-through pills.
      backgroundColor: gradient ? Colors.transparent : AppColors.background,
      foregroundColor: AppColors.text,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      elevation: 0,
      centerTitle: false,
      toolbarHeight: 64,
      titleSpacing: AppSpace.md,
      titleTextStyle: text.headlineSmall,
    ),
    bannerTheme: MaterialBannerThemeData(
      backgroundColor: AppColors.surface1,
      surfaceTintColor: Colors.transparent,
      dividerColor: Colors.transparent,
      contentTextStyle: text.bodyMedium,
      leadingPadding: const EdgeInsetsDirectional.only(end: AppSpace.md),
    ),

    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: AppColors.surface1,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      height: 68,
      indicatorColor: AppColors.indigoContainer,
      indicatorShape: const StadiumBorder(),
      labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      iconTheme: WidgetStateProperty.resolveWith(
        (s) => IconThemeData(
          size: AppSize.icon,
          color: s.contains(WidgetState.selected) ? AppColors.onIndigoContainer : AppColors.textMuted,
        ),
      ),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (s) => text.labelMedium!.copyWith(
          color: s.contains(WidgetState.selected) ? AppColors.onIndigoContainer : AppColors.textMuted,
          fontWeight: s.contains(WidgetState.selected) ? FontWeight.w600 : FontWeight.w500,
        ),
      ),
    ),

    navigationRailTheme: NavigationRailThemeData(
      backgroundColor: pageColor,
      elevation: 0,
      minWidth: AppSize.rail,
      useIndicator: true,
      indicatorColor: AppColors.indigoContainer,
      indicatorShape: const StadiumBorder(),
      labelType: NavigationRailLabelType.all,
      selectedIconTheme: const IconThemeData(color: AppColors.onIndigoContainer, size: AppSize.icon),
      unselectedIconTheme: const IconThemeData(color: AppColors.textMuted, size: AppSize.icon),
      selectedLabelTextStyle: text.labelMedium!.copyWith(color: AppColors.onIndigoContainer, fontWeight: FontWeight.w600),
      unselectedLabelTextStyle: text.labelMedium!.copyWith(color: AppColors.textMuted),
    ),

    iconTheme: const IconThemeData(color: AppColors.text, size: AppSize.icon),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        minimumSize: const Size(AppSize.touch, AppSize.touch),
        foregroundColor: AppColors.text,
        hoverColor: hoverOverlay,
        focusColor: focusOverlay,
      ),
    ),

    filledButtonTheme: FilledButtonThemeData(
      // Colours come from the scheme: primary (green) for filled, secondary
      // container (indigo) for tonal. Forcing them here would make both green.
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, AppSize.touch),
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
        shape: const StadiumBorder(),
        textStyle: text.labelLarge,
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.surface2,
        foregroundColor: AppColors.text,
        elevation: 0,
        minimumSize: const Size(64, AppSize.touch),
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
        shape: const StadiumBorder(),
        textStyle: text.labelLarge,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.text,
        side: const BorderSide(color: AppColors.outlineStrong),
        minimumSize: const Size(64, AppSize.touch),
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
        shape: const StadiumBorder(),
        textStyle: text.labelLarge,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: AppColors.accent,
        minimumSize: const Size(48, AppSize.touch),
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.md),
        shape: const StadiumBorder(),
        textStyle: text.labelLarge,
      ),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: AppColors.accent,
      foregroundColor: AppColors.onAccent,
      elevation: 2,
      shape: StadiumBorder(),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        backgroundColor: AppColors.surface1,
        foregroundColor: AppColors.textMuted,
        selectedBackgroundColor: AppColors.indigoContainer,
        selectedForegroundColor: AppColors.onIndigoContainer,
        side: const BorderSide(color: AppColors.outline),
        minimumSize: const Size(48, AppSize.touch),
        textStyle: text.labelLarge,
      ),
    ),

    listTileTheme: ListTileThemeData(
      minVerticalPadding: 10,
      contentPadding: const EdgeInsets.symmetric(horizontal: AppSpace.md),
      horizontalTitleGap: AppSpace.sm,
      iconColor: AppColors.textMuted,
      textColor: AppColors.text,
      selectedColor: AppColors.text,
      selectedTileColor: AppColors.indigoSelected,
      shape: const RoundedRectangleBorder(borderRadius: AppRadius.mdAll),
      titleTextStyle: text.bodyLarge!.copyWith(fontWeight: FontWeight.w500),
      subtitleTextStyle: text.bodySmall,
      leadingAndTrailingTextStyle: text.bodySmall,
    ),

    cardTheme: CardThemeData(
      color: AppColors.panel,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadius.lgAll,
        side: gradient ? const BorderSide(color: AppColors.glassEdge) : BorderSide.none,
      ),
      clipBehavior: Clip.antiAlias,
    ),

    chipTheme: ChipThemeData(
      backgroundColor: AppColors.chip,
      selectedColor: AppColors.indigo,
      disabledColor: AppColors.surface1,
      // Set as one colour for every state, so no chip falls back to Material's own solid fill.
      color: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? AppColors.indigo
            : states.contains(WidgetState.disabled)
            ? AppColors.surface1
            : AppColors.chip,
      ),
      checkmarkColor: AppColors.onIndigo,
      // Dark text on the indigo of a chosen chip, light text otherwise.
      labelStyle: WidgetStateTextStyle.resolveWith(
        (states) => text.labelLarge!.copyWith(
          fontWeight: FontWeight.w500,
          color: states.contains(WidgetState.selected) ? AppColors.onIndigo : AppColors.text,
        ),
      ),
      secondaryLabelStyle: text.labelLarge!.copyWith(color: AppColors.onIndigo),
      side: gradient ? const BorderSide(color: AppColors.glassEdge) : BorderSide.none,
      shape: const StadiumBorder(),
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs, vertical: AppSpace.xxs),
      showCheckmark: false,
    ),

    inputDecorationTheme: InputDecorationThemeData(
      filled: true,
      fillColor: AppColors.field,
      hoverColor: AppColors.fieldHover,
      contentPadding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.sm),
      hintStyle: text.bodyLarge!.copyWith(color: AppColors.textMuted),
      labelStyle: text.bodyLarge!.copyWith(color: AppColors.textMuted),
      floatingLabelStyle: text.bodyMedium!.copyWith(color: AppColors.indigo),
      helperStyle: text.bodySmall,
      errorStyle: text.bodySmall!.copyWith(color: AppColors.danger),
      prefixIconColor: AppColors.textMuted,
      suffixIconColor: AppColors.textMuted,
      border: const OutlineInputBorder(borderRadius: AppRadius.mdAll, borderSide: BorderSide.none),
      enabledBorder: const OutlineInputBorder(borderRadius: AppRadius.mdAll, borderSide: BorderSide.none),
      focusedBorder: const OutlineInputBorder(
        borderRadius: AppRadius.mdAll,
        borderSide: BorderSide(color: AppColors.indigo, width: 2),
      ),
      errorBorder: const OutlineInputBorder(
        borderRadius: AppRadius.mdAll,
        borderSide: BorderSide(color: AppColors.danger),
      ),
      focusedErrorBorder: const OutlineInputBorder(
        borderRadius: AppRadius.mdAll,
        borderSide: BorderSide(color: AppColors.danger, width: 2),
      ),
    ),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: AppColors.indigo,
      selectionColor: AppColors.indigo.withValues(alpha: 0.35),
      selectionHandleColor: AppColors.indigo,
    ),

    sliderTheme: SliderThemeData(
      activeTrackColor: AppColors.accent,
      inactiveTrackColor: AppColors.track,
      thumbColor: AppColors.text,
      overlayColor: Color(0x2918A957),
      trackHeight: 4,
      valueIndicatorColor: AppColors.surface3,
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: AppColors.accent,
      linearTrackColor: AppColors.surface2,
      circularTrackColor: Colors.transparent,
      borderRadius: BorderRadius.all(Radius.circular(AppRadius.xs)),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? AppColors.onAccent : AppColors.textMuted,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? AppColors.accent : AppColors.surface2,
      ),
      trackOutlineColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? Colors.transparent : AppColors.outlineStrong,
      ),
    ),
    checkboxTheme: CheckboxThemeData(
      fillColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? AppColors.indigo : Colors.transparent,
      ),
      checkColor: const WidgetStatePropertyAll(AppColors.onIndigo),
      side: const BorderSide(color: AppColors.textMuted, width: 2),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(AppRadius.xs))),
    ),
    radioTheme: RadioThemeData(
      fillColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? AppColors.indigo : AppColors.textMuted,
      ),
    ),
    badgeTheme: BadgeThemeData(
      backgroundColor: AppColors.accent,
      textColor: AppColors.onAccent,
      textStyle: text.labelSmall!.copyWith(fontWeight: FontWeight.w600),
    ),

    dividerTheme: DividerThemeData(color: AppColors.edgeLine, thickness: 1, space: 1),
    tooltipTheme: TooltipThemeData(
      decoration: const BoxDecoration(color: AppColors.glassMenu, borderRadius: AppRadius.smAll),
      textStyle: text.bodySmall!.copyWith(color: AppColors.text),
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs, vertical: AppSpace.xxs + 2),
      waitDuration: const Duration(milliseconds: 500),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: AppColors.glassMenu,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shape: const RoundedRectangleBorder(
        borderRadius: AppRadius.mdAll,
        side: BorderSide(color: AppColors.glassEdge),
      ),
      textStyle: text.bodyMedium,
      labelTextStyle: WidgetStatePropertyAll(text.bodyMedium),
    ),
    menuTheme: const MenuThemeData(
      style: MenuStyle(
        backgroundColor: WidgetStatePropertyAll(AppColors.glassMenu),
        surfaceTintColor: WidgetStatePropertyAll(Colors.transparent),
        elevation: WidgetStatePropertyAll(0),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(borderRadius: AppRadius.mdAll, side: BorderSide(color: AppColors.glassEdge)),
        ),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: AppColors.glass,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shape: const RoundedRectangleBorder(
        borderRadius: AppRadius.xlAll,
        side: BorderSide(color: AppColors.glassEdge),
      ),
      titleTextStyle: text.titleLarge,
      contentTextStyle: text.bodyMedium!.copyWith(color: AppColors.textMuted),
      barrierColor: AppColors.scrim,
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: AppColors.glass,
      surfaceTintColor: Colors.transparent,
      modalBackgroundColor: AppColors.glass,
      modalBarrierColor: AppColors.scrim,
      elevation: 0,
      showDragHandle: true,
      dragHandleColor: AppColors.outlineStrong,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
        side: BorderSide(color: AppColors.glassEdge),
      ),
    ),
    tabBarTheme: TabBarThemeData(
      labelColor: AppColors.text,
      unselectedLabelColor: AppColors.textMuted,
      indicatorColor: AppColors.accent,
      dividerColor: AppColors.outline,
      labelStyle: text.labelLarge,
      unselectedLabelStyle: text.labelLarge!.copyWith(fontWeight: FontWeight.w500),
    ),
    expansionTileTheme: const ExpansionTileThemeData(
      iconColor: AppColors.textMuted,
      collapsedIconColor: AppColors.textMuted,
      shape: Border(),
      collapsedShape: Border(),
    ),
    scrollbarTheme: ScrollbarThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.hovered) || s.contains(WidgetState.dragged)
            ? AppColors.textFaint
            : AppColors.outlineStrong,
      ),
      radius: const Radius.circular(AppRadius.pill),
      thickness: const WidgetStatePropertyAll(6),
    ),

    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: AppColors.glassMenu,
      contentTextStyle: text.bodyMedium,
      actionTextColor: AppColors.accent,
      closeIconColor: AppColors.textMuted,
      elevation: 0,
      shape: const RoundedRectangleBorder(
        borderRadius: AppRadius.mdAll,
        side: BorderSide(color: AppColors.glassEdge),
      ),
      // On the PC a narrow card instead of a bar across the whole window.
      width: !kIsWeb && Platform.isWindows ? AppSize.snackBarWide : null,
    ),
  );
}

/// Chips stand on a Material that paints the theme's (solid) canvas colour under their own
/// fill, so they never let the background through. Under this they are as see-through as
/// the other tiles (Settings → Appearance → Tiles).
class SeeThroughChips extends StatelessWidget {
  const SeeThroughChips({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Theme(data: theme.copyWith(canvasColor: Colors.transparent), child: child);
  }
}
