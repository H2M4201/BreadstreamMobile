import 'package:material_ui/material_ui.dart';

import '../../../components/ui/widgets.dart';
import '../../../i18n.dart';
import '../../../theme/palette.dart';
import '../../../types/invite_link.dart';

/// Pops with the chosen member's user id.
class TransferOwnershipDialog extends StatefulWidget {
  const TransferOwnershipDialog({super.key, required this.projectName, required this.members});

  final String projectName;
  final List<ProjectMember> members;

  @override
  State<TransferOwnershipDialog> createState() => _TransferOwnershipDialogState();
}

class _TransferOwnershipDialogState extends State<TransferOwnershipDialog> {
  String? _selected;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return AppDialog(
      title: t('Transfer Ownership'),
      icon: Icon(Icons.warning, color: c.warning, size: 20),
      actions: [
        const CancelButton(),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: c.danger, foregroundColor: Colors.white),
          onPressed: _selected == null ? null : () => Navigator.pop(context, _selected),
          child: Text(t('Transfer Ownership')),
        ),
      ],
      child: Gap(
        children: [
          Text(t('Transfer ownership of "{projectName}"', {'projectName': widget.projectName})),
          Muted(
            t('Transferring ownership is irreversible. The new owner will have full control over this project.'),
            color: c.danger,
          ),
          Muted(t('Select a member to transfer ownership to:')),
          SelectField<String>(
            value: _selected,
            hint: t('Select a member'),
            options: [for (final m in widget.members) (m.userId, m.email)],
            onChanged: (v) => setState(() => _selected = v),
          ),
        ],
      ),
    );
  }
}
