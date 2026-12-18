import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../net/towers_api.dart';
import '../services.dart';
import 'theme.dart';
import 'tower_widgets.dart';
import 'towers_screens.dart';
import '../l10n/l10n.dart';
import 'welcome/tour_keys.dart';

/// Shown above the search hint while nothing is searched: the tower games and search in towers.
class DiscoverSection extends StatefulWidget {
  const DiscoverSection({super.key, this.load, this.online});

  /// For tests; by default the games come from the server.
  final Future<List<TowerGame>> Function()? load;

  /// For tests; by default whether the server connection is up.
  final ValueListenable<bool>? online;

  @override
  State<DiscoverSection> createState() => _DiscoverSectionState();
}

class _DiscoverSectionState extends State<DiscoverSection> {
  Future<List<TowerGame>>? _games;
  Listenable? _connection;
  bool Function() _isOnline = () => false;
  bool _wasOnline = false;
  bool _failed = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_connection == null) {
      final online = widget.online;
      if (online != null) {
        _connection = online;
        _isOnline = () => online.value;
      } else if (widget.load == null) {
        final connection = Services.of(context).connection;
        _connection = connection;
        _isOnline = () => connection.isOnline;
      }
      _connection?.addListener(_onConnection);
      _wasOnline = _isOnline();
    }
    _games ??= _start();
  }

  @override
  void dispose() {
    _connection?.removeListener(_onConnection);
    super.dispose();
  }

  Future<List<TowerGame>>? _start() {
    final load = widget.load ?? Services.of(context).connection.api?.towerGames;
    if (load == null) {
      _failed = true;
      return null;
    }
    _failed = false;
    final games = load();
    games.then((list) => _failed = list.isEmpty, onError: (_) => _failed = true);
    return games;
  }

  /// Loads the games again when the server comes back after a failed first try (e.g. the phone
  /// started away from home).
  void _onConnection() {
    final online = _isOnline();
    if (online && !_wasOnline && _failed && mounted) {
      final games = _start();
      setState(() {
        _games = games;
      });
    }
    _wasOnline = online;
  }

  @override
  Widget build(BuildContext context) {
    final games = _games;
    if (games == null) return const SizedBox.shrink();
    final theme = Theme.of(context).textTheme;
    return FutureBuilder<List<TowerGame>>(
      future: games,
      builder: (context, snapshot) {
        final list = snapshot.data;
        if (list == null || list.isEmpty) return const SizedBox.shrink(); // offline or still loading
        return Padding(
          key: TourKeys.discoverTowers,
          padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.md, AppSpace.md, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.towerMusic, style: theme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
              const SizedBox(height: AppSpace.xs),
              Wrap(
                spacing: AppSpace.xs,
                runSpacing: AppSpace.xs,
                children: [for (final (i, game) in list.indexed) GameCard(game: game, index: i)],
              ),
              const SizedBox(height: AppSpace.xs),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.manage_search),
                title: Text(l10n.searchInTowers),
                subtitle: Text(l10n.searchInTowersHint),
                onTap: () => Navigator.of(context).push(TowerSearchScreen.route()),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Where a tower game's logo is kept in the app, shown behind its card.
String gameLogoAsset(String gameId) => 'assets/games/$gameId.png';

/// The game cards' motion: they rise into place one after another; on hover a card lifts and grows a
/// little at once while its logo slowly zooms in behind; a press pushes it in.
const cardRise = Duration(milliseconds: 300);
const cardStagger = Duration(milliseconds: 70);
const cardHover = Duration(milliseconds: 90);
const cardLogoZoom = Duration(milliseconds: 250);

class GameCard extends StatefulWidget {
  const GameCard({super.key, required this.game, this.index = 0});

  final TowerGame game;

  /// Its place in the row: each next card rises [cardStagger] later.
  final int index;

  @override
  State<GameCard> createState() => _GameCardState();
}

class _GameCardState extends State<GameCard> {
  bool _hover = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final game = widget.game;
    final still = MediaQuery.disableAnimationsOf(context);
    final theme = Theme.of(context).textTheme;
    final muted = theme.bodySmall?.copyWith(color: AppColors.textMuted);
    final lines = <String>[
      if (game.towerCount > 0) l10n.towerCount(game.towerCount) else l10n.noTowersCopied,
      if (game.towerCount > 0 && game.refreshedAt != null) l10n.asOf(shortDate(game.refreshedAt!)),
      if (game.lastError != null) game.lastError!,
    ];
    // hover in at once, out a little slower; a press answers in 120 ms
    final lift = _pressed ? 0.0 : (_hover ? -4.0 : 0.0);
    final scale = _pressed ? .97 : (_hover ? 1.02 : 1.0);
    final card = AnimatedContainer(
      key: const ValueKey('game-card-body'),
      duration: still ? Duration.zero : (_pressed ? const Duration(milliseconds: 120) : (_hover ? cardHover : cardLogoZoom)),
      curve: Curves.easeOutCubic,
      transform: Matrix4.translationValues(0, lift, 0)..scaleByDouble(scale, scale, 1, 1),
      transformAlignment: Alignment.center,
      width: 168,
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _hover ? const Color(0x59FFFFFF) : const Color(0x14FFFFFF)),
        boxShadow: [
          BoxShadow(
            color: const Color(0x8C000000),
            blurRadius: _hover ? 22 : 8,
            offset: Offset(0, _hover ? 10 : 3),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Stack(
          children: [
            // The game's logo behind the text (assets/games/<id>.png), slowly closer on hover.
            Positioned.fill(
              child: AnimatedScale(
                key: const ValueKey('game-card-logo'),
                scale: _hover ? 1.06 : 1,
                duration: still ? Duration.zero : cardLogoZoom,
                curve: Curves.easeOutCubic,
                child: Image.asset(
                  gameLogoAsset(game.id),
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                ),
              ),
            ),
            // darkened at the bottom for the text; a little lighter on hover
            Positioned.fill(
              child: AnimatedOpacity(
                opacity: _hover ? .8 : 1,
                duration: still ? Duration.zero : cardLogoZoom,
                child: const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0x330A0A14), Color(0xE60A0A14)],
                    ),
                  ),
                ),
              ),
            ),
            Material(
              type: MaterialType.transparency,
              child: InkWell(
                onTap: () => Navigator.of(context).push(TowerGameScreen.route(game)),
                onHover: (over) => setState(() => _hover = over),
                onHighlightChanged: (down) => setState(() => _pressed = down),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(AppSpace.sm, AppSpace.xl, AppSpace.sm, AppSpace.sm),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(game.name, style: theme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                      for (final line in lines) Text(line, style: muted),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
    if (still) return card;
    // rises 16 px into place as it fades in, each card a little after the one before
    final delay = cardStagger * widget.index;
    final total = delay + cardRise;
    return TweenAnimationBuilder<double>(
      key: const ValueKey('game-card-rise'),
      tween: Tween(begin: 0, end: 1),
      duration: total,
      curve: Interval(delay.inMicroseconds / total.inMicroseconds, 1, curve: Curves.easeOutCubic),
      child: card,
      builder: (context, v, child) =>
          Opacity(opacity: v, child: Transform.translate(offset: Offset(0, 16 * (1 - v)), child: child)),
    );
  }
}
