import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../contexts/scope.dart';
import '../i18n.dart';
import '../theme/palette.dart';
import '../types/invite_link.dart';
import '../views/invite/invite_claim_view.dart';
import 'ui/confirm_dialog.dart';
import 'ui/widgets.dart';

class PendingInvitationsBell extends StatefulWidget {
  const PendingInvitationsBell({super.key, this.onAccepted});

  /// Runs after an invitation is accepted, so a project list can reload.
  final VoidCallback? onAccepted;

  @override
  State<PendingInvitationsBell> createState() => _PendingInvitationsBellState();
}

class _PendingInvitationsBellState extends State<PendingInvitationsBell> {
  final _invitations = ValueNotifier<List<PendingInvitation>>(const []);

  @override
  void initState() {
    super.initState();
    unawaited(_fetch());
  }

  @override
  void dispose() {
    _invitations.dispose();
    super.dispose();
  }

  Future<void> _fetch() async {
    try {
      final list = await context.api.getMyInvitations();
      if (mounted) _invitations.value = list;
    } catch (_) {
      // The bell just shows nothing new.
    }
  }

  Future<void> _answer(PendingInvitation inv, {required bool accept}) async {
    final api = context.api;
    try {
      await (accept ? api.acceptMyInvitation(inv.projectId) : api.declineMyInvitation(inv.projectId));
      if (!mounted) return;
      _invitations.value = [
        for (final i in _invitations.value)
          if (i.projectId != inv.projectId) i,
      ];
      if (accept) widget.onAccepted?.call();
    } catch (_) {
      // The invitation stays listed and can be answered again.
    }
  }

  /// Links shared by a member point at the web app, so they can be pasted here.
  Future<void> _pasteLink(BuildContext sheet) async {
    Navigator.pop(sheet);
    final link = await prompt(
      context,
      title: t('Open an invite link'),
      confirmLabel: t('Open'),
      placeholder: 'https://…/#/invite/…',
    );
    if (link == null || link.isEmpty || !mounted) return;
    final token = inviteTokenFrom(link);
    if (token == null) return context.notify.error(t('This invitation link is invalid or has expired.'));
    context.go('/invite/${Uri.encodeComponent(token)}');
  }

  void _open() {
    unawaited(_fetch());
    unawaited(
      showModalBottomSheet<void>(
        context: context,
        useSafeArea: true,
        isScrollControlled: true,
        builder: (context) => ValueListenableBuilder(
          valueListenable: _invitations,
          builder: (context, invitations, _) => ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            children: [
              Strong(t('Invitations'), size: 16),
              const SizedBox(height: 12),
              if (invitations.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Muted(t('No pending invitations'), align: TextAlign.center),
                ),
              for (final inv in invitations)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Panel(
                    padding: const EdgeInsets.all(12),
                    child: Gap(
                      gap: 8,
                      children: [
                        Row(
                          children: [
                            Expanded(child: Strong(inv.projectName)),
                            Tag(roleLabel(inv.role), color: context.c.accent),
                          ],
                        ),
                        Muted(t('Invited by {email}', {'email': inv.invitedByEmail}), size: 12),
                        Row(
                          spacing: 8,
                          children: [
                            Expanded(
                              child: BusyButton(
                                label: t('Decline'),
                                icon: Icons.close,
                                variant: BusyVariant.outlined,
                                onPressed: () => _answer(inv, accept: false),
                              ),
                            ),
                            Expanded(
                              child: BusyButton(
                                label: t('Accept'),
                                icon: Icons.check,
                                onPressed: () => _answer(inv, accept: true),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              TextButton.icon(
                onPressed: () => _pasteLink(context),
                icon: const Icon(Icons.link, size: 18),
                label: Text(t('Open an invite link')),
              ),
              if (invitations.isNotEmpty)
                TextButton(
                  onPressed: () {
                    Navigator.pop(context);
                    context.go('/projects');
                  },
                  child: Text(t('View all projects')),
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: _invitations,
    builder: (context, invitations, _) => IconButton(
      tooltip: t('Invitations'),
      onPressed: _open,
      icon: Badge.count(
        count: invitations.length,
        isLabelVisible: invitations.isNotEmpty,
        backgroundColor: context.c.accent,
        textColor: context.c.accentText,
        child: Icon(Icons.notifications_none, size: 22, color: context.c.textMuted),
      ),
    ),
  );
}
