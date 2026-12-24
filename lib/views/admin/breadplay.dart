import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../components/ui/page_state.dart';
import '../../components/ui/widgets.dart';
import '../../contexts/scope.dart';
import '../../i18n.dart';
import '../../theme/palette.dart';
import '../../types/admin.dart';
import '../../utils/format.dart';
import '../billing/pricing.dart' show plainNumber;
import 'admin_common.dart';

String _hours(num h) => '${h.toStringAsFixed(1)} h';

/// End of the chosen day in Vietnam time, as RFC3339.
String endOfDayVN(String date) => '${date}T23:59:59+07:00';

class AdminBreadPlay extends StatefulWidget {
  const AdminBreadPlay({super.key});

  @override
  State<AdminBreadPlay> createState() => _AdminBreadPlayState();
}

class _AdminBreadPlayState extends State<AdminBreadPlay> {
  List<AdminBreadPlayPlan> _plans = const [];
  List<AdminBreadPlayRow> _rows = const [];
  int _total = 0;
  bool _loading = true, _error = false;
  String _search = '', _plan = 'all';
  int _request = 0;

  @override
  void initState() {
    super.initState();
    unawaited(_loadPlans());
    unawaited(_load());
  }

  Future<void> _loadPlans() async {
    final notify = context.notify;
    try {
      final plans = await context.api.adminListBreadPlayPlans();
      if (mounted) setState(() => _plans = plans);
    } catch (_) {
      notify.error(t('Failed to load BreadPlay plans.'));
    }
  }

  Future<void> _load() async {
    final request = ++_request;
    var failed = false;
    ({List<AdminBreadPlayRow> users, int total})? page;
    try {
      page = await context.api.adminListBreadPlayUsers(limit: 200, email: _search, plan: _plan == 'all' ? null : _plan);
    } catch (_) {
      failed = true;
    }
    if (!mounted || request != _request) return;
    setState(() {
      _loading = false;
      _error = failed;
      _rows = page?.users ?? _rows;
      _total = page?.total ?? _total;
    });
  }

  void _filter(VoidCallback change) {
    setState(() {
      change();
      _loading = true;
    });
    unawaited(_load());
  }

  void _open(AdminBreadPlayRow row) => unawaited(
    showDialog<void>(
      context: context,
      builder: (_) => BreadPlayUserDialog(row: row, plans: _plans, onChanged: _load),
    ),
  );

  @override
  Widget build(BuildContext context) => Gap(
    children: [
      SearchField(hint: t('Search by email...'), onChanged: (v) => _filter(() => _search = v)),
      SelectField(
        label: t('BreadPlay plan'),
        value: _plan,
        options: [('all', t('All Plans')), for (final p in _plans) (p.tier, capitalized(p.tier))],
        onChanged: (v) => _filter(() => _plan = v),
      ),
      PageState(
        loading: _loading,
        error: _error,
        onRetry: () => _filter(() {}),
        isEmpty: _rows.isEmpty,
        empty: EmptyState(title: t('No users match these filters.')),
        builder: (_) => Gap(
          gap: 10,
          children: [
            Muted(t('{total} users', {'total': _total}), size: 11),
            for (final r in _rows) _row(r),
          ],
        ),
      ),
    ],
  );

  Widget _row(AdminBreadPlayRow r) {
    final paid = r.plan != 'free';
    return Panel(
      padding: const EdgeInsets.all(14),
      onTap: () => _open(r),
      child: Gap(
        gap: 6,
        children: [
          Row(
            spacing: 8,
            children: [
              Expanded(child: Strong(r.displayName.isEmpty ? r.email.split('@').first : r.displayName, maxLines: 1)),
              PlanBadge(r.plan),
            ],
          ),
          Muted(r.email, size: 12),
          Muted(
            '${t('Expires')}: ${paid ? formatDate(r.planExpiresAt) : '—'}'
            ' · ${t('Extra hours')}: ${_hours(r.extraSeconds / 3600)}',
            size: 11,
          ),
          if (paid && !r.autoRenew) Muted(t('renewal off'), size: 11, color: context.c.warning),
          if (r.passType != null && r.passEndsAt != null)
            Muted(
              '${t('Active pass')}: ${adminPassLabel(r.passType!)} · ${t('until {0}', {'0': formatDateTime(r.passEndsAt!)})}',
              size: 11,
            ),
        ],
      ),
    );
  }
}

class BreadPlayUserDialog extends StatefulWidget {
  const BreadPlayUserDialog({super.key, required this.row, required this.plans, required this.onChanged});

  final AdminBreadPlayRow row;
  final List<AdminBreadPlayPlan> plans;
  final Future<void> Function() onChanged;

  @override
  State<BreadPlayUserDialog> createState() => _BreadPlayUserDialogState();
}

class _BreadPlayUserDialogState extends State<BreadPlayUserDialog> with AuditedActions {
  final _hoursField = TextEditingController();
  AdminBreadPlayUser? _user;
  bool _failed = false;
  String _plan = 'free';

