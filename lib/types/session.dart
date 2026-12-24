import '../utils/json.dart';

class Reader {
  Reader.fromJson(Json j)
    : readerId = j.str('reader_id'),
      sourceIp = j.str('source_ip'),
      protocol = j.str('protocol'),
      egressKbps = j.dbl('egress_kbps'),
      startedAtUnix = j.integer('started_at_unix'),
      state = j.str('state'),
      packetLossPct = j.dblN('packet_loss_pct'),
      rttMs = j.dblN('rtt_ms'),
      droppedFrames = j.integerN('dropped_frames');

  final String readerId, sourceIp, protocol, state;
  final double egressKbps;
  final int startedAtUnix;
  final double? packetLossPct, rttMs;
  final int? droppedFrames;
}

class ActiveRecording {
  const ActiveRecording({required this.id, required this.status, this.startedAt});

  ActiveRecording.fromJson(Json j) : id = j.str('id'), status = j.str('status'), startedAt = j.strN('started_at');

  final String id, status;
  final String? startedAt;
}

class IngressEndpoint {
  IngressEndpoint.fromJson(Json j)
    : connected = j.boolean('connected'),
      edgeNode = j.str('edge_node'),
      hostname = j.str('hostname'),
      dataPlaneId = j.str('data_plane_id'),
      protocol = j.str('protocol'),
      bitrateKbps = j.dbl('bitrate_kbps'),
      startedAt = j.strN('started_at'),
      packetLossPct = j.dblN('packet_loss_pct'),
      rttMs = j.dblN('rtt_ms'),
      droppedFrames = j.integerN('dropped_frames');

  final bool connected;
  final String edgeNode, hostname, dataPlaneId, protocol;
  final double bitrateKbps;
  final String? startedAt;

  /// Transport health from the broadcaster's ingest socket (SRT only).
  final double? packetLossPct, rttMs;
  final int? droppedFrames;
}

class SessionDestination {
  SessionDestination.fromJson(Json j)
    : id = j.str('id'),
      name = j.str('name'),
      serviceId = j.strN('service_id'),
      protocol = j.strN('protocol'),
      status = j.str('status'),
      egressKbps = j.dblN('egress_kbps'),
      packetLossPct = j.dblN('packet_loss_pct'),
      rttMs = j.dblN('rtt_ms'),
      droppedFrames = j.integerN('dropped_frames'),
      lastError = j.strN('last_error');

  final String id, name;
  final String? serviceId, protocol;

  /// pending | active | reconnecting | failed | inactive | unsupported_codec
  final String status;
  final double? egressKbps, packetLossPct, rttMs;
  final int? droppedFrames;

  /// Data-plane failure reason for a failed destination (e.g. target_busy).
  final String? lastError;
}

class ActiveSession {
  ActiveSession.fromJson(Json j)
    : id = j.str('id'),
      projectId = j.str('project_id'),
      protocol = j.str('protocol'),
      startedAt = j.str('started_at'),
      bytesReceived = j.integer('ingress_bytes'),
      currentBitrateKbps = j.dbl('current_bitrate_kbps'),
      videoCodec = j.strN('video_codec'),
      audioCodec = j.strN('audio_codec'),
      streamKey = j.strN('stream_key'),
      destinations = j.list('destinations', SessionDestination.fromJson),
      readers = j.list('readers', Reader.fromJson),
      viewerCount = j.integer('viewer_count'),
      primary = j.obj('primary', IngressEndpoint.fromJson),
      backup = j.obj('backup', IngressEndpoint.fromJson),
      recording = j.obj('recording', ActiveRecording.fromJson),
      delaySeconds = j.integer('delay_seconds'),
      delayHeldSeconds = j.dbl('delay_held_seconds'),
      delayRemainingSeconds = j.dbl('delay_remaining_seconds'),
      emergencyDegraded = j.boolean('emergency_degraded'),
      delayFinishing = j.boolean('delay_finishing');

  final String id, projectId, protocol, startedAt;
  final int bytesReceived, viewerCount;
  final double currentBitrateKbps;
  final String? videoCodec, audioCodec, streamKey;
  final List<SessionDestination> destinations;
  final List<Reader> readers;
  final IngressEndpoint? primary, backup;
  final ActiveRecording? recording;

  /// Stream delay (0 = off).
  final int delaySeconds;
  final double delayHeldSeconds, delayRemainingSeconds;
  final bool emergencyDegraded, delayFinishing;
}

class StreamSession {
  StreamSession.fromJson(Json j)
    : id = j.str('id'),
      projectId = j.strN('project_id'),
      projectName = j.strN('project_name'),
      protocol = j.str('protocol'),
      startedAt = j.str('started_at'),
      endedAt = j.str('ended_at'),
      durationSeconds = j.integer('duration_seconds'),
      avgBitrateKbps = j.dbl('avg_bitrate_kbps'),
      peakBitrateKbps = j.dbl('peak_bitrate_kbps'),
      ingressBytes = j.integer('ingress_bytes'),
      egressBytes = j.integer('egress_bytes'),
      destinationCount = j.integer('destination_count'),
      sourceProjectId = j.strN('source_project_id'),
      sourceProjectName = j.strN('source_project_name');

