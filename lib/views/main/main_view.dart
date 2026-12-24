import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../components/ui/confirm_dialog.dart';
import '../../components/ui/page_state.dart';
import '../../components/ui/widgets.dart';
import '../../contexts/notify.dart';
import '../../contexts/scope.dart';
import '../../i18n.dart';
import '../../theme/palette.dart';
import '../../types/destination.dart';
import '../../types/media.dart';
import '../../types/project.dart';
import '../../types/session.dart';
import '../../utils/breadstream.dart';
import '../../utils/json.dart';
import '../destinations/destination_form.dart';
import 'components/breadplay_panel.dart';
import 'components/channels_panel.dart';
import 'components/edit_destination_dialog.dart';
import 'components/live_analytics_view.dart';
import 'components/live_source_panel.dart';
import 'components/live_stream_view.dart';
import 'components/schedule_playout_dialog.dart';
import 'components/source_panel.dart';
import 'components/stream_settings_dialog.dart';
import 'components/top_bar.dart';
import 'components/vod_picker_main_view.dart';
import 'hooks/live_session.dart';

enum _LiveTab { preview, analytics, source }

/// One project's studio: ingest, live preview, destinations and VOD playout.
class MainView extends StatefulWidget {
  const MainView({super.key, required this.id});

  final String id;

  @override
  State<MainView> createState() => _MainViewState();
}

class _MainViewState extends State<MainView> with WidgetsBindingObserver {
  late final BreadstreamService _api = context.api;
  late final Notify _notify = context.notify;
  late final LiveSessionController _live;

  /// Bumped on every state change so the outputs sheet, which lives in its own
  /// route, rebuilds together with this page.
  final _revision = ValueNotifier(0);

  Project? _project;
  bool _projectError = false;
  String _planTier = 'free';
  List<ProjectDestination> _destinations = const [];
  List<LinkTarget> _linkTargets = const [];
  List<DataPlane> _servers = const [];
  String _selectedServer = '';

  /// Set when a backup data plane is promoted, cleared on stream end.
  String? _hlsOverride;
  String? _signedHlsUrl;
  String? _outputHlsUrl;

  bool _vodInput = false;
  VodAsset? _selectedVod;

  /// Data plane VOD playouts run on; empty lets the scheduler pick one.
  String _playoutServer = '';
  VodPlayout? _runningPlayout;
  _LiveTab _tab = _LiveTab.preview;

  bool _recordingBusy = false;
  ({ActiveRecording? recording, int version})? _recordingOverride;

  bool _wasLive = false;
  String? _lastSessionId;
  int _lastDelay = 0;

