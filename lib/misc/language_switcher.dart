import 'package:material_ui/material_ui.dart';

import '../components/ui/widgets.dart';
import '../i18n.dart';

class LanguageSwitcher extends StatelessWidget {
  const LanguageSwitcher({super.key});

  @override
  Widget build(BuildContext context) => Segments(
    options: const [('en', 'English'), ('vi', 'Tiếng Việt')],
    value: i18n.locale,
    onChanged: i18n.activate,
  );
}
