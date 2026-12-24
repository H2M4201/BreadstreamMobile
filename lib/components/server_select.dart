import 'package:material_ui/material_ui.dart';

import '../i18n.dart';
import '../theme/palette.dart';
import '../types/media.dart';
import 'ui/widgets.dart';

class ServerSelect extends StatelessWidget {
  const ServerSelect({
    super.key,
    required this.value,
    required this.onChanged,
    required this.servers,
    this.disabledServerIds = const [],
    this.disabledLabel,
    this.autoLabel,
  });

  final String value;
  final ValueChanged<String> onChanged;
  final List<DataPlane> servers;
  final List<String> disabledServerIds;
  final String? disabledLabel;

  /// When set, prepends an option with value '' shown with this label.
  final String? autoLabel;

  static String _label(DataPlane dp) => '${dp.name} (${dp.region})';

  Future<void> _open(BuildContext context) async {
    final c = context.c;
    Widget option(BuildContext context, String id, String label, {String? note}) => ListTile(
      enabled: note == null,
      title: Text(label, style: const TextStyle(fontSize: 14)),
      subtitle: note == null ? null : Muted(note, size: 11),
      textColor: id == value ? c.accent : c.text,
      trailing: id == value ? Icon(Icons.check, size: 18, color: c.accent) : null,
      onTap: () => Navigator.pop(context, id),
    );
    final picked = await showModalBottomSheet<String>(
      context: context,
      useSafeArea: true,
      builder: (context) => ListView(
        shrinkWrap: true,
        children: [
          if (autoLabel != null) option(context, '', autoLabel!),
          for (final s in servers)
            option(
              context,
              s.id,
              _label(s),
              // A full server cannot be picked for a new stream, but an
              // already-selected one stays selected.
              note: s.isFull && s.id != value
                  ? t('Full')
                  : disabledServerIds.contains(s.id)
                  ? (disabledLabel ?? '')
                  : null,
            ),
        ],
      ),
    );
    if (picked != null) onChanged(picked);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final selected = servers.where((s) => s.id == value).firstOrNull;
    return Panel(
      radius: 9,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      onTap: () => _open(context),
      child: Row(
        children: [
          Expanded(
            child: Text(
              selected == null
                  ? (autoLabel ?? t('Select server'))
                  : '${_label(selected)}${selected.isFull ? ' (${t('Full')})' : ''}',
              overflow: TextOverflow.ellipsis,
            ),
          ),
          Icon(Icons.expand_more, size: 18, color: c.textMuted),
        ],
      ),
    );
  }
}
