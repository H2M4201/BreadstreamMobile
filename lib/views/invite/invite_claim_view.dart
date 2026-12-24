import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../components/ui/widgets.dart';
import '../../contexts/scope.dart';
import '../../i18n.dart';
import '../../theme/palette.dart';
import '../../types/invite_link.dart';

/// Token inside a shared invite link (`https://host/#/invite/<token>`), or null
/// when the text holds none.
String? inviteTokenFrom(String text) {
  final m = RegExp(r'/invite/([^/?#\s]+)').firstMatch(text);
  return m == null ? null : Uri.decodeComponent(m[1]!);
}

/// Reached only while signed in: the sign-in gate sits above every route.
class InviteClaimView extends StatefulWidget {
  const InviteClaimView({super.key, required this.token});

  final String token;

  @override
  State<InviteClaimView> createState() => _InviteClaimViewState();
}

class _InviteClaimViewState extends State<InviteClaimView> {
  InvitePreview? _preview;
  String? _error;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    try {
      final p = await context.api.previewInvite(widget.token);
      if (mounted) setState(() => _preview = p);
    } catch (_) {
      if (mounted) setState(() => _error = t('This invitation link is invalid or has expired.'));
    }
  }

  Future<void> _accept() async {
    try {
      await context.api.acceptInvite(widget.token);
      if (mounted) context.go('/projects');
    } catch (_) {
      if (mounted) setState(() => _error = t('Failed to accept the invitation. Please try again.'));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: context.c.bg,
    body: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 470), child: _content(context)),
        ),
      ),
    ),
  );

  Widget _content(BuildContext context) {
    final c = context.c;
    final p = _preview;
    if (p == null && _error == null) return const Center(child: Spinner(size: 36));
    if (p == null) {
      return Panel(
        child: Gap(
          children: [
            Strong(t('Invalid Invitation'), color: c.danger),
            Muted(_error!, size: 14),
            FilledButton(onPressed: () => context.go('/'), child: Text(t('Go to Home'))),
          ],
        ),
      );
    }
    if (p.alreadyMember) {
      return Panel(
        child: Gap(
          children: [
            Strong(t('Already a Member'), color: c.success),
            Text(t('You are already a member of {projectName}.', {'projectName': p.projectName})),
            FilledButton(
              onPressed: () => context.go('/projects/${p.projectId}'),
              child: Text(t('Open Project')),
            ),
          ],
        ),
      );
    }
    final args = {'projectName': p.projectName, 'role': roleLabel(p.role)};
    return Panel(
      child: Gap(
        children: [
          Strong(t('Join Project'), size: 18),
          Text(t('Join {projectName} as {role}?', args), style: const TextStyle(fontSize: 16)),
          Muted(t('You will have {role} access to this project.', args)),
          Row(
            spacing: 8,
            children: [
              Expanded(
                child: OutlinedButton(onPressed: () => context.go('/projects'), child: Text(t('Cancel'))),
              ),
              Expanded(child: BusyButton(label: t('Confirm'), onPressed: _accept)),
            ],
          ),
          if (_error != null) Muted(_error!, color: c.danger),
        ],
      ),
    );
  }
}
