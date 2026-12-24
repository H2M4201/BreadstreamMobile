import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../components/copy_field.dart';
import '../../../components/ui/widgets.dart';
import '../../../contexts/notify.dart';
import '../../../contexts/scope.dart';
import '../../../i18n.dart';
import '../../../theme/palette.dart';
import '../../../types/invite_link.dart';
import '../../../utils/config.dart';
import '../../../utils/format.dart';

/// Same address the web app shares, so either app can claim it.
String inviteUrl(String token) => '$apiOrigin/#/invite/$token';

class InviteLinksDialog extends StatefulWidget {
  const InviteLinksDialog({super.key, required this.projectId});

  final String projectId;

  @override
  State<InviteLinksDialog> createState() => _InviteLinksDialogState();
}

class _InviteLinksDialogState extends State<InviteLinksDialog> {
  List<InviteLink> _links = const [];
  final _revoked = <String>{};
  bool _loading = true;
  String _role = 'viewer';
  String? _token;

  @override
  void initState() {
    super.initState();
    unawaited(_fetch());
  }

  Future<void> _fetch() async {
    try {
      final links = await context.api.listInviteLinks(widget.projectId);
      if (mounted) _links = links;
    } catch (_) {
      // Keeps the previous list.
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _create() async {
    final notify = context.notify;
    try {
      final token = await context.api.createInviteLink(widget.projectId, _role);
      notify.success(t('Invite link created.'));
      if (!mounted) return;
      setState(() => _token = token);
      await _fetch();
    } catch (_) {
      notify.error(t('Failed to create invite link.'));
    }
  }

  Future<void> _revoke(InviteLink link) async {
    final notify = context.notify;
    try {
      await context.api.revokeInviteLink(widget.projectId, link.id);
      if (mounted) setState(() => _revoked.add(link.id));
      notify(t('Invite link revoked.'), Severity.info);
    } catch (_) {
      notify.error(t('Failed to revoke invite link.'));
    }
  }

  (String, Color) _expiry(InviteLink link, {required bool revoked}) {
    final c = context.c;
    if (revoked) return (t('Revoked'), c.textMuted);
    final left = parseDate(link.expiresAt)?.difference(DateTime.now()) ?? Duration.zero;
    if (left.isNegative) return (t('Expired'), c.danger);
    final days = (left.inSeconds / Duration.secondsPerDay).ceil();
    return (t('{days} days left', {'days': days}), days <= 3 ? c.warning : c.success);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return AppDialog(
      title: t('Invite Links'),
      actions: [CancelButton(label: t('Close'))],
      child: Gap(
        gap: 14,
        children: [
          Muted(t('Create link with role:')),
          Row(
            spacing: 8,
            children: [
              Expanded(
                child: SelectField<String>(
                  value: _role,
                  options: [for (final r in roleOptions) (r, roleLabel(r))],
                  onChanged: (v) => setState(() => _role = v),
                ),
              ),
              BusyButton(label: t('Create'), onPressed: _create),
            ],
          ),
          if (_token != null)
            Panel(
              padding: const EdgeInsets.all(12),
              color: c.accentDim,
              child: CopyField(label: t('New invite link created'), value: inviteUrl(_token!)),
            ),
          Strong(t('Active links')),
          if (_loading)
            const CenteredSpinner(padding: 12)
          else if (_links.isEmpty)
            Muted(t('No invite links yet')),
          for (final link in _links) _row(link),
        ],
      ),
    );
  }

  // The list has no copy button: the server returns a link's token only once,
  // when it is created.
  Widget _row(InviteLink link) {
    final revoked = link.revokedAt != null || _revoked.contains(link.id);
    final (label, color) = _expiry(link, revoked: revoked);
    return Opacity(
      opacity: revoked ? 0.5 : 1,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Strong(roleLabel(link.role), size: 13),
                Muted('${t('Created')} ${formatDate(link.createdAt)}', size: 12),
              ],
            ),
          ),
          Muted(label, size: 12, color: color),
          if (revoked)
            const SizedBox(width: 48, height: 48)
          else
            IconButton(
              tooltip: t('Revoke'),
              onPressed: () => _revoke(link),
              icon: Icon(Icons.delete_outline, size: 20, color: context.c.textMuted),
            ),
        ],
      ),
    );
  }
}
