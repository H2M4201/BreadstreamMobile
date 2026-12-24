import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'components/layout.dart';
import 'components/ui/widgets.dart';
import 'contexts/auth.dart';
import 'i18n.dart';
import 'theme/palette.dart';
import 'views/admin/admin_view.dart';
import 'views/analytics/analytics_view.dart';
import 'views/billing/billing_view.dart';
import 'views/invite/invite_claim_view.dart';
import 'views/main/main_view.dart';
import 'views/projects/projects_view.dart';
import 'views/public_app.dart';
import 'views/settings/settings_view.dart';
import 'views/storage/storage_view.dart';

GoRouter createRouter({String initialLocation = '/'}) {
  GoRoute page(String path, Widget Function(GoRouterState) build, {List<RouteBase> routes = const []}) => GoRoute(
    path: path,
    routes: routes,
    pageBuilder: (_, state) => NoTransitionPage(key: state.pageKey, child: build(state)),
  );
  return GoRouter(
    initialLocation: initialLocation,
    redirect: (_, state) {
      // The web app routes on the fragment, so a shared link opens here as
      // `/#/invite/<token>`.
      final fragment = state.uri.fragment;
      if (fragment.startsWith('/')) return fragment;
      return state.uri.path == '/' ? '/projects' : null;
    },
    onException: (_, _, router) => router.go('/'),
    routes: [
      ShellRoute(
        pageBuilder: (_, state, child) => NoTransitionPage(
          key: state.pageKey,
          child: Gate(child: child),
        ),
        routes: [
          page(
            '/invite/:token',
            (s) => InviteClaimView(key: ValueKey(s.pathParameters['token']), token: s.pathParameters['token']!),
          ),
          ShellRoute(
            pageBuilder: (_, state, child) => NoTransitionPage(
              key: state.pageKey,
              child: Layout(path: state.uri.path, child: child),
            ),
            routes: [
              page('/projects', (_) => const ProjectsView()),
              GoRoute(
                path: '/projects/:id',
                pageBuilder: (_, s) {
                  final id = s.pathParameters['id']!;
                  return MaterialPage(
                    key: ValueKey('project-$id'),
                    child: MainView(key: ValueKey(id), id: id),
                  );
                },
              ),
              page('/analytics', (_) => const AnalyticsView()),
              page('/storage', (_) => const StorageView()),
              page('/billing', (_) => const BillingView()),
              page('/settings', (_) => const SettingsView()),
              GoRoute(
                path: '/admin',
                redirect: (context, _) => context.read<Auth>().hasRole(PlatformRole.moderator) ? null : '/',
                pageBuilder: (_, s) => NoTransitionPage(key: s.pageKey, child: const AdminView()),
              ),
            ],
          ),
        ],
      ),
    ],
  );
}

/// Lets the signed-in app through; otherwise shows progress, a profile error or
/// the sign-in screen. It sits inside the router so the requested location
/// survives signing in.
class Gate extends StatelessWidget {
  const Gate({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<Auth>();
    if (auth.loading) return const LoadingScreen();
    if (auth.profileError) {
      return ErrorScreen(
        message: t('Failed to load your profile. Please check your connection and retry.'),
        onRetry: auth.retryProfile,
      );
    }
    return auth.profile == null ? const PublicApp() : child;
  }
}

class LoadingScreen extends StatelessWidget {
  const LoadingScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: context.c.bg,
    body: const Center(child: Spinner(size: 36)),
  );
}

class ErrorScreen extends StatelessWidget {
  const ErrorScreen({super.key, required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: context.c.bg,
    body: Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 16,
          children: [
            Muted(message, size: 14, align: TextAlign.center),
            FilledButton(onPressed: onRetry, child: Text(t('Retry'))),
          ],
        ),
      ),
    ),
  );
}
