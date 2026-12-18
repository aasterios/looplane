import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../net/app_update.dart';
import '../services.dart';
import 'app_keys.dart';
import 'library_screen.dart';
import 'player_bar.dart';
import 'player_widgets.dart';
import 'playlists_screen.dart';
import 'search_screen.dart';
import 'tab_icon.dart';
import 'settings_screen.dart';
import 'stats_screen.dart';
import 'list_parts.dart';
import 'theme.dart';
import '../l10n/l10n.dart';
import 'welcome/tour_keys.dart';
import 'window_caption.dart' show kEdgeLine;

/// Tab names, the same in the rail and in the bottom bar.
String tabLabel(int index) => switch (index) {
  0 => l10n.navLibrary,
  1 => l10n.navDiscover,
  2 => l10n.navPlaylists,
  // short for the tab: "Estadísticas" broke over two lines under the phone's icon
  3 => l10n.navStatsTab,
  _ => l10n.settingsTitle,
};

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> with SingleTickerProviderStateMixin {
  int _index = 0;

  /// Switching tabs (pages keep their state): the old page fades out quickly while moving
  /// back a little, the new one comes in along the menu's axis from the side of the tab
  /// that was chosen (from below when going down the rail, from the right on the phone's
  /// bar) and settles. A shared axis, as for pages side by side.
  late final AnimationController _switch = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 340),
    value: 1,
  );

  /// The tab left behind while [_switch] runs.
  int? _previous;

  /// How tall the phone's mini player is (0 with nothing playing).
  double _miniHeight = 0;

  /// On a PC: the navigator of the page area (pages, player bar, full player).
  final _content = GlobalKey<NavigatorState>();

  /// 1 when the chosen tab is after the previous one, -1 when before.
  double _direction = 1;

  @override
  void dispose() {
    _switch.dispose();
    super.dispose();
  }

  /// One tab's page during a switch: the incoming one slides [enter] px in and fades in,
  /// the outgoing one fades out in the first 45 % while moving [exit] px the other way.
  Widget _tabPage(int i, Widget page, Axis axis) {
    final current = i == _index;
    final leaving = i == _previous && _switch.isAnimating;
    final hidden = !current && !leaving;
    return Offstage(
      offstage: hidden,
      child: TickerMode(
        enabled: !hidden,
        child: IgnorePointer(
          ignoring: !current,
          child: AnimatedBuilder(
            animation: _switch,
            child: page,
            builder: (context, child) {
              final t = _switch.value;
              double distance;
              double opacity;
              if (current) {
                final move = Curves.easeOutCubic.transform(t);
                distance = 28 * _direction * (1 - move);
                opacity = Curves.easeOut.transform(((t - 0.1) / 0.6).clamp(0.0, 1.0));
              } else if (leaving) {
                final gone = Curves.easeIn.transform((t / 0.45).clamp(0.0, 1.0));
                distance = -12 * _direction * gone;
                opacity = 1 - gone;
              } else {
                distance = 0;
                opacity = 1;
              }
              final offset = axis == Axis.vertical ? Offset(0, distance) : Offset(distance, 0);
              return Opacity(
                opacity: opacity,
                child: Transform.translate(offset: offset, child: child),
              );
            },
          ),
        ),
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    if (Platform.isAndroid) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _askBatteryOnce());
    }
  }

  Future<void> _askBatteryOnce() async {
    final db = Services.of(context).db;
    if (await db.getSetting('battery_asked') != null || !mounted) return;
    await db.putSetting('battery_asked', '1');
    if (mounted) await requestBatteryExemption(context);
  }

  static const _pages = [LibraryScreen(), SearchScreen(), PlaylistsScreen(), StatsScreen(), SettingsScreen()];

  /// Every tab has its own navigator, so a playlist or podcast opens inside the
  /// content area and the menu and player bar stay on screen. Global keys keep
  /// each tab's pages when the window crosses the wide-layout width.
  final _navigators = [for (final _ in _pages) GlobalKey<NavigatorState>()];
  late final _observers = [for (final _ in _pages) _StackObserver(_stackChanged)];

  void _stackChanged() {
    if (mounted) setState(() {});
  }

  bool get _tabCanPop => _navigators[_index].currentState?.canPop() ?? false;

  static const _destinations = [
    (Icons.library_music_outlined, Icons.library_music),
    (Icons.explore_outlined, Icons.explore),
    (Icons.queue_music_outlined, Icons.queue_music),
    (Icons.insights_outlined, Icons.insights),
    (Icons.settings_outlined, Icons.settings),
  ];

  /// The "Szukaj" tab shows how many tracks are downloading, from any screen.
  Widget _withCount(int index, Widget icon) {
    if (index != 1) return icon;
    final downloads = Services.of(context).downloads;
    return ListenableBuilder(
      listenable: downloads,
      builder: (context, _) {
        final active = downloads.tasks.where((t) => t.isActive).length;
        return Badge(isLabelVisible: active > 0, label: Text('$active'), child: icon);
      },
    );
  }

  @override
  Widget build(BuildContext context) => AppKeys(
    onSearch: () {
      _select(1);
      _navigators[1].currentState?.popUntil((route) => route.isFirst);
      WidgetsBinding.instance.addPostFrameCallback((_) => searchFieldFocus.requestFocus());
    },
    child: _shell(context),
  );

  void _select(int i) {
    if (i == _index) {
      // Tapping the open tab again goes back to its first page.
      _navigators[i].currentState?.popUntil((route) => route.isFirst);
      return;
    }
    setState(() {
      _direction = i > _index ? 1 : -1;
      _previous = _index;
      _index = i;
    });
    if (MediaQuery.disableAnimationsOf(context)) return;
    _switch.forward(from: 0);
  }

  Widget _shell(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= kWideLayout;
    final pages = AnimatedBuilder(
      // Rebuilt when a switch ends, so the page left behind goes offstage.
      animation: _switch,
      builder: (context, _) => PopScope(
        // Back first closes pages opened inside the current tab.
        canPop: !_tabCanPop,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _navigators[_index].currentState?.maybePop();
        },
        child: Stack(
          fit: StackFit.expand,
          children: [
            for (final (i, page) in _pages.indexed)
              _tabPage(
                i,
                Navigator(
                  key: _navigators[i],
                  observers: [_observers[i]],
                  onGenerateInitialRoutes: (_, _) => [MaterialPageRoute<void>(builder: (_) => page)],
                ),
                wide ? Axis.vertical : Axis.horizontal,
              ),
          ],
        ),
      ),
    );

    if (wide) {
      // PC: menu on the left; the page area beside it, with the player bar over its bottom
      // ([_ContentArea]).
      return Scaffold(
        body: Row(
          children: [
            NavigationRail(
              selectedIndex: _index,
              onDestinationSelected: _select,
              leading: Padding(
                padding: const EdgeInsets.fromLTRB(0, AppSpace.md, 0, AppSpace.lg),
                child: Tooltip(
                  message: 'Looplane $appVersionLabel',
                  child: const _AppMark(),
                ),
              ),
              // The version, small and centred at the foot of the menu.
              trailingAtBottom: true,
              trailing: Padding(
                padding: const EdgeInsets.only(bottom: AppSpace.md),
                child: Text(
                  appVersionLabel,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(color: AppColors.textMuted),
                ),
              ),
              destinations: [
                for (final (i, (icon, selected)) in _destinations.indexed)
                  NavigationRailDestination(
                    // Only one of the two is on screen at a time, so they can share the tour's key.
                    icon: KeyedSubtree(key: TourKeys.tabs[i], child: _withCount(i, Icon(icon))),
                    selectedIcon: KeyedSubtree(
                      key: TourKeys.tabs[i],
                      child: _withCount(i, TabIcon(tab: i, child: Icon(selected))),
                    ),
                    label: Text(tabLabel(i)),
                    padding: const EdgeInsets.symmetric(vertical: AppSpace.xxs),
                  ),
              ],
            ),
            // A thin line between the menu and the page, meeting the caption's line at the top.
            VerticalDivider(width: 1, thickness: 1, color: kEdgeLine),
            Expanded(
              // The pages and the player bar in a navigator of their own, so the full player
              // (and what it opens) covers them but not the menu. Back and Esc reach it.
              child: NavigatorPopHandler(
                onPopWithResult: (_) => _content.currentState?.maybePop(),
                child: _ContentScope(
                  pages: pages,
                  miniHeight: _miniHeight,
                  onBarSize: (height) {
                    if (mounted && height != _miniHeight) setState(() => _miniHeight = height);
                  },
                  child: Navigator(
                    key: _content,
                    onGenerateInitialRoutes: (_, _) => [
                      PageRouteBuilder<void>(pageBuilder: (_, _, _) => const _ContentArea()),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    // Phone: a mini player floating over the bottom of the page, above the navigation, so
    // the list scrolls on under it (see-through, it shows there). The page is told it is
    // there (bottom padding), so its lists end with room for it ([AppSpace.endOf]) and its
    // floating button stands above it.
    final media = MediaQuery.of(context);
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          MediaQuery(
            data: media.copyWith(
              padding: media.padding.copyWith(bottom: media.padding.bottom + _miniHeight),
              // also as view padding: a page's own floating button stands above the player
              viewPadding: media.viewPadding.copyWith(bottom: media.viewPadding.bottom + _miniHeight),
            ),
            child: SafeArea(bottom: false, child: pages),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: MeasureSize(
              onSize: (size) {
                if (mounted && size.height != _miniHeight) setState(() => _miniHeight = size.height);
              },
              child: const MiniPlayer(),
            ),
          ),
        ],
      ),
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          NavigationBar(
            selectedIndex: _index,
            onDestinationSelected: _select,
            destinations: [
              for (final (i, (icon, selected)) in _destinations.indexed)
                KeyedSubtree(
                  key: TourKeys.tabs[i],
                  child: NavigationDestination(
                    icon: _withCount(i, Icon(icon)),
                    selectedIcon: _withCount(i, TabIcon(tab: i, child: Icon(selected))),
                    label: tabLabel(i),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The app's mark at the top of the side menu.
class _AppMark extends StatelessWidget {
  const _AppMark();

  @override
  Widget build(BuildContext context) {
    return const AppMark(size: AppSize.touch);
  }
}

/// Tells the shell when a tab's stack of pages changes, so system back knows
/// whether to close a page or leave the app.
class _StackObserver extends NavigatorObserver {
  _StackObserver(this.onChange);

  final VoidCallback onChange;

  void _later() => WidgetsBinding.instance.addPostFrameCallback((_) => onChange());

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) => _later();

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) => _later();

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) => _later();

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) => _later();
}

/// What the PC's page area shows, handed down past its navigator ([_ContentArea]).
class _ContentScope extends InheritedWidget {
  const _ContentScope({required this.pages, required this.miniHeight, required this.onBarSize, required super.child});

  final Widget pages;
  final double miniHeight;
  final ValueChanged<double> onBarSize;

  @override
  bool updateShouldNotify(_ContentScope old) =>
      pages != old.pages || miniHeight != old.miniHeight || onBarSize != old.onBarSize;
}

/// A PC's page area: the pages, with the player bar floating over their bottom. The pages go
/// on under the bar (see-through, it shows there) and are told it is there (bottom padding),
/// so their lists end above it and what does not scroll (a tower, a realm's map) stands above it.
class _ContentArea extends StatelessWidget {
  const _ContentArea();

  @override
  Widget build(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<_ContentScope>()!;
    final media = MediaQuery.of(context);
    return Stack(
      fit: StackFit.expand,
      children: [
        MediaQuery(
          data: media.copyWith(
            padding: media.padding.copyWith(bottom: media.padding.bottom + scope.miniHeight),
            viewPadding: media.viewPadding.copyWith(bottom: media.viewPadding.bottom + scope.miniHeight),
          ),
          child: scope.pages,
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: MeasureSize(onSize: (size) => scope.onBarSize(size.height), child: const PlayerBar()),
        ),
      ],
    );
  }
}
