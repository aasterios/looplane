import 'package:audio_service/audio_service.dart';
import 'package:material_ui/material_ui.dart';

import '../data/database.dart';
import '../logic/collections.dart';
import '../player/audio_handler.dart';
import '../services.dart';
import 'theme.dart';
import 'track_actions.dart';
import '../l10n/l10n.dart';

String? _currentTrackId(MediaItem? item) => item?.extras?['trackId'] as String?;

/// The heart: add the playing track to (or remove it from) "Ulubione".
class FavoriteButton extends StatelessWidget {
  const FavoriteButton({super.key, this.size = 24});

  final double size;

  @override
  Widget build(BuildContext context) {
    final services = Services.of(context);
    return StreamBuilder<MediaItem?>(
      stream: services.player.mediaItem,
      builder: (context, itemSnap) {
        final id = _currentTrackId(itemSnap.data);
        final player = services.player;
        return ValueListenableBuilder<Set<String>>(
          valueListenable: player.notInLibrary,
          builder: (context, outside, _) {
            final url = id == null || !outside.contains(id) ? null : player.sourceUrlOf(id);
            final track = id == null ? null : player.trackOf(id);
            if (url != null && track != null) {
              // A search result played online: the heart needs it in the library first.
              return Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: l10n.addToLibraryOnline,
                    iconSize: size,
                    icon: const Icon(Icons.library_add_outlined),
                    onPressed: () async {
                      await services.downloads.addPlayingOnline(track, url);
                      player.markInLibrary(track.id);
                    },
                  ),
                  IconButton(
                    tooltip: l10n.downloadToLibrary,
                    iconSize: size,
                    icon: Icon(Icons.download, color: AppColors.accent),
                    onPressed: () {
                      services.downloads.downloadPlaying(track, url);
                      player.markInLibrary(track.id);
                    },
                  ),
                ],
              );
            }
            if (id == null) return _heart(services, id);
            // In the library for listening online: the ⬇ downloads it here.
            return StreamBuilder<List<Track>>(
              stream: services.db.watchTracks(),
              builder: (context, tracks) {
                final track = tracks.data?.where((t) => t.id == id).firstOrNull;
                return Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _heart(services, id),
                    if (track != null && track.online) OnlineMark(track: track),
                  ],
                );
              },
            );
          },
        );
      },
    );
  }

  Widget _heart(AppServices services, String? id) => StreamBuilder<Set<String>>(
    stream: services.db.watchFavoriteIds(),
    builder: (context, favSnap) {
      final on = id != null && (favSnap.data?.contains(id) ?? false);
      return IconButton(
        tooltip: on ? l10n.removeFromFavorites : l10n.addToFavorites,
        iconSize: size,
        icon: Icon(on ? Icons.favorite : Icons.favorite_border, color: on ? AppColors.accent : null),
        onPressed: id == null ? null : () => services.sync.setFavorite([id], !on),
      );
    },
  );
}

/// "Graj bez końca": the queue never runs out.
class EndlessButton extends StatelessWidget {
  const EndlessButton({super.key, this.size = 24});

  final double size;

  @override
  Widget build(BuildContext context) {
    final player = Services.of(context).player;
    return ValueListenableBuilder<bool>(
      valueListenable: player.endless,
      builder: (context, on, _) => IconButton(
        tooltip: on
            ? l10n.endlessOnLong
            : l10n.endlessOff,
        iconSize: size,
        isSelected: on,
        icon: Icon(Icons.all_inclusive, color: on ? AppColors.accent : null),
        onPressed: () {
          player.setEndless(!on);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                on
                    ? l10n.endlessTurnedOff
                    : l10n.endlessTurnedOn,
              ),
            ),
          );
        },
      ),
    );
  }
}

String _clock(Duration d) {
  final h = d.inHours;
  final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
  final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
  return h > 0 ? '$h:$m:$s' : '$m:$s';
}

/// Sleep timer: stop playing after a while (fading out) or after this track.
class SleepTimerButton extends StatelessWidget {
  const SleepTimerButton({super.key, this.size = 24, this.showLabel = false});

  final double size;
  final bool showLabel;

