import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../i18n.dart';
import '../../theme/palette.dart';

/// Small building blocks shared by every screen. They stand in for the sx-styled
/// MUI primitives the web app repeats inline.

class Muted extends StatelessWidget {
  const Muted(this.text, {super.key, this.size = 13, this.color, this.align, this.maxLines, this.italic = false});

  final String text;
  final double size;
  final Color? color;
  final TextAlign? align;
  final int? maxLines;
  final bool italic;

  @override
  Widget build(BuildContext context) => Text(
    text,
    textAlign: align,
    maxLines: maxLines,
    overflow: maxLines == null ? null : TextOverflow.ellipsis,
    style: TextStyle(
      fontSize: size,
      color: color ?? context.c.textMuted,
      fontStyle: italic ? FontStyle.italic : FontStyle.normal,
    ),
  );
}

class Strong extends StatelessWidget {
  const Strong(this.text, {super.key, this.size = 14, this.color, this.maxLines, this.align, this.mono = false});

  final String text;
  final double size;
  final Color? color;
  final int? maxLines;
  final TextAlign? align;
  final bool mono;

  @override
  Widget build(BuildContext context) => Text(
    text,
    textAlign: align,
    maxLines: maxLines,
    overflow: maxLines == null ? null : TextOverflow.ellipsis,
    style: TextStyle(
      fontSize: size,
      fontWeight: FontWeight.w600,
      color: color ?? context.c.text,
      fontFamily: mono ? 'monospace' : null,
    ),
  );
}

/// Uppercase section label.
class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text.toUpperCase(),
    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.6, color: context.c.textMuted),
  );
}

/// Bordered surface.
class Panel extends StatelessWidget {
  const Panel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.color,
    this.borderColor,
    this.radius = 13,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? color, borderColor;
  final double radius;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final r = BorderRadius.circular(radius);
    return Material(
      color: color ?? c.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: r,
        side: BorderSide(color: borderColor ?? c.surfaceBorder),
      ),
      child: onTap == null
          ? Padding(padding: padding, child: child)
          : InkWell(
              onTap: onTap,
              child: Padding(padding: padding, child: child),
            ),
    );
  }
}

class Tag extends StatelessWidget {
  const Tag(this.text, {super.key, this.color});

  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final color = this.color ?? context.c.textMuted;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(6)),
      child: Text(
        text,
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: color),
      ),
    );
  }
}

class Dot extends StatelessWidget {
  const Dot(this.color, {super.key, this.size = 8});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
  );
}

class Spinner extends StatelessWidget {
  const Spinner({super.key, this.size = 24, this.color});

  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: CircularProgressIndicator(strokeWidth: size / 9, color: color ?? context.c.accent),
  );
}

class CenteredSpinner extends StatelessWidget {
  const CenteredSpinner({super.key, this.padding = 32});

  final double padding;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.all(padding),
    child: const Center(child: Spinner()),
  );
}

/// Label on the left, value on the right.
class KeyValue extends StatelessWidget {
  const KeyValue(this.label, this.value, {super.key, this.color, this.mono = false});

  final String label, value;
  final Color? color;
  final bool mono;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Muted(label, size: 12),
        const SizedBox(width: 12),
        Expanded(
          child: Strong(value, size: 13, color: color, align: TextAlign.end, mono: mono),
        ),
      ],
    ),
  );
}

class SelectField<T> extends StatelessWidget {
  const SelectField({
    super.key,
    this.label,
    required this.value,
    required this.options,
    required this.onChanged,
    this.hint,
    this.helper,
  });

  final String? label, hint, helper;
  final T? value;
  final List<(T, String)> options;

  /// Null disables the field.
  final ValueChanged<T>? onChanged;

  @override
  Widget build(BuildContext context) {
    final known = options.any((o) => o.$1 == value);
    return InputDecorator(
      isEmpty: !known && hint == null,
      decoration: InputDecoration(
        labelText: label,
        helperText: helper,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<T>(
          value: known ? value : null,
          hint: hint == null ? null : Muted(hint!, size: 14),
          isExpanded: true,
          dropdownColor: context.c.surfaceHover,
          style: TextStyle(fontSize: 14, color: context.c.text),
          onChanged: onChanged == null ? null : (v) => onChanged!(v as T),
          items: [
            for (final (v, text) in options)
              DropdownMenuItem(
                value: v,
                child: Text(text, overflow: TextOverflow.ellipsis),
              ),
          ],
        ),
      ),
    );
  }
}

