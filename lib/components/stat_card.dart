import 'package:material_ui/material_ui.dart';

import '../theme/palette.dart';
import 'ui/widgets.dart';

class StatCard extends StatelessWidget {
  const StatCard({super.key, required this.label, required this.value, this.sub, this.color});

  final String label, value;
  final String? sub;
  final Color? color;

  @override
  Widget build(BuildContext context) => Panel(
    radius: 11,
    padding: const EdgeInsets.all(12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Muted(label, size: 12, maxLines: 2),
        const SizedBox(height: 6),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            value,
            style: TextStyle(
              fontSize: 21,
              fontWeight: FontWeight.w600,
              letterSpacing: -0.8,
              color: color ?? context.c.text,
            ),
          ),
        ),
        if (sub != null) ...[const SizedBox(height: 4), Muted(sub!, size: 11)],
      ],
    ),
  );
}

/// Lays cards out in equal columns (two on phones, more on tablets).
class CardGrid extends StatelessWidget {
  const CardGrid({super.key, required this.children, this.minWidth = 150, this.gap = 10});

  final List<Widget> children;
  final double minWidth, gap;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final columns = ((box.maxWidth + gap) / (minWidth + gap)).floor().clamp(
        1,
        children.isEmpty ? 1 : children.length,
      );
      return Column(
        spacing: gap,
        children: [
          for (var i = 0; i < children.length; i += columns)
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: gap,
                children: [
                  for (var j = i; j < i + columns; j++)
                    Expanded(child: j < children.length ? children[j] : const SizedBox()),
                ],
              ),
            ),
        ],
      );
    },
  );
}
