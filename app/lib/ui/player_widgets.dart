import 'package:audio_service/audio_service.dart';
import 'package:material_ui/material_ui.dart';

import '../player/audio_handler.dart';
import '../player/play_queue.dart';
import '../services.dart';
import '../util/text.dart';
import 'cover_image.dart';
import 'player_screen.dart';
import 'theme.dart';
import '../l10n/l10n.dart';

String? coverPathOf(MediaItem item) => item.artUri?.toFilePath();

/// Always visible above the bottom navigation while something is loaded: a
/// floating card on the playing track's blurred cover.
class MiniPlayer extends StatelessWidget {
  const MiniPlayer({super.key});

  @override
  Widget build(BuildContext context) {
    final player = Services.of(context).player;
    return StreamBuilder<MediaItem?>(
      stream: player.mediaItem,
      builder: (context, snapshot) {
        final item = snapshot.data;
        return AnimatedSize(
          duration: AppMotion.of(context, AppMotion.medium),
          curve: AppMotion.enter,
          alignment: Alignment.bottomCenter,
          child: item == null ? const SizedBox(width: double.infinity) : _MiniPlayerCard(player: player, item: item),
        );
      },
    );
  }
}

class _MiniPlayerCard extends StatelessWidget {
  const _MiniPlayerCard({required this.player, required this.item});

  final LooplaneAudioHandler player;
  final MediaItem item;

  @override
  Widget build(BuildContext context) {
    return Padding(
      // the same side margins as the search field above
      padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.xs, AppSpace.md, AppSpace.xs),
      child: PlayerBackdrop(
        path: coverPathOf(item),
        borderRadius: AppRadius.lgAll,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: () => Navigator.of(context).push(PlayerScreen.route()),
            // Swipe sideways to skip, like on the lock screen.
            child: GestureDetector(
              onHorizontalDragEnd: (d) {
                final v = d.primaryVelocity ?? 0;
                if (v < -300) player.skipToNext();
                if (v > 300) player.skipToPrevious();
              },
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(AppSpace.xs, AppSpace.xs, AppSpace.xxs, AppSpace.xxs),
                    child: Row(
                      children: [
                        SwapOnChange(
                          id: item.id,
                          child: CoverImage(
                            path: coverPathOf(item),
                            size: AppSize.coverSm,
                            radius: AppRadius.sm,
                            title: item.title,
                            seed: item.artist,
                          ),
                        ),
                        const SizedBox(width: AppSpace.sm),
                        Expanded(
                          child: SwapOnChange(
                            id: item.id,
                            child: TrackTitleBlock(title: item.title, artist: item.artist),
                          ),
                        ),
                        IconButton(
                          tooltip: l10n.previous,
                          iconSize: 28,
                          icon: const Icon(Icons.skip_previous_rounded),
                          onPressed: player.skipToPrevious,
                        ),
                        PlayPauseButton(player: player, size: 34),
                        IconButton(
                          tooltip: l10n.next,
                          iconSize: 28,
                          icon: const Icon(Icons.skip_next_rounded),
                          onPressed: player.skipToNext,
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(AppSpace.sm, 0, AppSpace.sm, AppSpace.xs),
                    child: _ThinProgress(player: player, duration: item.duration),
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

/// Title over a muted artist line, one line each.
class TrackTitleBlock extends StatelessWidget {
  const TrackTitleBlock({super.key, required this.title, this.artist});

  final String title;
  final String? artist;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: text.titleSmall),
        if (artist != null) ...[
          const SizedBox(height: AppSpace.xxxs),
          Text(artist!, maxLines: 1, overflow: TextOverflow.ellipsis, style: text.bodySmall),
        ],
      ],
    );
  }
}

/// Cross-fades its child when [id] changes (the next track's cover and title).
class SwapOnChange extends StatelessWidget {
  const SwapOnChange({super.key, required this.id, required this.child, this.alignment = Alignment.centerLeft});

  final Object id;
  final Widget child;
  final AlignmentGeometry alignment;

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: AppMotion.of(context, AppMotion.medium),
      switchInCurve: AppMotion.enter,
      switchOutCurve: AppMotion.exit,
      layoutBuilder: (current, previous) => Stack(alignment: alignment, children: [...previous, ?current]),
      child: KeyedSubtree(key: ValueKey(id), child: child),
    );
  }
}

class _ThinProgress extends StatelessWidget {
  const _ThinProgress({required this.player, required this.duration});

  final LooplaneAudioHandler player;
  final Duration? duration;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Duration>(
      stream: player.positionStream,
      initialData: player.livePosition,
      builder: (context, snapshot) {
        final total = duration?.inMilliseconds ?? 0;
        final value = total <= 0 ? 0.0 : ((snapshot.data?.inMilliseconds ?? 0) / total).clamp(0.0, 1.0);
        return LinearProgressIndicator(
          value: value,
          minHeight: 3,
          color: AppColors.accent,
          backgroundColor: AppColors.track,
          borderRadius: AppRadius.pillAll,
        );
      },
    );
  }
}

