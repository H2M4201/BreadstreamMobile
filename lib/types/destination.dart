import '../utils/json.dart';

class ProjectDestination {
  ProjectDestination.fromJson(Json j)
    : id = j.str('id'),
      projectId = j.str('projectId'),
      name = j.str('name'),
      serviceId = j.str('serviceId'),
      url = j.str('url'),
      streamKey = j.str('streamKey'),
      protocol = j.str('protocol', 'rtmp'),
      srtStreamId = j.str('srtStreamId'),
      srtLatencyMs = j.integerN('srtLatencyMs'),
      hlsSegmentSeconds = j.integerN('hlsSegmentSeconds'),
      hlsPlaylistSize = j.integerN('hlsPlaylistSize'),
      hlsSegmentName = j.strN('hlsSegmentName'),
      hlsPlaylistName = j.strN('hlsPlaylistName'),
      isEnabled = j.boolean('isEnabled'),
      isCustom = j.boolean('isCustom'),
      targetProjectId = j.strN('targetProjectId'),
      targetDataplaneId = j.strN('targetDataplaneId');

  final String id, projectId, name, serviceId, url, streamKey, srtStreamId;

  /// rtmp | srt | hls | project
  final String protocol;
  final int? srtLatencyMs, hlsSegmentSeconds, hlsPlaylistSize;
  final String? hlsSegmentName, hlsPlaylistName;
  final bool isEnabled, isCustom;

  /// Set on link destinations: the project this one forwards into, and the
  /// ingest server there that receives the stream.
  final String? targetProjectId, targetDataplaneId;
}

class CreateDestinationRequest {
  const CreateDestinationRequest({
    required this.name,
    required this.serviceId,
    required this.url,
    required this.streamKey,
    required this.protocol,
    required this.isCustom,
    this.srtStreamId,
    this.srtPassphrase,
    this.srtLatencyMs,
    this.hlsSegmentSeconds,
    this.hlsPlaylistSize,
    this.hlsSegmentName,
    this.hlsPlaylistName,
    this.targetProjectId,
    this.targetDataplaneId,
  });

  final String name, serviceId, url, streamKey, protocol;
  final bool isCustom;
  final String? srtStreamId, srtPassphrase;
  final int? srtLatencyMs, hlsSegmentSeconds, hlsPlaylistSize;
  final String? hlsSegmentName, hlsPlaylistName;
  final String? targetProjectId, targetDataplaneId;

  /// Absent optionals are omitted rather than sent as null.
  Json toJson() => {
    'name': name,
    'serviceId': serviceId,
    'url': url,
    'streamKey': streamKey,
    'protocol': protocol,
    'isCustom': isCustom,
    'srtStreamId': ?srtStreamId,
    'srtPassphrase': ?srtPassphrase,
    'srtLatencyMs': ?srtLatencyMs,
    'hlsSegmentSeconds': ?hlsSegmentSeconds,
    'hlsPlaylistSize': ?hlsPlaylistSize,
    'hlsSegmentName': ?hlsSegmentName,
    'hlsPlaylistName': ?hlsPlaylistName,
    'targetProjectId': ?targetProjectId,
    'targetDataplaneId': ?targetDataplaneId,
  };
}
