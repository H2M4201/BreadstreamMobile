import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../components/stat_card.dart';
import '../../components/ui/confirm_dialog.dart';
import '../../components/ui/page_state.dart';
import '../../components/ui/widgets.dart';
import '../../contexts/scope.dart';
import '../../i18n.dart';
import '../../theme/palette.dart';
import '../../types/admin.dart';
import '../../utils/format.dart';
import 'add_dataplane_dialog.dart';
import 'admin_common.dart';

class _OnlineBadge extends StatelessWidget {
  const _OnlineBadge({required this.online, required this.enabled});

  final bool online, enabled;

  @override
  Widget build(BuildContext context) => !enabled
      ? Tag(t('Disabled'))
      : Tag(online ? t('Online') : t('Offline'), color: online ? context.c.success : context.c.danger);
}

class AdminDataplanes extends StatefulWidget {
  const AdminDataplanes({super.key});

  @override
  State<AdminDataplanes> createState() => _AdminDataplanesState();
}

class _AdminDataplanesState extends State<AdminDataplanes> {
  List<AdminDataPlane> _planes = const [];
  bool _loading = true, _error = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    var failed = false;
    try {
      _planes = await context.api.adminListDataplanes();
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

  Future<void> _show(Widget dialog) => showDialog<void>(context: context, builder: (_) => dialog);

  Future<void> _remove(AdminDataPlane dp) async {
    final notify = context.notify;
    final reason = await prompt(
      context,
      title: t('Remove Data Plane'),
      body: dp.isOnline
          ? t(
              'This data plane is currently online. Removing it will disrupt any active streams. Permanently remove {0}? This cannot be undone.',
              {'0': dp.name},
            )
          : t('Permanently remove {0}? This cannot be undone.', {'0': dp.name}),
      tone: ConfirmTone.danger,
      confirmLabel: t('Remove'),
      placeholder: t('Reason (required)'),
    );
    if (reason == null || !mounted) return;
    if (reason.trim().isEmpty) return notify.error(t('A reason is required to remove a data plane.'));
    try {
      await context.api.adminDeleteDataplane(dp.id, reason.trim());
      if (mounted) await _load();
    } catch (_) {
      notify.error(t('Failed to delete dataplane.'));
    }
  }

  Future<void> _reEnroll(AdminDataPlane dp) async {
    final ok = await confirm(
      context,
      title: t('Re-enroll {0}?', {'0': dp.name}),
      body: t(
        'This will invalidate the existing enrollment token and issue a new one. The data plane must be restarted with the new URL.',
      ),
      tone: ConfirmTone.warning,
      confirmLabel: t('Re-enroll'),
    );
    if (!ok || !mounted) return;
    final notify = context.notify;
    try {
      final result = await context.api.adminIssueDataplaneEnrollToken(dp.id);
      if (!mounted) return;
      await _show(
        AppDialog(
          title: t('New Enrollment URL'),
          child: EnrollmentDetails(
            result: result,
            notice: t('Save this URL - it will not be shown again!'),
            noticeColor: context.c.warning,
          ),
        ),
      );
    } catch (_) {
      notify.error(t('Failed to create enroll token.'));
    }
  }

  @override
  Widget build(BuildContext context) => Gap(
    gap: 14,
    children: [
      AdminHeader(
        t('Data Planes'),
        actions: [
          FilledButton(
            onPressed: () => _show(AddDataplaneDialog(onCreated: _load)),
            child: Text(t('Add Data Plane')),
          ),
          OutlinedButton(
            onPressed: () => _show(_ProvisionDialog(onDone: _load)),
            child: Text(t('Provision server')),
          ),
        ],
      ),
      PageState(
        loading: _loading,
        error: _error,
        onRetry: () {
          setState(() => _loading = true);
          unawaited(_load());
        },
        isEmpty: _planes.isEmpty,
        empty: EmptyState(title: t('No dataplanes found')),
        builder: (_) => Gap(gap: 10, children: [for (final dp in _planes) _card(dp)]),
      ),
    ],
  );

  Widget _card(AdminDataPlane dp) {
    final c = context.c;
    final target = {'0': dp.upgradeTarget};
    return Panel(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 14),
      onTap: () => _show(_MonitorDialog(id: dp.id, name: dp.name)),
      child: Gap(
        gap: 8,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [Strong(dp.name, maxLines: 1), Muted(shortId(dp.id), size: 11)],
                ),
              ),
              PopupMenuButton<VoidCallback>(
                tooltip: t('Actions for {0}', {'0': dp.name}),
                onSelected: (action) => action(),
                itemBuilder: (_) => [
                  PopupMenuItem(value: () => _reEnroll(dp), child: Text(t('Re-enroll (new token)'))),
                  PopupMenuItem(
                    value: () => _show(_LimitsDialog(plane: dp, onSaved: _load)),
                    child: Text(t('Set limits')),
                  ),
                  PopupMenuItem(
                    value: () => _remove(dp),
                    child: Text(t('Remove'), style: TextStyle(color: c.danger)),
                  ),
                ],
              ),
            ],
          ),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _OnlineBadge(online: dp.isOnline, enabled: dp.isEnabled),
              if (dp.isFull) Tag(t('Full'), color: c.warning),
              if (dp.autoCreated) Tag(t('Auto'), color: c.info),
              if (dp.provisionState.isNotEmpty) Muted(dp.provisionState, size: 11),
              Muted('${t('Version')} ${dp.version.isEmpty ? '—' : dp.version}', size: 11),
            ],
          ),
          if (dp.upgradeState == 'pending')
            Muted(t('Waiting to upgrade to {0}', target), size: 12, color: c.warning)
          else if (dp.upgradeState == 'upgrading')
            Muted(t('Upgrading to {0}', target), size: 12, color: c.info)
          else if (dp.upgradeState == 'failed')
            Muted(t('Upgrade to {0} failed', target), size: 12, color: c.danger),
          Wrap(
            spacing: 14,
            runSpacing: 4,
            children: [
              for (final (label, value) in [
                (t('Streams'), '${dp.currentStreams}'),
                (t('CPU'), '${dp.cpuPercent.toStringAsFixed(1)}%'),
                (t('Mem %'), '${dp.memPercent.toStringAsFixed(1)}%'),
                (t('Disk %'), '${dp.diskPercent.toStringAsFixed(1)}%'),
                (
                  t('Network'),
                  '${dp.netMbps.toStringAsFixed(0)}${dp.netLimitMbps > 0 ? ' / ${dp.netLimitMbps}' : ''} Mbps',
                ),
              ])
                Muted('$label: $value', size: 12),
            ],
          ),
        ],
      ),
    );
  }
}

