import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../components/copy_field.dart';
import '../../components/ui/widgets.dart';
import '../../contexts/scope.dart';
import '../../i18n.dart';
import '../../theme/palette.dart';
import '../../types/admin.dart';
import '../../utils/format.dart';
import '../../utils/json.dart';
import 'admin_common.dart';

/// Enrollment credentials, returned by the server exactly once.
class EnrollmentDetails extends StatelessWidget {
  const EnrollmentDetails({
    super.key,
    required this.result,
    required this.notice,
    required this.noticeColor,
    this.fallbackCommand,
  });

  final Json result;
  final String notice;
  final Color noticeColor;

  /// Shown when the server sends no install command of its own.
  final String? fallbackCommand;

  @override
  Widget build(BuildContext context) {
    final command = result.strN('install_command') ?? fallbackCommand;
    return Gap(
      gap: 14,
      children: [
        InlineAlert(notice, color: noticeColor),
        CopyField(label: t('Enrollment URL'), value: result.str('enroll_url')),
        if (command != null) CopyField(label: t('Quick Start (Docker)'), value: command),
        Muted('${t('Expires:')} ${formatDateTime(result.str('expires_at'))}'),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(onPressed: () => Navigator.pop(context), child: Text(t('Done'))),
        ),
      ],
    );
  }
}

String dockerCommand(String enrollUrl, String name) => [
  'docker run -d',
  '-e DATAPLANE_ENROLL_URL=$enrollUrl',
  '-p 1935:1935',
  '-p 6000:6000/udp',
  '--name breadstream-dp-${name.toLowerCase().replaceAll(RegExp(r'\s+'), '-')}',
  'breadstream/dataplane:latest',
].join(' \\\n  ');

class AddDataplaneDialog extends StatefulWidget {
  const AddDataplaneDialog({super.key, required this.onCreated});

  final Future<void> Function() onCreated;

  @override
  State<AddDataplaneDialog> createState() => _AddDataplaneDialogState();
}

class _AddDataplaneDialogState extends State<AddDataplaneDialog> {
  List<AdminRegion> _regions = const [];
  String _name = '', _region = '', _hostname = '', _acmeEmail = '', _acmeProvider = '';
  final _ports = {
    'bind_rtmp_port': 1935,
    'bind_rtmps_port': 1936,
    'bind_srt_port': 6000,
    'bind_http_port': 80,
    'bind_https_port': 443,
  };
  int _capacity = 10;
  String? _error;
  Json? _result;

  @override
  void initState() {
    super.initState();
    unawaited(_loadRegions());
  }

  Future<void> _loadRegions() async {
    final notify = context.notify;
    try {
      final list = await context.api.adminListRegions();
      if (mounted) setState(() => _regions = [...list.where((r) => r.id != reservedRegion)]);
    } catch (_) {
      notify.error(t('Failed to load regions.'));
    }
  }

  String? _problem() {
    if (_name.isEmpty || _region.isEmpty || _hostname.isEmpty) {
      return t('Name, region, and public hostname are required');
    }
    if (_acmeEmail.isEmpty) return t('ACME email is required');
    if (_acmeProvider.isEmpty) return t('ACME provider is required');
    return null;
  }

  Future<void> _submit() async {
    final problem = _problem();
    setState(() => _error = problem);
    if (problem != null) return;
    try {
      final result = await context.api.adminCreateDataplane({
        'name': _name,
        'region': _region,
        'public_hostname': _hostname,
        ..._ports,
        'capacity_max_streams': _capacity,
        'acme_email': _acmeEmail,
        'acme_provider': _acmeProvider,
      });
      // Shown before the list reloads: these credentials are never sent again.
      if (mounted) setState(() => _result = result);
      unawaited(widget.onCreated());
    } catch (_) {
      if (mounted) setState(() => _error = t('Failed to create dataplane'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final result = _result;
    if (result != null) {
      return AppDialog(
        title: t('Data Plane Created!'),
        child: EnrollmentDetails(
          result: result,
          notice: t('Dataplane "{0}" has been created. Save the enrollment URL - it will not be shown again.', {
            '0': _name,
          }),
          noticeColor: context.c.success,
          fallbackCommand: dockerCommand(result.str('enroll_url'), _name),
        ),
      );
    }
    Expanded port(String key, String label) => Expanded(
      child: Field(
        label: label,
        initial: '${_ports[key]}',
        number: true,
        onChanged: (v) => _ports[key] = int.tryParse(v) ?? 0,
      ),
    );
    return AppDialog(
      title: t('Add Data Plane'),
      actions: [
        const CancelButton(),
        BusyButton(label: t('Create Data Plane'), onPressed: _submit),
      ],
      child: Gap(
        gap: 14,
        children: [
          if (_error != null) InlineAlert(_error!, color: context.c.danger),
          Field(label: t('Name'), onChanged: (v) => _name = v),
          SelectField(
            label: t('Region'),
            hint: t('Select region'),
            value: _region,
            options: [for (final r in _regions) (r.id, '${r.label} (${r.minPlanTier})')],
            onChanged: (v) => setState(() => _region = v),
          ),
          Field(
            label: t('Capacity (max streams)'),
            initial: '$_capacity',
            number: true,
            onChanged: (v) => _capacity = int.tryParse(v) ?? 0,
          ),
          Field(
            label: t('Public Hostname'),
            hint: t('e.g. live.example.com'),
            keyboard: TextInputType.url,
            onChanged: (v) => _hostname = v,
          ),
          Row(spacing: 8, children: [port('bind_rtmp_port', t('RTMP Port')), port('bind_rtmps_port', t('RTMPS Port'))]),
          port('bind_srt_port', t('SRT Port')).child,
          Row(spacing: 8, children: [port('bind_http_port', t('HTTP Port')), port('bind_https_port', t('HTTPS Port'))]),
          Field(
            label: t('ACME Email'),
            hint: t('admin@example.com'),
            keyboard: TextInputType.emailAddress,
            onChanged: (v) => _acmeEmail = v,
          ),
          SelectField(
            label: t('ACME Provider'),
            value: _acmeProvider,
            options: [('letsencrypt', "Let's Encrypt"), ('letsencrypt-staging', t("Let's Encrypt (Staging)"))],
            onChanged: (v) => setState(() => _acmeProvider = v),
          ),
        ],
      ),
    );
  }
}
