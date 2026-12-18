import 'package:material_ui/material_ui.dart';

import '../data/database.dart';
import '../data/library_view.dart';
import '../services.dart';
import '../util/text.dart';
import 'cover_image.dart';
import 'list_parts.dart';
import 'theme.dart';
import 'track_actions.dart';
import '../l10n/l10n.dart';
import 'top_bar.dart';

/// Tick tracks from the library to add them to a playlist in one go.
class TrackPickerScreen extends StatefulWidget {
  const TrackPickerScreen({super.key, required this.title, required this.already});

  final String title;

  /// Tracks the playlist has (marked, not offered again).
  final Set<String> already;

  static Route<List<String>> route({required String title, required Set<String> already}) =>
      MaterialPageRoute(builder: (_) => PageFrame(child: TrackPickerScreen(title: title, already: already)), fullscreenDialog: true);

  @override
  State<TrackPickerScreen> createState() => _TrackPickerScreenState();
}

class _TrackPickerScreenState extends State<TrackPickerScreen> {
  final _picked = <String>[]; // in the order ticked
  String _query = '';

  void _toggle(String id) => setState(() => _picked.contains(id) ? _picked.remove(id) : _picked.add(id));

  @override
  Widget build(BuildContext context) {
    final services = Services.of(context);
    return Scaffold(
      appBar: AppTopBar(
        title: Text(l10n.addToNamedTitle(widget.title)),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: AppSpace.xs),
            child: FilledButton(
              onPressed: _picked.isEmpty ? null : () => Navigator.pop(context, _picked),
              child: Text(_picked.isEmpty ? l10n.add : l10n.addCount(_picked.length)),
            ),
          ),
        ],
      ),
      body: StreamBuilder<List<Track>>(
        stream: services.db.watchTracks(),
        builder: (context, snap) {
          final tracks = filterAndSort(snap.data ?? const [], _query, LibrarySort.title);
          final selectable = tracks.where((t) => !widget.already.contains(t.id)).toList();
          final allPicked = selectable.isNotEmpty && selectable.every((t) => _picked.contains(t.id));
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(AppSpace.md, 0, AppSpace.md, AppSpace.xs),
                child: TextField(
                  autofocus: false,
                  onChanged: (v) => setState(() => _query = v),
                  decoration: searchDecoration(hint: l10n.searchLibraryHint),
                ),
              ),
              CheckboxListTile(
                value: allPicked,
                title: Text(_query.isEmpty ? l10n.selectAllCount(selectable.length) : l10n.selectAllFound(selectable.length)),
                onChanged: selectable.isEmpty
                    ? null
                    : (on) => setState(() {
                          for (final t in selectable) {
                            _picked.remove(t.id);
                            if (on == true) _picked.add(t.id);
                          }
                        }),
              ),
              const Divider(height: 1),
              Expanded(
                child: ListView.builder(
                  padding: EdgeInsets.fromLTRB(AppSpace.xs, AppSpace.xxs, AppSpace.xs, AppSpace.endOf(context, AppSpace.lg)),
                  itemCount: tracks.length,
                  itemBuilder: (context, i) {
                    final t = tracks[i];
                    final there = widget.already.contains(t.id);
                    final subtitle = [
                      if (t.artist != null) t.artist!,
                      formatDuration(t.durationMs == null ? null : Duration(milliseconds: t.durationMs!)),
                      if (there) l10n.alreadyOnPlaylist,
                    ].join(' · ');
                    return ListTile(
                      enabled: !there,
                      onTap: there ? null : () => _toggle(t.id),
                      leading: CoverImage(
                        path: t.coverPath,
                        size: AppSize.coverSm,
                        radius: AppRadius.sm,
                        title: t.title,
                        seed: t.artist,
                      ),
                      title: Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                      subtitle: Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis),
                      trailing: there
                          ? Icon(Icons.check, color: AppColors.accent)
                          : Checkbox(value: _picked.contains(t.id), onChanged: (_) => _toggle(t.id)),
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
      bottomNavigationBar: _picked.isEmpty
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(AppSpace.sm),
                child: FilledButton.icon(
                  onPressed: () => Navigator.pop(context, _picked),
                  icon: const Icon(Icons.playlist_add),
                  label: Text(l10n.addCountSongs(tracksCount(_picked.length))),
                ),
              ),
            ),
    );
  }
}
