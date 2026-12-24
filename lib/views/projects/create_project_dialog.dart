import 'package:material_ui/material_ui.dart';

import '../../components/ui/widgets.dart';
import '../../contexts/scope.dart';
import '../../i18n.dart';
import '../../theme/palette.dart';
import '../../utils/api.dart';

class CreateProjectDialog extends StatefulWidget {
  const CreateProjectDialog({super.key, required this.onCreated});

  final VoidCallback onCreated;

  @override
  State<CreateProjectDialog> createState() => _CreateProjectDialogState();
}

class _CreateProjectDialogState extends State<CreateProjectDialog> {
  String _name = '';
  String? _error;
  bool _busy = false;

  Future<void> _create() async {
    if (_name.trim().isEmpty || _busy) return;
    setState(() {
      _error = null;
      _busy = true;
    });
    try {
      // BreadPlay channels are created in BreadPlay itself.
      await context.api.createProject(_name.trim());
      widget.onCreated();
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = e is! ApiException
            ? t('Failed to create project. Please try again.')
            : e.status == 402
            ? t("You've reached the project limit for your plan. Upgrade to create more.")
            : e.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) => AppDialog(
    title: t('New Project'),
    actions: [
      const CancelButton(),
      BusyButton(label: t('Create'), busy: _busy, onPressed: _name.trim().isEmpty ? null : _create),
    ],
    child: Gap(
      children: [
        Field(
          label: t('Project name'),
          hint: t('e.g. Live April 19'),
          autofocus: true,
          onChanged: (v) => setState(() => _name = v),
          onSubmitted: (_) => _create(),
        ),
        if (_error != null) InlineAlert(_error!, color: context.c.danger),
      ],
    ),
  );
}
