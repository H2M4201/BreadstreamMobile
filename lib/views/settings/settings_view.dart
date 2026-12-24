import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../components/ui/widgets.dart';
import '../../contexts/auth.dart';
import '../../contexts/scope.dart';
import '../../i18n.dart';
import '../../misc/language_switcher.dart';
import '../../theme/palette.dart';

class SettingsView extends StatelessWidget {
  const SettingsView({super.key});

  Future<void> _account(BuildContext context, Future<void> Function() action) async {
    final notify = context.notify;
    try {
      await action();
    } catch (e) {
      if (!isSignInCancelled(e)) notify.error(t("Couldn't open account settings. Try again."));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final auth = context.watch<Auth>();
    final user = auth.profile;
    Widget heading(IconData icon, String text) => Row(
      spacing: 10,
      children: [
        Icon(icon, color: c.textMuted),
        Strong(text, size: 15),
      ],
    );
    return PageBody(
      title: t('Settings'),
      children: [
        Panel(
          child: Gap(
            children: [
              heading(Icons.language, t('Language')),
              Muted(t('Choose your preferred interface language.')),
              const Align(alignment: Alignment.centerLeft, child: LanguageSwitcher()),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Panel(
          child: Gap(
            children: [
              heading(Icons.account_circle, t('Account')),
              if (user != null)
                Row(
                  spacing: 10,
                  children: [
                    Flexible(child: Text(user.label)),
                    if (user.plan.isNotEmpty) Tag(_capitalize(user.plan), color: c.accent),
                  ],
                ),
              BusyButton(
                label: t('Manage account'),
                icon: Icons.open_in_new,
                variant: BusyVariant.outlined,
                onPressed: () => _account(context, auth.openAccountPortal),
              ),
              BusyButton(
                label: t('Change password'),
                icon: Icons.lock_outline,
                variant: BusyVariant.outlined,
                onPressed: () => _account(context, auth.startPasswordChange),
              ),
              Muted(t('Choose "Forgot password?" on the sign-in page to set a new one.'), size: 12),
              BusyButton(
                label: t('Sign out'),
                icon: Icons.logout,
                variant: BusyVariant.outlined,
                color: c.danger,
                onPressed: auth.signOut,
              ),
            ],
          ),
        ),
      ],
    );
  }

  static String _capitalize(String s) => s[0].toUpperCase() + s.substring(1);
}
