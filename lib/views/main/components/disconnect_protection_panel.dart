import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../components/ui/widgets.dart';
import '../../../components/vod_preview_dialog.dart';
import '../../../contexts/scope.dart';
import '../../../i18n.dart';
import '../../../theme/palette.dart';
import '../../../types/media.dart';
import '../../../utils/format_bytes.dart';
import '../../../utils/pick_video.dart';

/// Stream delay and disconnect protection.
class DisconnectProtectionPanel extends StatefulWidget {
  const DisconnectProtectionPanel({super.key, required this.projectId, required this.userRole});

  final String projectId;
  final String? userRole;

  @override
  State<DisconnectProtectionPanel> createState() => _DisconnectProtectionPanelState();
}

class _DisconnectProtectionPanelState extends State<DisconnectProtectionPanel> {
  static const _emergency = 'emergency_playback';

  int _delay = 0;
  bool _delaySaving = false;
  String _delayError = '';

  String _mode = 'off';
  int _hold = 30;
  String? _assetId;
  bool _saving = false;
  String _error = '';

  List<VodAsset> _assets = const [];

  /// The fallback-video limit comes from the server (project owner's plan), so
  /// no per-tier value is hardcoded here.
  int _maxMB = 0;
  int? _uploadPct;
  String _uploadError = '';

  String get _id => widget.projectId;
  bool get _canUseEmergency => _maxMB > 0;

  @override
  void initState() {
    super.initState();
    unawaited(_loadDelay());
    unawaited(_loadProtection());
  }

  Future<void> _loadDelay() async {
    try {
      final d = await context.api.getStreamDelay(_id);
      if (mounted) setState(() => _delay = d);
    } catch (_) {
      if (mounted) setState(() => _delayError = t('Failed to load stream delay settings.'));
    }
  }

  void _apply(DisconnectProtection cfg, {String mode = 'off', int hold = 30}) {
    _mode = cfg.mode ?? mode;
    _hold = cfg.holdSeconds ?? hold;
    _assetId = cfg.fallbackAssetId;
  }

  Future<void> _loadProtection() async {
    try {
      final cfg = await context.api.getDisconnectProtection(_id);
      if (!mounted) return;
      setState(() {
        _apply(cfg);
        _maxMB = cfg.maxFallbackAssetMB;
      });
      if (_mode == _emergency) await _loadAssets();
    } catch (_) {
      if (mounted) setState(() => _error = t('Failed to load disconnect protection settings.'));
    }
  }

  Future<void> _loadAssets() async {
    try {
      final assets = await context.api.listFallbackAssets(_id);
      if (mounted) setState(() => _assets = assets);
    } catch (_) {
      // An empty list still offers the upload button.
    }
  }

  Future<void> _saveDelay(int seconds) async {
    final api = context.api;
    setState(() {
      _delay = seconds;
      _delaySaving = true;
      _delayError = '';
    });
    try {
      // Reflect what the server persisted so a rejected change never stays in
      // the UI as if it were saved.
      final saved = await api.updateStreamDelay(_id, seconds);
      if (mounted) setState(() => _delay = saved);
    } catch (_) {
      if (mounted) setState(() => _delayError = t('Failed to save stream delay settings.'));
      try {
        final saved = await api.getStreamDelay(_id);
        if (mounted) setState(() => _delay = saved);
      } catch (_) {
        // The error above already says the state is uncertain.
      }
    }
    if (mounted) setState(() => _delaySaving = false);
  }

  Future<void> _save() async {
    final api = context.api;
    final (mode, hold, asset) = (_mode, _hold, _assetId);
    setState(() {
      _saving = true;
      _error = '';
    });
    try {
      final cfg = await api.updateDisconnectProtection(_id, mode: mode, holdSeconds: hold, fallbackAssetId: asset);
      if (mounted) setState(() => _apply(cfg, mode: mode, hold: hold));
    } catch (_) {
      if (mounted) setState(() => _error = t('Failed to save disconnect protection settings.'));
      try {
        final cfg = await api.getDisconnectProtection(_id);
        if (mounted) setState(() => _apply(cfg));
      } catch (_) {
        // The error above already says the state is uncertain.
      }
    }
    if (mounted) setState(() => _saving = false);
  }

  void _setMode(String mode) {
    setState(() => _mode = mode);
    // Emergency playback is saved once a fallback video is chosen.
    if (mode == _emergency) {
      unawaited(_loadAssets());
    } else {
      _assetId = null;
      unawaited(_save());
    }
  }

  void _setAsset(String id) {
    setState(() => _assetId = id);
    unawaited(_save());
  }

  Future<void> _upload() async {
    final file = await pickVideo(extensions: const ['mp4', 'mov']);
    if (file == null || !mounted) return;
    // Decimal MB (10^6), matching the server's plan-limit convention.
    if (file.size > _maxMB * 1000000) {
      return setState(
        () => _uploadError = t('File exceeds {maxFallbackMB} MB limit for your plan', {'maxFallbackMB': _maxMB}),
      );
    }
    setState(() {
      _uploadError = '';
      _uploadPct = 0;
    });
    try {
      final asset = await context.api.createFallbackAsset(_id, file, (pct) {
        if (mounted && pct != _uploadPct) setState(() => _uploadPct = pct);
      });
      if (!mounted) return;
      _assets = [asset, ..._assets];
      _setAsset(asset.id);
    } catch (_) {
      if (mounted) setState(() => _uploadError = t('Upload failed. Please try again.'));
    }
    if (mounted) setState(() => _uploadPct = null);
  }

