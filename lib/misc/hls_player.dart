import 'dart:async';

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';

import '../components/ui/widgets.dart';
import '../i18n.dart';
import '../theme/palette.dart';

/// What to do about a stream that failed to load or broke off.
enum PlaybackFailure { regrant, tooManyViewers, retry }

/// The platform players report failures without an HTTP status, so the playlist
/// is requested once more to learn why: 403 means the token expired or the
/// preview session hit its duration cap, 429 is the per-stream viewer cap, and
/// anything else is worth retrying.
Future<PlaybackFailure> classifyFailure(http.Client client, Uri uri) async {
  try {
    final res = await client.send(http.Request('GET', uri)).timeout(const Duration(seconds: 8));
    unawaited(res.stream.listen(null).cancel());
    return switch (res.statusCode) {
      403 => PlaybackFailure.regrant,
      429 => PlaybackFailure.tooManyViewers,
      _ => PlaybackFailure.retry,
    };
  } catch (_) {
    return PlaybackFailure.retry;
  }
}

class HLSPlayer extends StatefulWidget {
  const HLSPlayer({super.key, required this.src, this.live = false, this.muted = false, this.onNeedsFreshUrl});

  final String src;
  final bool live, muted;

  /// Called when the server rejects our token (403). The parent re-fetches a
  /// grant; the new src flows back down and the player is rebuilt.
  final VoidCallback? onNeedsFreshUrl;

  @override
  State<HLSPlayer> createState() => _HLSPlayerState();
}

class _HLSPlayerState extends State<HLSPlayer> with WidgetsBindingObserver {
  static const _retryDelay = Duration(seconds: 2);
  static const _hideDelay = Duration(seconds: 3);

