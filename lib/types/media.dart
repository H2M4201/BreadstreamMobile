import '../utils/json.dart';

/// Ingest server visible to users.
class DataPlane {
  DataPlane.fromJson(Json j)
    : id = j.str('id'),
      name = j.str('name'),
      region = j.str('region'),
      isOnline = j.boolean('is_online'),
      capacityMaxStreams = j.integer('capacity_max_streams'),
      version = j.str('version'),
      publicRtmpUrl = j.str('public_rtmp_url'),
      publicRtmpsUrl = j.str('public_rtmps_url'),
      publicSrtUrl = j.str('public_srt_url'),
      publicHostname = j.str('public_hostname'),
      srtPassphrase = j.strN('srt_passphrase'),
      isFull = j.boolean('is_full');

  final String id, name, region, version;
  final bool isOnline;
  final int capacityMaxStreams;
  final String publicRtmpUrl, publicRtmpsUrl, publicSrtUrl, publicHostname;
  final String? srtPassphrase;

  /// Marked full by the fleet loop: visible but not selectable.
  final bool isFull;
}

class VodAsset {
  VodAsset.fromJson(Json j)
    : id = j.str('id'),
      userId = j.str('userId'),
      projectId = j.strN('projectId'),
      name = j.str('name'),
      originalFilename = j.str('originalFilename'),
      sizeBytes = j.integer('sizeBytes'),
      durationMs = j.integer('durationMs'),
      purpose = j.str('purpose'),
      status = j.str('status'),
      errorMessage = j.strN('errorMessage'),
      createdAt = j.str('createdAt');

  final String id, userId, name, originalFilename, purpose, createdAt;

  /// uploading | ready | error
  final String status;
  final String? projectId, errorMessage;
  final int sizeBytes, durationMs;
}

class VodPlayout {
  VodPlayout.fromJson(Json j)
    : id = j.str('id'),
      vodId = j.str('vodId'),
      loopMode = j.str('loopMode'),
      status = j.str('status'),
      dataplaneId = j.strN('dataplaneId'),
      sessionId = j.strN('sessionId');

  final String id, vodId, loopMode, status;
  final String? dataplaneId, sessionId;
}

class DisconnectProtection {
  DisconnectProtection.fromJson(Json j)
    : mode = j.strN('mode'),
      fallbackAssetId = j.strN('fallbackAssetId'),
      holdSeconds = j.integerN('holdSeconds'),
      maxFallbackAssetMB = j.integer('maxFallbackAssetMB');

  /// off | hold_last_segment | emergency_playback
  final String? mode;
  final String? fallbackAssetId;
  final int? holdSeconds;

  /// Fallback-video size limit (MB) from the project owner's plan;
  /// 0 = emergency playback unavailable.
  final int maxFallbackAssetMB;
}

class Recording {
  Recording.fromJson(Json j)
    : id = j.str('id'),
      sessionId = j.strN('session_id'),
      isWinner = j.booleanN('is_winner'),
      status = j.str('status'),
      objectKey = j.str('object_key'),
      sizeBytes = j.integer('size_bytes'),
      startedAt = j.str('started_at'),
      endedAt = j.strN('ended_at'),
      discardAt = j.strN('discard_at'),
      durationSeconds = j.integerN('duration_seconds'),
      projectName = j.strN('project_name');

  final String id, status, objectKey, startedAt;
  final String? sessionId, endedAt, discardAt, projectName;
  final bool? isWinner;
  final int sizeBytes;
  final int? durationSeconds;
}

class PlanInfo {
  PlanInfo.fromJson(Json j)
    : plan = j.str('plan'),
      retentionDays = j.integer('retention_days'),
      maxRecordingSeconds = j.integer('max_recording_seconds'),
      maxStorageBytes = j.integer('max_storage_bytes');

  final String plan;
  final int retentionDays, maxRecordingSeconds, maxStorageBytes;
}

class BreadPlayChannel {
  BreadPlayChannel.fromJson(Json j)
    : accessMode = j.str('accessMode', 'public'),
      allowedDomains = j.strings('allowedDomains'),
      playUrl = j.str('playUrl'),
      embedCode = j.str('embedCode'),
      signingKey = j.strN('signingKey'),
      hoursUsed = j.dbl('hoursUsed'),
      hoursLimit = j.dbl('hoursLimit'),
      maxChannels = j.integer('maxChannels');

  /// public | domain | private
  final String accessMode;
  final List<String> allowedDomains;
  final String playUrl, embedCode;
  final String? signingKey;
  final double hoursUsed, hoursLimit;
  final int maxChannels;
}

class PullKey {
  PullKey.fromJson(Json j)
    : id = j.str('id'),
      label = j.str('label'),
      protocol = j.str('protocol'),
      key = j.str('key'),
      maxConcurrentViewers = j.integerN('maxConcurrentViewers');

  final String id, label, protocol, key;
  final int? maxConcurrentViewers;
}

typedef LinkTargetDataplane = ({String id, String name, String region});

/// A target of a project-link destination: another project the user manages,
/// with the ingest servers it can receive a linked stream on.
class LinkTarget {
  LinkTarget.fromJson(Json j)
    : projectId = j.str('projectId'),
      name = j.str('name'),
      product = j.str('product'),
      dataplanes = j.list('dataplanes', (d) => (id: d.str('id'), name: d.str('name'), region: d.str('region')));

  final String projectId, name, product;
  final List<LinkTargetDataplane> dataplanes;
}
