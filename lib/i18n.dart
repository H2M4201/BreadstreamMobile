import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Lingui counterpart. Catalogs come from the web app's .po files (see
/// tool/compile_locales.dart), so message ids are the English source strings.
class I18n {
  String locale = 'en';
  Map<String, Map<String, String>> _catalogs = const {};
  late SharedPreferences _prefs;

  bool get isVietnamese => locale.startsWith('vi');

  Future<void> load(SharedPreferences prefs) async {
    _prefs = prefs;
    final loaded = <String, Map<String, String>>{};
    for (final lang in ['en', 'vi']) {
      final raw = await rootBundle.loadString('assets/locales/$lang.json');
      loaded[lang] = (jsonDecode(raw) as Map).cast<String, String>();
    }
    _catalogs = loaded;
    locale = prefs.getString('lang') ?? 'en';
  }

  void activate(String code) {
    locale = code;
    _prefs.setString('lang', code);
    // Strings are read through the global t(), not an inherited widget, so
    // every mounted element is rebuilt. State objects are kept.
    void rebuild(Element el) {
      el.markNeedsBuild();
      el.visitChildren(rebuild);
    }

    WidgetsBinding.instance.rootElement?.visitChildren(rebuild);
  }

  String translate(String id, [Map<String, Object?> args = const {}, String? context]) {
    final key = context == null ? id : '$context\u0004$id';
    var msg = _catalogs[locale]?[key] ?? _catalogs[locale]?[id] ?? id;
    args.forEach((k, v) => msg = msg.replaceAll('{$k}', '$v'));
    return msg;
  }
}

final i18n = I18n();

/// Translates [id]; `{name}` placeholders are filled from [args].
String t(String id, [Map<String, Object?> args = const {}]) => i18n.translate(id, args);
