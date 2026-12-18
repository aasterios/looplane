import 'package:material_ui/material_ui.dart';

import '../logic/tower_actions.dart';
import '../net/server_api.dart';
import '../net/towers_api.dart';
import '../services.dart';
import 'theme.dart';
import 'tower_screen.dart';
import '../l10n/l10n.dart';

/// Recent answers, so the player bar can ask about each new track without waiting.
final _cache = <String, (DateTime, List<TowerPlace>)>{};
const _keep = Duration(minutes: 10);

/// The tower floors that play a track (cached for a few minutes).
Future<List<TowerPlace>> towerPlacesOf(ServerApi api, String trackId) async {
  final cached = _cache[trackId];
  if (cached != null && DateTime.now().difference(cached.$1) < _keep) return cached.$2;
  final places = await api.towersForTrack(trackId);
  _cache[trackId] = (DateTime.now(), places);
  return places;
}

/// Every place a track plays in the tower games, grouped by tower with its floors;
/// a tap on a tower opens it.
Future<void> showTowerPlaces(BuildContext context, {required String trackId, required String title}) async {
  final api = Services.of(context).connection.api;
  final messenger = ScaffoldMessenger.of(context);
  if (api == null) {
    messenger.showSnackBar(SnackBar(content: Text(l10n.towerMusicOffline)));
    return;
  }
  final navigator = Navigator.of(context);
  late final List<TowerPlace> places;
  late final Map<String, String> names;
  try {
    places = await towerPlacesOf(api, trackId);
    names = places.isEmpty ? const {} : {for (final g in await api.towerGames()) g.id: g.name};
  } catch (e) {
    messenger.showSnackBar(SnackBar(content: Text(friendlyError(e))));
    return;
  }
  if (!context.mounted) return;
  final groups = groupPlaces(places);
  await showModalBottomSheet<void>(
    useRootNavigator: true,
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (context) => SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .75),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpace.md, 0, AppSpace.md, AppSpace.xs),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l10n.inTowersTitle(title), style: Theme.of(context).textTheme.titleMedium),
                  if (places.isNotEmpty)
                    Text(placesCount(places), style: const TextStyle(color: AppColors.textMuted)),
                ],
              ),
            ),
            if (places.isEmpty)
              Padding(
                padding: EdgeInsets.all(AppSpace.md),
                child: Text(l10n.playsInNoTower, style: TextStyle(color: AppColors.textMuted)),
              )
            else
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final group in groups)
                      ListTile(
                        leading: const Icon(Icons.domain),
                        title: Text(group.towerTitle),
                        subtitle: Text('${names[group.game] ?? group.game.toUpperCase()} · ${group.floors.join(', ')}'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () {
                          Navigator.pop(context);
                          navigator.push(TowerScreen.route(group.towerId, names[group.game] ?? group.game.toUpperCase()));
                        },
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

/// A small "in N towers" pill for the playing track; hidden when it plays in none.
class TowerPlacesBadge extends StatelessWidget {
  const TowerPlacesBadge({super.key, required this.trackId, required this.title});

  final String trackId;
  final String title;

  @override
  Widget build(BuildContext context) {
    final connection = Services.of(context).connection;
    return ListenableBuilder(
      listenable: connection,
      builder: (context, _) {
        final api = connection.isOnline ? connection.api : null;
        if (api == null) return const SizedBox.shrink();
        return FutureBuilder<List<TowerPlace>>(
          key: ValueKey(trackId),
          future: towerPlacesOf(api, trackId),
          builder: (context, snap) {
            final places = snap.data;
            if (places == null || places.isEmpty) return const SizedBox.shrink();
            final towers = {for (final p in places) p.towerId}.length;
            return Tooltip(
              message: l10n.inTowersCount(placesCount(places)),
              child: SeeThroughChips(
                child: ActionChip(
                avatar: Icon(Icons.domain, size: 16, color: AppColors.accent),
                label: Text('$towers'),
                visualDensity: VisualDensity.compact,
                onPressed: () => showTowerPlaces(context, trackId: trackId, title: title),
              ),
              ),
            );
          },
        );
      },
    );
  }
}
