import '../utils/json.dart';

// Admin dashboard data types, from the web app's views/Admin/data.ts.

class AdminPlan {
  AdminPlan.fromJson(Json j)
    : planTier = j.str('plan_tier'),
      dataTransferQuotaGb = j.dbl('data_transfer_quota_gb'),
      maxDestinations = j.integer('max_destinations'),
      maxProjects = j.integer('max_projects'),
      priority = j.integer('priority');

  final String planTier;
  final double dataTransferQuotaGb;
  final int maxDestinations, maxProjects, priority;
}

class AdminBreadPlayPlan {
  AdminBreadPlayPlan.fromJson(Json j)
    : tier = j.str('tier'),
      hoursMonth = j.dbl('hours_month'),
      maxChannels = j.integer('max_channels');

  final String tier;
  final double hoursMonth;
  final int maxChannels;
}

class AdminBreadPlayRow {
  AdminBreadPlayRow.fromJson(Json j)
    : userId = j.str('user_id'),
      email = j.str('email'),
      displayName = j.str('display_name'),
      plan = j.str('plan'),
      planExpiresAt = j.strN('plan_expires_at'),
      autoRenew = j.boolean('auto_renew'),
      extraSeconds = j.dbl('extra_seconds'),
      passType = j.strN('pass_type'),
      passEndsAt = j.strN('pass_ends_at'),
      createdAt = j.str('created_at');

  final String userId, email, displayName, plan, createdAt;
  final String? planExpiresAt, passType, passEndsAt;
  final bool autoRenew;
  final double extraSeconds;
}

class AdminBreadPlayPass {
  AdminBreadPlayPass.fromJson(Json j)
    : id = j.str('id'),
      passType = j.str('pass_type'),
      startsAt = j.str('starts_at'),
      endsAt = j.str('ends_at'),
      granted = j.boolean('granted'),
      revokedAt = j.strN('revoked_at');

  final String id, passType, startsAt, endsAt;
  final bool granted;
  final String? revokedAt;
}

class AdminBreadPlayUser {
  AdminBreadPlayUser.fromJson(Json j)
    : userId = j.str('user_id'),
      email = j.str('email'),
      displayName = j.str('display_name'),
      plan = j.str('plan'),
      planExpiresAt = j.strN('plan_expires_at'),
      autoRenew = j.boolean('auto_renew'),
      maxChannels = j.integer('max_channels'),
      periodStart = j.str('period_start'),
      hoursUsed = j.dbl('hours_used'),
      hoursAvailable = j.dbl('hours_available'),
      extraHours = j.dbl('extra_hours'),
      passes = j.list('passes', AdminBreadPlayPass.fromJson);

  final String userId, email, displayName, plan, periodStart;
  final String? planExpiresAt;
  final bool autoRenew;
  final int maxChannels;
  final double hoursUsed, hoursAvailable, extraHours;
  final List<AdminBreadPlayPass> passes;
}

class AdminRegion {
  AdminRegion.fromJson(Json j)
    : id = j.str('id'),
      label = j.str('label'),
      flag = j.str('flag'),
      minPlanTier = j.str('min_plan_tier'),
      isActive = j.boolean('is_active'),
      createdAt = j.str('created_at');

  final String id, label, flag, minPlanTier, createdAt;
  final bool isActive;
}

class AdminUser {
  AdminUser.fromJson(Json j)
    : id = j.str('id'),
      email = j.str('email'),
      displayName = j.str('display_name'),
      plan = j.str('plan'),
      platformRole = j.str('platform_role'),
      isActive = j.boolean('is_active'),
      billingAnchorDay = j.integer('billing_anchor_day'),
      extraQuotaBytes = j.integer('extra_quota_bytes'),
      subscribedAt = j.str('subscribed_at'),
      lastLoginAt = j.strN('last_login_at'),
      createdAt = j.str('created_at');

  final String id, email, displayName, plan, platformRole, subscribedAt, createdAt;
  final bool isActive;
  final int billingAnchorDay, extraQuotaBytes;
  final String? lastLoginAt;
}

/// One day/week pass in the admin user detail.
class AdminStreamPass {
  AdminStreamPass.fromJson(Json j)
    : id = j.str('id'),
      passType = j.str('pass_type'),
      startsAt = j.str('starts_at'),
      endsAt = j.str('ends_at'),
      dataBytes = j.integer('data_bytes'),
      usedBytes = j.integer('used_bytes'),
      revokedAt = j.strN('revoked_at'),
      orderId = j.strN('order_id'),
      createdAt = j.str('created_at');

