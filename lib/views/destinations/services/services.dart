import 'package:flutter_svg/flutter_svg.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../../theme/palette.dart';

typedef HlsFields = ({
  int? hlsSegmentSeconds,
  int? hlsPlaylistSize,
  String? hlsSegmentName,
  String? hlsPlaylistName,
});

/// Form values of a destination, kept as typed.
class ServiceSettings {
  ServiceSettings({this.url = '', this.streamKey = ''});

  String url, streamKey;
  String srtStreamId = '', srtPassphrase = '', srtLatencyMs = '200';
  String hlsSegmentSeconds = '2', hlsPlaylistSize = '6', hlsSegmentName = '', hlsPlaylistName = '';

  /// Turns the strings into the request fields; blank means the default. The
  /// names pass through as typed so an edit can clear them.
  HlsFields get hls {
    int? n(String v) => switch (int.tryParse(v)) {
      null || 0 => null,
      final i => i,
    };
    return (
      hlsSegmentSeconds: n(hlsSegmentSeconds),
      hlsPlaylistSize: n(hlsPlaylistSize),
      hlsSegmentName: hlsSegmentName.trim(),
      hlsPlaylistName: hlsPlaylistName.trim(),
    );
  }
}

class ServiceDef {
  const ServiceDef(this.id, this.name, this.icon, this.urlTemplate, {this.protocol = 'rtmp'}) : material = null;
  const ServiceDef.material(this.id, this.name, this.material, this.urlTemplate, {this.protocol = 'rtmp'})
    : icon = null;

  final String id, name, urlTemplate;

  /// rtmp | srt | hls
  final String protocol;
  final FaIconData? icon;
  final IconData? material;

  ServiceSettings init() => ServiceSettings(url: urlTemplate);
}

/// Order determines display order in the picker.
final List<ServiceDef> services = [
  const ServiceDef('youtube', 'YouTube', FontAwesomeIcons.youtube, 'rtmp://a.rtmp.youtube.com/live2'),
  const ServiceDef(
    'youtube-backup',
    'YouTube Backup',
    FontAwesomeIcons.youtube,
    'rtmp://b.rtmp.youtube.com/live2?backup=1',
  ),
  const ServiceDef('twitch', 'Twitch', FontAwesomeIcons.twitch, 'rtmp://live.twitch.tv/app'),
  const ServiceDef('facebook', 'Facebook', FontAwesomeIcons.facebook, 'rtmps://live-api-s.facebook.com:443/rtmp'),
  const ServiceDef('tiktok', 'TikTok', FontAwesomeIcons.tiktok, 'rtmp://push.tiktokcdn.com/third'),
  const ServiceDef('instagram', 'Instagram', FontAwesomeIcons.instagram, 'rtmps://live-upload.instagram.com:443/rtmp'),
  const ServiceDef(
    'kick',
    'Kick',
    FontAwesomeIcons.kickstarterK,
    'rtmp://fa723fc1b171.global-contribute.live-video.net/app',
  ),
  const ServiceDef('rumble', 'Rumble', FontAwesomeIcons.video, 'rtmp://live.rumble.com/live'),
  const ServiceDef('trovo', 'Trovo', FontAwesomeIcons.mixer, 'rtmp://livepush.trovo.live/live'),
  const ServiceDef('dlive', 'DLive', FontAwesomeIcons.dailymotion, 'rtmp://stream.dlive.tv/live'),
  const ServiceDef('restream', 'Restream', FontAwesomeIcons.cloud, 'rtmp://live.restream.io/live'),
  const ServiceDef('twitterx', 'Twitter/X', FontAwesomeIcons.xTwitter, 'rtmps://ingest.pscp.tv:443/x'),
  const ServiceDef('vimeo', 'Vimeo', FontAwesomeIcons.vimeoV, 'rtmps://rtmp.cloud.vimeo.com:443/live'),
  const ServiceDef('linkedin', 'LinkedIn', FontAwesomeIcons.linkedin, 'rtmps://stream.linkedin.com:443/live'),
  const ServiceDef('telegram', 'Telegram', FontAwesomeIcons.telegram, 'rtmp://dc4-1.rtmp.t.me/s'),
  const ServiceDef(
    'dailymotion',
    'Dailymotion',
    FontAwesomeIcons.dailymotion,
    'rtmp://publish.dailymotion.com/publish',
  ),
  const ServiceDef('nimotv', 'NimoTV', FontAwesomeIcons.nimblr, 'rtmp://txpush.rtmp.nimo.tv/live'),
  const ServiceDef('picartotv', 'PicartoTV', FontAwesomeIcons.patreon, 'rtmp://live.picarto.tv/golive'),
  const ServiceDef.material('livepush', 'Livepush', Icons.ondemand_video, 'rtmp://live.livepush.io/live'),
  const ServiceDef.material('custom-rtmp', 'Custom RTMP', Icons.settings_input_antenna, ''),
  const ServiceDef.material('srt', 'SRT', Icons.settings_input_antenna, '', protocol: 'srt'),
  const ServiceDef.material('hls-custom', 'HLS upload', Icons.cloud_upload, '', protocol: 'hls'),
  const ServiceDef(
    'youtube-hls',
    'YouTube (HLS)',
    FontAwesomeIcons.youtube,
    'https://a.upload.youtube.com/http_upload_hls?cid={key}&copy=0&file={file}',
    protocol: 'hls',
  ),
];

final _byId = {for (final s in services) s.id: s};

ServiceDef? serviceById(String? id) => _byId[id];

const customServices = ['custom-rtmp', 'srt', 'hls-custom'];

const _logos = {
  'dailymotion': 'dailymotion',
  'dlive': 'dlive',
  'kick': 'kick',
  'livepush': 'livepush',
  'nimotv': 'nimo-tv',
  'picartotv': 'picarto-tv',
  'restream': 'restream',
  'rumble': 'rumble',
  'telegram': 'telegram',
  'trovo': 'trovo',
};

class ServiceIcon extends StatelessWidget {
  const ServiceIcon(this.serviceId, {super.key, this.size = 20, this.color, this.logo = false});

  final String serviceId;
  final double size;
  final Color? color;

  /// Prefer the full-colour logo when there is one.
  final bool logo;

  @override
  Widget build(BuildContext context) {
    final color = this.color ?? context.c.textMuted;
    final file = logo ? _logos[serviceId] : null;
    if (file != null) return SvgPicture.asset('assets/logos/$file.svg', width: size, height: size);
    final def = serviceById(serviceId);
    if (def?.icon != null) return FaIcon(def!.icon, size: size * 0.9, color: color);
    return Icon(def?.material ?? Icons.rss_feed, size: size, color: color);
  }
}
