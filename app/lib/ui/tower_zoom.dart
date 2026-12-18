import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:audio_service/audio_service.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/scheduler.dart' show SchedulerBinding;

import '../data/database.dart';
import '../logic/realms.dart';
import '../logic/tower_actions.dart';
import '../logic/tower_layout.dart';
import '../net/server_api.dart';
import '../net/towers_api.dart';
import '../services.dart';
import '../util/text.dart';
import 'capped_clock.dart';
import 'realm_art.dart';
import 'realm_chrome.dart';
import 'search_screen.dart';
import 'smooth_scroll.dart';
import 'wiki_button.dart';
import 'song_pick.dart';
import 'theme.dart';
import 'tower_actions_mixin.dart';
import 'tower_screen.dart';
import '../l10n/l10n.dart';

/// A tower opened from the realm map: the realm zooms in on it, its miniature grows into a big tower of
/// the same square tiles, and each floor's song comes out of its tile as a band. A tower of up to ten
/// floors fits the screen; a taller one keeps the ten-floor tile and scrolls, starting at floor 1.

const _top = 118.0;
const _below = 54.0;

/// The tower scrolls under the bar and the actions, from here down.
const _viewTop = 110.0;

/// Taller towers keep the tile of this many floors and scroll.
const _fitFloors = 10;

/// Where the tower stands in a box of [size].
double _towerLeft(Size size) => math.max(14.0, (size.width * .1).roundToDouble());

/// [inset] is the status bar's height over the screen (a phone's), which pushes the bar down.
double _tileFor(TowerSummary tower, Size size, int floors, double inset) => zoomTile(
    height: size.height - _below - _top - inset, floors: math.min(floors, _fitFloors), mini: isMiniTower(tower));

/// Lets the screen close an open "+N" list on back instead of leaving the tower.
class TowerZoomController {
  _TowerZoomBodyState? _state;

  /// Closes the open list; false when none was open.
  bool closePopover() {
    final state = _state;
    if (state == null) return false;
    if (state._open != null) {
      state._close();
      return true;
    }
    // then back (Escape) leaves picking songs, before it leaves the tower
    if (state._pick.active) {
      state._pick.clear();
      return true;
    }
    return false;
  }
}

/// The tower, its bands and the tower's buttons, laid out to fill [size].
class TowerZoomBody extends StatefulWidget {
  const TowerZoomBody({
    super.key,
    required this.detail,
    required this.size,
    required this.songButtons,
    required this.onPlay,
    required this.onPlayAll,
    required this.onPlaylist,
    required this.onDownloadAll,
    this.onHistory,
    this.reveal,
    this.from,
    this.controller,
    this.onAddPicked,
  });

  /// Adds the songs held and tapped to a playlist; null: songs cannot be picked.
  final Future<void> Function(SongPick pick)? onAddPicked;

  final TowerDetail detail;
  final Size size;

  /// Download and add to playlist for a song, or "Find song" for a floor without one.
  final Widget Function(TowerRow row) songButtons;
  final void Function(TowerRow row) onPlay;
  final VoidCallback onPlayAll, onPlaylist, onDownloadAll;
  final VoidCallback? onHistory;

  /// 0 → 1 while the tower grows out of [from] (local to this box); null: shown at once.
  final Animation<double>? reveal;
  final Rect? from;
  final TowerZoomController? controller;

  @override
  State<TowerZoomBody> createState() => _TowerZoomBodyState();
}

class _TowerZoomBodyState extends State<TowerZoomBody> {
  /// The band whose "+N" is open; -1 for "Other music"; null when nothing is open.
  int? _open;

  /// The floors of the song tile under the mouse, lit on the tower.
  (int, int)? _hover;

  /// Songs held and tapped, to add to a playlist together.
  final _pick = SongPick();

  @override
  void initState() {
    super.initState();
    widget.controller?._state = this;
  }