class PlayPauseButton extends StatelessWidget {
  const PlayPauseButton({super.key, required this.player, this.size = 40, this.filled = false});

  final LooplaneAudioHandler player;

  /// Icon size; a filled button is a circle twice as wide (at least 48 px).
  final double size;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<PlaybackState>(
      stream: player.playbackState,
      builder: (context, snapshot) {
        final state = snapshot.data;
        final playing = state?.playing ?? false;
        final loading =
            state?.processingState == AudioProcessingState.loading ||
            state?.processingState == AudioProcessingState.buffering;
        final onPressed = playing ? player.pause : player.play;
        final tooltip = playing ? l10n.pause : l10n.playAction;
        final Widget icon = loading && playing && filled
            ? SizedBox(
                key: const ValueKey('loading'),
                width: size * 0.8,
                height: size * 0.8,
                child: CircularProgressIndicator(strokeWidth: 3, color: AppColors.onAccent),
              )
            : Icon(playing ? Icons.pause_rounded : Icons.play_arrow_rounded, key: ValueKey(playing), size: size);
        final animated = AnimatedSwitcher(
          duration: AppMotion.of(context, AppMotion.fast),
          transitionBuilder: (child, a) => ScaleTransition(
            scale: Tween(begin: 0.6, end: 1.0).animate(a),
            child: FadeTransition(opacity: a, child: child),
          ),
          child: icon,
        );
        if (!filled) {
          return IconButton(tooltip: tooltip, onPressed: onPressed, icon: animated);
        }
        final diameter = size * 2 < AppSize.touch ? AppSize.touch : size * 2;
        return IconButton.filled(
          tooltip: tooltip,
          onPressed: onPressed,
          style: IconButton.styleFrom(
            backgroundColor: AppColors.accent,
            foregroundColor: AppColors.onAccent,
            hoverColor: AppColors.onAccent.withValues(alpha: 0.08),
            fixedSize: Size(diameter, diameter),
            padding: EdgeInsets.zero,
          ),
          icon: animated,
        );
      },
    );
  }
}

class ShuffleButton extends StatelessWidget {
  const ShuffleButton({super.key, required this.player, this.iconSize = 30});

  final LooplaneAudioHandler player;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<PlaybackState>(
      stream: player.playbackState,
      builder: (context, snapshot) {
        final on = snapshot.data?.shuffleMode == AudioServiceShuffleMode.all;
        return IconButton(
          tooltip: on ? l10n.shuffleOn : l10n.shuffleOff,
          iconSize: iconSize,
          color: on ? AppColors.accent : null,
          icon: const Icon(Icons.shuffle),
          onPressed: player.toggleShuffle,
        );
      },
    );
  }
}

class RepeatButton extends StatelessWidget {
  const RepeatButton({super.key, required this.player, this.iconSize = 30});

  final LooplaneAudioHandler player;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<PlaybackState>(
      stream: player.playbackState,
      builder: (context, snapshot) {
        final mode = switch (snapshot.data?.repeatMode) {
          AudioServiceRepeatMode.one => QueueRepeat.one,
          AudioServiceRepeatMode.all || AudioServiceRepeatMode.group => QueueRepeat.all,
          _ => QueueRepeat.off,
        };
        final (icon, label) = switch (mode) {
          QueueRepeat.off => (Icons.repeat, l10n.repeatOff),
          QueueRepeat.all => (Icons.repeat, l10n.repeatAll),
          QueueRepeat.one => (Icons.repeat_one, l10n.repeatOne),
        };
        return IconButton(
          tooltip: label,
          iconSize: iconSize,
          color: mode == QueueRepeat.off ? null : AppColors.accent,
          icon: Icon(icon),
          onPressed: player.cycleRepeatMode,
        );
      },
    );
  }
}

/// Position slider that follows playback but doesn't jump around while dragged.
class SeekBar extends StatefulWidget {
  const SeekBar({super.key, required this.player, required this.duration, this.inline = false, this.remaining = false});

  final LooplaneAudioHandler player;
  final Duration? duration;

  /// One row: time, slider, total time (desktop player bar).
  final bool inline;

  /// A slim slider over the time played and the time left ("−2:02"), as in the full player.
  final bool remaining;

  @override
  State<SeekBar> createState() => _SeekBarState();
}

class _SeekBarState extends State<SeekBar> {
  double? _dragMs;

