import 'package:material_ui/material_ui.dart';

import '../../components/ui/widgets.dart';
import '../../i18n.dart';
import '../../theme/palette.dart';
import '../../types/destination.dart';
import '../../types/media.dart';
import '../../utils/api.dart';
import 'service_form.dart';
import 'services/services.dart';

/// Maps a destination save failure to user copy. A rejected project link
/// arrives as a 400 whose message is the server's reason code.
String destinationSaveErrorMessage(Object err) {
  if (err is ApiException && err.status == 402) {
    return t(
      "You've reached the destination limit for this project. Upgrade your plan to add more destinations per project.",
    );
  }
  final msg = err is ApiException ? err.message : '';
  if (msg.contains('link_loop')) return t('This link would create a loop');
  if (msg.contains('link_permission_revoked')) return t('You no longer manage the target project');
  return msg.isNotEmpty ? msg : t('Failed to add destination. Please try again.');
}

/// Client-side checks before a destination is sent; null when it may be sent.
String? validateService(ServiceDef def, ServiceSettings s) {
  if (def.protocol == 'srt' && srtUrlMissingPort(s.url)) {
    return t('SRT URL must include a port, e.g. srt://example.com:6000');
  }
  if (def.protocol == 'hls' && !s.url.startsWith('https://')) return t('Upload URL must start with https://');
  return null;
}

CreateDestinationRequest buildServiceRequest(ServiceDef def, String name, ServiceSettings s) {
  final isSrt = def.protocol == 'srt';
  final hls = def.protocol == 'hls' ? s.hls : null;
  return CreateDestinationRequest(
    serviceId: def.id,
    name: name.isEmpty ? def.name : name,
    url: s.url,
    streamKey: s.streamKey,
    protocol: def.protocol,
    srtStreamId: isSrt ? s.srtStreamId : null,
    srtPassphrase: isSrt && s.srtPassphrase.isNotEmpty ? s.srtPassphrase : null,
    srtLatencyMs: isSrt ? int.tryParse(s.srtLatencyMs) : null,
    hlsSegmentSeconds: hls?.hlsSegmentSeconds,
    hlsPlaylistSize: hls?.hlsPlaylistSize,
    hlsSegmentName: hls?.hlsSegmentName,
    hlsPlaylistName: hls?.hlsPlaylistName,
    isCustom: customServices.contains(def.id),
  );
}

enum _Tab { services, custom, projects, play }

class DestinationForm extends StatefulWidget {
  const DestinationForm({super.key, required this.onSubmit, required this.linkTargets});

  final Future<void> Function(CreateDestinationRequest) onSubmit;
  final List<LinkTarget> linkTargets;

  @override
  State<DestinationForm> createState() => _DestinationFormState();
}

class _DestinationFormState extends State<DestinationForm> {
  final _name = TextEditingController();
  _Tab _tab = _Tab.services;
  ServiceDef _def = services.first;
  late ServiceSettings _settings = _def.init();
  String? _error, _projectId, _dataplaneId;

  bool get _isLink => _tab == _Tab.projects || _tab == _Tab.play;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  List<ServiceDef> _pool(_Tab tab) => [
    for (final s in services)
      if (customServices.contains(s.id) == (tab == _Tab.custom)) s,
  ];

  void _select(ServiceDef def) => setState(() {
    _def = def;
    _settings = def.init();
    _name.clear();
    _error = null;
  });

  void _setTab(_Tab tab) {
    if (tab == _tab) return;
    setState(() {
      _tab = tab;
      _projectId = _dataplaneId = null;
    });
    // Keep the selection in the visible pool, else submit sends the other tab's service.
    if (!_isLink && !_pool(tab).contains(_def)) _select(_pool(tab).first);
  }

  Future<void> _submit(LinkTarget? project) async {
    final CreateDestinationRequest req;
    if (_isLink) {
      req = CreateDestinationRequest(
        name: _name.text.isEmpty ? project!.name : _name.text,
        serviceId: 'project',
        url: '',
        streamKey: '',
        protocol: 'project',
        isCustom: false,
        targetProjectId: project!.projectId,
        targetDataplaneId: _dataplaneId,
      );
    } else {
      final invalid = validateService(_def, _settings);
      if (invalid != null) return setState(() => _error = invalid);
      req = buildServiceRequest(_def, _name.text, _settings);
    }
    setState(() => _error = null);
    try {
      await widget.onSubmit(req);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) setState(() => _error = destinationSaveErrorMessage(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final targets = [
      for (final p in widget.linkTargets)
        if ((p.product == 'breadplay') == (_tab == _Tab.play)) p,
    ];
    final project = targets.where((p) => p.projectId == _projectId).firstOrNull;
    return AppDialog(
      title: t('Add Destination'),
      actions: [
        const CancelButton(),
        BusyButton(
          label: t('Add'),
          onPressed: _isLink && (project == null || _dataplaneId == null) ? null : () => _submit(project),
        ),
      ],
      child: Gap(
        gap: 14,
        children: [
          Segments(
            options: [
              (_Tab.services, t('Services')),
              (_Tab.custom, t('Custom')),
              (_Tab.projects, t('Projects')),
              (_Tab.play, i18n.translate('Play', const {}, 'BreadPlay destination tab')),
            ],
            value: _tab,
            onChanged: _setTab,
          ),
          if (_isLink && targets.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: Muted(
                _tab == _Tab.play ? t('No BreadPlay projects you can link to') : t('No projects you can link to'),
                align: TextAlign.center,
                italic: true,
              ),
            )
          else if (_isLink) ...[
            SelectField<String>(
              label: t('Project'),
              value: _projectId,
              options: [for (final p in targets) (p.projectId, p.name)],
              onChanged: (v) => setState(() {
                _projectId = v;
                _dataplaneId = null;
              }),
            ),
            SelectField<String>(
              label: t('Server'),
              value: _dataplaneId,
              options: [for (final dp in project?.dataplanes ?? const <LinkTargetDataplane>[]) (dp.id, dp.name)],
              onChanged: project == null ? null : (v) => setState(() => _dataplaneId = v),
            ),
          ] else
            GridView.extent(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              maxCrossAxisExtent: 104,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              childAspectRatio: 1.02,
              children: [
                for (final s in _pool(_tab))
                  Semantics(
                    selected: s == _def,
                    button: true,
                    child: Panel(
                      radius: 10,
                      padding: const EdgeInsets.all(8),
                      color: s == _def ? c.accentDim : null,
                      borderColor: s == _def ? c.accent : null,
                      onTap: () => _select(s),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        spacing: 5,
                        children: [
                          ServiceIcon(s.id, size: 26, logo: true, color: s == _def ? c.accent : null),
                          Muted(s.name, size: 11, maxLines: 1, color: s == _def ? c.text : null),
                          Muted(s.protocol.toUpperCase(), size: 9, color: c.accent),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          Field(
            controller: _name,
            label: t('Name (optional)'),
            hint: _isLink ? project?.name : _def.name,
          ),
          if (!_isLink)
            ServiceForm(
              key: ValueKey(_def.id),
              def: _def,
              settings: _settings,
              onChanged: () => setState(() {}),
            ),
          if (_error != null) InlineAlert(_error!, color: c.danger),
        ],
      ),
    );
  }
}
