import 'package:material_ui/material_ui.dart';

import '../data/database.dart';
import '../net/server_api.dart';
import '../services.dart';
import 'search_screen.dart';
import 'track_actions.dart';
import 'list_parts.dart';
import 'theme.dart';
import '../l10n/l10n.dart';
import 'top_bar.dart';

/// Songs similar to a track (YouTube Music radio), with "Pobierz wszystkie".
class RadioScreen extends StatefulWidget {
  const RadioScreen({super.key, required this.track});

  final Track track;

  static Route<void> route(Track track) => MaterialPageRoute(builder: (_) => PageFrame(child: RadioScreen(track: track)));

  @override
  State<RadioScreen> createState() => _RadioScreenState();
}

class _RadioScreenState extends State<RadioScreen> {
  List<SearchHit>? _hits;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    final api = Services.of(context).connection.api;
    setState(() {
      _hits = null;
      _error = null;
    });
    try {
      if (api == null) throw const OfflineException();
      final hits = await api.radio(widget.track.id);
      if (mounted) setState(() => _hits = hits);
    } on OfflineException {
      if (mounted) setState(() => _error = l10n.radioNeedsServer);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  void _downloadAll(List<SearchHit> missing) {
    final downloads = Services.of(context).downloads;
    for (final hit in missing) {
      downloads.addHit(hit);
    }
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(l10n.downloadingSee(tracksCount(missing.length))),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final services = Services.of(context);
    return Scaffold(
      appBar: AppTopBar(
        title: Text(l10n.similarSongs),
        actions: [IconButton(tooltip: l10n.refresh, icon: const Icon(Icons.refresh), onPressed: _load)],
      ),
      body: StreamBuilder<List<Track>>(
        stream: services.db.watchTracks(),
        builder: (context, snap) {
          final local = {for (final t in snap.data ?? const <Track>[]) t.id};
          final online = {
            for (final t in snap.data ?? const <Track>[])
              if (t.online) t.id,
          };
          final hits = _hits;
          if (_error != null) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(AppSpace.xl),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(_error!, textAlign: TextAlign.center),
                  const SizedBox(height: AppSpace.md),
                  OutlinedButton(onPressed: _load, child: Text(l10n.tryAgain)),
                ]),
              ),
            );
          }
          if (hits == null) return const SkeletonList();
          if (hits.isEmpty) return EmptyState(icon: Icons.radio_outlined, text: l10n.noSimilar);
          final missing = [
            for (final h in hits)
              if (!local.contains(h.trackId) && services.downloads.taskFor(h.trackId) == null) h,
          ];
          return ListView(
            padding: EdgeInsets.fromLTRB(AppSpace.xs, 0, AppSpace.xs, AppSpace.endOf(context, AppSpace.lg)),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(AppSpace.xs, AppSpace.xxs, AppSpace.xs, AppSpace.sm),
                child: Card(
                  child: ListTile(
                    contentPadding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.xxs, AppSpace.sm, AppSpace.xxs),
                    leading: IconTile(
                      icon: Icons.radio_rounded,
                      gradient: [AppColors.accent, AppColors.indigo],
                      size: AppSize.coverSm,
                    ),
                    title: Text(l10n.basedOn(widget.track.title), maxLines: 1, overflow: TextOverflow.ellipsis),
                    subtitle: Text(l10n.radioCount(tracksCount(hits.length), missing.length)),
                    trailing: FilledButton.icon(
                      onPressed: missing.isEmpty ? null : () => _downloadAll(missing),
                      icon: const Icon(Icons.download),
                      label: Text(l10n.downloadAll),
                    ),
                  ),
                ),
              ),
              for (final hit in hits)
                ResultTile(hit: hit, onDevice: local.contains(hit.trackId), online: online.contains(hit.trackId)),
            ],
          );
        },
      ),
    );
  }
}
