import '../l10n/l10n.dart';

const _fold = {
  'ą': 'a',
  'ć': 'c',
  'ę': 'e',
  'ł': 'l',
  'ń': 'n',
  'ó': 'o',
  'ś': 's',
  'ź': 'z',
  'ż': 'z',
  'á': 'a',
  'à': 'a',
  'â': 'a',
  'ä': 'a',
  'ã': 'a',
  'å': 'a',
  'é': 'e',
  'è': 'e',
  'ê': 'e',
  'ë': 'e',
  'í': 'i',
  'ì': 'i',
  'î': 'i',
  'ï': 'i',
  'ò': 'o',
  'ô': 'o',
  'ö': 'o',
  'õ': 'o',
  'ø': 'o',
  'ú': 'u',
  'ù': 'u',
  'û': 'u',
  'ü': 'u',
  'ý': 'y',
  'ÿ': 'y',
  'ç': 'c',
  'ñ': 'n',
  'š': 's',
  'č': 'c',
  'ř': 'r',
  'ž': 'z',
  'ď': 'd',
  'ť': 't',
  'ň': 'n',
  'ě': 'e',
  'ů': 'u',
  'ß': 'ss',
};

/// Lowercase without diacritics, so "zolw" finds "Żółw".
String foldForSearch(String text) {
  final lower = text.toLowerCase();
  final out = StringBuffer();
  for (final rune in lower.runes) {
    final ch = String.fromCharCode(rune);
    out.write(_fold[ch] ?? ch);
  }
  return out.toString();
}

/// Every word of the query must appear somewhere in the haystack.
bool matchesQuery(String foldedHaystack, String query) => matchesWords(foldedHaystack, queryWords(query));

/// The query's words, folded as [foldForSearch] does: work this out once for a whole list.
List<String> queryWords(String query) =>
    foldForSearch(query).split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();

/// Every one of [words] (from [queryWords]) appears somewhere in the haystack.
bool matchesWords(String foldedHaystack, List<String> words) => words.every(foldedHaystack.contains);

/// 3:07, 1:02:03
String formatDuration(Duration? d) {
  if (d == null) return '--:--';
  final total = d.inSeconds;
  final h = total ~/ 3600;
  final m = (total % 3600) ~/ 60;
  final s = total % 60;
  final ss = s.toString().padLeft(2, '0');
  return h > 0 ? '$h:${m.toString().padLeft(2, '0')}:$ss' : '$m:$ss';
}

/// "95 MB", "4.2 MB", "1.3 GB"; with a decimal comma in Spanish and Polish.
String formatSize(int bytes) {
  const mb = 1024 * 1024;
  if (bytes >= 1024 * mb) return '${formatDecimal(bytes / (1024 * mb))} GB';
  if (bytes >= 10 * mb) return '${(bytes / mb).round()} MB';
  return '${formatDecimal(bytes / mb)} MB';
}