  @override
  void didUpdateWidget(TowerZoomBody old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      if (old.controller?._state == this) old.controller?._state = null;
      widget.controller?._state = this;
    }
  }

  @override
  void dispose() {
    if (widget.controller?._state == this) widget.controller?._state = null;
    _pick.dispose();
    super.dispose();
  }

  void _close() => setState(() => _open = null);

  @override
  Widget build(BuildContext context) {
    final reveal = widget.reveal;
    final body = reveal == null
        ? _layout(1)
        : AnimatedBuilder(animation: reveal, builder: (context, _) => _layout(reveal.value));
    return widget.onAddPicked == null ? body : SongPickScope(pick: _pick, child: body);
  }

  Widget _layout(double t) {
    final size = widget.size;
    final tower = widget.detail.tower;
    final colours = towerFloorColours(tower);
    final n = math.max(1, colours.length);
    final (:bands, :other) = towerBands(widget.detail.rows, colours.length);
    // The bar sits under a phone's status bar; the actions and the tower move down with it.
    final inset = MediaQuery.paddingOf(context).top;
    final viewTop = _viewTop + inset;
    final tile = _tileFor(tower, size, n, inset);
    // The scrolled part: from [viewTop] to the bottom, or taller when the tower needs it.
    final viewHeight = math.max(0.0, size.height - viewTop);
    final contentHeight = math.max(viewHeight, n * tile + (_top - _viewTop) + _below);
    // Where the content starts on screen while it is scrolled to the bottom (as it opens).
    final shift = tower.descending ? viewTop : size.height - contentHeight;
    final ground = contentHeight - _below;
    final left = _towerLeft(size);
    final bandLeft = left + tile;
    final bandWidth = math.max(0.0, size.width - bandLeft - 12);
    final towerRect = Rect.fromLTWH(left, ground - n * tile, tile, n * tile);
    final grow = Curves.easeOutCubic.transform((t / .75).clamp(0.0, 1.0));
    final shown = Rect.lerp(widget.from?.translate(0, -shift) ?? towerRect, towerRect, grow)!;
    final fade = ((t - .75) / .25).clamp(0.0, 1.0);
    final scale = shown.height / towerRect.height;
    final open = _open;
    final black = glowColour(tower) == const Color(0xFF000000);
    int slot(int f) => floorSlot(f, n, descending: tower.descending);
    // the most crowded floor sets the song tiles' width, so every floor's tiles line up in columns
    final columns = bands.map((b) => b.tiles(bandWidth)).fold(1, math.max);
    final content = SizedBox(
      width: size.width,
      height: contentHeight,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // Ukraine Tower (once IKEA Tower) has the game's IKEA sign beside it, where there is room
          if (hasIkeaSign(tower) && left >= 70)
            Positioned(
              key: const ValueKey('ikea-sign'),
              left: 6,
              width: left - 16,
              top: ground - math.min(n * tile * .75, (left - 16) * 2.6),
              bottom: contentHeight - ground,
              child: Opacity(opacity: fade, child: const CustomPaint(painter: IkeaSignPainter())),
            ),
          // the difficulty glow under the tower
          if (fade > 0)
            Positioned(
              left: left + tile / 2 - tile * 1.2,
              width: tile * 2.4,
              top: ground - 10,
              height: 22,
              child: Opacity(
                opacity: fade * (black ? 1 : .85),
                child: ImageFiltered(
                  imageFilter: ImageFilter.blur(sigmaX: 9, sigmaY: 9),
                  child: DecoratedBox(
                    decoration: BoxDecoration(color: glowColour(tower), borderRadius: BorderRadius.circular(99)),
                  ),
                ),
              ),
            ),
          // the tower's outline and drop shadow
          Positioned.fromRect(
            rect: shown,
            child: const DecoratedBox(
              decoration: BoxDecoration(
                boxShadow: [
                  BoxShadow(color: Color(0x99000000), spreadRadius: 1),
                  BoxShadow(color: Color(0xBB000000), blurRadius: 34, offset: Offset(0, 16)),
                ],
              ),
            ),
          ),
          // the tower: square tiles, floor 1 at the bottom (at the top of a descending tower)
          for (var f = 1; f <= colours.length; f++)
            Positioned(
              key: ValueKey('tile-$f'),
              left: shown.left,
              top: shown.bottom - slot(f) * tile * scale,
              width: shown.width,
              height: tile * scale,
              child: _Tile(parts: colours[f - 1], floor: f, showNumber: tile >= 14 && fade > 0, edge: tower.floorEdge,
                  rainbow: tower.rainbowFloors.contains(f)),
            ),
          // the outline round the whole tower, over its tiles
          Positioned.fromRect(
            rect: shown,
            child: IgnorePointer(
              child: DecoratedBox(
                key: const ValueKey('tower-outline'),
                decoration: BoxDecoration(border: Border.all(color: towerOutline(tower), width: 2)),
              ),
            ),
          ),
          // the floors of the song under the mouse, lit on the tower: an earlier song's own floors
          if (_hover case (final a, final b) when fade > 0 && a >= 1 && b <= colours.length)
            Positioned(
              key: const ValueKey('floor-hover'),
              left: shown.left - 2,
              width: shown.width + 4,
              top: ground - math.max(slot(a), slot(b)) * tile - 2,
              height: (b - a + 1) * tile + 4,
              child: const IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: Color(0x33FFFFFF),
                    border: Border.fromBorderSide(BorderSide(color: Colors.white, width: 2)),
                    boxShadow: [BoxShadow(color: Color(0x66FFFFFF), blurRadius: 10)],
                  ),
                ),
              ),
            ),
          for (final (i, band) in bands.indexed)
            if (bandReveal(t, i) case final v when v > 0)
              Positioned(
                left: bandLeft,
                width: bandWidth,
                top: ground - math.max(slot(band.from), slot(band.to)) * tile + 1,
                height: (band.to - band.from + 1) * tile - 2,
                // each band slides 12 px out of its tile as it fades in, floor 1's first
                child: Transform.translate(
                  key: ValueKey('band-slide-$i'),
                  offset: Offset(-12 * (1 - v), 0),
                  child: Opacity(
                  opacity: v,
                  child: ZoomBand(
                    band: band,
                    descending: tower.descending,
                    columns: columns,
                    colours: colours,
                    rainbow: tower.rainbowFloors,
                    tile: tile,
                    songButtons: widget.songButtons,
                    onPlay: widget.onPlay,
                    onMore: () => setState(() => _open = _open == i ? null : i),
                    onHover: (floors) {
                      if (floors != _hover) setState(() => _hover = floors);
                    },
                  ),
                ),
                ),
              ),
          if (open != null && open >= 0 && open < bands.length) ...[
            Positioned.fill(
              child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: () => setState(() => _open = null)),
            ),
            _popover(open, bands, other, tile, ground, bandLeft, bandWidth, contentHeight),
          ],
        ],
      ),
    );
    return SizedBox.fromSize(
      size: size,
      child: Stack(
        clipBehavior: Clip.hardEdge,
        children: [
          Positioned(
            left: 0,
            right: 0,
            top: viewTop,
            bottom: 0,
            child: SmoothScroll(
              child: SingleChildScrollView(
                key: const ValueKey('tower-scroll'),
                primary: true,
                // a tall tower opens at floor 1: the bottom, or the top of a descending one
                reverse: !tower.descending,
                physics: contentHeight > viewHeight ? null : const NeverScrollableScrollPhysics(),
                child: content,
              ),
            ),
          ),
          if (fade > 0)
            Positioned(
              left: 12,
              right: 12,
              top: 62 + inset,
              height: 48,
              child: Opacity(
                opacity: fade,
                // while songs are picked, "N songs picked · Add to playlist" stands in for the buttons
                child: ListenableBuilder(
                  listenable: _pick,
                  builder: (context, _) => _pick.active && widget.onAddPicked != null
                      ? Row(
                          children: [
                            Expanded(child: SongPickBar(pick: _pick, onAdd: () => widget.onAddPicked!(_pick))),
                            // earlier music and the winroom stay in reach while picking
                            if (other.isNotEmpty) _otherMusic(other),
                          ],
                        )
                      : _actions(other),
                ),
              ),
            ),
          if (open == -1) ...[
            Positioned.fill(
              child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: () => setState(() => _open = null)),
            ),
            _popover(-1, bands, other, tile, ground, bandLeft, bandWidth, size.height),
          ],
        ],
      ),
    );
  }

  /// "Other music (3)": lobby, winroom and earlier songs not tied to a floor.
  Widget _otherMusic(List<TowerRow> other) {
    final narrow = widget.size.width < 600;
    return ActionPill(
      icon: narrow ? Icons.library_music_outlined : null,
      // on a phone the icon and the count, the words on hover
      label: narrow ? '${other.length}' : l10n.otherMusicNarrow(other.length),
      tooltip: l10n.otherMusicNarrow(other.length),
      onPressed: () => setState(() => _open = _open == -1 ? null : -1),
    );
  }

  Widget _actions(List<TowerRow> other) {
    final tower = widget.detail.tower;
    // One line that never grows past its slot: icons only on a phone, scaled down if still too wide.
    final narrow = widget.size.width < 600;
    return Row(
      children: [
        Expanded(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Row(
              spacing: 8,
              children: [
                ActionPill(
                  icon: Icons.play_arrow_rounded,
                  label: l10n.playAll,
                  onPressed: widget.onPlayAll,
                  primary: true,
                  play: true,
                  iconOnly: narrow,
                ),
                ActionPill(
                  icon: Icons.playlist_add,
                  label: l10n.createPlaylist,
                  onPressed: widget.onPlaylist,
                  iconOnly: narrow,
                ),
                ActionPill(
                  icon: Icons.download_rounded,
                  label: l10n.downloadAll,
                  onPressed: widget.onDownloadAll,
                  iconOnly: narrow,
                ),
                if (!narrow)
                  ActionPill(
                    icon: Icons.menu_book_outlined,
                    label: 'Wiki',
                    onPressed: () => openWikiPage(context, tower.game, tower.title),
                  ),
                if (widget.detail.winroomId case final winroom?)
                  ActionPill(
                    icon: Icons.emoji_events_outlined,
                    label: 'Winroom',
                    onPressed: () => Navigator.of(context).push(TowerScreen.route(winroom, widget.detail.gameName)),
                    iconOnly: narrow,
                  ),
                if (other.isNotEmpty) _otherMusic(other),
              ],
            ),
          ),
        ),
        // on a phone the wiki joins the history in "More", so every pill keeps its full size
        if (widget.onHistory != null || narrow)
          PopupMenuButton<void>(
            tooltip: l10n.towerMore,
            iconColor: Colors.white,
            itemBuilder: (_) => [
              if (narrow)
                PopupMenuItem(onTap: () => openWikiPage(context, tower.game, tower.title), child: const Text('Wiki')),
              if (widget.onHistory != null) PopupMenuItem(onTap: widget.onHistory, child: Text(l10n.musicHistory)),
            ],
          ),
      ],
    );
  }

  /// The other songs of a band (or the songs without a floor), above the band when there is room, else
  /// under it, as wide as the band.
  Widget _popover(int open, List<TowerBand> bands, List<TowerRow> other, double tile, double ground, double bandLeft,
      double bandWidth, double height) {
    final size = widget.size;
    final List<(TowerRow, String?)> rows;
    final String title;
    double anchorTop, anchorBottom, left, width;
    if (open < 0 || open >= bands.length) {
      rows = [for (final r in other) (r, r.section == 'current' ? null : sectionWord(r.section))];
      title = l10n.otherMusicTitle(other.length);
      anchorTop = 0;
      anchorBottom = 110 + MediaQuery.paddingOf(context).top;
      width = math.min(420.0, size.width - 24);
      left = size.width - width - 12;
    } else {
      final band = bands[open];
      // a split band shows its next songs beside the first: the list starts after them
      final shown = band.tiles(bandWidth) - 1;
      rows = [
        for (final r in band.extras.skip(shown)) (r, bandSongTag(band, r)),
      ];
      final floors = band.from == band.to
        ? l10n.floorOne('${band.from}')
        : l10n.floorRange('${band.from}', '${band.to}');
      title = l10n.floorsMore(floors, '${rows.length}');
      final n = math.max(1, towerFloorColours(widget.detail.tower).length);
      int slot(int f) => floorSlot(f, n, descending: widget.detail.tower.descending);
      anchorTop = ground - math.max(slot(band.from), slot(band.to)) * tile;
      anchorBottom = ground - (math.min(slot(band.from), slot(band.to)) - 1) * tile;
      left = bandLeft;
      width = bandWidth;
    }
    final boxHeight = math.min(36.0 + rows.length * 54, size.height * .6);
    final above = anchorTop - boxHeight - 6 > 60;
    final top = above ? anchorTop - boxHeight - 6 : math.min(anchorBottom + 6, height - boxHeight - 8);
    return Positioned(
      left: left,
      top: math.max(8, top),
      width: width,
      height: boxHeight,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
        builder: (context, v, child) =>
            Opacity(opacity: v, child: Transform.translate(offset: Offset(0, 6 * (1 - v)), child: child)),
        // See-through and frosted: the tower stays visible behind the floor's songs.
        child: ClipRRect(
          borderRadius: BorderRadius.circular(realmRadius),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0x8C1B1B2B),
                borderRadius: BorderRadius.circular(realmRadius),
                border: Border.all(color: const Color(0x26FFFFFF)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 2, 4, 4),
                    child: Text(
                      title.toUpperCase(),
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: .8,
                        color: realmMuted,
                      ),
                    ),
                  ),
                  Expanded(
                    child: ListView(
                      primary: false,
                      padding: EdgeInsets.zero,
                      children: [
                        for (final (row, tag) in rows)
                          Container(
                            height: 50,
                            margin: const EdgeInsets.only(top: 4),
                            decoration: BoxDecoration(
                              color: const Color(0x0DFFFFFF),
                              borderRadius: BorderRadius.circular(9),
                            ),
                            child: _SongLine(
                              row: row,
                              tag: tag,
                              ink: Colors.white,
                              compact: false,
                              buttons: widget.songButtons(row),
                              onPlay: () => widget.onPlay(row),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A colour shifting smoothly round the hue circle, red to red, every few seconds.
class _Rainbow extends StatefulWidget {
  const _Rainbow({super.key});

  @override
  State<_Rainbow> createState() => _RainbowState();
}

class _RainbowState extends State<_Rainbow> {
  // 30 colour steps a second, not one per screen refresh (240 on a fast screen)
  final _clock = CappedClock(fps: 30);

  /// The colour comes from the frame's time, the same for every rainbow drawn in it (a
  /// floor's tile and its band), so they all show the same colour.
  static const _loopMs = 4000;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // "Remove animations" in the system's settings: the floor keeps one rainbow colour (red).
    _clock.run(CappedClock.shouldRun(context));
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _clock,
    builder: (context, _) {
      final turn = MediaQuery.disableAnimationsOf(context) ? 0.0 : (SchedulerBinding.instance.currentFrameTimeStamp.inMilliseconds % _loopMs) / _loopMs;
      return ColoredBox(color: HSVColor.fromAHSV(1, turn * 360, .85, 1).toColor());
    },
  );
}

class _Tile extends StatelessWidget {
  const _Tile({required this.parts, required this.floor, required this.showNumber, this.edge, this.rainbow = false});

  /// The floor shifts through the rainbow, red to red, instead of its own colour.
  final bool rainbow;

  final List<Color> parts;

  /// The tower's outline colour (Ukraine Tower's yellow), drawn round the floor instead of its shading.
  final Color? edge;
  final int floor;
  final bool showNumber;

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (rainbow)
            Expanded(child: _Rainbow(key: ValueKey('rainbow-floor-$floor')))
          else
            for (final c in parts) Expanded(child: ColoredBox(color: c)),
        ],
      ),
      // a lit top edge and a dark bottom edge, so each floor reads as a block; or the tower's own outline
      if (edge != null)
        DecoratedBox(decoration: BoxDecoration(border: Border.all(color: edge!, width: 2)))
      else
        const DecoratedBox(
          decoration: BoxDecoration(
            border: Border(
              top: BorderSide(color: Color(0x22FFFFFF)),
              bottom: BorderSide(color: Color(0x55000000)),
            ),
          ),
        ),
      // the floor number in the middle of its tile, as big as the tile allows
      if (showNumber)
        LayoutBuilder(
          builder: (context, box) => Center(
            child: Text(
              '$floor',
              maxLines: 1,
              style: TextStyle(
                fontSize: (math.min(box.maxWidth, box.maxHeight) * .42).clamp(10.0, 28.0),
                fontWeight: FontWeight.w600,
                height: 1,
                color: inkOn(parts.first).withValues(alpha: .75),
              ),
            ),
          ),
        ),
    ],
  );
}

