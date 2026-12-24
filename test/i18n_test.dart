import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Every literal passed to t() must be a catalog id, or it silently shows
/// English to Vietnamese users.
void main() {
  test('every translated literal exists in the Vietnamese catalog', () {
    final catalog = (jsonDecode(File('assets/locales/vi.json').readAsStringSync()) as Map).keys.toSet();
    final call = RegExp(r'''(?<![\w.])t\(\s*('(?:[^'\\]|\\.)*'|"(?:[^"\\]|\\.)*")''');
    final missing = <String>{};
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>()) {
      if (!f.path.endsWith('.dart')) continue;
      for (final m in call.allMatches(f.readAsStringSync())) {
        final id = m[1]!.substring(1, m[1]!.length - 1).replaceAllMapped(RegExp(r'\\(.)'), (e) => e[1]!);
        if (!catalog.contains(id)) missing.add(id);
      }
    }
    expect(missing, isEmpty);
  });
}
