import 'dart:io' show Platform;

import 'package:audio_service/audio_service.dart';
import 'package:material_ui/material_ui.dart';

import 'smooth_scroll.dart';

import '../data/database.dart';
import '../services.dart';
import 'cover_image.dart';
import 'player_extras.dart';
import 'track_actions.dart';
import 'player_widgets.dart';
import 'queue_screen.dart';
import 'list_parts.dart';
import 'theme.dart';
import 'tower_places_sheet.dart';
import '../l10n/l10n.dart';
import 'top_bar.dart';

class PlayerScreen extends StatelessWidget {
  const PlayerScreen({super.key});

  static Route<void> route() => MaterialPageRoute(builder: (_) => const PlayerScreen(), fullscreenDialog: true);

  @override
  Widget build(BuildContext context) {
    final player = Services.of(context).player;
    return StreamBuilder<MediaItem?>(
      stream: player.mediaItem,
      builder: (context, snapshot) {
        final item = snapshot.data;
        return SmoothScroll(
      // the mouse wheel glides, as on every other page
      child: Scaffold(
          backgroundColor: AppColors.background,
          extendBodyBehindAppBar: true,
          appBar: AppTopBar(
            backgroundColor: Colors.transparent,
            leading: IconButton(
              tooltip: l10n.collapse,
              icon: const Icon(Icons.keyboard_arrow_down, size: 32),
              onPressed: () => Navigator.of(context).pop(),
            ),
          ),
          body: item == null
              ? EmptyState(icon: Icons.music_off_outlined, text: l10n.nothingPlaying)
              : BlurredCover(
                  path: coverPathOf(item),
                  minDim: 0.45,
                  // the blurred cover fills the whole page, however small what is on it
                  child: SizedBox.expand(
                    child: SafeArea(
                    child: LayoutBuilder(
                      builder: (context, c) => c.maxWidth >= 640 && c.maxWidth > c.maxHeight
                          ? _wide(context, item, c)
                          : _narrow(context, item, c),
                    ),
                  ),
                  ),
                ),
        ),
    );
      },
    );
  }

  /// Below this height the page scrolls; above it everything is on one screen.
  static const double _oneScreen = 520;

  /// Phone and narrow windows: cover on top, everything else below, on one screen: the
  /// cover takes the room the controls leave (no scrolling down for the song's buttons).
  Widget _narrow(BuildContext context, MediaItem item, BoxConstraints c) {
    if (c.maxHeight < _oneScreen) return _narrowScrolling(context, item, c);
    // Pulling down closes the player (the phone gesture).
    var pulled = 0.0;
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onVerticalDragStart: (_) => pulled = 0,
      onVerticalDragUpdate: (d) => pulled += d.delta.dy,
      onVerticalDragEnd: (d) {
        if (pulled > 80 || (d.primaryVelocity ?? 0) > 700) Navigator.of(context).maybePop();
      },
      child: Padding(
        // the top bar (collapse button) floats over the page
        padding: const EdgeInsets.fromLTRB(AppSpace.lg, kToolbarHeight, AppSpace.lg, AppSpace.md),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, room) => Center(
                      child: _Cover(item: item, size: room.maxWidth < room.maxHeight ? room.maxWidth : room.maxHeight),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpace.lg),
                _Details(item: item),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Very short windows (a phone on its side): the old scrolling page.
  Widget _narrowScrolling(BuildContext context, MediaItem item, BoxConstraints c) {
    final coverSize = (c.maxWidth - 2 * AppSpace.lg).clamp(120.0, c.maxHeight * 0.40).clamp(120.0, 520.0);
    var pulled = 0.0;
    return NotificationListener<ScrollNotification>(
      onNotification: (n) {
        if (n is OverscrollNotification && n.dragDetails != null && n.overscroll < 0) {
          pulled -= n.overscroll;
          if (pulled > 80) {
            pulled = double.negativeInfinity; // once
            Navigator.of(context).maybePop();
          }
        } else if (n is ScrollEndNotification) {
          pulled = 0;
        }
        return false;
      },
      child: _narrowScroll(context, item, coverSize),
    );
  }

  Widget _narrowScroll(BuildContext context, MediaItem item, double coverSize) {
    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(parent: ClampingScrollPhysics()),
      padding: const EdgeInsets.fromLTRB(AppSpace.lg, AppSpace.xl, AppSpace.lg, AppSpace.md),
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: coverSize < 360 ? 360 : coverSize),
          child: Column(
            children: [
              _Cover(item: item, size: coverSize),
              const SizedBox(height: AppSpace.xl),
              _Details(item: item),
            ],
          ),
        ),
      ),
    );
  }

  /// Wide windows (PC): cover on the left, details and controls on the right.
  Widget _wide(BuildContext context, MediaItem item, BoxConstraints c) {
    final coverSize = (c.maxHeight - 2 * AppSpace.xl).clamp(200.0, c.maxWidth * 0.45).clamp(200.0, 560.0);
    return Padding(
      padding: const EdgeInsets.all(AppSpace.xl),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _Cover(item: item, size: coverSize),
          const SizedBox(width: AppSpace.xl + AppSpace.md),
          Flexible(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: SingleChildScrollView(child: _Details(item: item)),
            ),
          ),
        ],
      ),
    );
  }
}

/// The cover, a little smaller while paused.
class _Cover extends StatelessWidget {
  const _Cover({required this.item, required this.size});

  final MediaItem item;
  final double size;