/// Floors [TowerBand.from]..[TowerBand.to] beside the tower: each floor's colour next to its tile (a
/// split floor split in half here too), the first song with its buttons, and "+N" for the rest.
class ZoomBand extends StatelessWidget {
  const ZoomBand({
    super.key,
    required this.band,
    required this.colours,
    required this.tile,
    required this.songButtons,
    required this.onPlay,
    required this.onMore,
    this.onHover,
    this.descending = false,
    this.rainbow = const {},
    this.columns = 1,
  });

  /// The song tiles of the tower's most crowded band: every split band's tiles are 1/[columns] wide.
  final int columns;

  /// The tower is climbed downwards: its floors run top to bottom from floor 1.
  final bool descending;

  /// Floors that shift through the rainbow: the band beside them shifts with them.
  final Set<int> rainbow;

  final TowerBand band;
  final List<List<Color>> colours;
  final double tile;
  final Widget Function(TowerRow row) songButtons;
  final void Function(TowerRow row) onPlay;
  final VoidCallback onMore;

  /// The mouse moved onto a song tile (its song's floors) or off it (null).
  final void Function((int, int)? floors)? onHover;

  @override
  Widget build(BuildContext context) {
    // top to bottom as on the tower beside it
    final numbers = [for (var f = band.to; f >= band.from; f--) f];
    if (descending) numbers.setAll(0, numbers.reversed.toList());
    final floors = [for (final f in numbers) colours[f - 1]];
    final all = [for (final parts in floors) ...parts];
    // a rainbow floor's colour keeps moving: white text with a shadow reads on all of it
    final mixed = all.toSet().length > 1 || numbers.any(rainbow.contains);
    final ink = mixed ? Colors.white : inkOn(all.first);
    final disc = playDisc(all, changing: numbers.any(rainbow.contains));
    final compact = tile < 46;
    final song = band.songs.firstOrNull;
    final label = band.from == band.to ? 'F${band.from}' : 'F${band.from}–${band.to}';
    return DecoratedBox(
      decoration: const BoxDecoration(
        borderRadius: BorderRadius.horizontal(right: Radius.circular(realmRadius)),
        boxShadow: [BoxShadow(color: Color(0x66000000), blurRadius: 12, offset: Offset(0, 4))],
      ),
      child: ClipRRect(
      borderRadius: const BorderRadius.horizontal(right: Radius.circular(realmRadius)),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (k, parts) in floors.indexed)
                Expanded(
                  child: rainbow.contains(numbers[k])
                      ? _Rainbow(key: ValueKey('rainbow-band-${numbers[k]}'))
                      : Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [for (final c in parts) Expanded(child: ColoredBox(color: c))],
                        ),
                ),
            ],
          ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(colors: [Color(0x00000000), Color(0x30000000)]),
            ),
          ),
          if (song == null)
            Padding(
              padding: const EdgeInsets.only(left: 12, right: 10),
              child: Align(
                alignment: Alignment.centerLeft,
                child: FittedBox(
                  child: Text(l10n.noSongOn(label), style: TextStyle(color: ink.withValues(alpha: .75))),
                ),
              ),
            )
          else
            LayoutBuilder(
              builder: (context, box) {
                // a wide band has room for up to 4 songs side by side, each in a tile of its own; the
                // last one carries "+N" for the songs that did not fit
                final n = band.tiles(box.maxWidth);
                final shown = [song, ...band.extras.take(n - 1)];
                Widget line(int k) {
                  final row = shown[k];
                  return _HoverTile(
                    key: ValueKey('hover-tile-$k'),
                    onHover: (on) => onHover?.call(on ? songFloors(band, row) : null),
                    child: _SongLine(
                    row: row,
                    tag: k == 0 ? null : bandSongTag(band, row),
                    ink: ink,
                    shadow: mixed,
                    compact: compact,
                    buttons: songButtons(row),
                    onPlay: () => onPlay(row),
                    disc: disc,
                    more: k == n - 1 ? band.more - (n - 1) : 0,
                    onMore: onMore,
                    band: true,
                  ),
                  );
                }
                if (n == 1) return line(0);
                return Row(
                  key: const ValueKey('split-band'),
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // every tile as wide as on the most crowded floor, a 1 px line between them
                    for (var k = 0; k < n; k++) ...[
                      if (k > 0)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: SizedBox(width: 1, child: ColoredBox(color: ink.withValues(alpha: .3))),
                        ),
                      SizedBox(
                        key: ValueKey('song-tile-$k'),
                        width: (box.maxWidth - (math.max(n, columns) - 1)) / math.max(n, columns),
                        child: line(k),
                      ),
                    ],
                  ],
                );
              },
            ),
        ],
      ),
    ),
    );
  }
}

