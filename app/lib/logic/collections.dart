import 'dart:math';

/// Result of adding tracks to a playlist.
class AddOutcome {
  const AddOutcome(this.trackIds, this.added, this.skipped);

  final List<String> trackIds;
  final int added;

  /// Already on the playlist (or repeated in the selection): not added again.
  final int skipped;
}

/// Append [add] to [current], skipping tracks the playlist already has.
AddOutcome addToPlaylist(List<String> current, Iterable<String> add) {
  final present = current.toSet();
  final out = List.of(current);
  var added = 0;
  var skipped = 0;
  for (final id in add) {
    if (present.add(id)) {
      out.add(id);
      added++;
    } else {
      skipped++;
    }
  }
  return AddOutcome(out, added, skipped);
}

/// Remove the items at [indexes] (positions, so a repeated track can be removed once).
List<String> removeAtIndexes(List<String> list, Set<int> indexes) =>
    [for (var i = 0; i < list.length; i++) if (!indexes.contains(i)) list[i]];

/// Remove every occurrence of [ids].
List<String> removeIds(List<String> list, Set<String> ids) => [for (final id in list) if (!ids.contains(id)) id];

/// Move the item at [from] so it ends up at index [to] (as onReorderItem reports it).
List<String> reorder(List<String> list, int from, int to) {
  final out = List.of(list);
  if (from < 0 || from >= out.length) return out;
  final item = out.removeAt(from);
  out.insert(to.clamp(0, out.length), item);
  return out;
}

/// Pick [count] tracks to keep "Graj bez końca" going.
///
/// Tracks heard recently ([recentNewestFirst]) are avoided while there is enough
/// else to play: up to half of the pool is kept "resting". When the pool runs
/// out, it starts over in a new order, never repeating the track that just played.
List<String> pickEndless(List<String> pool, List<String> recentNewestFirst, int count, Random random) {
  final unique = pool.toSet().toList();
  if (unique.isEmpty || count <= 0) return [];
  final resting = recentNewestFirst.toSet().take(unique.length ~/ 2).toSet();
  final fresh = unique.where((id) => !resting.contains(id)).toList()..shuffle(random);
  final out = <String>[...fresh.take(count)];
  var last = out.isNotEmpty ? out.last : (recentNewestFirst.isNotEmpty ? recentNewestFirst.first : null);
  while (out.length < count) {
    final round = List.of(unique)..shuffle(random);
    if (round.length > 1 && round.first == last) {
      round.add(round.removeAt(0));
    }
    for (final id in round) {
      if (out.length == count) break;
      out.add(id);
    }
    last = out.last;
  }
  return out;
}

/// Recordings at least this long are "long": their position is remembered and
/// the playback speed setting applies to them.
const kLongTrack = Duration(minutes: 20);

/// Where to continue a long recording, or null to start from the beginning
/// (nothing saved, barely started, or practically finished).
Duration? resumePosition(int? savedMs, int? durationMs) {
  if (savedMs == null || savedMs < 10000) return null;
  if (durationMs != null && savedMs > durationMs - 30000) return null;
  return Duration(milliseconds: savedMs);
}

bool isLong(int? durationMs) => durationMs != null && durationMs >= kLongTrack.inMilliseconds;

/// Put tracks that just reached the library into a playlist being imported, each
/// after the nearest earlier track of the [desired] order that is already there,
/// so the playlist ends up in the original order. Tracks the user added or moved
/// in the meantime stay where they are.
List<String> placeArrived(List<String> current, List<String> desired, Iterable<String> arrived) {
  final result = [...current];
  final arriving = arrived.toSet();
  for (var i = 0; i < desired.length; i++) {
    final id = desired[i];
    if (!arriving.contains(id) || result.contains(id)) continue;
    var at = 0;
    for (var j = i - 1; j >= 0; j--) {
      final before = result.indexOf(desired[j]);
      if (before >= 0) {
        at = before + 1;
        break;
      }
    }
    result.insert(at, id);
  }
  return result;
}