class _MonitorDialog extends StatefulWidget {
  const _MonitorDialog({required this.id, required this.name});

  final String id, name;

  @override
  State<_MonitorDialog> createState() => _MonitorDialogState();
}

class _MonitorDialogState extends State<_MonitorDialog> {
  DataPlaneAnalysis? _analysis;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    try {
      final a = await context.api.adminGetDataplaneAnalysis(widget.id);
      if (mounted) setState(() => _analysis = a);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  static String _mbps(double kbps) => '${(kbps / 1000).toStringAsFixed(1)} Mbps';

  @override
  Widget build(BuildContext context) {
    final a = _analysis;
    return AppDialog(
      title: widget.name,
      child: _failed
          ? InlineAlert(t('Failed to load dataplane analysis.'), color: context.c.danger)
          : a == null
          ? const CenteredSpinner()
          : _content(a),
    );
  }

  Widget _content(DataPlaneAnalysis a) {
    final c = context.c;
    final streams = a.health.currentStreams, capacity = a.config.capacityMaxStreams;
    final usage = capacity > 0 ? min(1.0, streams / capacity) : 0.0;
    final ingress = a.sessions.fold(0.0, (n, s) => n + s.bitrateKbps);
    final egress = a.sessions.fold(0.0, (n, s) => s.destinations.fold(n, (m, d) => m + d.egressKbps));
    return Gap(
      gap: 14,
      children: [
        Row(
          spacing: 8,
          children: [
            _OnlineBadge(online: a.health.isOnline, enabled: a.config.isEnabled),
            Expanded(child: Muted(a.config.id, size: 11, maxLines: 1)),
          ],
        ),
        CardGrid(
          minWidth: 120,
          children: [
            StatCard(label: t('Active Streams'), value: '$streams'),
            StatCard(label: t('Capacity'), value: '$capacity'),
            StatCard(label: t('Ingress'), value: _mbps(ingress), color: c.info),
            StatCard(label: t('Egress'), value: _mbps(egress), color: c.warning),
          ],
        ),
        Strong(t('Capacity Usage')),
        LinearProgressIndicator(
          value: usage,
          minHeight: 8,
          borderRadius: BorderRadius.circular(4),
          backgroundColor: c.surfaceBorder,
          color: usage > 0.8
              ? c.danger
              : usage > 0.6
              ? c.warning
              : c.success,
        ),
        Muted('$streams / $capacity (${(usage * 100).round()}%)', size: 12),
        Strong(t('Active Sessions')),
        if (a.sessions.isEmpty) Muted(t('No active sessions')),
        for (final s in a.sessions)
          Panel(
            color: c.bg,
            padding: const EdgeInsets.all(10),
            child: Gap(
              gap: 4,
              children: [
                Strong(s.streamKey, size: 12, mono: true, maxLines: 1),
                Muted(
                  '${s.resolution.isEmpty ? '—' : s.resolution} · ${_mbps(s.bitrateKbps)}'
                  ' · ${t('Destinations')}: ${s.destinations.length}',
                  size: 12,
                ),
              ],
            ),
          ),
        if (a.health.lastHeartbeatAt != null)
          Muted('${t('Last heartbeat:')} ${formatDateTime(a.health.lastHeartbeatAt!)}', size: 11),
      ],
    );
  }
}

class _LimitsDialog extends StatefulWidget {
  const _LimitsDialog({required this.plane, required this.onSaved});

