import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../i18n.dart';
import '../theme/palette.dart';
import 'ui/widgets.dart';

class CopyField extends StatefulWidget {
  const CopyField({
    super.key,
    required this.value,
    this.label,
    this.showEye = false,
    this.onRefresh,
    this.disabled = false,
  });

  final String value;
  final String? label;

  /// Hides the value behind a show/hide button.
  final bool showEye;
  final VoidCallback? onRefresh;
  final bool disabled;

  @override
  State<CopyField> createState() => _CopyFieldState();
}

class _CopyFieldState extends State<CopyField> {
  late bool _visible = !widget.showEye;
  bool _copied = false;
  Timer? _reset;

  @override
  void dispose() {
    _reset?.cancel();
    super.dispose();
  }

  void _copy() {
    unawaited(Clipboard.setData(ClipboardData(text: widget.value)));
    setState(() => _copied = true);
    _reset?.cancel();
    _reset = Timer(const Duration(milliseconds: 1500), () => setState(() => _copied = false));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final canCopy = widget.value.isNotEmpty && !widget.disabled;
    final shown = widget.showEye && !_visible ? '************' : (widget.value.isEmpty ? 'N/A' : widget.value);
    Widget button(String label, IconData icon, VoidCallback? onPressed, [Color? color]) => IconButton(
      tooltip: label,
      onPressed: onPressed,
      visualDensity: VisualDensity.compact,
      icon: Icon(icon, size: 18, color: color ?? c.textMuted),
    );
    return Opacity(
      opacity: widget.disabled ? 0.5 : 1,
      child: Gap(
        gap: 4,
        children: [
          if (widget.label != null) Muted(widget.label!, size: 12),
          Container(
            padding: const EdgeInsets.only(left: 12),
            decoration: BoxDecoration(
              color: c.bg,
              border: Border.all(color: c.surfaceBorder),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Text(
                      shown,
                      maxLines: 1,
                      style: TextStyle(fontSize: 13, fontFamily: 'monospace', color: c.text),
                    ),
                  ),
                ),
                if (widget.showEye)
                  button(
                    _visible ? t('Hide') : t('Show'),
                    _visible ? Icons.visibility_off : Icons.visibility,
                    () => setState(() => _visible = !_visible),
                  ),
                if (widget.onRefresh != null) button(t('Refresh'), Icons.refresh, widget.onRefresh),
                button(
                  t('Copy'),
                  _copied ? Icons.check : Icons.content_copy,
                  canCopy ? _copy : null,
                  _copied ? c.success : null,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