/// Play, title, "artist · 3:07", the tag of an earlier song, "+N" and the song's buttons, all scaled
/// down to fit a short band.
class _SongLine extends StatelessWidget {
  const _SongLine({
    required this.row,
    required this.ink,
    required this.compact,
    required this.buttons,
    required this.onPlay,
    this.tag,
    this.shadow = false,
    this.more = 0,
    this.onMore,
    this.band = false,
    this.disc,
  });

  /// The play disc's fill; the app's green when null.
  final Color? disc;
  final TowerRow row;
  final String? tag;
  final Color ink;
  final bool shadow, compact, band;
  final Widget buttons;
  final VoidCallback onPlay;
  final int more;
  final VoidCallback? onMore;

  @override
  Widget build(BuildContext context) {
    final hit = row.hit;
    final playable = hit != null && row.match != TowerMatch.dead;
    final unknown = isUnknownSong(row);
    final title = unknown ? l10n.unknownSong : (hit?.title ?? (row.text.isEmpty ? '—' : row.text));
    final details = [?hit?.artist, if (hit?.durationS case final s?) formatDuration(Duration(seconds: s))].join(' · ');
    // hold a song to pick it for a playlist; while picking, a tap picks or lets go
    final pick = SongPickScope.of(context);
    final pickHit = pick == null ? null : pickableHit(row);
    final picking = pick != null && pick.active;
    final picked = pickHit != null && pick!.has(pickHit);
    final shadows = shadow
        ? const [Shadow(color: Color(0x99000000), blurRadius: 4), Shadow(color: Color(0x99000000), blurRadius: 2, offset: Offset(0, 1))]
        : null;
    return LayoutBuilder(
      builder: (context, box) {
        final h = box.maxHeight;
        final button = math.min(compact ? 22.0 : 34.0, math.max(10.0, h - 4));
        final titleSize = compact ? 12.0 : 14.0;
        final line = Padding(
          padding: EdgeInsets.only(left: band ? 12 : 8, right: band ? 10 : 8),
          child: Row(
            spacing: compact ? 5 : 8,
            children: [
              if (picking && pickHit != null)
                RoundSongButton(
                  key: ValueKey('pick-${row.section}-${row.position}'),
                  icon: picked ? Icons.check_rounded : Icons.add_rounded,
                  tooltip: picked ? l10n.picked : l10n.pick,
                  play: picked,
                  size: button,
                  onPressed: () => pick.toggle(pickHit),
                )
              else
                _PlayPause(hit: playable ? hit : null, size: button, fill: disc, onPlay: playable ? onPlay : null),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: ink,
                          fontSize: titleSize,
                          fontWeight: FontWeight.w700,
                          fontStyle: unknown ? FontStyle.italic : null,
                          shadows: shadows,
                        ),
                      ),
                    ),
                    if (!compact && (details.isNotEmpty || tag != null) && h >= 36)
                      Row(
                        children: [
                          if (tag != null)
                            Container(
                              margin: const EdgeInsets.only(right: 6),
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: const Color(0x336C6CFF),
                                borderRadius: BorderRadius.circular(5),
                              ),
                              child: Text(
                                tag!.toUpperCase(),
                                style: const TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: .6,
                                  color: Color(0xFFC8C8FF),
                                ),
                              ),
                            ),
                          Flexible(
                            child: Text(
                              details,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: ink.withValues(alpha: .8), fontSize: 12, shadows: shadows),
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
              if (more > 0)
                Tooltip(
                  message: l10n.moreFloorSongs,
                  // a small pill, tappable round it: as wide as any button, as tall as the band allows
                  child: InkWell(
                    borderRadius: BorderRadius.circular(99),
                    onTap: onMore,
                    child: Container(
                      constraints: BoxConstraints(minWidth: minTarget, minHeight: math.min(minTarget, h)),
                      alignment: Alignment.center,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: shadow ? const Color(0x55000000) : const Color(0x33000000),
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          child: Text(
                            '+$more',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: shadow ? Colors.white : ink,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              SizedBox(
                height: button,
                child: FittedBox(child: IconTheme.merge(data: IconThemeData(color: ink), child: buttons)),
              ),
            ],
          ),
        );
        if (pickHit == null) return line;
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onLongPress: () => pick!.toggle(pickHit),
          onTap: picking ? () => pick.toggle(pickHit) : null,
          // a picked song wears a white frame
          child: DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: BoxDecoration(
              border: picked ? Border.all(color: Colors.white, width: 2) : null,
              borderRadius: BorderRadius.circular(band ? 0 : 9),
            ),
            child: line,
          ),
        );
      },
    );
  }
}