  @override
  Widget build(BuildContext context) {
    final player = Services.of(context).player;
    return StreamBuilder<PlaybackState>(
      stream: player.playbackState,
      builder: (context, snapshot) {
        final playing = snapshot.data?.playing ?? false;
        return AnimatedScale(
          scale: playing ? 1 : 0.86,
          duration: AppMotion.of(context, AppMotion.slow),
          curve: Curves.easeOutBack,
          child: Container(
            decoration: const BoxDecoration(borderRadius: AppRadius.lgAll, boxShadow: AppShadows.floating),
            child: SwapOnChange(
              id: item.id,
              alignment: Alignment.center,
              child: CoverImage(
                path: coverPathOf(item),
                size: size,
                radius: AppRadius.lg,
                title: item.title,
                seed: item.artist,
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Title and artist with the track menu, position, the main controls, volume and the
/// extras row.
class _Details extends StatelessWidget {
  const _Details({required this.item});

  final MediaItem item;

  @override
  Widget build(BuildContext context) {
    final services = Services.of(context);
    final player = services.player;
    final text = Theme.of(context).textTheme;
    final trackId = item.extras?['trackId'] as String?;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: AppSpace.md),
          child: Row(
            children: [
              Expanded(
                child: SwapOnChange(
                  id: item.id,
                  alignment: Alignment.centerLeft,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: text.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: AppSpace.xxs),
                      Text(
                        item.artist ?? '',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.titleMedium?.copyWith(color: AppColors.textMuted, fontWeight: FontWeight.w500),
                      ),
                    ],
                  ),
                ),
              ),
              const FavoriteButton(size: 26),
              TowerPlacesBadge(trackId: item.extras?['trackId'] as String? ?? item.id, title: item.title),
              if (trackId != null) _TrackMenu(key: ValueKey(trackId), trackId: trackId),
            ],
          ),
        ),
        const SizedBox(height: AppSpace.md),
        SeekBar(player: player, duration: item.duration, remaining: true),
        const SizedBox(height: AppSpace.md),
        // The usual five: shuffle and repeat either side of previous, play and next.
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            ShuffleButton(player: player, iconSize: AppSize.icon),
            IconButton(
              tooltip: l10n.previous,
              iconSize: 36,
              icon: const Icon(Icons.skip_previous_rounded),
              onPressed: player.skipToPrevious,
            ),
            PlayPauseButton(player: player, size: 36, filled: true),
            IconButton(
              tooltip: l10n.next,
              iconSize: 36,
              icon: const Icon(Icons.skip_next_rounded),
              onPressed: player.skipToNext,
            ),
            RepeatButton(player: player, iconSize: AppSize.icon),
          ],
        ),
        const _NextUp(),
        // A phone has its own volume keys; a PC gets the slider.
        if (!Platform.isAndroid) ...[
          const SizedBox(height: AppSpace.xs),
          VolumeControl(player: player, expand: true),
        ],
        const SizedBox(height: AppSpace.xs),
        // Only the buttons that apply: speed is there for long recordings only, and "in
        // towers" is the badge beside the title.
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            const SleepTimerButton(size: AppSize.icon),
            const EndlessButton(size: AppSize.icon),
            if (SpeedButton.shownFor(item)) const SpeedButton(),
            IconButton(
              tooltip: l10n.queueTitle,
              icon: const Icon(Icons.queue_music),
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const QueueScreen())),
            ),
          ],
        ),
      ],
    );
  }
}

/// "Następny: title · artist" — what plays after this track; tap for the queue.
class _NextUp extends StatelessWidget {
  const _NextUp();

  @override
  Widget build(BuildContext context) {
    final player = Services.of(context).player;
    return StreamBuilder<List<MediaItem>>(
      stream: player.queue,
      builder: (context, queueSnap) => StreamBuilder<PlaybackState>(
        stream: player.playbackState,
        builder: (context, stateSnap) {
          final queue = queueSnap.data ?? const <MediaItem>[];
          final state = stateSnap.data;
          final index = state?.queueIndex;
          MediaItem? next;
          if (index != null && state?.repeatMode != AudioServiceRepeatMode.one) {
            if (index + 1 < queue.length) {
              next = queue[index + 1];
            } else if (state?.repeatMode == AudioServiceRepeatMode.all && queue.length > 1) {
              next = queue.first;
            }
          }
          final style = Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.textMuted);
          return SizedBox(
            height: AppSize.touch,
            child: next == null
                ? null
                : InkWell(
                    borderRadius: AppRadius.mdAll,
                    onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const QueueScreen())),
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm),
                        child: Text.rich(
                          TextSpan(
                            text: l10n.nextUpPrefix,
                            children: [
                              TextSpan(
                                text: next.title,
                                style: const TextStyle(color: AppColors.text, fontWeight: FontWeight.w600),
                              ),
                              if ((next.artist ?? '').isNotEmpty) TextSpan(text: ' · ${next.artist}'),
                            ],
                          ),
                          style: style,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ),
          );
        },
      ),
    );
  }
}

/// The playing track's ⋮ menu; the track is read once per track, not on every rebuild.
class _TrackMenu extends StatefulWidget {
  const _TrackMenu({super.key, required this.trackId});

  final String trackId;

  @override
  State<_TrackMenu> createState() => _TrackMenuState();
}

class _TrackMenuState extends State<_TrackMenu> {
  late final Future<Track?> _track = Services.of(context).db.trackById(widget.trackId);

  @override
  Widget build(BuildContext context) => FutureBuilder<Track?>(
    future: _track,
    builder: (context, t) => t.data == null ? const SizedBox.shrink() : TrackMenuButton(track: t.data!),
  );
}
