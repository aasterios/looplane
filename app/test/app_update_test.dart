import 'package:flutter_test/flutter_test.dart';
import 'package:looplane/net/app_update.dart';

void main() {
  test('compareVersions compares numerically, part by part', () {
    expect(compareVersions('1.0.1', '1.0.0'), greaterThan(0));
    expect(compareVersions('1.10.0', '1.9.9'), greaterThan(0));
    expect(compareVersions('1.2.0', '1.10.0'), lessThan(0));
    expect(compareVersions('2.0.0', '2.0.0'), 0);
    expect(compareVersions('1.0', '1.0.0'), 0);
    expect(compareVersions('1.0.0+5', '1.0.0'), 0, reason: 'build suffix ignored');
    expect(compareVersions('1.1.0', '1.0.0+1'), greaterThan(0));
  });

  test('AppRelease reads the server response', () {
    final r = AppRelease.fromJson({'version': '1.1.0', 'version_code': 10100, 'size': 123, 'sha256': 'ab', 'file': 'x'});
    expect(r.version, '1.1.0');
    expect(r.size, 123);
    expect(r.sha256, 'ab');
  });
}
