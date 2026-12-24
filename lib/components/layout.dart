import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../appearance.dart';
import '../contexts/auth.dart';
import '../i18n.dart';
import '../misc/bottom_nav.dart';
import '../theme/palette.dart';
import 'product_menu.dart';

/// Header, page and bottom navigation around every signed-in screen.
class Layout extends StatelessWidget {
  const Layout({super.key, required this.path, required this.child});

  final String path;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final name = context.watch<Auth>().profile?.label ?? 'User';
    final studio = path.startsWith('/projects/');
    return Scaffold(
      appBar: AppBar(
        backgroundColor: c.bg,
        surfaceTintColor: Colors.transparent,
        titleSpacing: studio ? 0 : 16,
        toolbarHeight: 52,
        shape: Border(bottom: BorderSide(color: c.surfaceBorder)),
        leading: studio ? BackButton(color: c.text, onPressed: () => context.go('/projects')) : null,
        title: const ProductMenu(),
        actions: [
          const AppearanceButton(),
          Padding(
            padding: const EdgeInsets.only(right: 12, left: 4),
            child: IconButton(
              tooltip: '$name, ${t('Settings')}',
              onPressed: () => context.go('/settings'),
              icon: CircleAvatar(
                radius: 15,
                backgroundColor: c.accentDim,
                child: Text(
                  name.characters.first.toUpperCase(),
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: c.accent),
                ),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(top: false, bottom: false, child: child),
      bottomNavigationBar: BottomNav(path: path),
    );
  }
}
