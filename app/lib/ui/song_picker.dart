/// A dialog to pick a floor's song by hand: search YouTube Music or YouTube, tap a result.
library;

import 'package:material_ui/material_ui.dart';

import '../net/server_api.dart';
import 'theme.dart';
import '../l10n/l10n.dart';

typedef SongSearch = Future<List<SearchHit>> Function(String query, String type);

/// Opens the picker with [query] already searched. Returns the tapped song, or null.
Future<SearchHit?> pickSong(BuildContext context, {required String query, required SongSearch search}) =>
    showDialog<SearchHit>(context: context, builder: (_) => _SongPicker(query: query, search: search));

class _SongPicker extends StatefulWidget {
  const _SongPicker({required this.query, required this.search});

  final String query;
  final SongSearch search;

  @override
  State<_SongPicker> createState() => _SongPickerState();
}

class _SongPickerState extends State<_SongPicker> {
  late final _text = TextEditingController(text: widget.query);
  String _type = 'songs';
  Future<List<SearchHit>>? _results;

  @override
  void initState() {
    super.initState();
    _run();
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _run() {
    final q = _text.text.trim();
    if (q.isEmpty) return;
    final results = widget.search(q, _type).then((hits) => hits.where((h) => h.source == 'yt').toList());
    setState(() {
      _results = results;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return AlertDialog(
      title: Text(l10n.changeTheSong),
      content: SizedBox(
        width: 520,
        height: 460,
        child: Column(
          children: [
            TextField(
              controller: _text,
              autofocus: true,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _run(),
              decoration: InputDecoration(
                hintText: l10n.pickerHint,
                suffixIcon: IconButton(icon: const Icon(Icons.search), onPressed: _run),
              ),
            ),
            const SizedBox(height: AppSpace.sm),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'songs', label: Text('YouTube Music')),
                ButtonSegment(value: 'videos', label: Text('YouTube')),
              ],
              selected: {_type},
              onSelectionChanged: (s) {
                _type = s.first;
                _run();
              },
            ),
            const SizedBox(height: AppSpace.sm),
            Expanded(
              child: FutureBuilder<List<SearchHit>>(
                future: _results,
                builder: (context, snap) {
                  if (snap.connectionState != ConnectionState.done) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (snap.hasError) return Center(child: Text(l10n.towerSearchFailed('${snap.error}')));
                  final hits = snap.data ?? const [];
                  if (hits.isEmpty) return Center(child: Text(l10n.towerNothingFound));
                  return ListView(
                    children: [
                      for (final hit in hits)
                        ListTile(
                          leading: hit.thumbnail == null
                              ? const Icon(Icons.music_note)
                              : Image.network(hit.thumbnail!, width: 56, fit: BoxFit.cover,
                                  // decode at the size shown, not the full YouTube picture
                                  cacheWidth: (56 * MediaQuery.devicePixelRatioOf(context)).round(),
                                  errorBuilder: (_, _, _) => const Icon(Icons.music_note)),
                          title: Text(hit.title, maxLines: 2, overflow: TextOverflow.ellipsis),
                          subtitle: Text(
                            [hit.artist, if (hit.durationS != null) _time(hit.durationS!)]
                                .whereType<String>()
                                .join(' · '),
                            style: theme.bodySmall?.copyWith(color: AppColors.textMuted),
                          ),
                          onTap: () => Navigator.pop(context, hit),
                        ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
      actions: [TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.cancel))],
    );
  }
}

String _time(int s) => '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
