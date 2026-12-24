import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../components/ui/confirm_dialog.dart';
import '../../components/ui/widgets.dart';
import '../../contexts/scope.dart';
import '../../i18n.dart';
import '../../theme/palette.dart';
import '../../utils/api.dart';
import '../../utils/format.dart';

/// Region that hosts user-managed data planes; it cannot be edited or picked.
const reservedRegion = 'user-dp';

/// The server's own message, or [fallback] when there is none.
String errorText(Object e, String fallback) => e is ApiException && e.message.isNotEmpty ? e.message : fallback;

String capitalized(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

/// Admin tables count decimal gigabytes.
String formatGB(num bytes) => bytes == 0 ? '0 GB' : '${(bytes / 1e9).toStringAsFixed(1)} GB';

/// "pro:day" → "Pro · day"
String adminPassLabel(String passType) {
  final [tier, ...rest] = passType.split(':');
  return [capitalized(tier), ...rest].join(' · ');
}

class PlanBadge extends StatelessWidget {
  const PlanBadge(this.tier, {super.key});

  final String tier;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Tag(
      capitalized(tier),
      color: switch (tier) {
        'starter' => c.info,
        'standard' => c.success,
        'pro' => c.accent,
        'business' => c.warning,
        _ => null,
      },
    );
  }
}

/// Search box that reports once typing pauses.
class SearchField extends StatefulWidget {
  const SearchField({super.key, required this.hint, required this.onChanged});

  final String hint;
  final ValueChanged<String> onChanged;

  @override
  State<SearchField> createState() => _SearchFieldState();
}

class _SearchFieldState extends State<SearchField> {
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Field(
    hint: widget.hint,
    prefixIcon: Icons.search,
    onChanged: (v) {
      _debounce?.cancel();
      _debounce = Timer(const Duration(milliseconds: 300), () => widget.onChanged(v.trim()));
    },
  );
}

/// Section title with its actions on the right.
class AdminHeader extends StatelessWidget {
  const AdminHeader(this.title, {super.key, this.subtitle, this.actions = const []});

  final String title;
  final String? subtitle;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => Gap(
    gap: 8,
    children: [
      Strong(title, size: 17),
      if (subtitle != null) Muted(subtitle!),
      if (actions.isNotEmpty) Wrap(spacing: 8, runSpacing: 8, children: actions),
    ],
  );
}

/// A pass as the BreadStream and BreadPlay admin endpoints both describe it.
typedef PassRow = ({String id, String passType, String startsAt, String endsAt, String? revokedAt, bool granted});

/// State shared by the two account sheets: every change carries one audited
/// reason, reports its own error and reloads the account.
mixin AuditedActions<T extends StatefulWidget> on State<T> {
  final reason = TextEditingController();
  bool busy = false;
  String? actionError;

  bool get blocked => busy || reason.text.trim().isEmpty;

  /// Reloads the account and the list behind the sheet.
  Future<void> reload();

  @override
  void initState() {
    super.initState();
    reason.addListener(_changed);
  }

  @override
  void dispose() {
    reason.dispose();
    super.dispose();
  }

  void _changed() => setState(() {});

  /// Returns whether the change was saved.
  Future<bool> run(Future<void> Function() action, String done, {String Function(Object e)? describe}) async {
    final notify = context.notify;
    setState(() {
      busy = true;
      actionError = null;
    });
    try {
      await action();
      notify.success(done);
      if (!mounted) return true;
      reason.clear();
      await reload();
      return true;
    } catch (e) {
      if (mounted) {
        setState(() => actionError = describe?.call(e) ?? errorText(e, t('The change was not saved.')));
      }
      return false;
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  List<Widget> reasonFields() => [
    Field(controller: reason, label: t('Reason (required, audited)')),
    if (actionError != null) InlineAlert(actionError!, color: context.c.danger),
  ];

  Widget actionButton(String label, VoidCallback onPressed, {bool enabled = true}) =>
      OutlinedButton(onPressed: blocked || !enabled ? null : onPressed, child: Text(label));

  /// Tier and length pickers with their grant button.
  Widget passForm({
    required List<String> tiers,
    required String? tier,
    required String length,
    required ValueChanged<String> onTier,
    required ValueChanged<String> onLength,
    required VoidCallback onGrant,
  }) => Gap(
    gap: 10,
    children: [
      Strong(t('Grant Pass')),
      Row(
        spacing: 8,
        children: [
          Expanded(
            child: SelectField(
              value: tier,
              options: [
                for (final v in tiers)
                  if (v != 'free') (v, capitalized(v)),
              ],
              onChanged: onTier,
            ),
          ),
          Expanded(
            child: SelectField(value: length, options: [('day', t('Day')), ('week', t('Week'))], onChanged: onLength),
          ),
        ],
      ),
      actionButton(t('Grant Pass'), onGrant, enabled: tier != null),
      Muted(t('Starts now. No payment order is created.'), size: 11),
    ],
  );

  Widget passList(List<PassRow> passes, Future<void> Function(String passId) revoke) {
    final c = context.c;
    final now = DateTime.now();
    return Gap(
      gap: 10,
      children: [
        Strong(t('Passes')),
        if (passes.isEmpty) Muted(t('No passes.')),
        for (final p in passes)
          () {
            final active = p.revokedAt == null && (parseDate(p.endsAt)?.isAfter(now) ?? false);
            return Row(
              spacing: 8,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${adminPassLabel(p.passType)}${p.granted ? ' · ${t('staff grant')}' : ''}',
                        style: TextStyle(fontSize: 13, color: active ? c.text : c.textMuted),
                      ),
                      Muted('${formatDateTime(p.startsAt)} → ${formatDateTime(p.endsAt)}', size: 11, color: c.textDim),
                    ],
                  ),
                ),
                if (p.revokedAt != null)
                  Muted(t('Revoked'), size: 12, color: c.danger)
                else if (active)
                  TextButton(
                    onPressed: blocked ? null : () => _revoke(p, revoke),
                    style: TextButton.styleFrom(foregroundColor: c.danger),
                    child: Text(t('Revoke')),
                  )
                else
                  Muted(t('Ended'), size: 12),
              ],
            );
          }(),
      ],
    );
  }

  Future<void> _revoke(PassRow p, Future<void> Function(String passId) revoke) async {
    final ok = await confirm(
      context,
      title: t('Revoke the {label} pass?', {'label': adminPassLabel(p.passType)}),
      body: t('The pass ends now. Its unused hours and extra channels stop counting immediately.'),
      tone: ConfirmTone.danger,
      confirmLabel: t('Revoke pass'),
    );
    if (ok && mounted) await run(() => revoke(p.id), t('Pass revoked.'));
  }
}

String shortId(String id) => id.length <= 8 ? id : '${id.substring(0, 8)}…';
