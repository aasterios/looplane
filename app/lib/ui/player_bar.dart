import 'package:audio_service/audio_service.dart';
import 'package:material_ui/material_ui.dart';

import '../player/audio_handler.dart';
import '../services.dart';
import 'cover_image.dart';
import 'player_extras.dart';
import 'player_screen.dart';
import 'player_widgets.dart';
import 'queue_screen.dart';
import 'theme.dart';
import 'tower_places_sheet.dart';
import '../l10n/l10n.dart';

/// Full-width player bar for wide windows (PC): track on the left, controls and
/// position in the middle, queue / volume / full player on the right. It floats
/// as a card over the page, on the playing track's blurred cover.
class PlayerBar extends StatelessWidget {
  const PlayerBar({super.key});

  static const double height = 84;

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
          child: item == null ? const SizedBox(width: double.infinity) : _bar(context, item, player),
        );
      },
    );
  }

  Widget _bar(BuildContext context, MediaItem item, LooplaneAudioHandler player) {
    return Container(
      height: height,
      // the same room above as below, so the bar sits in the middle of its strip
      margin: const EdgeInsets.all(AppSpace.xs),
      decoration: BoxDecoration(
        borderRadius: AppRadius.lgAll,
        border: Border.all(color: AppColors.outline),
        boxShadow: AppShadows.floating,
      ),
      child: PlayerBackdrop(
        path: coverPathOf(item),
        borderRadius: AppRadius.lgAll,
        // A click anywhere on the bar but its buttons and sliders opens the full player.
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => Navigator.of(context).push(PlayerScreen.route()),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm),
            child: Row(
              children: [
                Expanded(flex: 3, child: _NowPlaying(item: item)),
                Expanded(
                  flex: 4,
                  child: _Transport(player: player, item: item),
                ),
                Expanded(flex: 3, child: _Extras(player: player)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NowPlaying extends StatelessWidget {
  const _NowPlaying({required this.item});

  final MediaItem item;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: InkWell(
              borderRadius: AppRadius.mdAll,
              onTap: () => Navigator.of(context).push(PlayerScreen.route()),
              child: Padding(
                padding: const EdgeInsets.all(AppSpace.xxs),
                child: SwapOnChange(
                  id: item.id,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CoverImage(
                        path: coverPathOf(item),
                        size: AppSize.coverMd,
                        radius: AppRadius.sm,
                        title: item.title,
                        seed: item.artist,
                      ),
                      const SizedBox(width: AppSpace.sm),
                      Flexible(
                        child: TrackTitleBlock(title: item.title, artist: item.artist),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: AppSpace.xxs),
          const FavoriteButton(size: AppSize.iconSm),
          TowerPlacesBadge(trackId: item.extras?['trackId'] as String? ?? item.id, title: item.title),
        ],
      ),
    );
  }
}

class _Transport extends StatelessWidget {
  const _Transport({required this.player, required this.item});

  final LooplaneAudioHandler player;
  final MediaItem item;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                ShuffleButton(player: player, iconSize: AppSize.iconSm),
                const SizedBox(width: AppSpace.xxs),
                IconButton(
                  tooltip: l10n.previous,
                  iconSize: 28,
                  icon: const Icon(Icons.skip_previous_rounded),
                  onPressed: player.skipToPrevious,
                ),
                const SizedBox(width: AppSpace.xxs),
                PlayPauseButton(player: player, size: 26, filled: true),
                const SizedBox(width: AppSpace.xxs),
                IconButton(
                  tooltip: l10n.next,
                  iconSize: 28,
                  icon: const Icon(Icons.skip_next_rounded),
                  onPressed: player.skipToNext,
                ),
                const SizedBox(width: AppSpace.xxs),
                RepeatButton(player: player, iconSize: AppSize.iconSm),
              ],
            ),
            SizedBox(
              height: 20,
              child: SeekBar(player: player, duration: item.duration, inline: true),
            ),
          ],
        ),
      ),
    );
  }
}

class _Extras extends StatelessWidget {
  const _Extras({required this.player});

  final LooplaneAudioHandler player;

  /// Room for every button and the volume slider in a row, worked out from their sizes
  /// (a fixed guess left the last button half under the bar's rounded corner).
  static double _roomy(BuildContext context, bool speed) {
    // an icon button takes 48 px whatever the visual density (measured on the PC)
    const button = kMinInteractiveDimension;
    // endless, sleep, queue, mute, full player, and the speed button (about two buttons wide)
    final buttons = 5 + (speed ? 2 : 0);
    return buttons * button + VolumeControl.shortSliderWidth(context) + _edge;
  }

  /// Space between the last button and the bar's rounded corner.
  static const double _edge = AppSpace.xxs;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<MediaItem?>(
      stream: player.mediaItem,
      builder: (context, snap) {
        final speed = SpeedButton.shownFor(snap.data);
        return LayoutBuilder(
          builder: (context, box) => Align(
            alignment: Alignment.centerRight,
            child: Padding(
              padding: const EdgeInsets.only(right: _edge),
              // Small windows keep every button at full size: endless, sleep and speed move into
              // a ⋯ menu and the volume becomes a button with its slider in a pop-up.
              child: box.maxWidth >= _roomy(context, speed) ? _full(context, speed) : _compact(context, speed),
            ),
          ),
        );
      },
    );
  }

  Widget _queue(BuildContext context) => IconButton(
    tooltip: l10n.queueTitle,
    iconSize: AppSize.iconSm,
    icon: const Icon(Icons.queue_music),
    onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const QueueScreen())),
  );

  Widget _fullPlayer(BuildContext context) => IconButton(
    tooltip: l10n.fullPlayer,
    iconSize: AppSize.iconSm,
    icon: const Icon(Icons.open_in_full),
    onPressed: () => Navigator.of(context).push(PlayerScreen.route()),
  );

  Widget _full(BuildContext context, bool speed) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      const EndlessButton(size: AppSize.iconSm),
      const SleepTimerButton(size: AppSize.iconSm),
      if (speed) const SpeedButton(),
      _queue(context),
      VolumeControl(player: player),
      _fullPlayer(context),
    ],
  );

  Widget _compact(BuildContext context, bool speed) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      _queue(context),
      _PopOver(
        tooltip: l10n.volume,
        icon: Icons.volume_up,
        child: SizedBox(width: 220, child: VolumeControl(player: player, expand: true)),
      ),
      _PopOver(
        tooltip: l10n.more,
        icon: Icons.more_horiz,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const EndlessButton(size: AppSize.iconSm),
            const SleepTimerButton(size: AppSize.iconSm),
            if (speed) const SpeedButton(),
          ],
        ),
      ),
      _fullPlayer(context),
    ],
  );
}

/// An icon button that opens a small panel above it (the volume slider, the extra buttons).
class _PopOver extends StatelessWidget {
  const _PopOver({required this.tooltip, required this.icon, required this.child});

  final String tooltip;
  final IconData icon;
  final Widget child;

  @override
  Widget build(BuildContext context) => MenuAnchor(
    alignmentOffset: const Offset(0, -AppSpace.xs),
    menuChildren: [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs),
        child: child,
      ),
    ],
    builder: (context, controller, _) => IconButton(
      tooltip: tooltip,
      iconSize: AppSize.iconSm,
      isSelected: controller.isOpen,
      icon: Icon(icon),
      onPressed: () => controller.isOpen ? controller.close() : controller.open(),
    ),
  );
}

/// Windows wider than this get the side menu and the player bar.
const double kWideLayout = 800;
