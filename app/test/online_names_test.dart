import 'package:flutter_test/flutter_test.dart';
import 'package:looplane/logic/online_names.dart';

void main() {
  test('names survive being kept in a setting', () {
    final names = {'yt_abc': ('Song', 'Band'), 'yt_def': ('Other', null)};
    expect(decodeOnlineNames(encodeOnlineNames(names)), names);
    expect(decodeOnlineNames(null), isEmpty);
    expect(decodeOnlineNames('not json'), isEmpty);
  });

  test('a stand-in YouTube track can be streamed again; others cannot', () {
    final hit = onlineOnlyHit(onlineOnlyTrack('yt_abcdefghijk', 'Song', 'Band'))!;
    expect(hit.url, 'https://www.youtube.com/watch?v=abcdefghijk');
    expect((hit.trackId, hit.title, hit.artist), ('yt_abcdefghijk', 'Song', 'Band'));
    expect(onlineOnlyHit(onlineOnlyTrack('sc_123', 'Song', null)), isNull);
  });
}