  String get _id => widget.id;
  ActiveSession? get _session => _live.session;
  bool get _isLive => _session != null;
  bool get _playoutActive => _session?.protocol == 'file';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _live = LiveSessionController(
      projectId: _id,
      breadstream: _api,
      onToast: _onToast,
      onPrimarySwitch: (url) {
        _set(() => _hlsOverride = url);
        unawaited(_refreshOutputHlsUrl());
      },
      onDestinationsChanged: _loadDestinations,
    )..addListener(_onSession);
    _live.start();
    unawaited(_loadProject());
    unawaited(_loadDestinations(notifyError: true));
    unawaited(_loadExtras());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _live.dispose();
    _revision.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _live.onAppResumed();
  }

  void _set(VoidCallback change) {
    if (!mounted) return;
    setState(change);
    _revision.value++;
  }

  Future<void> _loadProject() async {
    _set(() => _projectError = false);
    try {
      final p = await _api.getProject(_id);
      _set(() => _project = p);
    } catch (_) {
      _set(() {
        _project = null;
        _projectError = true;
      });
      _notify.error(t('Failed to load project'));
    }
  }

  Future<void> _loadDestinations({bool notifyError = false}) async {
    try {
      final list = await _api.getDestinations(_id);
      _set(() => _destinations = list);
    } catch (_) {
      if (notifyError) _notify.error(t('Failed to load destinations'));
    }
  }

  Future<void> _loadExtras() async {
    Future<void> load<T>(Future<T> request, void Function(T) apply, [String? error]) async {
      try {
        final v = await request;
        _set(() => apply(v));
      } catch (_) {
        if (error != null) _notify.error(error);
      }
    }

    await Future.wait([
      load(_api.getBillingInfo(), (b) => _planTier = b.planTier),
      load(_api.getLinkTargets(_id), (l) => _linkTargets = l),
      load(_api.getDataplanes(), (dps) {
        _servers = dps;
        if (dps.isNotEmpty && _selectedServer.isEmpty) _selectedServer = dps.first.id;
      }, t('Failed to load servers')),
    ]);
  }

  void _onToast(String event, Json data) {
    if (!mounted) return;
    switch (event) {
      case 'session.started':
        _notify.success(t('Stream went live'));
      case 'session.ended':
        _set(() => _hlsOverride = null);
        _notify(t('Stream ended'), Severity.info);
      case 'session.primary_switched':
        _notify(t('Primary source lost, switched to backup'), Severity.warning);
      case 'destination.failed':
        _notify.error(t('Destination {0} failed', {'0': data['dest_name'] ?? ''}));
      case 'quota.warning':
        final limit = data.dbl('limit_bytes', 1);
        final pct = limit > 0 ? (data.dbl('used_bytes') / limit * 100).round() : 100;
        _notify(t('Bandwidth quota at {pct}%', {'pct': pct}), Severity.warning);
    }
  }

  /// Everything that hangs off the session snapshot.
  void _onSession() {
    final s = _session;
    final live = s != null;
    final delay = s?.delaySeconds ?? 0;
    final sessionChanged = live != _wasLive || s?.id != _lastSessionId;
    final delayChanged = delay != _lastDelay;
    final wentLive = live && !_wasLive;
    _set(() {
      if (sessionChanged) _recordingBusy = false;
      final override = _recordingOverride;
      if (sessionChanged || (override != null && _live.snapshotVersion > override.version)) {
        _recordingOverride = null;
      }
      if (live != _wasLive) _tab = _LiveTab.preview;
      // VOD playouts stay on the VOD panel so its Stop control remains reachable.
      if (wentLive && s.protocol != 'file') _vodInput = false;
      if (!live) _signedHlsUrl = null;
      if (delay <= 0) _outputHlsUrl = null;
      if (!_playoutActive) _runningPlayout = null;
      _wasLive = live;
      _lastSessionId = s?.id;
      _lastDelay = delay;
    });
    if (wentLive || (live && delayChanged)) unawaited(_refreshHlsUrl());
    if (sessionChanged && _playoutActive) unawaited(_loadRunningPlayout());
  }

  Future<void> _loadRunningPlayout() async {
    try {
      final playouts = await _api.listPlayouts(_id, 'running');
      if (_playoutActive) _set(() => _runningPlayout = playouts.firstOrNull);
    } catch (e) {
      debugPrint('running playout: $e');
    }
  }

  /// Fetches a fresh signed preview URL: when the stream goes live, and when
  /// the player's token expires mid-preview.
  Future<void> _refreshHlsUrl() async {
    // The delayed preview is re-granted together with the live one, so both
    // stay playable after a token expiry or a promotion.
    if ((_session?.delaySeconds ?? 0) > 0) unawaited(_refreshOutputHlsUrl());
    try {
      final url = await _api.getProjectHLSURL(_id);
      if (!_isLive) return;
      _set(() {
        // The fresh grant is resolved against the current primary, so a
        // promotion override has nothing left to add and would mask it.
        _hlsOverride = null;
        _signedHlsUrl = url;
      });
    } catch (_) {
      // The player surfaces the failure.
    }
  }

  Future<void> _refreshOutputHlsUrl() async {
    try {
      final url = await _api.getProjectHLSURL(_id, output: true);
      if ((_session?.delaySeconds ?? 0) > 0) _set(() => _outputHlsUrl = url);
    } catch (_) {
      // The delayed preview surfaces its own failure.
    }
  }

  // Destinations
  Future<void> _addDestination(CreateDestinationRequest req) async {
    await _api.createDestination(_id, req);
    unawaited(_loadDestinations());
  }

  Future<void> _saveDestination(String destId, CreateDestinationRequest r) async {
    // A link has no credentials to update; only its label is editable.
    await (r.protocol == 'project'
        ? _api.updateDestination(_id, destId, name: r.name)
        : _api.updateDestination(
            _id,
            destId,
            name: r.name,
            url: r.url,
            streamKey: r.streamKey,
            srtStreamId: r.srtStreamId,
            srtPassphrase: r.srtPassphrase,
            srtLatencyMs: r.srtLatencyMs,
            hlsSegmentSeconds: r.hlsSegmentSeconds,
            hlsPlaylistSize: r.hlsPlaylistSize,
            hlsSegmentName: r.hlsSegmentName,
            hlsPlaylistName: r.hlsPlaylistName,
          ));
    unawaited(_loadDestinations());
  }

  Future<void> _removeDestination(String destId) async {
    final ok = await confirm(
      context,
      title: t('Delete this destination?'),
      body: t('The stream will stop forwarding to this destination immediately.'),
      tone: ConfirmTone.danger,
    );
    if (!ok) return;
    try {
      await _api.deleteDestination(_id, destId);
      unawaited(_loadDestinations());
      _notify.success(t('Destination deleted'));
    } catch (_) {
      _notify.error(t('Failed to delete destination'));
    }
  }

  Future<void> _toggle(Iterable<String> ids, bool enabled) async {
    try {
      await Future.wait([for (final id in ids) _api.toggleDestination(_id, id, enabled)]);
    } catch (_) {
      _notify.error(t('Something went wrong'));
    }
    await _loadDestinations();
  }

  // VOD playout
  Future<void> _createPlayout(LoopOptions loop, DateTime at, {required String done, required String failed}) async {
    final vod = _selectedVod;
    if (vod == null) return;
    try {
      await _api.createPlayout(
        _id,
        vodId: vod.id,
        loopMode: loop.loopMode,
        loopDurationSeconds: loop.loopDurationSeconds,
        scheduledStartAt: at.toUtc().toIso8601String(),
        dataplaneId: _playoutServer.isEmpty ? null : _playoutServer,
      );
      _notify.success(done);
      _set(() => _selectedVod = null);
    } catch (_) {
      _notify.error(failed);
    }
  }

  Future<void> _stopPlayout() async {
    final playout = _runningPlayout;
    if (playout == null) return;
    try {
      await _api.cancelPlayout(_id, playout.id);
      _notify(t('Stopping VOD playout…'), Severity.info);
    } catch (_) {
      _notify.error(t('Failed to stop playout'));
    }
  }

  void _openSchedule() {
    final vod = _selectedVod;
    if (vod == null) return;
    unawaited(
      showDialog<void>(
        context: context,
        builder: (_) => SchedulePlayoutDialog(
          vod: vod,
          onSchedule: (at, loop) => _createPlayout(
            loop,
            at,
            done: t('VOD playout scheduled'),
            failed: t('Failed to schedule playout'),
          ),
        ),
      ),
    );
  }

  // Recording
  Future<void> _setAutoRecord(bool enabled) async {
    try {
      final updated = await _api.updateProject(_id, autoRecordEnabled: enabled);
      _set(() => _project = updated);
      _notify.success(enabled ? t('Auto-record enabled') : t('Auto-record disabled'));
    } catch (_) {
      _notify.error(t('Failed to update auto-record setting'));
    }
  }

  Future<void> _record({required bool start}) async {
    if (!_isLive || _recordingBusy) return;
    _set(() => _recordingBusy = true);
    try {
      final rec = await (start ? _api.startProjectRecording(_id) : _api.stopProjectRecording(_id));
      _set(() => _recordingOverride = (recording: rec, version: _live.snapshotVersion));
      _notify.success(start ? t('Recording started') : t('Recording stopped'));
      await _live.refetch();
    } catch (_) {
      _notify.error(t('Failed to update recording'));
    } finally {
      _set(() => _recordingBusy = false);
    }
  }

  // Dialogs
  void _openSettings(Project project) => unawaited(
    showDialog<void>(
      context: context,
      builder: (_) => StreamSettingsDialog(
        project: project,
        servers: _servers,
        selectedServer: _selectedServer,
        live: _live,
      ),
    ),
  );

  void _openAdd() => unawaited(
    showDialog<void>(
      context: context,
      builder: (_) => DestinationForm(onSubmit: _addDestination, linkTargets: _linkTargets),
    ),
  );

  void _openEdit(ProjectDestination dest) => unawaited(
    showDialog<void>(
      context: context,
      builder: (_) => EditDestinationDialog(
        destination: dest,
        linkTargets: _linkTargets,
        onSave: (req) => _saveDestination(dest.id, req),
        onDelete: _removeDestination,
      ),
    ),
  );

  void _openOutputs() => unawaited(
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.85),
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(16, 0, 16, 24 + MediaQuery.viewInsetsOf(context).bottom),
          child: ValueListenableBuilder(valueListenable: _revision, builder: (_, _, _) => _outputs()),
        ),
      ),
    ),
  );

  Widget _outputs() => ChannelsPanel(
    session: _session,
    destinations: _destinations,
    linkTargets: _linkTargets,
    onEdit: _openEdit,
    onAdd: _openAdd,
    onToggle: (id, enabled) => _toggle([id], enabled),
    onToggleAll: (enabled) => _toggle(_destinations.map((d) => d.id), enabled),
    source: SourcePanel(
      vodInput: _vodInput,
      selectedVod: _selectedVod,
      onClearVod: () => _set(() => _selectedVod = null),
      primary: _session?.primary,
      backup: _session?.backup,
      servers: _servers,
      playoutServer: _playoutServer,
      onPlayoutServerChange: (v) => _set(() => _playoutServer = v),
      playoutActive: _playoutActive,
      onLiveNow: (loop) => _createPlayout(
        loop,
        DateTime.now(),
        done: t('VOD playout started'),
        failed: t('Failed to start playout'),
      ),
      onSchedule: _openSchedule,
      onStopPlayout: _stopPlayout,
    ),
  );

  Widget _encoder(Project project) => LiveSourcePanel(
    projectId: _id,
    streamKey: project.streamKey,
    servers: _servers,
    selectedServer: _selectedServer,
    onServerChange: (v) => _set(() => _selectedServer = v),
    planTier: _planTier,
    livePrimaryServerId: _live.livePrimaryServerId,
    onStreamKeyRotated: (key) => _set(() => _project = _project?.withStreamKey(key)),
  );

  Widget _content(Project project) {
    final session = _session;
    if (session != null && _tab == _LiveTab.analytics) return LiveAnalyticsView(session: session);
    if (session != null && _tab == _LiveTab.preview) {
      return LiveStreamView(
        session: session,
        hlsUrl: _hlsOverride ?? _signedHlsUrl ?? '',
        outputHlsUrl: _outputHlsUrl ?? '',
        onNeedsFreshUrl: () => unawaited(_refreshHlsUrl()),
        onStopNow: () async {
          try {
            await _api.stopDelayedStream(_id);
            unawaited(_live.refetch());
          } catch (_) {
            _notify.error(t('Something went wrong'));
          }
        },
      );
    }
    if (_vodInput) {
      return VodPickerMainView(
        projectId: _id,
        selectedVod: _selectedVod,
        onSelect: (v) => _set(() => _selectedVod = v),
      );
    }
    return _encoder(project);
  }

  Widget _recordingControl() {
    final override = _recordingOverride;
    final rec = override != null ? override.recording : _session?.recording;
    return RecordingControl(
      active: rec?.status == 'recording',
      startedAt: rec?.startedAt,
      busy: _recordingBusy,
      onStart: () => _record(start: true),
      onStop: () => _record(start: false),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final project = _project;
    if (project == null) {
      return _projectError
          ? ErrorState(onRetry: _loadProject)
          : const Align(alignment: Alignment.topCenter, child: LoadingSkeleton(rows: 4));
    }
    final isBreadPlay = project.product == 'breadplay';
    final wide = MediaQuery.sizeOf(context).width >= 900;
    final analytics = _isLive && _tab == _LiveTab.analytics;
    // Phones stack the outputs under the live preview; elsewhere they open in a
    // sheet. Tablets show them beside the main view.
    final stacked = !wide && _isLive && _tab == _LiveTab.preview;
    final source = !_isLive || _tab == _LiveTab.source;
    // (tab, vod input) for each section.
    final sections = <((_LiveTab, bool), String)>[
      if (_isLive) ...[
        ((_LiveTab.preview, false), t('Preview')),
        ((_LiveTab.analytics, false), t('Live stats')),
      ],
      ((_LiveTab.source, false), t('Encoder')),
      ((_LiveTab.source, true), t('VOD playout')),
    ];
    final Widget body;
    if (isBreadPlay) {
      body = _scroll(BreadPlayPanel(project: project, source: _encoder(project)));
    } else if (wide && !analytics) {
      body = Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(flex: 65, child: _scroll(_content(project))),
          Expanded(flex: 35, child: _scroll(_outputs())),
        ],
      );
    } else {
      body = _scroll(
        stacked ? Gap(gap: 16, children: [_content(project), _outputs()]) : _content(project),
      );
    }
    return Column(
      children: [
        TopBar(
          projectName: project.name,
          startedAt: _session?.startedAt,
          isLive: _isLive,
          autoRecordEnabled: project.autoRecordEnabled,
          onAutoRecordToggle: _setAutoRecord,
          recording: _recordingControl(),
          onOpenSettings: () => _openSettings(project),
        ),
        if (!isBreadPlay)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
            child: Row(
              children: [
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Segments(
                      options: sections,
                      value: source ? (_LiveTab.source, _vodInput) : (_tab, false),
                      onChanged: (v) => _set(() {
                        _tab = v.$1;
                        if (v.$1 == _LiveTab.source) _vodInput = v.$2;
                      }),
                    ),
                  ),
                ),
                if (!wide && !stacked && !analytics)
                  TextButton(onPressed: _openOutputs, child: Text(t('Destinations'))),
              ],
            ),
          ),
        if (_live.error != null)
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(top: 8),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            color: c.warningDim,
            child: Muted(t('Connection lost — reconnecting…'), size: 12, color: c.warning),
          ),
        Expanded(child: body),
      ],
    );
  }

  static Widget _scroll(Widget child) => SingleChildScrollView(
    padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
    child: Center(
      child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 760), child: child),
    ),
  );
}