  final String id, protocol, startedAt, endedAt;
  final String? projectId, projectName;
  final int durationSeconds, ingressBytes, egressBytes, destinationCount;
  final double avgBitrateKbps, peakBitrateKbps;

  /// Set when the session's ingest came from a linked project.
  final String? sourceProjectId, sourceProjectName;
}

class Quota {
  Quota.fromJson(Json j)
    : usedBytes = j.integer('usedBytes'),
      planBytes = j.integer('planBytes'),
      extraBytes = j.integer('extraBytes'),
      passBytes = j.integer('passBytes'),
      planUsedBytes = j.integer('planUsedBytes'),
      extraUsedBytes = j.integer('extraUsedBytes'),
      availableBytes = j.integer('availableBytes'),
      remainingBytes = j.integer('remainingBytes'),
      fractionUsed = j.dbl('fractionUsed'),
      exceeded = j.boolean('exceeded'),
      shouldWarn = j.boolean('shouldWarn');

  final int usedBytes, planBytes, extraBytes;

  /// Bytes left across every live pass; spent before the plan.
  final int passBytes;
  final int planUsedBytes, extraUsedBytes, availableBytes, remainingBytes;
  final double fractionUsed;
  final bool exceeded, shouldWarn;
}

/// A day/week pass layered on the monthly plan.
class StreamPass {
  StreamPass.fromJson(Json j)
    : id = j.str('id'),
      passType = j.str('pass_type'),
      startsAt = j.str('starts_at'),
      endsAt = j.str('ends_at'),
      dataBytes = j.integer('data_bytes'),
      usedBytes = j.integer('used_bytes'),
      revokedAt = j.strN('revoked_at');

  /// `<tier>:<day|week>`
  final String passType;
  final String id, startsAt, endsAt;
  final int dataBytes, usedBytes;

  /// Set when an admin or a refund ended the pass early (recent passes only).
  final String? revokedAt;
}

class BillingInfo {
  BillingInfo.fromJson(Json j)
    : planTier = j.str('planTier', 'free'),
      quota = Quota.fromJson(j['quota'] as Json? ?? {}),
      autoPurchaseEnabled = j.boolean('autoPurchaseEnabled'),
      autoPurchaseThresholdGB = j.dbl('autoPurchaseThresholdGB'),
      autoPurchaseAmountGB = j.dbl('autoPurchaseAmountGB'),
      subscribedAt = j.str('subscribedAt'),
      planExpiresAt = j.strN('planExpiresAt'),
      planAutoRenew = j.boolean('planAutoRenew'),
      passes = j.list('passes', StreamPass.fromJson),
      recentPasses = j.list('recentPasses', StreamPass.fromJson);

  final String planTier, subscribedAt;
  final Quota quota;
  final bool autoPurchaseEnabled, planAutoRenew;
  final double autoPurchaseThresholdGB, autoPurchaseAmountGB;
  final String? planExpiresAt;

  /// Live passes only; a pass never changes the monthly plan.
  final List<StreamPass> passes;

  /// The last five ended or revoked passes, newest first.
  final List<StreamPass> recentPasses;
}

class DestinationInterval {
  DestinationInterval.fromJson(Json j)
    : startedAt = j.str('started_at'),
      endedAt = j.str('ended_at'),
      durationSeconds = j.integer('duration_seconds'),
      egressBytes = j.integer('egress_bytes'),
      avgBitrateKbps = j.dbl('avg_bitrate_kbps'),
      finalState = j.str('final_state'),
      lastError = j.strN('last_error');

  final String startedAt, endedAt, finalState;
  final int durationSeconds, egressBytes;
  final double avgBitrateKbps;
  final String? lastError;
}

class DestinationGroup {
  DestinationGroup.fromJson(Json j)
    : refId = j.str('ref_id'),
      name = j.str('name'),
      protocol = j.str('protocol'),
      totalEgressBytes = j.integer('total_egress_bytes'),
      finalState = j.str('final_state'),
      lastError = j.strN('last_error'),
      intervals = j.list('intervals', DestinationInterval.fromJson);

  final String refId, name, protocol, finalState;
  final int totalEgressBytes;
  final String? lastError;
  final List<DestinationInterval> intervals;
}

class ViewerEntry {
  ViewerEntry.fromJson(Json j)
    : label = j.str('label'),
      protocol = j.str('protocol'),
      startedAt = j.str('started_at'),
      endedAt = j.str('ended_at'),
      durationSeconds = j.integer('duration_seconds'),
      egressBytes = j.integer('egress_bytes'),
      avgBitrateKbps = j.dbl('avg_bitrate_kbps'),
      finalState = j.str('final_state');

  final String label, protocol, startedAt, endedAt, finalState;
  final int durationSeconds, egressBytes;
  final double avgBitrateKbps;
}

class SessionDetail {
  SessionDetail.fromJson(Json j)
    : destinations = j.list('destinations', DestinationGroup.fromJson),
      viewers = j.list('viewers', ViewerEntry.fromJson),
      recording = j.obj('recording', (r) => (status: r.str('status'), sizeBytes: r.integer('size_bytes')));

  final List<DestinationGroup> destinations;
  final List<ViewerEntry> viewers;
  final ({String status, int sizeBytes})? recording;
}
