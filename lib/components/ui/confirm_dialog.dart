import 'package:material_ui/material_ui.dart';

import '../../i18n.dart';
import '../../theme/palette.dart';
import 'widgets.dart';

enum ConfirmTone { info, warning, danger }

Future<bool> confirm(
  BuildContext context, {
  required String title,
  String? body,
  ConfirmTone tone = ConfirmTone.info,
  String? confirmLabel,
  String? cancelLabel,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: body == null ? null : Muted(body, size: 14),
        actions: [
          CancelButton(label: cancelLabel),
          _ConfirmButton(tone, confirmLabel, () => Navigator.pop(context, true)),
        ],
      ),
    ) ??
    false;

/// Null when dismissed.
Future<String?> prompt(
  BuildContext context, {
  required String title,
  String? body,
  ConfirmTone tone = ConfirmTone.info,
  String? confirmLabel,
  String defaultValue = '',
  String? placeholder,
}) {
  var value = defaultValue;
  return showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: SingleChildScrollView(
        child: Gap(
          children: [
            if (body != null) Muted(body, size: 14),
            Field(
              initial: defaultValue,
              hint: placeholder,
              autofocus: true,
              onChanged: (v) => value = v,
              onSubmitted: (v) => Navigator.pop(context, v),
            ),
          ],
        ),
      ),
      actions: [const CancelButton(), _ConfirmButton(tone, confirmLabel, () => Navigator.pop(context, value))],
    ),
  );
}

class _ConfirmButton extends StatelessWidget {
  const _ConfirmButton(this.tone, this.label, this.onPressed);

  final ConfirmTone tone;
  final String? label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => FilledButton(
    onPressed: onPressed,
    style: switch (tone) {
      ConfirmTone.info => null,
      ConfirmTone.warning => FilledButton.styleFrom(
        backgroundColor: context.c.warning,
        foregroundColor: Colors.black,
      ),
      ConfirmTone.danger => FilledButton.styleFrom(backgroundColor: context.c.danger, foregroundColor: Colors.white),
    },
    child: Text(label ?? (tone == ConfirmTone.danger ? t('Delete') : t('Confirm'))),
  );
}
