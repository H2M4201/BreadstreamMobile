import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../components/ui/confirm_dialog.dart';
import '../../components/ui/page_state.dart';
import '../../components/ui/widgets.dart';
import '../../contexts/scope.dart';
import '../../i18n.dart';
import '../../theme/palette.dart';
import '../../types/admin.dart';
import '../../utils/format.dart';
import 'admin_common.dart';

class AdminAutoscalePools extends StatefulWidget {
  const AdminAutoscalePools({super.key});

  @override
  State<AdminAutoscalePools> createState() => _AdminAutoscalePoolsState();
}

class _AdminAutoscalePoolsState extends State<AdminAutoscalePools> {
  List<AutoscalePool> _pools = const [];
  List<AdminRegion> _regions = const [];
  bool _loading = true, _error = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final api = context.api;
    var failed = false;
    try {
      final (pools, regions) = await (api.adminListAutoscalePools(), api.adminListRegions()).wait;
      _pools = pools;
      _regions = [
        for (final r in regions)
          if (r.id != reservedRegion) r,
      ];
    } catch (_) {
      failed = true;
    }
    if (mounted) {
      setState(() {
        _loading = false;
        _error = failed;
      });
    }
  }

  AdminRegion? _region(String id) => _regions.where((r) => r.id == id).firstOrNull;
  String _regionName(String id) => _region(id)?.label ?? id;

  /// A new pool can only use a region that exists and has no pool yet.
  List<AdminRegion> get _free => [
    for (final r in _regions)
      if (!_pools.any((p) => p.regionId == r.id)) r,
  ];

  void _edit([AutoscalePool? pool]) => unawaited(
    showDialog<void>(
      context: context,
      builder: (_) => _PoolDialog(pool: pool, regions: pool == null ? _free : _regions, onSaved: _load),
    ),
  );

  Future<void> _delete(AutoscalePool p) async {
    final ok = await confirm(
      context,
      title: t('Delete the pool for {0}?', {'0': _regionName(p.regionId)}),
      body: t('Servers already running in this region stay. No new servers will be created here.'),
      tone: ConfirmTone.danger,
      confirmLabel: t('Delete'),
    );
    if (!ok || !mounted) return;
    final notify = context.notify;
    try {
      await context.api.adminDeleteAutoscalePool(p.regionId);
      if (mounted) await _load();
    } catch (e) {
      notify.error(errorText(e, t('Failed to delete the pool.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Gap(
      gap: 14,
      children: [
        AdminHeader(
          t('Autoscale Pools'),
          actions: [FilledButton(onPressed: _free.isEmpty ? null : _edit, child: Text(t('Add Pool')))],
        ),
        PageState(
          loading: _loading,
          error: _error,
          onRetry: () {
            setState(() => _loading = true);
            unawaited(_load());
          },
          isEmpty: _pools.isEmpty,
          empty: EmptyState(
            title: t('No pools yet'),
            body: _regions.isEmpty ? t('Add a region under Regions first, then create its pool here.') : null,
          ),
          builder: (_) => Gap(
            gap: 10,
            children: [
              for (final p in _pools)
                Panel(
                  child: Gap(
                    gap: 6,
                    children: [
                      Row(
                        spacing: 8,
                        children: [
                          Expanded(child: Strong(_regionName(p.regionId), maxLines: 1)),
                          Tag(p.autoscaleEnabled ? t('On') : t('Off'), color: p.autoscaleEnabled ? c.success : null),
                        ],
                      ),
                      if (_region(p.regionId)?.isActive == false) Tag(t('Region inactive'), color: c.warning),
                      if (p.lastFailedAt != null)
                        Muted(
                          t('Last provisioning failed {0}', {'0': formatDateTime(p.lastFailedAt!)}),
                          size: 12,
                          color: c.danger,
                        ),
                      KeyValue(t('Provider'), '${p.provider} / ${p.providerRegion}'),
                      KeyValue(t('Plan'), p.plan),
                      KeyValue(t('Capacity'), '${p.capacityMaxStreams}'),
                      KeyValue(t('Network'), '${p.netLimitMbps} Mbps'),
                      KeyValue(t('Transfer (GB)'), '${p.monthlyTransferGb}'),
                      KeyValue(t('Max Auto'), '${p.maxAutoServers}'),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          TextButton(onPressed: () => _edit(p), child: Text(t('Edit'))),
                          TextButton(
                            onPressed: () => _delete(p),
                            style: TextButton.styleFrom(foregroundColor: c.danger),
                            child: Text(t('Delete')),
                          ),
                        ],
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
}

class _PoolDialog extends StatefulWidget {
  const _PoolDialog({required this.pool, required this.regions, required this.onSaved});

  /// Null creates a pool.
  final AutoscalePool? pool;
  final List<AdminRegion> regions;
  final Future<void> Function() onSaved;

  @override
  State<_PoolDialog> createState() => _PoolDialogState();
}

class _PoolDialogState extends State<_PoolDialog> {
  late String _regionId = widget.pool?.regionId ?? widget.regions.firstOrNull?.id ?? '';
  late String _provider = widget.pool?.provider ?? 'vultr';
  late String _providerRegion = widget.pool?.providerRegion ?? '';
  late String _plan = widget.pool?.plan ?? '';
  late String _image = widget.pool?.image ?? '';
  late int _capacity = widget.pool?.capacityMaxStreams ?? 20;
  late int _netLimit = widget.pool?.netLimitMbps ?? 500;
  late int _transfer = widget.pool?.monthlyTransferGb ?? 2000;
  late int _maxServers = widget.pool?.maxAutoServers ?? 2;
  late bool _enabled = widget.pool?.autoscaleEnabled ?? false;

  bool get _valid => [_regionId, _providerRegion, _plan, _image].every((v) => v.trim().isNotEmpty) && _maxServers >= 1;

  Future<void> _save() async {
    final notify = context.notify;
    try {
      await context.api.adminUpsertAutoscalePool(_regionId, {
        'region_id': _regionId,
        'provider': _provider,
        'provider_region': _providerRegion,
        'plan': _plan,
        'image': _image,
        'capacity_max_streams': _capacity,
        'net_limit_mbps': _netLimit,
        'monthly_transfer_gb': _transfer,
        'max_auto_servers': _maxServers,
        'autoscale_enabled': _enabled,
        'last_failed_at': widget.pool?.lastFailedAt,
      });
      await widget.onSaved();
      if (mounted) Navigator.pop(context);
    } catch (e) {
      notify.error(errorText(e, t('Failed to save the pool.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final creating = widget.pool == null;
    final vultr = _provider == 'vultr';
    final regions = <(String, String)>[
      for (final r in widget.regions)
        if (creating || r.id == _regionId) (r.id, '${r.label} (${r.id})${r.isActive ? '' : ' · ${t('inactive')}'}'),
    ];
    Widget text(String label, String value, String helper, void Function(String v) set) =>
        Field(label: '$label *', initial: value, helper: helper, onChanged: (v) => setState(() => set(v)));
    Widget number(String label, int value, void Function(int v) set, [String? helper]) => Field(
      label: label,
      initial: '$value',
      helper: helper,
      number: true,
      onChanged: (v) => setState(() => set(int.tryParse(v) ?? 0)),
    );
    return AppDialog(
      title: t('Autoscale Pool'),
      actions: [
        const CancelButton(),
        BusyButton(label: t('Save'), onPressed: _valid ? _save : null),
      ],
      child: Gap(
        gap: 14,
        children: [
          SelectField<String>(
            label: t('Region'),
            value: _regionId,
            options: regions.isEmpty ? [(_regionId, _regionId)] : regions,
            helper: creating ? t('Regions come from the Regions tab. Each region has at most one pool.') : null,
            onChanged: creating ? (v) => setState(() => _regionId = v) : null,
          ),
          SelectField(
            label: t('Provider'),
            value: _provider,
            options: const [('vultr', 'Vultr'), ('digitalocean', 'DigitalOcean')],
            onChanged: (v) => setState(() => _provider = v),
          ),
          text(
            t('Provider region'),
            _providerRegion,
            vultr ? t('Vultr region code, e.g. sgp') : t('DigitalOcean region slug, e.g. sgp1'),
            (v) => _providerRegion = v,
          ),
          text(t('Plan'), _plan, vultr ? t('e.g. vc2-1c-1gb') : t('e.g. s-1vcpu-1gb'), (v) => _plan = v),
          text(
            t('Image'),
            _image,
            vultr ? t('Vultr OS id, e.g. 1743') : t('Image slug, e.g. ubuntu-24-04-x64'),
            (v) => _image = v,
          ),
          number(t('Capacity (streams)'), _capacity, (v) => _capacity = v),
          number(t('Network limit (Mbps)'), _netLimit, (v) => _netLimit = v, t('0 = no limit')),
          number(t('Monthly transfer (GB)'), _transfer, (v) => _transfer = v, t('0 = no limit')),
          number(t('Max auto servers'), _maxServers, (v) => _maxServers = v),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(t('Autoscaling enabled')),
            value: _enabled,
            onChanged: (v) => setState(() => _enabled = v),
          ),
        ],
      ),
    );
  }
}
