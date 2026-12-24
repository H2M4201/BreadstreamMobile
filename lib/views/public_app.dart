import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../components/brand_logo.dart';
import '../components/ui/widgets.dart';
import '../contexts/auth.dart';
import '../contexts/scope.dart';
import '../i18n.dart';
import '../theme/palette.dart';

/// Shown while nobody is signed in. Opens the sign-in page by itself the first
/// time; afterwards (signed out, cancelled, failed) it waits for a tap.
class PublicApp extends StatefulWidget {
  const PublicApp({super.key});

  @override
  State<PublicApp> createState() => _PublicAppState();
}

class _PublicAppState extends State<PublicApp> {
  bool _busy = false, _failed = false;

  @override
  void initState() {
    super.initState();
    if (context.auth.takeAutoSignIn()) {
      WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(_signIn()));
    }
  }

  Future<void> _signIn() async {
    if (!mounted || _busy) return;
    final auth = context.auth;
    final notify = context.notify;
    setState(() {
      _busy = true;
      _failed = false;
    });
    try {
      await auth.signIn();
    } catch (e) {
      if (!isSignInCancelled(e)) {
        notify.error(t('Failed to start sign-in. Please try again.'));
        if (mounted) setState(() => _failed = true);
      }
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: context.c.bg,
    body: SafeArea(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            spacing: 16,
            children: [
              const BrandLogo(size: 72),
              Strong('BreadStream', size: 22),
              if (_failed) Muted(t('Failed to start sign-in. Please retry.'), align: TextAlign.center),
              BusyButton(
                label: _failed ? t('Retry') : t('Sign in with Kinde'),
                busy: _busy,
                onPressed: _signIn,
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