  static String _delayLabel(int s) {
    if (s == 0) return t('Off');
    final (m, sec) = (s ~/ 60, s % 60);
    return sec == 0 ? t('{m} min', {'m': m}) : t('{m} min {sec} s', {'m': m, 'sec': sec});
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    // Delay is set at publish time; while it is on, disconnect protection is
    // forced off by the control plane, so its controls are disabled.
    final canDelay = widget.userRole == 'owner' || widget.userRole == 'admin';
    final delayOn = _delay > 0;
    // Presets plus a saved off-preset value, so it still shows as selected.
    final delays = {0, 60, 120, 180, 300, _delay}.toList()..sort();
    return Gap(
      children: [
        Strong(t('Stream delay')),
        IgnorePointer(
          ignoring: !canDelay || _delaySaving,
          child: Opacity(
            opacity: canDelay && !_delaySaving ? 1 : 0.5,
            child: Segments(
              options: [for (final s in delays) (s, _delayLabel(s))],
              value: _delay,
              onChanged: (v) {
                if (v != _delay) unawaited(_saveDelay(v));
              },
            ),
          ),
        ),
        Muted(t('Applies to the next stream. A stream that is already live keeps its current delay.'), size: 12),
        if (_delayError.isNotEmpty) Muted(_delayError, size: 12, color: c.danger),
        const SizedBox(height: 6),
        Strong(t('Disconnect protection')),
        Muted(t('Keep your outbound streams alive when your encoder disconnects.')),
        if (delayOn) Muted(t('Disconnect protection is off while stream delay is on.'), size: 12),
        if (_error.isNotEmpty) Muted(_error, size: 12, color: c.danger),
        RadioGroup<String>(
          groupValue: _mode,
          onChanged: (v) => _setMode(v!),
          child: Column(
            children: [
              _option('off', t('Off'), t('Destinations disconnect immediately'), enabled: !delayOn),
              _option(
                'hold_last_segment',
                t('Hold last segment'),
                t('Replay the last frame on all destinations for a set duration'),
                enabled: !delayOn,
              ),
              _option(
                _emergency,
                t('Emergency playback'),
                t('Play an uploaded placeholder video on loop for the hold duration'),
                enabled: !delayOn && _canUseEmergency,
                locked: !_canUseEmergency,
              ),
            ],
          ),
        ),
        if (!_canUseEmergency)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: () {
                final router = GoRouter.of(context);
                Navigator.pop(context);
                router.go('/billing');
              },
              child: Text(t('Upgrade to Starter+ to unlock')),
            ),
          ),
        if (_mode != 'off') ...[
          Muted(t('Hold duration: {dpHoldSeconds}s', {'dpHoldSeconds': _hold}), size: 12),
          Slider(
            min: 5,
            max: 300,
            divisions: 59,
            label: '${_hold}s',
            value: _hold.clamp(5, 300).toDouble(),
            onChanged: _saving || delayOn ? null : (v) => setState(() => _hold = v.round()),
            onChangeEnd: (_) => _save(),
          ),
        ],
        if (_mode == _emergency && _canUseEmergency) ...[
          Strong(t('Fallback video')),
          for (final a in _assets) _asset(a, enabled: !delayOn),
          BusyButton(
            label: t('Upload fallback video (MP4, max {maxFallbackMB} MB)', {'maxFallbackMB': _maxMB}),
            variant: BusyVariant.outlined,
            onPressed: delayOn ? null : _upload,
          ),
          if (_uploadPct != null) ...[
            LinearProgressIndicator(value: _uploadPct! / 100),
            Muted('$_uploadPct%', size: 11),
          ],
          if (_uploadError.isNotEmpty) Muted(_uploadError, size: 12, color: c.danger),
        ],
      ],
    );
  }

  Widget _option(String value, String title, String subtitle, {required bool enabled, bool locked = false}) =>
      RadioListTile<String>(
        value: value,
        enabled: enabled,
        dense: true,
        contentPadding: EdgeInsets.zero,
        title: Row(
          spacing: 4,
          children: [
            Flexible(child: Strong(title, size: 13, color: enabled ? null : context.c.textMuted)),
            if (locked) Icon(Icons.lock, size: 14, color: context.c.textMuted),
          ],
        ),
        subtitle: Muted(subtitle, size: 12),
      );

  Widget _asset(VodAsset a, {required bool enabled}) {
    final c = context.c;
    final selected = a.id == _assetId;
    return Panel(
      radius: 10,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      color: selected ? c.accentDim : null,
      borderColor: selected ? c.accent : null,
      onTap: enabled ? () => _setAsset(a.id) : null,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Strong(a.name, size: 13, maxLines: 1),
                Muted('${formatBytes(a.sizeBytes)} / ${a.status}', size: 11),
              ],
            ),
          ),
          if (a.status == 'ready')
            IconButton(
              tooltip: t('Preview'),
              icon: Icon(Icons.play_arrow, size: 18, color: c.textMuted),
              onPressed: () => showVodPreview(context, a.name, () => context.api.getFallbackAssetPreview(_id, a.id)),
            ),
          if (selected) Icon(Icons.check, size: 18, color: c.accent),
        ],
      ),
    );
  }
}