/// Text field that keeps its own text and reports edits. Secret fields get a
/// show/hide button.
class Field extends StatefulWidget {
  const Field({
    super.key,
    this.label,
    this.initial = '',
    this.controller,
    this.onChanged,
    this.onSubmitted,
    this.hint,
    this.helper,
    this.secret = false,
    this.showLabel,
    this.hideLabel,
    this.number = false,
    this.enabled = true,
    this.autofocus = false,
    this.maxLines = 1,
    this.keyboard,
    this.prefixIcon,
  });

  final String? label, hint, helper;
  final String initial;
  final TextEditingController? controller;
  final ValueChanged<String>? onChanged, onSubmitted;
  final bool secret, number, enabled, autofocus;
  final String? showLabel, hideLabel;
  final int maxLines;
  final TextInputType? keyboard;
  final IconData? prefixIcon;

  @override
  State<Field> createState() => _FieldState();
}

class _FieldState extends State<Field> {
  late final _own = TextEditingController(text: widget.initial);
  bool _visible = false;

  @override
  void dispose() {
    _own.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextField(
    controller: widget.controller ?? _own,
    onChanged: widget.onChanged,
    onSubmitted: widget.onSubmitted,
    obscureText: widget.secret && !_visible,
    enabled: widget.enabled,
    autofocus: widget.autofocus,
    maxLines: widget.maxLines,
    autocorrect: false,
    enableSuggestions: !widget.secret,
    keyboardType: widget.keyboard ?? (widget.number ? const TextInputType.numberWithOptions(decimal: true) : null),
    style: TextStyle(fontSize: 14, color: widget.enabled ? context.c.text : context.c.textMuted),
    decoration: InputDecoration(
      labelText: widget.label,
      hintText: widget.hint,
      helperText: widget.helper,
      prefixIcon: widget.prefixIcon == null ? null : Icon(widget.prefixIcon, size: 18, color: context.c.textMuted),
      suffixIcon: widget.secret
          ? IconButton(
              tooltip: _visible ? (widget.hideLabel ?? t('Hide')) : (widget.showLabel ?? t('Show')),
              icon: Icon(_visible ? Icons.visibility_off : Icons.visibility, size: 18, color: context.c.textMuted),
              onPressed: () => setState(() => _visible = !_visible),
            )
          : null,
    ),
  );
}

/// Single choice shown as adjacent buttons; scrolls sideways when it overflows.
class Segments<T> extends StatelessWidget {
  const Segments({super.key, required this.options, required this.value, required this.onChanged, this.expand = false});

  final List<(T, String)> options;
  final T value;
  final ValueChanged<T> onChanged;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    Widget button((T, String) o) {
      final active = o.$1 == value;
      return Semantics(
        selected: active,
        child: TextButton(
          onPressed: () => onChanged(o.$1),
          style: TextButton.styleFrom(
            foregroundColor: active ? c.text : c.textMuted,
            backgroundColor: active ? c.surfaceBorder : Colors.transparent,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            minimumSize: const Size(0, 36),
            textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          ),
          child: Text(o.$2, maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: c.bg,
        border: Border.all(color: c.surfaceBorder),
        borderRadius: BorderRadius.circular(11),
      ),
      child: expand
          ? Row(children: [for (final o in options) Expanded(child: button(o))])
          : SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(mainAxisSize: MainAxisSize.min, children: [for (final o in options) button(o)]),
            ),
    );
  }
}

enum BusyVariant { filled, outlined, text }

/// Button that disables itself and shows a spinner while its action runs.
class BusyButton extends StatefulWidget {
  const BusyButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.variant = BusyVariant.filled,
    this.color,
    this.busy = false,
  });

  final String label;
  final FutureOr<void> Function()? onPressed;
  final IconData? icon;
  final BusyVariant variant;
  final Color? color;

  /// Forces the busy look when the work is tracked elsewhere.
  final bool busy;

  @override
  State<BusyButton> createState() => _BusyButtonState();
}

