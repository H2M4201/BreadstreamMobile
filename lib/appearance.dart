import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'i18n.dart';
import 'theme/palette.dart';

const _key = 'breadstream.appearance';

class Appearance extends ChangeNotifier {
  Appearance(this._prefs) : _dark = (_prefs.getString(_key) ?? 'dark') == 'dark';

  final SharedPreferences _prefs;
  bool _dark;

  bool get dark => _dark;

  void toggle() {
    _dark = !_dark;
    _prefs.setString(_key, _dark ? 'dark' : 'light');
    notifyListeners();
  }
}

class AppearanceButton extends StatelessWidget {
  const AppearanceButton({super.key});

  @override
  Widget build(BuildContext context) {
    final appearance = context.watch<Appearance>();
    return IconButton(
      tooltip: appearance.dark ? t('Light mode') : t('Dark mode'),
      onPressed: appearance.toggle,
      color: context.c.textMuted,
      icon: Icon(appearance.dark ? Icons.light_mode_outlined : Icons.dark_mode_outlined, size: 20),
    );
  }
}
