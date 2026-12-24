import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../components/ui/confirm_dialog.dart';
import '../../components/ui/page_state.dart';
import '../../components/ui/widgets.dart';
import '../../contexts/scope.dart';
import '../../i18n.dart';
import '../../theme/palette.dart';
import '../../types/admin.dart';
import '../../utils/countries.dart';
import '../../utils/flags.dart';
import 'admin_common.dart';

class AdminRegions extends StatefulWidget {
  const AdminRegions({super.key, required this.plans});

  final List<AdminPlan> plans;

  @override
  State<AdminRegions> createState() => _AdminRegionsState();
}

class _AdminRegionsState extends State<AdminRegions> {
  List<AdminRegion> _regions = const [];
  bool _loading = true, _error = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    var failed = false;
    try {
      _regions = await context.api.adminListRegions();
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

  void _edit([AdminRegion? region]) => unawaited(
    showDialog<void>(
      context: context,
      builder: (_) => _RegionDialog(region: region, plans: widget.plans, onSaved: _load),
    ),
  );

  Future<void> _delete(AdminRegion r) async {
    final ok = await confirm(
      context,
      title: t('Delete region "{0}"?', {'0': r.label}),
      body: t('This region will be permanently removed. This cannot be undone.'),
      tone: ConfirmTone.danger,
      confirmLabel: t('Delete'),
    );
    if (!ok || !mounted) return;
    final notify = context.notify;
    try {
      await context.api.adminDeleteRegion(r.id);
      if (mounted) await _load();
    } catch (e) {
      notify.error(errorText(e, t('Failed to delete region')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Gap(
      gap: 14,
      children: [
        AdminHeader(
          t('Regions'),
          actions: [FilledButton(onPressed: _edit, child: Text(t('Add Region')))],
        ),
        PageState(
          loading: _loading,
          error: _error,
          onRetry: () {
            setState(() => _loading = true);
            unawaited(_load());
          },
          builder: (_) => Gap(
            gap: 10,
            children: [
              for (final r in _regions)
                Panel(
                  padding: const EdgeInsets.fromLTRB(14, 8, 4, 8),
                  child: Row(
                    spacing: 10,
                    children: [
                      FlagImage(code: r.flag, size: 28),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          spacing: 4,
                          children: [
                            Strong(r.label, maxLines: 1),
                            Muted(r.id, size: 11),
                            Wrap(
                              spacing: 6,
                              children: [
                                Tag(r.minPlanTier),
                                Tag(r.isActive ? t('Active') : t('Inactive'), color: r.isActive ? c.success : c.danger),
                              ],
                            ),
                            if (r.id == reservedRegion)
                              Muted(t('Reserved region for user-managed data planes'), size: 11),
                          ],
                        ),
                      ),
                      if (r.id != reservedRegion) ...[
                        IconButton(
                          tooltip: t('Edit'),
                          onPressed: () => _edit(r),
                          icon: Icon(Icons.edit_outlined, size: 20, color: c.accent),
                        ),
                        IconButton(
                          tooltip: t('Delete'),
                          onPressed: () => _delete(r),
                          icon: Icon(Icons.delete_outline, size: 20, color: c.danger),
                        ),
                      ],
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _RegionDialog extends StatefulWidget {
  const _RegionDialog({required this.region, required this.plans, required this.onSaved});

  /// Null creates a region.
  final AdminRegion? region;
  final List<AdminPlan> plans;
  final Future<void> Function() onSaved;

  @override
  State<_RegionDialog> createState() => _RegionDialogState();
}

class _RegionDialogState extends State<_RegionDialog> {
  String _id = '';
  late String _label = widget.region?.label ?? '';
  late String _flag = widget.region?.flag.toLowerCase() ?? 'global';
  late String _tier = widget.region?.minPlanTier ?? '';
  late bool _active = widget.region?.isActive ?? true;

  Future<void> _save() async {
    final notify = context.notify;
    final api = context.api;
    final region = widget.region;
    try {
      if (region == null) {
        await api.adminCreateRegion(id: _id, label: _label, flag: _flag, minPlanTier: _tier);
      } else {
        await api.adminUpdateRegion(region.id, {
          'label': _label,
          'flag': _flag,
          'min_plan_tier': _tier,
          'is_active': _active,
        });
      }
      await widget.onSaved();
      if (mounted) Navigator.pop(context);
    } catch (e) {
      notify.error(errorText(e, region == null ? t('Failed to create region') : t('Failed to update region')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final creating = widget.region == null;
    return AppDialog(
      title: creating ? t('Add Region') : t('Edit Region'),
      actions: [
        const CancelButton(),
        BusyButton(label: creating ? t('Create') : t('Save'), onPressed: _save),
      ],
      child: Gap(
        gap: 14,
        children: [
          if (creating) Field(label: t('ID'), onChanged: (v) => _id = v),
          Field(label: t('Label'), initial: _label, onChanged: (v) => _label = v),
          Row(
            spacing: 10,
            children: [
              FlagImage(code: _flag, size: 28),
              Expanded(
                child: SelectField(
                  label: t('Country Flag'),
                  value: _flag,
                  options: const [('global', 'Global'), ...countries],
                  onChanged: (v) => setState(() => _flag = v),
                ),
              ),
            ],
          ),
          SelectField(
            label: t('Minimum Plan Tier'),
            value: _tier,
            options: [for (final p in widget.plans) (p.planTier, p.planTier)],
            onChanged: (v) => setState(() => _tier = v),
          ),
          if (!creating)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(t('Active')),
              value: _active,
              onChanged: (v) => setState(() => _active = v),
            ),
        ],
      ),
    );
  }
}
