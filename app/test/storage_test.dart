import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:looplane/data/storage.dart';

void main() {
  test('inbox folder sits next to tracks', () {
    final storage = MusicStorage(Directory(r'C:\m'));
    expect(storage.inboxDir.path, p.join(r'C:\m', 'do-dodania'));
  });
}