  final String id, passType, startsAt, endsAt, createdAt;
  final int dataBytes, usedBytes;
  final String? revokedAt, orderId;
}

class AdminUserDetail {
  AdminUserDetail.fromJson(Json j)
    : user = AdminUser.fromJson(j['user'] as Json),
      passes = j.list('passes', AdminStreamPass.fromJson);

  final AdminUser user;
  final List<AdminStreamPass> passes;
}

class AdminDataPlane {
  AdminDataPlane.fromJson(Json j)
    : id = j.str('id'),
      name = j.str('name'),
      isOnline = j.boolean('is_online'),
      lastHeartbeatAt = j.strN('last_heartbeat_at'),
      isEnabled = j.boolean('is_enabled'),
      currentStreams = j.integer('current_streams'),
      cpuPercent = j.dbl('cpu_percent'),
      memMb = j.dbl('mem_mb'),
      isFull = j.boolean('is_full'),
      memPercent = j.dbl('mem_percent'),
      diskPercent = j.dbl('disk_percent'),
      netMbps = j.dbl('net_mbps'),
      netLimitMbps = j.integer('net_limit_mbps'),
      monthlyTransferGb = j.integer('monthly_transfer_gb'),
      provisionState = j.str('provision_state'),
      autoCreated = j.boolean('auto_created'),
      version = j.str('version'),
      upgradeState = j.str('upgrade_state', 'none'),
      upgradeTarget = j.str('upgrade_target');

  final String id, name, provisionState, version, upgradeTarget;
  final bool isOnline, isEnabled, isFull, autoCreated;
  final String? lastHeartbeatAt;
  final int currentStreams, netLimitMbps, monthlyTransferGb;
  final double cpuPercent, memMb, memPercent, diskPercent, netMbps;

  /// none | pending | upgrading | failed
  final String upgradeState;
}

class AutoscalePool {
  AutoscalePool.fromJson(Json j)
    : regionId = j.str('region_id'),
      provider = j.str('provider'),
      providerRegion = j.str('provider_region'),
      plan = j.str('plan'),
      image = j.str('image'),
      capacityMaxStreams = j.integer('capacity_max_streams'),
      netLimitMbps = j.integer('net_limit_mbps'),
      monthlyTransferGb = j.integer('monthly_transfer_gb'),
      maxAutoServers = j.integer('max_auto_servers'),
      autoscaleEnabled = j.boolean('autoscale_enabled'),
      lastFailedAt = j.strN('last_failed_at');

  final String regionId, provider, providerRegion, plan, image;
  final int capacityMaxStreams, netLimitMbps, monthlyTransferGb, maxAutoServers;
  final bool autoscaleEnabled;
  final String? lastFailedAt;
}

class DataPlaneConfig {
  DataPlaneConfig.fromJson(Json j)
    : id = j.str('id'),
      name = j.str('name'),
      region = j.str('region'),
      publicHostname = j.str('public_hostname'),
      publicRtmpUrl = j.str('public_rtmp_url'),
      publicRtmpsUrl = j.str('public_rtmps_url'),
      publicSrtUrl = j.str('public_srt_url'),
      capacityMaxStreams = j.integer('capacity_max_streams'),
      version = j.str('version'),
      isEnabled = j.boolean('is_enabled'),
      createdAt = j.str('created_at'),
      updatedAt = j.str('updated_at'),
      bindRtmpPort = j.integer('bind_rtmp_port'),
      bindRtmpsPort = j.integer('bind_rtmps_port'),
      bindSrtPort = j.integer('bind_srt_port'),
      acmeEmail = j.str('acme_email'),
      acmeProvider = j.str('acme_provider');

  final String id, name, region, publicHostname, publicRtmpUrl, publicRtmpsUrl, publicSrtUrl;
  final String version, createdAt, updatedAt, acmeEmail, acmeProvider;
  final int capacityMaxStreams, bindRtmpPort, bindRtmpsPort, bindSrtPort;
  final bool isEnabled;
}

