import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../components/ui/page_state.dart';
import '../../components/ui/widgets.dart';
import '../../contexts/auth.dart';
import '../../contexts/scope.dart';
import '../../i18n.dart';
import '../../theme/palette.dart';
import '../../types/admin.dart';
import '../../utils/api.dart';
import '../../utils/format.dart';
import 'admin_common.dart';

String platformRoleLabel(String? role) => switch (PlatformRole.parse(role)) {
  PlatformRole.superAdmin => 'Super Admin',
  PlatformRole.admin => 'Admin',
  PlatformRole.moderator => 'Moderator',
  PlatformRole.user || null => 'User',
};

/// Roles the actor may assign to the target, mirroring the backend canManage
/// rule.
List<PlatformRole> assignableRoles(PlatformRole? actor, PlatformRole? target) => switch ((actor, target)) {
  (PlatformRole.superAdmin, _) => PlatformRole.values,
  (PlatformRole.admin, PlatformRole.user || PlatformRole.moderator) => const [
    PlatformRole.user,
    PlatformRole.moderator,
  ],
  _ => const [],
};

class _RoleBadge extends StatelessWidget {
  const _RoleBadge(this.role);

  final String role;

  @override
  Widget build(BuildContext context) => Tag(
    platformRoleLabel(role),
    color: switch (role) {
      'moderator' => context.c.info,
      'admin' => context.c.accent,
      'super_admin' => context.c.warning,
      _ => null,
    },
  );
}

class _ActiveBadge extends StatelessWidget {
  const _ActiveBadge(this.active);

  final bool active;

  @override
  Widget build(BuildContext context) =>
      Tag(active ? t('Active') : t('Suspended'), color: active ? context.c.success : context.c.danger);
}

class AdminUsers extends StatefulWidget {
  const AdminUsers({super.key, required this.plans});

  final List<AdminPlan> plans;

  @override
  State<AdminUsers> createState() => _AdminUsersState();
}