  /// yyyy-MM-dd, or empty for no expiry.
  String _expiry = '';
  late String? _passTier = widget.plans.where((p) => p.tier != 'free').lastOrNull?.tier;
  String _passLength = 'day';

  static String _day(String? iso) => iso == null || iso.length < 10 ? '' : iso.substring(0, 10);

  @override
  void initState() {
    super.initState();
    _hoursField.addListener(() => setState(() {}));
    unawaited(_loadUser());
  }

  @override
  void dispose() {
    _hoursField.dispose();
    super.dispose();
  }

  Future<void> _loadUser() async {
    try {
      final u = await context.api.adminGetBreadPlayUser(widget.row.userId);
      if (!mounted) return;
      setState(() {
        _user = u;
        _plan = u.plan;
        _expiry = _day(u.planExpiresAt);
        _failed = false;
      });
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  Future<void> reload() async {
    _hoursField.clear();
    await Future.wait([_loadUser(), widget.onChanged()]);
  }

  Future<void> _pickExpiry() async {
    final now = DateTime.now();
    final current = DateTime.tryParse(_expiry) ?? now;
    final picked = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: current.isBefore(now) ? current : now,
      lastDate: DateTime(now.year + 10),
    );
    if (picked != null && mounted) setState(() => _expiry = picked.toIso8601String().substring(0, 10));
  }

  @override
  Widget build(BuildContext context) {
    final u = _user;
    return AppDialog(
      title: widget.row.displayName.isEmpty ? widget.row.email : widget.row.displayName,
      child: Gap(
        gap: 16,
        children: [
          Muted(widget.row.email),
          if (_failed)
            InlineAlert(t("Could not load this account's BreadPlay billing."), color: context.c.danger)
          else if (u == null)
            const CenteredSpinner(),
          if (u != null) ..._account(u),
        ],
      ),
    );
  }

  List<Widget> _account(AdminBreadPlayUser u) {
    final api = context.api;
    final hours = int.tryParse(_hoursField.text) ?? 0;
    return [
      Wrap(
        spacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          PlanBadge(u.plan),
          if (u.plan != 'free' && u.planExpiresAt != null)
            Muted(
              '${t('until {0}', {'0': formatDate(u.planExpiresAt)})}${u.autoRenew ? '' : ' · ${t('renewal off')}'}',
              size: 12,
            ),
        ],
      ),
      Column(
        children: [
          KeyValue(t('Used'), _hours(u.hoursUsed)),
          KeyValue(t('Left'), _hours(u.hoursAvailable)),
          KeyValue(t('Extra pool'), _hours(u.extraHours)),
          KeyValue(t('Channels'), '${u.maxChannels}'),
        ],
      ),
      Muted(t('Period from {0}', {'0': formatDate(u.periodStart)}), size: 11),
      ...reasonFields(),
      Gap(
        gap: 10,
        children: [
          Strong(t('Change Plan')),
          SelectField(
            value: _plan,
            options: [
              for (final p in widget.plans)
                (p.tier, '${capitalized(p.tier)} (${plainNumber(p.hoursMonth)} h, ${p.maxChannels} ch)'),
            ],
            onChanged: (v) => setState(() => _plan = v),
          ),
          if (_plan != 'free')
            OutlinedButton.icon(
              onPressed: _pickExpiry,
              onLongPress: () => setState(() => _expiry = ''),
              icon: const Icon(Icons.event, size: 18),
              label: Text('${t('Expires')}: ${_expiry.isEmpty ? '—' : _expiry}'),
            ),
          actionButton(
            t('Update Plan'),
            () => run(
              () => api.adminUpdateBreadPlayPlan(
                u.userId,
                plan: _plan,
                expiresAt: _plan != 'free' && _expiry.isNotEmpty ? endOfDayVN(_expiry) : null,
                reason: reason.text,
              ),
              t('BreadPlay plan updated.'),
            ),
            enabled: _plan != u.plan || _expiry != _day(u.planExpiresAt),
          ),
        ],
      ),
      Gap(
        gap: 10,
        children: [
          Strong(t('Grant Extra Hours')),
          Field(controller: _hoursField, hint: t('Hours'), number: true),
          actionButton(
            t('Grant Hours'),
            () => run(
              () => api.adminGrantBreadPlayHours(u.userId, hours: hours, reason: reason.text),
              t('Hours granted.'),
            ),
            enabled: hours > 0,
          ),
        ],
      ),
      passForm(
        tiers: [for (final p in widget.plans) p.tier],
        tier: _passTier,
        length: _passLength,
        onTier: (v) => setState(() => _passTier = v),
        onLength: (v) => setState(() => _passLength = v),
        onGrant: () => run(
          () => api.adminGrantBreadPlayPass(u.userId, tier: _passTier!, length: _passLength, reason: reason.text),
          t('Pass granted.'),
        ),
      ),
      passList([
        for (final p in u.passes)
          (
            id: p.id,
            passType: p.passType,
            startsAt: p.startsAt,
            endsAt: p.endsAt,
            revokedAt: p.revokedAt,
            granted: p.granted,
          ),
      ], (passId) => api.adminRevokeBreadPlayPass(u.userId, passId, reason.text)),
    ];
  }
}
