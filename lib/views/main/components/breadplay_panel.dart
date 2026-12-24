import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../components/copy_field.dart';
import '../../../components/ui/confirm_dialog.dart';
import '../../../components/ui/widgets.dart';
import '../../../contexts/scope.dart';
import '../../../i18n.dart';
import '../../../theme/palette.dart';
import '../../../types/media.dart';
import '../../../types/project.dart';

class BreadPlayPanel extends StatefulWidget {
  const BreadPlayPanel({super.key, required this.project, required this.source});

  final Project project;

  /// The encoder connection panel, shared with the streaming studio.
  final Widget source;

  @override
  State<BreadPlayPanel> createState() => _BreadPlayPanelState();
}

class _BreadPlayPanelState extends State<BreadPlayPanel> {
  final _domain = TextEditingController();
  BreadPlayChannel? _channel;
  ({int? peakConcurrent, int? totalViewers})? _viewers;
  bool _loading = true, _saving = false;
  int _ttl = 21600;
  String _viewerLink = '', _rotatedKey = '';

  String get _id => widget.project.id;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void dispose() {
    _domain.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final notify = context.notify;
    try {
      final (channel, viewers) = await (context.api.getBreadPlay(_id), context.api.getBreadPlayViewers(_id)).wait;
      _channel = channel;
      _viewers = viewers;
    } catch (_) {
      notify.error(t('Failed to load BreadPlay settings'));
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _save(String accessMode, List<String> domains) async {
    final notify = context.notify;
    setState(() => _saving = true);
    try {
      final updated = await context.api.updateBreadPlay(_id, accessMode: accessMode, allowedDomains: domains);
      _channel = updated;
      _rotatedKey = '';
      _viewerLink = '';
    } catch (_) {
      notify.error(t('Failed to save access settings'));
    }
    if (mounted) setState(() => _saving = false);
  }

  Future<void> _addDomain() async {
    final value = _domain.text.trim();
    final channel = _channel;
    if (channel == null || value.isEmpty || _saving) return;
    if (!channel.allowedDomains.contains(value.toLowerCase())) {
      await _save(channel.accessMode, [...channel.allowedDomains, value]);
    }
    if (mounted) _domain.clear();
  }

  Future<void> _rotate() async {
    final ok = await confirm(
      context,
      title: t('Rotate the BreadPlay signing key?'),
      body: t('Every private viewer link signed with the old key stops working immediately.'),
      tone: ConfirmTone.warning,
      confirmLabel: t('Rotate key'),
    );
    if (!ok || !mounted) return;
    final notify = context.notify;
    try {
      final key = await context.api.rotateBreadPlayKey(_id);
      if (mounted) setState(() => _rotatedKey = key);
      notify.success(t('Signing key rotated'));
    } catch (_) {
      notify.error(t('Failed to rotate the signing key'));
    }
  }

  Future<void> _createViewerLink() async {
    final notify = context.notify;
    try {
      final link = await context.api.createBreadPlayViewerLink(_id, _ttl);
      if (mounted) setState(() => _viewerLink = link.url);
    } catch (_) {
      notify.error(t('Failed to create a viewer link'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final channel = _channel;
    final isAdmin = widget.project.role == 'owner' || widget.project.role == 'admin';
    final signingKey = _rotatedKey.isNotEmpty ? _rotatedKey : channel?.signingKey ?? '';
    return Gap(
      gap: 16,
      children: [
        Panel(
          child: Gap(children: [Strong(t('Encoder connection'), size: 15), widget.source]),
        ),
        Panel(
          child: Gap(
            gap: 14,
            children: [
              Strong(t('Audience access'), size: 15),
              if (_loading) const LinearProgressIndicator() else if (channel != null) ..._access(channel),
            ],
          ),
        ),
        if (isAdmin && signingKey.isNotEmpty)
          Panel(
            child: Gap(
              children: [
                Strong(t('Private signing key'), size: 15),
                Muted(t('Sign viewer tokens from your server, or use the dashboard link above.'), size: 12),
                CopyField(value: signingKey, showEye: true),
                BusyButton(
                  label: t('Rotate'),
                  variant: BusyVariant.outlined,
                  color: context.c.warning,
                  onPressed: _rotate,
                ),
              ],
            ),
          ),
      ],
    );
  }

  List<Widget> _access(BreadPlayChannel channel) => [
    SelectField<String>(
      label: t('Access mode'),
      value: channel.accessMode,
      options: [('public', t('Public')), ('domain', t('Embedded on listed domains'))],
      onChanged: _saving ? null : (v) => _save(v, channel.allowedDomains),
    ),
    if (channel.accessMode == 'domain') ...[
      Row(
        spacing: 8,
        children: [
          Expanded(
            child: Field(
              controller: _domain,
              label: t('Allowed domain'),
              hint: t('client.example.com'),
              keyboard: TextInputType.url,
              enabled: !_saving,
              onSubmitted: (_) => _addDomain(),
            ),
          ),
          ListenableBuilder(
            listenable: _domain,
            builder: (_, _) => OutlinedButton(
              onPressed: _saving || _domain.text.trim().isEmpty ? null : _addDomain,
              child: Text(t('Add')),
            ),
          ),
        ],
      ),
      if (channel.allowedDomains.isNotEmpty)
        Wrap(
          spacing: 6,
          runSpacing: 4,
          children: [
            for (final d in channel.allowedDomains)
              InputChip(
                label: Text(d),
                onDeleted: _saving
                    ? null
                    : () => _save(channel.accessMode, [
                        for (final x in channel.allowedDomains)
                          if (x != d) x,
                      ]),
              ),
          ],
        ),
    ],
    if (channel.accessMode != 'private') ...[
      CopyField(value: channel.playUrl, label: t('Share link')),
      CopyField(value: channel.embedCode, label: t('Embed code')),
    ] else ...[
      SelectField<int>(
        label: t('Link lifetime'),
        value: _ttl,
        options: [(21600, t('6 hours')), (86400, t('24 hours')), (604800, t('7 days'))],
        onChanged: (v) => setState(() => _ttl = v),
      ),
      BusyButton(label: t('Create viewer link'), onPressed: _createViewerLink),
    ],
    if (_viewerLink.isNotEmpty) CopyField(value: _viewerLink, label: t('Viewer link')),
    Gap(
      gap: 6,
      children: [
        Row(
          children: [
            Expanded(child: Muted(t('Hours streamed this month'), size: 12)),
            Muted('${channel.hoursUsed.toStringAsFixed(1)} / ${_plain(channel.hoursLimit)} h', size: 12),
          ],
        ),
        LinearProgressIndicator(
          value: channel.hoursLimit > 0 ? (channel.hoursUsed / channel.hoursLimit).clamp(0, 1) : 0,
          minHeight: 6,
          borderRadius: BorderRadius.circular(3),
        ),
      ],
    ),
    if (_viewers case (peakConcurrent: final int peak, totalViewers: final int total))
      Muted(t('Peak {0} concurrent · {1} viewers total', {'0': peak, '1': total}), size: 12),
  ];

  static String _plain(double v) => v == v.roundToDouble() ? '${v.round()}' : '$v';
}