class _BusyButtonState extends State<BusyButton> {
  bool _running = false;

  Future<void> _run() async {
    setState(() => _running = true);
    try {
      await widget.onPressed!();
    } finally {
      if (mounted) setState(() => _running = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final busy = _running || widget.busy;
    final onPressed = busy || widget.onPressed == null ? null : _run;
    final child = Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (busy) ...[
          Spinner(size: 16, color: context.c.textMuted),
          const SizedBox(width: 8),
        ] else if (widget.icon != null) ...[
          Icon(widget.icon, size: 18),
          const SizedBox(width: 6),
        ],
        Flexible(child: Text(widget.label, textAlign: TextAlign.center)),
      ],
    );
    final color = widget.color;
    return switch (widget.variant) {
      BusyVariant.filled => FilledButton(
        onPressed: onPressed,
        style: color == null
            ? null
            : FilledButton.styleFrom(backgroundColor: color, foregroundColor: Colors.white),
        child: child,
      ),
      BusyVariant.outlined => OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(foregroundColor: color ?? context.c.text),
        child: child,
      ),
      BusyVariant.text => TextButton(
        onPressed: onPressed,
        style: color == null ? null : TextButton.styleFrom(foregroundColor: color),
        child: child,
      ),
    };
  }
}

/// Dialog sized for phones: title with close button, scrolling body, actions.
class AppDialog extends StatelessWidget {
  const AppDialog({super.key, required this.title, required this.child, this.actions = const [], this.icon});

  final String title;
  final Widget child;
  final List<Widget> actions;
  final Widget? icon;

  @override
  Widget build(BuildContext context) => Dialog(
    insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 24),
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 600),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 8, 4),
            child: Row(
              children: [
                if (icon != null) ...[icon!, const SizedBox(width: 8)],
                Expanded(child: Strong(title, size: 17, maxLines: 2)),
                IconButton(
                  tooltip: t('Close'),
                  icon: Icon(Icons.close, size: 20, color: context.c.textMuted),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),
          Flexible(
            child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 16), child: child),
          ),
          if (actions.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
              child: OverflowBar(
                alignment: MainAxisAlignment.end,
                overflowAlignment: OverflowBarAlignment.end,
                spacing: 8,
                overflowSpacing: 4,
                children: actions,
              ),
            ),
        ],
      ),
    ),
  );
}

class CancelButton extends StatelessWidget {
  const CancelButton({super.key, this.label});

  final String? label;

  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: () => Navigator.pop(context),
    style: TextButton.styleFrom(foregroundColor: context.c.textMuted),
    child: Text(label ?? t('Cancel')),
  );
}

/// Coloured inline message.
class InlineAlert extends StatelessWidget {
  const InlineAlert(this.text, {super.key, required this.color, this.action});

  final String text;
  final Color color;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.1),
      border: Border.all(color: color.withValues(alpha: 0.3)),
      borderRadius: BorderRadius.circular(9),
    ),
    child: Row(
      children: [
        Expanded(child: Text(text, style: TextStyle(fontSize: 13, color: color))),
        ?action,
      ],
    ),
  );
}

/// Column with a fixed gap between children.
class Gap extends StatelessWidget {
  const Gap({super.key, required this.children, this.gap = 12, this.align = CrossAxisAlignment.stretch});

  final List<Widget> children;
  final double gap;
  final CrossAxisAlignment align;

  @override
  Widget build(BuildContext context) =>
      Column(crossAxisAlignment: align, mainAxisSize: MainAxisSize.min, spacing: gap, children: children);
}

/// Scrolling page body with pull-to-refresh and a title row.
class PageBody extends StatelessWidget {
  const PageBody({super.key, required this.title, required this.children, this.onRefresh, this.trailing, this.subtitle});

  final String title;
  final String? subtitle;
  final List<Widget> children;
  final Future<void> Function()? onRefresh;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final list = ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.8,
                  color: context.c.text,
                ),
              ),
            ),
            ?trailing,
          ],
        ),
        if (subtitle != null) Muted(subtitle!),
        const SizedBox(height: 14),
        ...children,
      ],
    );
    return onRefresh == null ? list : RefreshIndicator(onRefresh: onRefresh!, child: list);
  }
}