  @override
  Widget build(BuildContext context) {
    final totalMs = (widget.duration?.inMilliseconds ?? 0).toDouble();
    return StreamBuilder<Duration>(
      stream: widget.player.positionStream,
      initialData: widget.player.livePosition,
      builder: (context, snapshot) {
        final posMs = (_dragMs ?? (snapshot.data?.inMilliseconds ?? 0).toDouble()).clamp(0.0, totalMs);
        final textStyle = Theme.of(context).textTheme.bodySmall;
        final slider = Slider(
          value: totalMs > 0 ? posMs : 0,
          max: totalMs > 0 ? totalMs : 1,
          onChanged: totalMs > 0 ? (v) => setState(() => _dragMs = v) : null,
          onChangeEnd: (v) {
            widget.player.seek(Duration(milliseconds: v.round()));
            setState(() => _dragMs = null);
          },
        );
        if (widget.inline) {
          final small = textStyle?.copyWith(fontFeatures: const [FontFeature.tabularFigures()]);
          return Row(
            children: [
              SizedBox(
                width: 48,
                child: Text(
                  formatDuration(Duration(milliseconds: posMs.round())),
                  textAlign: TextAlign.right,
                  style: small,
                ),
              ),
              Expanded(
                child: SliderTheme(data: thinSliderTheme(context), child: slider),
              ),
              SizedBox(width: 48, child: Text(formatDuration(widget.duration), style: small)),
            ],
          );
        }
        if (widget.remaining) {
          final small = textStyle?.copyWith(
            color: AppColors.textMuted,
            fontFeatures: const [FontFeature.tabularFigures()],
          );
          final left = Duration(milliseconds: (totalMs - posMs).round());
          return Column(
            children: [
              SliderTheme(data: thinSliderTheme(context), child: slider),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.md),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(formatDuration(Duration(milliseconds: posMs.round())), style: small),
                    Text(totalMs > 0 ? '−${formatDuration(left)}' : '', style: small),
                  ],
                ),
              ),
            ],
          );
        }
        return Column(
          children: [
            Slider(
              value: totalMs > 0 ? posMs : 0,
              max: totalMs > 0 ? totalMs : 1,
              onChanged: totalMs > 0 ? (v) => setState(() => _dragMs = v) : null,
              onChangeEnd: (v) {
                widget.player.seek(Duration(milliseconds: v.round()));
                setState(() => _dragMs = null);
              },
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(formatDuration(Duration(milliseconds: posMs.round())), style: textStyle),
                  Text(formatDuration(widget.duration), style: textStyle),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Mute button and volume slider. [expand]: the slider fills the row, with a loud
/// icon at its end (full player); otherwise a short slider (player bar).
class VolumeControl extends StatefulWidget {
  const VolumeControl({super.key, required this.player, this.expand = false});

  final LooplaneAudioHandler player;
  final bool expand;

  /// The short slider's width in the player bar.
  static double shortSliderWidth(BuildContext context) => MediaQuery.sizeOf(context).width >= 1200 ? 120 : 80;

  @override
  State<VolumeControl> createState() => _VolumeControlState();
}

class _VolumeControlState extends State<VolumeControl> {
  double _beforeMute = 1;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<double>(
      stream: widget.player.volumeStream,
      initialData: widget.player.volume,
      builder: (context, snapshot) {
        final volume = snapshot.data ?? 1;
        final icon = volume == 0
            ? Icons.volume_off
            : volume < 0.5
            ? Icons.volume_down
            : Icons.volume_up;
        final slider = SliderTheme(
          data: thinSliderTheme(context),
          child: Slider(value: volume.clamp(0.0, 1.0), onChanged: widget.player.setVolume),
        );
        return Row(
          mainAxisSize: widget.expand ? MainAxisSize.max : MainAxisSize.min,
          children: [
            IconButton(
              tooltip: volume == 0 ? l10n.unmute : l10n.mute,
              iconSize: AppSize.iconSm,
              icon: Icon(icon),
              onPressed: () {
                if (volume > 0) {
                  _beforeMute = volume;
                  widget.player.setVolume(0);
                } else {
                  widget.player.setVolume(_beforeMute > 0 ? _beforeMute : 1);
                }
              },
            ),
            if (widget.expand)
              Expanded(child: slider)
            else
              // Narrower on smaller windows so the buttons always fit.
              SizedBox(width: VolumeControl.shortSliderWidth(context), child: slider),
            if (widget.expand)
              IconButton(
                tooltip: l10n.maxVolume,
                iconSize: AppSize.iconSm,
                icon: const Icon(Icons.volume_up),
                onPressed: () => widget.player.setVolume(1),
              ),
          ],
        );
      },
    );
  }
}

/// Slim slider used in the desktop player bar (seek and volume).
SliderThemeData thinSliderTheme(BuildContext context) => SliderTheme.of(context).copyWith(
  trackHeight: 4,
  thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6, elevation: 0, pressedElevation: 0),
  overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
);