class DataPlaneSession {
  DataPlaneSession.fromJson(Json j)
    : sessionId = j.str('session_id'),
      streamKey = j.str('stream_key'),
      bitrateKbps = j.dbl('bitrate_kbps'),
      bytesReceived = j.integer('bytes_received'),
      resolution = j.str('resolution'),
      fps = j.dbl('fps'),
      destinations = j.list('destinations', (d) => (state: d.str('state'), egressKbps: d.dbl('egress_kbps')));

  final String sessionId, streamKey, resolution;
  final double bitrateKbps, fps;
  final int bytesReceived;
  final List<({String state, double egressKbps})> destinations;
}

class DataPlaneAnalysis {
  DataPlaneAnalysis.fromJson(Json j)
    : config = DataPlaneConfig.fromJson(j['config'] as Json? ?? {}),
      health = AdminDataPlane.fromJson(j['health'] as Json? ?? {}),
      sessions = j.list('sessions', DataPlaneSession.fromJson);

  final DataPlaneConfig config;

  /// The health view is the runtime subset of [AdminDataPlane].
  final AdminDataPlane health;
  final List<DataPlaneSession> sessions;
}

typedef LabelValue = ({String label, num value});

class MetricsSnapshot {
  MetricsSnapshot.fromJson(Json j)
    : counters = (j['counters'] as Json? ?? {}).cast<String, num>(),
      counterVecs = {
        for (final e in (j['counter_vecs'] as Json? ?? {}).entries)
          e.key: listOf(e.value, (v) => (label: v.str('label'), value: v['value'] as num? ?? 0)),
      };

  final Map<String, num> counters;
  final Map<String, List<LabelValue>> counterVecs;
}

/// Mirrors repo.VodAssetWithOwner from GET /api/admin/vods.
class AdminVod {
  AdminVod.fromJson(Json j)
    : id = j.str('id'),
      userId = j.str('user_id'),
      projectId = j.strN('project_id'),
      name = j.str('name'),
      originalFilename = j.str('original_filename'),
      durationMs = j.integer('duration_ms'),
      sizeBytes = j.integer('size_bytes'),
      purpose = j.str('purpose'),
      status = j.str('status'),
      errorMessage = j.strN('error_message'),
      createdAt = j.str('created_at'),
      ownerEmail = j.str('owner_email'),
      ownerDisplayName = j.strN('owner_display_name');

  final String id, userId, name, originalFilename, purpose, status, createdAt, ownerEmail;
  final String? projectId, errorMessage, ownerDisplayName;
  final int durationMs, sizeBytes;
}

/// Mirrors repo.RecordingWithOwner from GET /api/admin/recordings.
class AdminRecording {
  AdminRecording.fromJson(Json j)
    : id = j.str('id'),
      status = j.str('status'),
      isWinner = j.booleanN('is_winner'),
      objectKey = j.str('object_key'),
      sizeBytes = j.integer('size_bytes'),
      startedAt = j.str('started_at'),
      endedAt = j.strN('ended_at'),
      discardAt = j.strN('discard_at'),
      durationSeconds = j.integerN('duration_seconds'),
      projectName = j.strN('project_name'),
      ownerId = j.str('owner_id'),
      ownerEmail = j.str('owner_email'),
      ownerDisplayName = j.strN('owner_display_name'),
      streamKeyLabel = j.strN('stream_key_label'),
      isStale = j.boolean('is_stale');

  final String id, status, objectKey, startedAt, ownerId, ownerEmail;
  final bool? isWinner;
  final int sizeBytes;
  final int? durationSeconds;
  final String? endedAt, discardAt, projectName, ownerDisplayName, streamKeyLabel;

  /// Nominally in progress but nothing is writing it any more, so an admin may
  /// remove it. Computed server-side.
  final bool isStale;
}

class AdminSetting {
  AdminSetting.fromJson(Json j)
    : key = j.str('key'),
      value = j['value'],
      isSecret = j.boolean('is_secret'),
      hasValue = j.boolean('has_value'),
      updatedAt = j.str('updated_at');

  final String key, updatedAt;
  final Object? value;
  final bool isSecret, hasValue;
}

/// One entry of GET /api/admin/audit-log.
class AuditEntry {
  AuditEntry.fromJson(Json j)
    : id = j.str('id'),
      actorSubject = j.str('actor_subject'),
      actorEmail = j.str('actor_email'),
      action = j.str('action'),
      targetType = j.str('target_type'),
      targetId = j.str('target_id'),
      createdAt = j.str('created_at');

  final String id, actorSubject, actorEmail, action, targetType, targetId, createdAt;
}
