import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../components/ui/widgets.dart';
import '../../../contexts/notify.dart';
import '../../../contexts/scope.dart';
import '../../../i18n.dart';
import '../../../theme/palette.dart';
import '../../../types/invite_link.dart';
import '../../../utils/api.dart';

typedef UserHit = ({String id, String username, String displayName});

class AddMemberDialog extends StatefulWidget {
  const AddMemberDialog({super.key, required this.projectId, required this.onAdded});

  final String projectId;
  final VoidCallback onAdded;

  @override
  State<AddMemberDialog> createState() => _AddMemberDialogState();
}

class _AddMemberDialogState extends State<AddMemberDialog> {
  static const _debounceDelay = Duration(milliseconds: 250);

  final _username = TextEditingController();
  bool _byEmail = true;
  String _email = '', _role = 'viewer';
  List<UserHit> _hits = const [];
  UserHit? _picked;
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    _username.dispose();
    super.dispose();
  }

  /// Debounced username search; the server ignores queries under 2 characters.
  void _search(String text) {
    _debounce?.cancel();
    setState(() => _picked = null);
    final q = text.trim();
    if (q.length < 2) return setState(() => _hits = const []);
    _debounce = Timer(_debounceDelay, () async {
      List<UserHit> hits;
      try {
        hits = await context.api.searchUsersByUsername(widget.projectId, q);
      } catch (_) {
        hits = const [];
      }
      // A newer query (or closed dialog) makes this answer stale.
      if (mounted && _username.text.trim() == q) setState(() => _hits = hits);
    });
  }

  Future<void> _submit() async {
    final notify = context.notify;
    try {
      if (_byEmail) {
        await context.api.addProjectMemberByEmail(widget.projectId, email: _email.trim(), role: _role);
        notify.success(t('Invitation sent successfully.'));
      } else {
        await context.api.addProjectMember(widget.projectId, userId: _picked!.id, role: _role);
        notify.success(t('Member added successfully.'));
      }
      widget.onAdded();
      if (mounted) Navigator.pop(context);
    } on ApiException catch (e) {
      if (_byEmail && e.status == 429) {
        notify(t('Too many attempts. Please try again later.'), Severity.warning);
      } else {
        notify.error(_failed);
      }
    } catch (_) {
      notify.error(_failed);
    }
  }

  String get _failed => _byEmail
      ? t('Failed to send invitation.')
      : t('Failed to add member. They may already be in this project.');

  @override
  Widget build(BuildContext context) => AppDialog(
    title: t('Add Member'),
    actions: [
      const CancelButton(),
      BusyButton(
        label: _byEmail ? t('Send Invite') : t('Add'),
        onPressed: (_byEmail ? _email.trim().isEmpty : _picked == null) ? null : _submit,
      ),
    ],
    child: Gap(
      gap: 14,
      children: [
        Segments(
          expand: true,
          options: [(true, t('By email')), (false, t('By username'))],
          value: _byEmail,
          onChanged: (v) => setState(() => _byEmail = v),
        ),
        SelectField<String>(
          label: t('Role'),
          value: _role,
          options: [for (final r in roleOptions) (r, roleLabel(r))],
          onChanged: (v) => setState(() => _role = v),
        ),
        if (_byEmail)
          Field(
            key: const ValueKey('email'),
            label: t('Email address'),
            hint: 'user@example.com',
            initial: _email,
            keyboard: TextInputType.emailAddress,
            onChanged: (v) => setState(() => _email = v),
          )
        else ...[
          Field(
            key: const ValueKey('username'),
            controller: _username,
            label: t('Username'),
            hint: 'username',
            onChanged: _search,
          ),
          if (_picked == null && _hits.isEmpty)
            Muted(
              _username.text.trim().length < 2 ? t('Type at least 2 characters') : t('No users with that username'),
              size: 12,
            ),
          for (final h in _picked == null ? _hits : [_picked!])
            ListTile(
              dense: true,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
              selected: h == _picked,
              selectedTileColor: context.c.accentDim,
              title: Text('@${h.username}'),
              subtitle: h.displayName.isEmpty ? null : Text(h.displayName),
              trailing: h == _picked ? const Icon(Icons.check, size: 18) : null,
              onTap: () => setState(() => _picked = h),
            ),
        ],
      ],
    ),
  );
}