  Future<void> _choose(BuildContext context, LooplaneAudioHandler player) async {
    const options = [15, 30, 45, 60, 90, 120];
    final choice = await showModalBottomSheet<Object>(
      useRootNavigator: true,
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpace.lg, 0, AppSpace.lg, AppSpace.xs),
              child: Text(l10n.sleepTimer, style: Theme.of(context).textTheme.titleMedium),
            ),
            for (final m in options)
              ListTile(
                leading: const Icon(Icons.timer_outlined),
                title: Text(
                  m < 60
                      ? l10n.sleepMinutes(m)
                      : l10n.sleepHours(m / 60, formatDecimal(m / 60, m % 60 == 0 ? 0 : 1)),
                ),
                onTap: () => Navigator.pop(context, Duration(minutes: m)),
              ),
            ListTile(
              leading: const Icon(Icons.music_off_outlined),
              title: Text(l10n.afterThisSong),
              onTap: () => Navigator.pop(context, 'track'),
            ),
            if (player.sleepTimer.value != null)
              ListTile(
                leading: const Icon(Icons.timer_off_outlined),
                title: Text(l10n.sleepOff),
                onTap: () => Navigator.pop(context, 'off'),
              ),
          ],
        ),
      ),
    );
    if (choice == null || !context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    if (choice == 'off') {
      player.setSleepTimer(null);
      messenger.showSnackBar(SnackBar(content: Text(l10n.sleepTurnedOff)));
    } else if (choice == 'track') {
      player.sleepAfterThisTrack();
      messenger.showSnackBar(SnackBar(content: Text(l10n.sleepAfterSong)));
    } else if (choice is Duration) {
      player.setSleepTimer(choice);
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.sleepInMinutes(choice.inMinutes))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final player = Services.of(context).player;
    return ValueListenableBuilder<SleepTimer?>(
      valueListenable: player.sleepTimer,
      builder: (context, timer, _) {
        final on = timer != null;
        final label = timer == null ? null : (timer.endOfTrack ? l10n.sleepAfterShort : _clock(timer.remaining!));
        final icon = Icon(on ? Icons.bedtime : Icons.bedtime_outlined, color: on ? AppColors.accent : null);
        if (showLabel && label != null) {
          return TextButton.icon(
            onPressed: () => _choose(context, player),
            icon: icon,
            label: Text(
              label,
              style: TextStyle(color: AppColors.accent, fontFeatures: [FontFeature.tabularFigures()]),
            ),
          );
        }
        return IconButton(
          tooltip: label == null ? l10n.sleepTimer : l10n.sleepTimerLeft(label),
          iconSize: size,
          icon: icon,
          onPressed: () => _choose(context, player),
        );
      },
    );
  }
}

/// Speed for long recordings (podcasts, mixes over 20 minutes); hidden for music.
class SpeedButton extends StatelessWidget {
  const SpeedButton({super.key});

  static const speeds = [0.75, 1.0, 1.25, 1.5, 1.75, 2.0];

  /// "1.5×" in English, "1,5×" in Spanish and Polish; whole speeds without a fraction.
  static String label(double s) {
    final digits = s == s.roundToDouble() ? 0 : ((s * 10) == (s * 10).roundToDouble() ? 1 : 2);
    return '${formatDecimal(s, digits)}×';
  }

  /// Shown only for long recordings (podcasts, mixes).
  static bool shownFor(MediaItem? item) => isLong(item?.duration?.inMilliseconds);

  @override
  Widget build(BuildContext context) {
    final player = Services.of(context).player;
    return StreamBuilder<MediaItem?>(
      stream: player.mediaItem,
      builder: (context, snap) {
        if (!isLong(snap.data?.duration?.inMilliseconds)) return const SizedBox.shrink();
        return ValueListenableBuilder<double>(
          valueListenable: player.podcastSpeed,
          builder: (context, speed, _) => PopupMenuButton<double>(
            tooltip: l10n.playbackSpeed,
            initialValue: speed,
            onSelected: player.setPodcastSpeed,
            itemBuilder: (_) => [for (final s in speeds) PopupMenuItem(value: s, child: Text(label(s)))],
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs),
              child: Text(
                label(speed),
                style: TextStyle(fontWeight: FontWeight.w600, color: speed == 1.0 ? null : AppColors.accent),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// "Zapisz kolejkę jako playlistę".
Future<void> saveQueueAsPlaylist(BuildContext context) async {
  final services = Services.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final ids = [for (final item in services.player.queue.value) item.extras?['trackId'] as String? ?? ''];
  final trackIds = ids.where((id) => id.isNotEmpty).toList();
  if (trackIds.isEmpty) return;
  final name = await askPlaylistName(context, title: l10n.saveQueueTitle);
  if (name == null) return;
  await services.sync.createPlaylist(name, trackIds);
  messenger.showSnackBar(SnackBar(content: Text(l10n.savedPlaylist(name, tracksCount(trackIds.toSet().length)))));
}

/// Look up the playing track (for menus that need the whole row).
Future<Track?> currentTrack(BuildContext context) async {
  final services = Services.of(context);
  final id = _currentTrackId(services.player.mediaItem.value);
  return id == null ? null : services.db.trackById(id);
}
