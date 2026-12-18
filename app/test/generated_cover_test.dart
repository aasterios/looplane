import 'package:flutter_test/flutter_test.dart';
import 'package:looplane/ui/cover_image.dart';

void main() {
  test('the same seed always gives the same colours, others differ', () {
    expect(GeneratedCover.colorsFor('Daft Punk'), GeneratedCover.colorsFor('daft punk'));
    expect(GeneratedCover.colorsFor('Daft Punk'), isNot(GeneratedCover.colorsFor('Radiohead')));
  });

  test('the initial is the first letter or digit', () {
    expect(GeneratedCover.initialOf('(Untitled) song'), 'U');
    expect(GeneratedCover.initialOf('ładne'), 'Ł');
    expect(GeneratedCover.initialOf('99 Problems'), '9');
    expect(GeneratedCover.initialOf('…'), isNull);
    expect(GeneratedCover.initialOf(null), isNull);
  });
}