// -- screen ----------------------------------------------------------------------------

class TowerZoomScreen extends StatefulWidget {
  const TowerZoomScreen({
    super.key,
    required this.towerId,
    required this.gameName,
    required this.realm,
    required this.summary,
    required this.from,
  });

  final String towerId;
  final String gameName;
  final Realm realm;
  final TowerSummary summary;

  /// Where the miniature stood on the realm map, in the tab's navigator.
  final Rect from;

  static Route<void> route({
    required String towerId,
    required String gameName,
    required Realm realm,
    required TowerSummary summary,
    required Rect from,
  }) => PageRouteBuilder<void>(
    opaque: false,
    transitionDuration: const Duration(milliseconds: 200),
    reverseTransitionDuration: const Duration(milliseconds: 120),
    // No PageFrame: the scene fills the whole tab, so [from] needs no shifting.
    pageBuilder: (_, _, _) =>
        TowerZoomScreen(towerId: towerId, gameName: gameName, realm: realm, summary: summary, from: from),
    transitionsBuilder: (_, animation, _, child) => FadeTransition(opacity: animation, child: child),
  );

  @override
  State<TowerZoomScreen> createState() => _TowerZoomScreenState();
}

class _TowerZoomScreenState extends State<TowerZoomScreen>
    with TowerActions<TowerZoomScreen>, SingleTickerProviderStateMixin {
  final _zoom = TowerZoomController();
  late final AnimationController _grow = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 450),
    reverseDuration: const Duration(milliseconds: 380),
  )
    ..forward();
  Future<TowerDetail>? _tower;

  @override
  String get towerId => widget.towerId;

  @override
  String get gameName => widget.gameName;

  @override
  void reloadTower() => setState(() => _tower = _load());

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _tower ??= _load();
  }

  @override
  void dispose() {
    _grow.dispose();
    super.dispose();
  }

  Future<TowerDetail> _load() {
    final api = Services.of(context).connection.api;
    if (api == null) return Future.error(l10n.towerMusicOffline);
    return api.tower(widget.towerId);
  }

  Future<void> _back() async {
    final navigator = Navigator.of(context);
    await _grow.reverse();
    if (mounted) navigator.pop();
  }

  Widget _buttons(TowerRow row, Set<String> local, Set<String> online) {
    final hit = row.hit;
    if (needsSong(row)) {
      return finding.contains(rowKey(row))
          ? const SizedBox(width: 44, height: 44, child: Center(child: CircularProgressIndicator(strokeWidth: 2)))
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(tooltip: l10n.searchMyself, icon: const Icon(Icons.manage_search), onPressed: () => changeSong(row)),
                OutlinedButton(onPressed: () => findOne(row), child: Text(l10n.findSong)),
              ],
            );
    }
    if (hit == null) return IconButton(tooltip: l10n.searchMyself, icon: const Icon(Icons.manage_search), onPressed: () => changeSong(row));
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (isFromYouTube(row)) const YouTubeBadge(),
        IconButton(tooltip: l10n.changeSong, icon: const Icon(Icons.swap_horiz), onPressed: () => changeSong(row)),
        DownloadButton(hit: hit, onDevice: local.contains(hit.trackId), online: online.contains(hit.trackId)),
        ToPlaylistButton(hit: hit, onDevice: local.contains(hit.trackId), online: online.contains(hit.trackId)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final services = Services.of(context);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_zoom.closePopover()) unawaited(_back());
      },
      child: Scaffold(
        backgroundColor: realmInk,
        body: LayoutBuilder(
          builder: (context, box) {
            // The tower and its floors stand above a player bar floating over the page's bottom
            // (the page's bottom padding); only the realm behind them goes on under it.
            final below = MediaQuery.paddingOf(context).bottom;
            final size = Size(box.maxWidth, math.max(0.0, box.maxHeight - below));
            // The screen fills the tab's navigator, the space [TowerZoomScreen.from] is measured in.
            final from = widget.from;
            final focus = Alignment(
              (from.center.dx / math.max(1, box.maxWidth)) * 2 - 1,
              (from.center.dy / math.max(1, box.maxHeight)) * 2 - 1,
            );
            return Stack(
              children: [
                // the realm zooms in on the tower
                Positioned.fill(
                  child: AnimatedBuilder(
                    animation: _grow,
                    builder: (context, child) {
                      final t = Curves.easeOutCubic.transform(_grow.value);
                      return Transform.scale(scale: 1 + 1.4 * t, alignment: focus, child: child);
                    },
                    child: RealmBackdrop(realm: widget.realm),
                  ),
                ),
                Positioned.fill(
                  child: FadeTransition(
                    opacity: _grow,
                    // the realm dims a little (as at 70 % brightness) and its shade stays
                    child: const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Color(0xA6000000), Color(0x4D000000), Color(0x4D000000), Color(0xDD000000)],
                          stops: [0, .25, .45, 1],
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: 0,
                  top: 0,
                  right: 0,
                  bottom: below,
                  child: FutureBuilder<TowerDetail>(
                    future: _tower,
                    builder: (context, snapshot) {
                      if (snapshot.hasError) {
                        return Center(
                          child: Padding(
                            padding: const EdgeInsets.all(AppSpace.lg),
                            child: Text(
                              snapshot.error is String ? snapshot.error as String : friendlyError(snapshot.error!),
                              style: const TextStyle(color: Colors.white),
                            ),
                          ),
                        );
                      }
                      final detail = snapshot.data;
                      if (detail == null) return const Center(child: CircularProgressIndicator());
                      final all = towerPlayOrder(detail.rows);
                      return StreamBuilder<List<Track>>(
                        stream: services.db.watchTracks(),
                        builder: (context, tracks) {
                          final list = tracks.data ?? const <Track>[];
                          final local = {for (final t in list) t.id};
                          final online = {
                            for (final t in list)
                              if (t.online) t.id,
                          };
                          return TowerZoomBody(
                            detail: detail,
                            size: size,
                            reveal: _grow,
                            from: from,
                            controller: _zoom,
                            songButtons: (row) => _buttons(row, local, online),
                            onPlay: (row) => playFrom(detail, all, from: row.hit),
                            onPlayAll: () => playFrom(detail, all),
                            onPlaylist: () => makePlaylist(detail, all),
                            onAddPicked: addPickedToPlaylist,
                            onDownloadAll: () => downloadAll(detail, all),
                            onHistory: () =>
                                Navigator.of(context)
                                    .push(TowerHistoryScreen.route(widget.towerId, detail.tower.title)),
                          );
                        },
                      );
                    },
                  ),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  top: 0,
                  child: FadeTransition(
                    opacity: CurvedAnimation(parent: _grow, curve: const Interval(.55, 1)),
                    child: OverlayBar(
                      darker: true,
                      onBack: _back,
                      title: widget.summary.title,
                      besideTitle: DifficultyChip(tower: widget.summary, withValue: true),
                      subtitle: [
                        ?widget.summary.acronym,
                        widget.summary.towerType ?? l10n.towerWord,
                        l10n.floorsUnknown('${widget.summary.floors ?? '?'}'),
                        // how it is climbed when not straight up: Horizontal, Mixed Progression, Wacky-Framed
                        ?shapeWords(widget.summary),
                      ].join(' · '),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// How far the band at [index] is into its entrance at [t] of the zoom's opening: the bands start as
/// the tower lands, floor 1's first and each next one a little later (all within 90 ms of 450), and
/// each takes a quarter of the opening, decelerating.
double bandReveal(double t, int index) {
  final start = .55 + math.min(index * .04, .2);
  return Curves.easeOutCubic.transform(((t - start) / .25).clamp(0.0, 1.0));
}

/// The tag of a song under a band's "+N" or in its side tile: the earlier section's word, and the
/// song's own floors when they are not the band's ("Previously · F10" on floors 2–10, "F1–2" on
/// floor 1), as an earlier song joins the band of its first floor.
String? bandSongTag(TowerBand band, TowerRow row) {
  final word = row.section == 'current' ? null : sectionWord(row.section);
  String? where;
  if (floorRange(row.label) case (final a, final b) when a != band.from || b != band.to) {
    where = a == b ? 'F$a' : 'F$a–$b';
  }
  final parts = [?word, ?where];
  return parts.isEmpty ? null : parts.join(' · ');
}

/// The floors a song in [band] is on: its own (an earlier song's may differ), else the band's.
(int, int) songFloors(TowerBand band, TowerRow row) => floorRange(row.label) ?? (band.from, band.to);

/// A song tile that lights up under the mouse, in under 100 ms.
class _HoverTile extends StatefulWidget {
  const _HoverTile({super.key, required this.onHover, required this.child});

  final void Function(bool on) onHover;
  final Widget child;

  @override
  State<_HoverTile> createState() => _HoverTileState();
}

class _HoverTileState extends State<_HoverTile> {
  bool _on = false;

  void _set(bool on) {
    if (on == _on) return;
    setState(() => _on = on);
    widget.onHover(on);
  }

  @override
  Widget build(BuildContext context) => MouseRegion(
    onEnter: (_) => _set(true),
    onExit: (_) => _set(false),
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 90),
      foregroundDecoration: BoxDecoration(
        color: _on ? const Color(0x1FFFFFFF) : const Color(0x00FFFFFF),
        border: Border.all(color: _on ? const Color(0xCCFFFFFF) : const Color(0x00FFFFFF), width: 1.5),
      ),
      child: widget.child,
    ),
  );
}

/// What a song's round button does: play it, or (while it is the song playing) pause it, or resume it.
enum SongButtonState { play, pause, resume }

SongButtonState songButtonState({required String trackId, required String? currentId, required bool playing}) =>
    currentId != trackId ? SongButtonState.play : (playing ? SongButtonState.pause : SongButtonState.resume);

/// The white play disc of a song; a pause disc while that song plays. The icons swap with a quick
/// scale, 150 ms.
class _PlayPause extends StatelessWidget {
  const _PlayPause({required this.hit, required this.size, required this.onPlay, this.fill});

  final Color? fill;
  final SearchHit? hit;
  final double size;
  final VoidCallback? onPlay;

  Widget _button(SongButtonState state, VoidCallback? onPressed) => AnimatedSwitcher(
    duration: const Duration(milliseconds: 150),
    transitionBuilder: (child, animation) => ScaleTransition(
      scale: CurvedAnimation(parent: animation, curve: Curves.easeOutBack),
      child: FadeTransition(opacity: animation, child: child),
    ),
    child: RoundSongButton(
      key: ValueKey(state),
      icon: state == SongButtonState.pause ? Icons.pause_rounded : Icons.play_arrow_rounded,
      tooltip: state == SongButtonState.pause ? l10n.towerPause : l10n.towerPlay,
      play: true,
      fill: fill,
      size: size,
      onPressed: onPressed,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final player = Services.maybeOf(context)?.player;
    final hit = this.hit;
    if (player == null || hit == null) return _button(SongButtonState.play, onPlay);
    return StreamBuilder<MediaItem?>(
      stream: player.mediaItem,
      builder: (context, item) => StreamBuilder<PlaybackState>(
        stream: player.playbackState,
        builder: (context, playback) {
          final state = songButtonState(
            trackId: hit.trackId,
            currentId: item.data?.extras?['trackId'] as String?,
            playing: playback.data?.playing ?? false,
          );
          return _button(state, switch (state) {
            SongButtonState.play => onPlay,
            SongButtonState.pause => player.pause,
            SongButtonState.resume => player.play,
          });
        },
      ),
    );
  }
}
