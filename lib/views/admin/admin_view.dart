import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../components/ui/widgets.dart';
import '../../contexts/auth.dart';
import '../../contexts/scope.dart';
import '../../i18n.dart';
import '../../theme/palette.dart';
import '../../types/admin.dart';
import 'autoscale_pools.dart';
import 'breadplay.dart';
import 'dataplanes.dart';
import 'overview.dart';
import 'payments.dart';
import 'regions.dart';
import 'settings.dart';
import 'storage.dart';
import 'users.dart';

class AdminView extends StatefulWidget {
  const AdminView({super.key});

  @override
  State<AdminView> createState() => _AdminViewState();
}

class _AdminViewState extends State<AdminView> {
  List<AdminPlan> _plans = const [];
  int _tab = 0;

  /// Bumped by pull to refresh: remounting the open tab reloads it.
  int _round = 0;

  @override
  void initState() {
    super.initState();
    unawaited(_loadPlans());
  }

  Future<void> _loadPlans() async {
    final notify = context.notify;
    try {
      final plans = await context.api.adminListPlans();
      if (mounted) setState(() => _plans = plans);
    } catch (_) {
      notify.error(t('Failed to load plans.'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<Auth>();
    if (!auth.hasRole(PlatformRole.moderator)) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: InlineAlert(t('Access denied. Admin privileges required.'), color: context.c.danger),
      );
    }
    final tabs = <(String, PlatformRole, Widget Function())>[
      (t('Overview'), PlatformRole.admin, () => const AdminOverview()),
      (t('Users'), PlatformRole.moderator, () => _UsersSection(plans: _plans)),
      (t('Dataplanes'), PlatformRole.admin, () => const AdminDataplanes()),
      (t('Autoscale'), PlatformRole.admin, () => const AdminAutoscalePools()),
      (t('Regions'), PlatformRole.admin, () => AdminRegions(plans: _plans)),
      (t('Storage'), PlatformRole.admin, () => const AdminStorage()),
      (t('Payments'), PlatformRole.superAdmin, () => const AdminPayments()),
      (t('Settings'), PlatformRole.superAdmin, () => const AdminSettings()),
    ].where((e) => auth.hasRole(e.$2)).toList();
    final tab = _tab.clamp(0, tabs.length - 1);
    return PageBody(
      title: t('Admin Dashboard'),
      trailing: Muted(platformRoleLabel(auth.profile?.platformRole)),
      onRefresh: () async {
        setState(() => _round++);
        await _loadPlans();
      },
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Segments(
            options: [for (final (i, e) in tabs.indexed) (i, e.$1)],
            value: tab,
            onChanged: (i) => setState(() => _tab = i),
          ),
        ),
        const SizedBox(height: 16),
        KeyedSubtree(key: ValueKey((tab, _round)), child: tabs[tab].$3()),
      ],
    );
  }
}

/// BreadStream accounts and BreadPlay billing.
class _UsersSection extends StatefulWidget {
  const _UsersSection({required this.plans});

  final List<AdminPlan> plans;

  @override
  State<_UsersSection> createState() => _UsersSectionState();
}

class _UsersSectionState extends State<_UsersSection> {
  bool _play = false;

  @override
  Widget build(BuildContext context) => Gap(
    children: [
      Segments(
        expand: true,
        options: [(false, t('Stream')), (true, t('Play'))],
        value: _play,
        onChanged: (v) => setState(() => _play = v),
      ),
      if (_play) const AdminBreadPlay() else AdminUsers(plans: widget.plans),
    ],
  );
}
