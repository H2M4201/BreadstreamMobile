import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../contexts/auth.dart';
import '../i18n.dart';
import '../theme/palette.dart';

class BottomNav extends StatelessWidget {
  const BottomNav({super.key, required this.path});

  final String path;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final isAdmin = context.watch<Auth>().hasRole(PlatformRole.moderator);
    final items = [
      ('/projects', t('Home'), Icons.home_filled),
      ('/storage', t('Storage'), Icons.storage),
      ('/analytics', t('Analytics'), Icons.analytics),
      ('/billing', t('Billing'), Icons.payment),
      ('/settings', t('Settings'), Icons.settings),
      if (isAdmin) ('/admin', t('Admin'), Icons.admin_panel_settings),
    ];
    final index = items.indexWhere((i) => path.startsWith(i.$1));
    return DecoratedBox(
      decoration: BoxDecoration(
        color: c.sidebar,
        border: Border(top: BorderSide(color: c.surfaceBorder)),
      ),
      child: NavigationBarTheme(
        data: NavigationBarThemeData(
          backgroundColor: Colors.transparent,
          indicatorColor: c.accentDim,
          height: 64,
          iconTheme: WidgetStateProperty.resolveWith(
            (s) => IconThemeData(size: 22, color: s.contains(WidgetState.selected) ? c.accent : c.textMuted),
          ),
          labelTextStyle: WidgetStateProperty.resolveWith(
            (s) => TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: s.contains(WidgetState.selected) ? c.accent : c.textMuted,
            ),
          ),
        ),
        child: NavigationBar(
          selectedIndex: index < 0 ? 0 : index,
          onDestinationSelected: (i) => context.go(items[i].$1),
          destinations: [
            for (final (_, label, icon) in items) NavigationDestination(icon: Icon(icon), label: label),
          ],
        ),
      ),
    );
  }
}