  final _client = http.Client();
  final _controller = ValueNotifier<VideoPlayerController?>(null);
  final _regrants = <DateTime>[];
  Timer? _retryTimer, _hideTimer;
  int _generation = 0;
  String? _error;
  bool _showControls = true;
  late bool _muted = widget.muted;
  bool _resumeOnForeground = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_load());
  }

  @override
  void didUpdateWidget(HLSPlayer old) {
    super.didUpdateWidget(old);
    if (old.src != widget.src) unawaited(_load());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      _resumeOnForeground = _controller.value?.value.isPlaying ?? false;
      unawaited(_controller.value?.pause());
    } else if (state == AppLifecycleState.resumed && _resumeOnForeground) {
      _resumeOnForeground = false;
      _play();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _generation++;
    _retryTimer?.cancel();
    _hideTimer?.cancel();
    unawaited(_controller.value?.dispose());
    _controller.dispose();
    _client.close();
    super.dispose();
  }

  /// Builds a fresh platform player. Loading a live playlist starts at the live
  /// edge, so this is also how a paused live stream resumes.
  Future<void> _load() async {
    final generation = ++_generation;
    _retryTimer?.cancel();
    final old = _controller.value;
    _controller.value = null;
    unawaited(old?.dispose());
    if (_error != null) setState(() => _error = null);
    if (widget.src.isEmpty) return;

    final controller = VideoPlayerController.networkUrl(
      Uri.parse(widget.src),
      formatHint: VideoFormat.hls,
      videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true),
    );
    try {
      await controller.initialize();
      if (generation != _generation) return unawaited(controller.dispose());
      await controller.setVolume(_muted ? 0 : 1);
      await controller.play();
    } catch (_) {
      unawaited(controller.dispose());
      if (generation == _generation) unawaited(_recover(generation));
      return;
    }
    if (generation != _generation) return unawaited(controller.dispose());
    controller.addListener(() {
      if (generation == _generation && controller.value.hasError) unawaited(_recover(generation));
    });
    _controller.value = controller;
    setState(() {});
    _scheduleHide();
  }

  Future<void> _recover(int generation) async {
    _generation++; // One recovery per failure: later events of this player are ignored.
    final mine = _generation;
    final failure = await classifyFailure(_client, Uri.parse(widget.src));
    if (!mounted || mine != _generation) return;
    switch (failure) {
      case PlaybackFailure.regrant:
        _requestFreshUrl();
      case PlaybackFailure.tooManyViewers:
        // The cap is per stream, shared across every project member, so the
        // open sessions may well belong to a colleague.
        setState(
          () => _error = t('Too many people are previewing this stream right now. Try again in a moment.'),
        );
      case PlaybackFailure.retry:
        // Right after a VOD playout starts the data plane is still downloading
        // the file and the playlist 404s for a while.
        _retryTimer = Timer(_retryDelay, _load);
    }
  }

  /// Cap re-grants so a persistent 403 cannot spin the API.
  void _requestFreshUrl() {
    final now = DateTime.now();
    _regrants.removeWhere((at) => now.difference(at) >= const Duration(minutes: 1));
    if (_regrants.length >= 3 || widget.onNeedsFreshUrl == null) {
      setState(() => _error = t('Preview session could not be renewed.'));
      return;
    }
    _regrants.add(now);
    widget.onNeedsFreshUrl!();
  }

  void _play() {
    if (widget.live) {
      unawaited(_load());
    } else {
      unawaited(_controller.value?.play());
    }
  }

  void _togglePlay() {
    final controller = _controller.value;
    if (controller == null) return;
    if (controller.value.isPlaying) {
      unawaited(controller.pause());
    } else {
      _play();
    }
    _scheduleHide();
  }

  void _toggleMute() {
    setState(() => _muted = !_muted);
    unawaited(_controller.value?.setVolume(_muted ? 0 : 1));
    _scheduleHide();
  }

  void _scheduleHide() {
    _hideTimer?.cancel();
    if (!_showControls) setState(() => _showControls = true);
    _hideTimer = Timer(_hideDelay, () {
      if (_controller.value?.value.isPlaying ?? false) setState(() => _showControls = false);
    });
  }

  Future<void> _fullscreen() async {
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    await SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    if (mounted) {
      await Navigator.of(context, rootNavigator: true).push(
        MaterialPageRoute<void>(
          fullscreenDialog: true,
          builder: (context) => Scaffold(
            backgroundColor: Colors.black,
            body: GestureDetector(
              onTap: () => Navigator.pop(context),
              child: ValueListenableBuilder(
                valueListenable: _controller,
                builder: (_, controller, _) => controller == null
                    ? const Center(child: Spinner())
                    : SizedBox.expand(child: _video(controller)),
              ),
            ),
          ),
        ),
      );
    }
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    await SystemChrome.setPreferredOrientations([]);
  }

  Widget _video(VideoPlayerController controller) => Center(
    child: AspectRatio(
      aspectRatio: controller.value.aspectRatio,
      child: VideoPlayer(controller),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final controller = _controller.value;
    Widget control(String label, IconData icon, VoidCallback onPressed) => IconButton(
      tooltip: label,
      onPressed: onPressed,
      icon: Icon(icon, color: Colors.white, size: 22, shadows: const [Shadow(blurRadius: 6)]),
    );
    return ColoredBox(
      color: Colors.black,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (controller != null)
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _showControls ? _togglePlay : _scheduleHide,
              child: _video(controller),
            ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                spacing: 8,
                children: [
                  Strong(t('Playback error'), color: context.c.danger),
                  Muted(_error!, align: TextAlign.center, color: darkScheme.textMuted),
                ],
              ),
            )
          else if (controller == null && widget.src.isNotEmpty)
            Center(child: Muted(t('Loading stream...'), size: 14, color: darkScheme.textMuted))
          else if (controller != null && _showControls)
            Positioned(
              left: 4,
              right: 4,
              bottom: 2,
              child: ValueListenableBuilder(
                valueListenable: controller,
                builder: (_, value, _) => Row(
                  children: [
                    control(
                      value.isPlaying ? t('Pause') : t('Play'),
                      value.isPlaying ? Icons.pause : Icons.play_arrow,
                      _togglePlay,
                    ),
                    control(
                      _muted ? t('Unmute') : t('Mute'),
                      _muted ? Icons.volume_off : Icons.volume_up,
                      _toggleMute,
                    ),
                    const Spacer(),
                    control(t('Fullscreen'), Icons.fullscreen, _fullscreen),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