class _AdminUsersState extends State<AdminUsers> {
  List<AdminUser> _users = const [];
  bool _loading = true, _error = false;
  String _search = '', _plan = 'all', _status = 'all';
  int _request = 0;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final request = ++_request;
    var failed = false;
    List<AdminUser>? users;
    try {
      users = (await context.api.adminListUsers(
        limit: 200,
        email: _search,
        plan: _plan == 'all' ? null : _plan,
        isActive: _status == 'all' ? null : _status == 'active',
      )).users;
    } catch (_) {
      failed = true;
    }
    // Filters changed while this one loaded.
    if (!mounted || request != _request) return;
    setState(() {
      _loading = false;
      _error = failed;
      _users = users ?? _users;
    });
  }

  void _filter(VoidCallback change) {
    setState(() {
      change();
      _loading = true;
    });
    unawaited(_load());
  }

  void _open(AdminUser u) => unawaited(
    showDialog<void>(
      context: context,
      builder: (_) => UserDetailDialog(user: u, plans: widget.plans, onChanged: _load),
    ),
  );

  @override
  Widget build(BuildContext context) => Gap(
    children: [
      SearchField(hint: t('Search by email...'), onChanged: (v) => _filter(() => _search = v)),
      Row(
        spacing: 8,
        children: [
          Expanded(
            child: SelectField(
              label: t('Plan'),
              value: _plan,
              options: [('all', t('All Plans')), for (final p in widget.plans) (p.planTier, capitalized(p.planTier))],
              onChanged: (v) => _filter(() => _plan = v),
            ),
          ),
          Expanded(
            child: SelectField(
              label: t('Status'),
              value: _status,
              options: [('all', t('All')), ('active', t('Active')), ('suspended', t('Suspended'))],
              onChanged: (v) => _filter(() => _status = v),
            ),
          ),
        ],
      ),
      PageState(
        loading: _loading,
        error: _error,
        onRetry: () => _filter(() {}),
        isEmpty: _users.isEmpty,
        empty: EmptyState(title: t('No users found')),
        builder: (_) => Gap(
          gap: 10,
          children: [
            for (final u in _users)
              Panel(
                padding: const EdgeInsets.all(14),
                onTap: () => _open(u),
                child: Gap(
                  gap: 6,
                  children: [
                    Strong(u.displayName.isEmpty ? u.email.split('@').first : u.displayName, maxLines: 1),
                    Muted(u.email, size: 12),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [PlanBadge(u.plan), _RoleBadge(u.platformRole), _ActiveBadge(u.isActive)],
                    ),
                    Muted(
                      '${t('Extra pool')}: ${formatGB(u.extraQuotaBytes)} · ${t('Joined')}: ${formatDate(u.createdAt)}',
                      size: 11,
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    ],
  );
}

/// Stats on top, one audited reason shared by every action, and each action
/// applies on its own button.
class UserDetailDialog extends StatefulWidget {
  const UserDetailDialog({super.key, required this.user, required this.plans, required this.onChanged});

  final AdminUser user;
  final List<AdminPlan> plans;
  final Future<void> Function() onChanged;

  @override
  State<UserDetailDialog> createState() => _UserDetailDialogState();
}

class _UserDetailDialogState extends State<UserDetailDialog> with AuditedActions {
  final _quota = TextEditingController();
  late AdminUser _user = widget.user;
  List<AdminStreamPass> _passes = const [];
  late String _plan = _user.plan;
  late String _role = _user.platformRole;
  late String? _passTier = widget.plans.where((p) => p.planTier != 'free').lastOrNull?.planTier;
  String _passLength = 'day';

  @override
  void initState() {
    super.initState();
    _quota.addListener(() => setState(() {}));
    unawaited(_loadDetail());
  }

  @override
  void dispose() {
    _quota.dispose();
    super.dispose();
  }

  Future<void> _loadDetail() async {
    try {
      final d = await context.api.adminGetUser(_user.id);
      if (!mounted) return;
      setState(() {
        _user = d.user;
        _plan = d.user.plan;
        _role = d.user.platformRole;
        _passes = d.passes;
      });
    } catch (e) {
      debugPrint('user detail: $e');
    }
  }

  @override
  Future<void> reload() async {
    _quota.clear();
    await Future.wait([_loadDetail(), widget.onChanged()]);
  }

  String _roleError(Object e) => switch (e) {
    ApiException(status: 403) => t('You are not permitted to make this change.'),
    ApiException(status: 409) => t('Cannot demote the last super-admin.'),
    ApiException(status: 400) => t('Invalid role.'),
    _ => errorText(e, t('Failed to change role.')),
  };

  @override
  Widget build(BuildContext context) {
    final api = context.api;
    final auth = context.auth;
    final u = _user;
    final gb = int.tryParse(_quota.text) ?? 0;
    final planQuota = widget.plans.where((p) => p.planTier == u.plan).firstOrNull?.dataTransferQuotaGb;
    final roles = u.id == auth.profile?.id
        ? const <PlatformRole>[]
        : assignableRoles(auth.role, PlatformRole.parse(u.platformRole));
    return AppDialog(
      title: u.displayName.isEmpty ? u.email : u.displayName,
      child: Gap(
        gap: 16,
        children: [
          Muted(u.email),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [PlanBadge(u.plan), _ActiveBadge(u.isActive), _RoleBadge(u.platformRole)],
          ),
          Column(
            children: [
              KeyValue(t('Plan quota'), planQuota == null ? '—' : '${planQuota.round()} GB'),
              KeyValue(t('Extra pool'), formatGB(u.extraQuotaBytes)),
              KeyValue(t('Last login'), formatDate(u.lastLoginAt)),
              KeyValue(t('Joined'), formatDate(u.createdAt)),
            ],
          ),
          ...reasonFields(),
          Gap(
            gap: 10,
            children: [
              Strong(t('Change Plan')),
              SelectField(
                value: _plan,
                options: [
                  for (final p in widget.plans)
                    (p.planTier, '${capitalized(p.planTier)} (${p.dataTransferQuotaGb.round()} GB)'),
                ],
                onChanged: (v) => setState(() => _plan = v),
              ),
              actionButton(
                t('Update Plan'),
                () => run(() => api.adminUpdateUserPlan(u.id, _plan, reason.text), t('Plan updated.')),
                enabled: _plan != u.plan,
              ),
            ],
          ),
          Gap(
            gap: 10,
            children: [
              Strong(t('Grant Extra Quota (GB)')),
              Field(controller: _quota, hint: t('Amount in GB'), number: true),
              actionButton(
                t('Grant Quota'),
                () => run(() => api.adminGrantUserQuota(u.id, gb: gb, reason: reason.text), t('Quota granted.')),
                enabled: gb > 0,
              ),
            ],
          ),
          passForm(
            tiers: [for (final p in widget.plans) p.planTier],
            tier: _passTier,
            length: _passLength,
            onTier: (v) => setState(() => _passTier = v),
            onLength: (v) => setState(() => _passLength = v),
            onGrant: () => run(
              () => api.adminGrantStreamPass(u.id, tier: _passTier!, length: _passLength, reason: reason.text),
              t('Pass granted.'),
            ),
          ),
          passList([
            for (final p in _passes)
              (
                id: p.id,
                passType: p.passType,
                startsAt: p.startsAt,
                endsAt: p.endsAt,
                revokedAt: p.revokedAt,
                granted: p.orderId == null,
              ),
          ], (passId) => api.adminRevokeStreamPass(u.id, passId, reason.text)),
          if (roles.isNotEmpty)
            Gap(
              gap: 10,
              children: [
                Strong(t('Platform Role')),
                SelectField(
                  value: _role,
                  options: [for (final r in roles) (r.id, platformRoleLabel(r.id))],
                  onChanged: (v) => setState(() => _role = v),
                ),
                actionButton(
                  t('Update Role'),
                  () => run(
                    () => api.adminChangeUserRole(u.id, _role, reason.text),
                    t('Role updated.'),
                    describe: _roleError,
                  ),
                  enabled: _role != u.platformRole,
                ),
              ],
            ),
        ],
      ),
    );
  }
}
