import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../components/ui/confirm_dialog.dart';
import '../../components/ui/page_state.dart';
import '../../components/ui/widgets.dart';
import '../../contexts/scope.dart';
import '../../i18n.dart';
import '../../theme/palette.dart';
import '../../types/admin.dart';
import '../../utils/format.dart';
import 'admin_common.dart';

List<({String title, String description, List<String> keys})> _groups() => [
  (title: t('Networking'), description: t('Public URLs and proxy settings'), keys: ['base_url', 'trust_proxy_headers']),
  (
    title: t('Authentication'),
    description: t('OIDC role claim configuration'),
    keys: ['oidc_roles_claim', 'oidc_admin_role'],
  ),
  (title: t('Tokens'), description: t('Token lifetimes and expiration'), keys: ['enrollment_token_ttl']),
  (
    title: t('Payments - SePay'),
    description: t('SePay payment gateway credentials'),
    keys: ['sepay_merchant_id', 'sepay_secret_key', 'sepay_ipn_secret', 'sepay_env'],
  ),
  (
    title: t('Payments - NOWPayments (USDT)'),
    description: t('NOWPayments USDT hosted-invoice credentials'),
    keys: ['nowpayments_api_key', 'nowpayments_ipn_secret', 'nowpayments_env'],
  ),
  (
    title: t('Storage - S3 Compatible'),
    description: t('S3-compatible object storage (Cloudflare R2, AWS S3, etc.)'),
    keys: [
      'storage_endpoint',
      'storage_access_key_id',
      'storage_secret_access_key',
      'storage_bucket_name',
      'storage_region',
    ],
  ),
];

String formatSettingKey(String key) => key.split('_').map(capitalized).join(' ');

class AdminSettings extends StatefulWidget {
  const AdminSettings({super.key});

  @override
  State<AdminSettings> createState() => _AdminSettingsState();
}

class _AdminSettingsState extends State<AdminSettings> {
  List<AdminSetting> _settings = const [];
  bool _loading = true, _error = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    var failed = false;
    try {
      _settings = await context.api.adminListSettings();
    } catch (_) {
      failed = true;
    }
    if (mounted) {
      setState(() {
        _loading = false;
        _error = failed;
      });
    }
  }

  Future<void> _save(AdminSetting s, String value) async {
    final notify = context.notify;
    final args = {'key': s.key};
    try {
      await context.api.adminUpdateSetting(s.key, value: value, isSecret: s.isSecret);
      notify.success(t('Setting {key} updated successfully', args));
      if (mounted) await _load();
    } catch (_) {
      notify.error(t('Failed to update {key}', args));
    }
  }

  Future<void> _revert(AdminSetting s) async {
    final ok = await confirm(
      context,
      title: t('Revert "{0}" to environment default?', {'0': formatSettingKey(s.key)}),
      body: t(
        'This clears the database override and restores the value from the environment variable. It cannot be undone.',
      ),
      tone: ConfirmTone.danger,
      confirmLabel: t('Revert'),
    );
    if (!ok || !mounted) return;
    final notify = context.notify;
    final args = {'key': s.key};
    try {
      await context.api.adminRevertSetting(s.key);
      notify.success(t('Setting {key} reverted to environment default', args));
      if (mounted) await _load();
    } catch (_) {
      notify.error(t('Failed to revert {key}', args));
    }
  }

  @override
  Widget build(BuildContext context) => Gap(
    gap: 14,
    children: [
      AdminHeader(t('Settings'), subtitle: t('Runtime configuration. Values set here override environment variables.')),
      InlineAlert(
        t(
          'Environment variables are used as defaults. Database values set here take precedence. Secret values are encrypted and masked.',
        ),
        color: context.c.info,
      ),
      PageState(
        loading: _loading,
        error: _error,
        onRetry: () {
          setState(() => _loading = true);
          unawaited(_load());
        },
        builder: (_) => Gap(
          gap: 14,
          children: [
            for (final g in _groups())
              if (_settings.where((s) => g.keys.contains(s.key)).toList() case final rows when rows.isNotEmpty)
                Panel(
                  child: Gap(
                    gap: 16,
                    children: [
                      Gap(gap: 4, children: [Strong(g.title, size: 15), Muted(g.description)]),
                      for (final s in rows)
                        _SettingRow(
                          key: ValueKey((s.key, s.value, s.updatedAt)),
                          setting: s,
                          onSave: (v) => _save(s, v),
                          onRevert: () => _revert(s),
                        ),
                    ],
                  ),
                ),
          ],
        ),
      ),
    ],
  );
}

class _SettingRow extends StatefulWidget {
  const _SettingRow({super.key, required this.setting, required this.onSave, required this.onRevert});

  final AdminSetting setting;
  final Future<void> Function(String value) onSave;
  final Future<void> Function() onRevert;

  @override
  State<_SettingRow> createState() => _SettingRowState();
}

class _SettingRowState extends State<_SettingRow> {
  late String _value = '${widget.setting.value ?? ''}';

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final s = widget.setting;
    return Gap(
      gap: 8,
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Strong(formatSettingKey(s.key), size: 13),
            if (s.isSecret) Tag(t('Secret'), color: c.warning),
            if (s.hasValue) Tag(t('DB Override'), color: c.accent),
          ],
        ),
        _input(s),
        Row(
          spacing: 8,
          children: [
            BusyButton(label: t('Save'), onPressed: () => widget.onSave(_value)),
            if (s.hasValue)
              BusyButton(label: t('Revert to Env'), variant: BusyVariant.outlined, onPressed: widget.onRevert),
          ],
        ),
        if (s.updatedAt.isNotEmpty) Muted(t('Last updated: {0}', {'0': formatDateTime(s.updatedAt)}), size: 11),
      ],
    );
  }

  Widget _input(AdminSetting s) {
    if (s.value is bool) {
      final on = _value == 'true';
      return SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(on ? t('Enabled') : t('Disabled')),
        value: on,
        onChanged: (v) => setState(() => _value = '$v'),
      );
    }
    if (s.key == 'sepay_env' || s.key == 'nowpayments_env') {
      return SelectField(
        value: _value.isEmpty ? 'sandbox' : _value,
        options: [('sandbox', t('Sandbox')), ('production', t('Production'))],
        onChanged: (v) => setState(() => _value = v),
      );
    }
    return Field(
      initial: _value,
      secret: s.isSecret,
      hint: s.isSecret
          ? (s.hasValue ? '••••••••' : t('Enter value'))
          : (s.value == null ? null : t('Default: {0}', {'0': s.value})),
      onChanged: (v) => _value = v,
    );
  }
}
