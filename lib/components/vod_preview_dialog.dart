import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';

import '../i18n.dart';
import '../theme/palette.dart';
import 'ui/widgets.dart';

/// [loadPreview] fetches the short-lived playback URL each time the dialog
/// opens, so an expired presigned URL is never reused.
Future<void> showVodPreview(BuildContext context, String title, Future<String> Function() loadPreview) =>
    showDialog<void>(
      context: context,
      builder: (_) => _VodPreviewDialog(title: title, loadPreview: loadPreview),
    );

class _VodPreviewDialog extends StatefulWidget {
  const _VodPreviewDialog({required this.title, required this.loadPreview});

  final String title;
  final Future<String> Function() loadPreview;

  @override
  State<_VodPreviewDialog> createState() => _VodPreviewDialogState();
}

class _VodPreviewDialogState extends State<_VodPreviewDialog> {
  VideoPlayerController? _controller;
  bool _error = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    try {
      final url = await widget.loadPreview();
      if (!mounted) return;
      final controller = _controller = VideoPlayerController.networkUrl(Uri.parse(url));
      await controller.initialize();
      if (!mounted) return;
      setState(() {});
      await controller.play();
    } catch (_) {
      if (mounted) setState(() => _error = true);
    }
  }

  @override
  void dispose() {
    unawaited(_controller?.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    final ready = controller != null && controller.value.isInitialized;
    return AppDialog(
      title: widget.title,
      child: _error
          ? Padding(
              padding: const EdgeInsets.symmetric(vertical: 40),
              child: Muted(
                t('Failed to load preview. Please try again.'),
                color: context.c.danger,
                align: TextAlign.center,
              ),
            )
          : !ready
          ? const CenteredSpinner(padding: 48)
          : Gap(
              gap: 4,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: AspectRatio(aspectRatio: controller.value.aspectRatio, child: VideoPlayer(controller)),
                ),
                Row(
                  children: [
                    ValueListenableBuilder(
                      valueListenable: controller,
                      builder: (_, value, _) => IconButton(
                        tooltip: value.isPlaying ? t('Pause') : t('Play'),
                        icon: Icon(value.isPlaying ? Icons.pause : Icons.play_arrow),
                        onPressed: () => value.isPlaying ? controller.pause() : controller.play(),
                      ),
                    ),
                    Expanded(child: VideoProgressIndicator(controller, allowScrubbing: true)),
                  ],
                ),
              ],
            ),
    );
  }
}