  final AdminDataPlane plane;
  final Future<void> Function() onSaved;

  @override
  State<_LimitsDialog> createState() => _LimitsDialogState();
}

class _LimitsDialogState extends State<_LimitsDialog> {
  late int _net = widget.plane.netLimitMbps;
  late int _transfer = widget.plane.monthlyTransferGb;

  Future<void> _save() async {
    final notify = context.notify;
    try {
      await context.api.adminSetDataplaneLimits(widget.plane.id, _net, _transfer);
      await widget.onSaved();
      if (mounted) Navigator.pop(context);
    } catch (e) {
      notify.error(errorText(e, t('Failed to save limits.')));
    }
  }

  @override
  Widget build(BuildContext context) => AppDialog(
    title: t('Limits'),
    actions: [
      const CancelButton(),
      BusyButton(label: t('Save'), onPressed: _save),
    ],
    child: Gap(
      gap: 14,
      children: [
        Field(
          label: t('Network limit (Mbps)'),
          helper: t('0 = no limit'),
          initial: '$_net',
          number: true,
          onChanged: (v) => _net = int.tryParse(v) ?? 0,
        ),
        Field(
          label: t('Monthly transfer (GB)'),
          helper: t('0 = no limit'),
          initial: '$_transfer',
          number: true,
          onChanged: (v) => _transfer = int.tryParse(v) ?? 0,
        ),
      ],
    ),
  );
}

class _ProvisionDialog extends StatefulWidget {
  const _ProvisionDialog({required this.onDone});

  final Future<void> Function() onDone;

  @override
  State<_ProvisionDialog> createState() => _ProvisionDialogState();
}

class _ProvisionDialogState extends State<_ProvisionDialog> {
  List<AutoscalePool>? _pools;
  Map<String, String> _names = const {};
  String? _region;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final api = context.api;
    var pools = const <AutoscalePool>[];
    try {
      final (list, regions) = await (api.adminListAutoscalePools(), api.adminListRegions()).wait;
      pools = list;
      _names = {for (final r in regions) r.id: r.label};
    } catch (e) {
      // Pools are optional; the dialog then has nothing to offer.
      debugPrint('pools: $e');
    }
    if (mounted) setState(() => _pools = pools);
  }

  Future<void> _provision() async {
    final notify = context.notify;
    try {
      await context.api.adminProvisionDataplane(_region!);
      notify.success(t('Provisioning started. The server appears here when it boots.'));
      if (mounted) Navigator.pop(context);
      await widget.onDone();
    } catch (e) {
      notify.error(errorText(e, t('Failed to provision a server.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final pools = _pools;
    return AppDialog(
      title: t('Provision server'),
      actions: [
        const CancelButton(),
        BusyButton(label: t('Provision'), onPressed: _region == null ? null : _provision),
      ],
      child: pools == null
          ? const CenteredSpinner()
          : pools.isEmpty
          ? Muted(t('No autoscale pools configured. Add one in the Autoscale tab.'))
          : SelectField(
              label: t('Region'),
              value: _region,
              options: [
                for (final p in pools)
                  (p.regionId, '${_names[p.regionId] ?? p.regionId} · ${p.provider} ${p.providerRegion}'),
              ],
              onChanged: (v) => setState(() => _region = v),
            ),
    );
  }
}
