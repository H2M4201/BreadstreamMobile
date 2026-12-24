import 'package:material_ui/material_ui.dart';

import '../../i18n.dart';
import '../../theme/palette.dart';
import 'widgets.dart';

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, this.icon, required this.title, this.body, this.actionLabel, this.onAction});

  final IconData? icon;
  final String title;
  final String? body, actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 12,
          children: [
            if (icon != null)
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(color: c.accentDim, borderRadius: BorderRadius.circular(14)),
                child: Icon(icon, color: c.accent, size: 26),
              ),
            Strong(title, size: 16, align: TextAlign.center),
            if (body != null) Muted(body!, align: TextAlign.center),
            if (actionLabel != null && onAction != null)
              FilledButton(onPressed: onAction, child: Text(actionLabel!)),
          ],
        ),
      ),
    );
  }
}

class ErrorState extends StatelessWidget {
  const ErrorState({super.key, this.onRetry, this.message});

  final VoidCallback? onRetry;
  final String? message;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 12,
        children: [
          Icon(Icons.error_outline, size: 40, color: context.c.danger),
          Strong(t('Something went wrong'), size: 16),
          Muted(
            message ?? t('Failed to load data. Please check your connection and try again.'),
            align: TextAlign.center,
          ),
          if (onRetry != null) OutlinedButton(onPressed: onRetry, child: Text(t('Retry'))),
        ],
      ),
    ),
  );
}

class LoadingSkeleton extends StatelessWidget {
  const LoadingSkeleton({super.key, this.rows = 3});

  final int rows;

  @override
  Widget build(BuildContext context) {
    Widget bar(double height, [double? width]) => Container(
      height: height,
      width: width,
      decoration: BoxDecoration(color: context.c.surfaceHover, borderRadius: BorderRadius.circular(8)),
    );
    return Semantics(
      label: t('Loading…'),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 12,
          children: [bar(16, 140), for (var i = 0; i < rows; i++) bar(48)],
        ),
      ),
    );
  }
}

/// Loading, error, empty or content.
class PageState extends StatelessWidget {
  const PageState({
    super.key,
    required this.loading,
    this.error = false,
    this.onRetry,
    this.isEmpty = false,
    this.empty,
    required this.builder,
  });

  final bool loading, error, isEmpty;
  final VoidCallback? onRetry;
  final Widget? empty;
  final WidgetBuilder builder;

  @override
  Widget build(BuildContext context) {
    if (loading) return const LoadingSkeleton();
    if (error) return ErrorState(onRetry: onRetry);
    if (isEmpty && empty != null) return empty!;
    return builder(context);
  }
}
