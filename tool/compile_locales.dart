// Counterpart of `lingui compile`: turns lib/locales/<lang>/*.po into the
// JSON catalogs the app loads. Run after editing a .po file:
//   dart run tool/compile_locales.dart
import 'dart:convert';
import 'dart:io';

Map<String, String> parsePo(String source) {
  final out = <String, String>{};
  String? field;
  String? context;
  final buf = <String, StringBuffer>{};
  void flush() {
    final id = buf['msgid']?.toString() ?? '';
    final str = buf['msgstr']?.toString() ?? '';
    // A context makes the id distinct, the same way gettext joins them.
    if (id.isNotEmpty && str.isNotEmpty) out[context == null ? id : '$context\u0004$id'] = str;
    buf.clear();
    context = null;
    field = null;
  }

  for (final raw in const LineSplitter().convert(source)) {
    final line = raw.trim();
    if (line.isEmpty) {
      flush();
      continue;
    }
    if (line.startsWith('#')) continue;
    final m = RegExp(r'^(msgctxt|msgid|msgstr)\s+(".*")$').firstMatch(line);
    if (m != null) {
      field = m[1];
      buf[field!] = StringBuffer(jsonDecode(m[2]!) as String);
    } else if (line.startsWith('"') && field != null) {
      buf[field]!.write(jsonDecode(line) as String);
    }
    if (field == 'msgctxt') context = buf['msgctxt'].toString();
  }
  flush();
  return out;
}

void main() {
  for (final lang in ['en', 'vi']) {
    final merged = <String, String>{};
    final files =
        Directory('lib/locales/$lang').listSync().whereType<File>().where((f) => f.path.endsWith('.po')).toList()
          ..sort((a, b) => a.path.compareTo(b.path));
    for (final f in files) {
      merged.addAll(parsePo(f.readAsStringSync()));
    }
    File('assets/locales/$lang.json').writeAsStringSync('${const JsonEncoder.withIndent(' ').convert(merged)}\n');
    stdout.writeln('$lang: ${merged.length} messages');
  }
}
