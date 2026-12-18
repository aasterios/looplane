import 'package:flutter_test/flutter_test.dart';
import 'package:looplane/l10n/l10n.dart';
import 'package:looplane/ui/cover_image.dart';
import 'package:looplane/util/text.dart';

void main() {
  test('sizes use the decimal mark of the language', () {
    expect(formatSize(4404019), '4.2 MB');
    expect(formatSize(99614720), '95 MB');
    expect(formatSize(1395864371), '1.3 GB');
    appLanguage.value = AppLanguage.pl;
    addTearDown(() => appLanguage.value = AppLanguage.en);
    expect(formatSize(4404019), '4,2 MB');
  });

  test('bright covers are darkened more than dark ones', () {
    expect(CoverBrightness.dimFor(0.02), 0.35); // dark: the least
    expect(CoverBrightness.dimFor(1.0), 0.85); // white: the most
    final mid = CoverBrightness.dimFor(0.2);
    expect(mid, greaterThan(0.35));
    expect(mid, lessThan(0.85));
    expect(CoverBrightness.dimFor(0.02, min: 0.45), 0.45);
  });
}
