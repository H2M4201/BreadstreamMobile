import 'dart:async';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

import '../types/admin.dart';
import '../types/billing.dart';
import '../types/destination.dart';
import '../types/invite_link.dart';
import '../types/media.dart';
import '../types/pricing.dart';
import '../types/project.dart';
import '../types/session.dart';
import 'api.dart';
import 'json.dart';

/// A file chosen for upload, streamed from disk rather than held in memory.
class UploadFile {
  const UploadFile({required this.name, required this.size, required this.openRead, this.contentType = 'video/mp4'});

  final String name;
  final int size;
  final Stream<List<int>> Function() openRead;
  final String contentType;
}

String _query(Map<String, Object?> params) {
  final present = {
    for (final e in params.entries)
      if (e.value != null) e.key: '${e.value}',
  };
  return present.isEmpty ? '' : '?${Uri(queryParameters: present).query}';
}

/// Client for the BreadStream control plane. One method per endpoint, same
/// names, paths and payloads as the web app's BreadstreamService.
class BreadstreamService {
  BreadstreamService(this.api);

  final API api;

  Future<List<DataPlane>> getDataplanes() async =>
      listOf((await api.get('/dataplanes') as Json)['data_planes'], DataPlane.fromJson);

  Future<String> getProjectHLSURL(String projectId, {bool output = false}) async =>
      (await api.get('/projects/$projectId/hls${output ? '?view=output' : ''}') as Json).str('hls_url');

  // BreadPlay
  Future<BreadPlayChannel> getBreadPlay(String projectId) async =>
      BreadPlayChannel.fromJson(await api.get('/projects/$projectId/breadplay') as Json);

  Future<BreadPlayChannel> updateBreadPlay(
    String projectId, {
    required String accessMode,
    required List<String> allowedDomains,
  }) async => BreadPlayChannel.fromJson(
    await api.put('/projects/$projectId/breadplay', {'accessMode': accessMode, 'allowedDomains': allowedDomains})
        as Json,
  );

  Future<String> rotateBreadPlayKey(String projectId) async =>
      (await api.post('/projects/$projectId/breadplay/rotate-key', <String, Object?>{}) as Json).str('signingKey');

  Future<({String url, String expiresAt})> createBreadPlayViewerLink(String projectId, int ttlSeconds) async {
    final j = await api.post('/projects/$projectId/breadplay/viewer-links', {'ttlSeconds': ttlSeconds}) as Json;
    return (url: j.str('url'), expiresAt: j.str('expiresAt'));
  }

  Future<({int? peakConcurrent, int? totalViewers})> getBreadPlayViewers(String projectId) async {
    final j = await api.get('/projects/$projectId/breadplay/viewers') as Json;
    return (peakConcurrent: j.integerN('peakConcurrent'), totalViewers: j.integerN('totalViewers'));
  }

  /// Ends a delayed stream that is playing out its held footage.
  Future<void> stopDelayedStream(String projectId) => api.post('/projects/$projectId/stream-delay/stop');

  // Projects
  Future<List<Project>> getProjects([String? product]) async =>
      listOf(await api.get('/projects${_query({'product': product})}'), Project.fromJson);

  Future<Project> createProject(String name, {String description = '', String product = 'breadstream'}) async =>
      Project.fromJson(
        await api.post('/projects', {'name': name, 'description': description, 'product': product}) as Json,
      );

  Future<void> deleteProject(String id) => api.delete('/projects/$id');

  Future<Project> getProject(String id) async => Project.fromJson(await api.get('/projects/$id') as Json);

  Future<Project> updateProject(
    String id, {
    String? name,
    String? description,
    bool? isActive,
    bool? autoRecordEnabled,
  }) async => Project.fromJson(
    await api.put('/projects/$id', {
      'name': ?name,
      'description': ?description,
      'isActive': ?isActive,
      'autoRecordEnabled': ?autoRecordEnabled,
    }) as Json,
  );

  Future<RotatedKey> rotateStreamKey(String id) async {
    final j = await api.post('/projects/$id/rotate-key') as Json;
    return (streamKey: j.str('stream_key'), rawStreamKey: j.str('raw_stream_key'));
  }

  Future<ActiveSession?> getActiveSession(String projectId) async {
    final raw = await api.get('/projects/$projectId/sessions');
    return raw == null ? null : ActiveSession.fromJson(raw as Json);
  }

  Future<ActiveRecording?> startProjectRecording(String projectId) async =>
      _recording(await api.post('/projects/$projectId/recording/start', <String, Object?>{}));

  Future<ActiveRecording?> stopProjectRecording(String projectId) async =>
      _recording(await api.post('/projects/$projectId/recording/stop', <String, Object?>{}));

  ActiveRecording? _recording(Object? raw) => (raw as Json? ?? {}).obj(
    'recording',
    (r) => ActiveRecording(
      id: r.str('id'),
      status: r.str('status'),
      startedAt: r.strN('startedAt') ?? r.strN('started_at'),
    ),
  );

  // Billing
  Future<BillingInfo> getBillingInfo() async => BillingInfo.fromJson(await api.get('/billing/info') as Json);

  Future<List<ProjectUsage>> getBillingUsageByProject() async =>
      listOf(await api.get('/billing/usage-by-project'), ProjectUsage.fromJson);

  Future<List<Invoice>> getInvoices() async => listOf(await api.get('/billing/invoices'), Invoice.fromJson);

  Future<void> setPlanAutoRenew(bool enabled) => api.put('/billing/auto-renew', {'enabled': enabled});

  Future<List<PaymentProviderInfo>> getPaymentProviders() async =>
      listOf(await api.get('/billing/providers'), PaymentProviderInfo.fromJson);

  Future<List<ProviderPrices>> getBillingPrices() async =>
      listOf(await api.get('/billing/prices'), ProviderPrices.fromJson);

  Future<Pricing> getPricing() async => Pricing.fromJson(await api.get('/pricing') as Json);

  Future<PaymentProviderIntent> createPlanPayment(String planTier, String provider, {bool autoRenewal = false}) async =>
      PaymentProviderIntent.fromJson(
        await api.post('/billing/plan', {'plan_tier': planTier, 'provider': provider, 'auto_renewal': autoRenewal})
            as Json,
      );

  /// A day or week pass: the tier for that window, returning to the plan it
  /// replaced.
  Future<PaymentProviderIntent> createPassPayment(String tier, String length, String provider) async =>
      PaymentProviderIntent.fromJson(
        await api.post('/billing/pass', {'pass_type': tier, 'length': length, 'provider': provider}) as Json,
      );

  Future<PaymentProviderIntent> createQuotaPayment(num amountGB, String provider) async =>
      PaymentProviderIntent.fromJson(
        await api.post('/billing/quota', {'amount_gb': amountGB, 'provider': provider}) as Json,
      );

  /// pending | paid | failed | refunded
  Future<String> getOrderStatus(String id) async => (await api.get('/billing/orders/$id') as Json).str('status');

  // Destinations
  Future<List<ProjectDestination>> getDestinations(String projectId) async =>
      listOf(await api.get('/projects/$projectId/destinations'), ProjectDestination.fromJson);

  Future<void> createDestination(String projectId, CreateDestinationRequest req) =>
      api.post('/projects/$projectId/destinations', req.toJson());

  Future<void> deleteDestination(String projectId, String destId) =>
      api.delete('/projects/$projectId/destinations/$destId');

  Future<void> updateDestination(
    String projectId,
    String destId, {
    String? name,
    String? url,
    String? streamKey,
    String? srtStreamId,
    String? srtPassphrase,
    int? srtLatencyMs,
    int? hlsSegmentSeconds,
    int? hlsPlaylistSize,
    String? hlsSegmentName,
    String? hlsPlaylistName,
  }) => api.put('/projects/$projectId/destinations/$destId', {
    'name': ?name,
    'url': ?url,
    'stream_key': ?streamKey,
    'srt_stream_id': ?srtStreamId,
    'srt_passphrase': ?srtPassphrase,
    'srt_latency_ms': ?srtLatencyMs,
    'hls_segment_seconds': ?hlsSegmentSeconds,
    'hls_playlist_size': ?hlsPlaylistSize,
    'hls_segment_name': ?hlsSegmentName,
    'hls_playlist_name': ?hlsPlaylistName,
  });

  Future<void> toggleDestination(String projectId, String destId, bool enabled) =>
      api.patch('/projects/$projectId/destinations/$destId/toggle', {'enabled': enabled});

  /// Projects this project may forward into, with their ingest servers.
  Future<List<LinkTarget>> getLinkTargets(String projectId) async =>
      listOf(await api.get('/projects/$projectId/link-targets'), LinkTarget.fromJson);

  // Pull keys (read-only pull credentials)
  Future<List<PullKey>> listPullKeys(String projectId) async =>
      listOf(await api.get('/projects/$projectId/pull-keys'), PullKey.fromJson);

  Future<void> createPullKey(String projectId, String label, String protocol, [int? maxConcurrentViewers]) => api.post(
    '/projects/$projectId/pull-keys',
    {'label': label, 'protocol': protocol, 'maxConcurrentViewers': maxConcurrentViewers},
  );

  Future<void> deletePullKey(String projectId, String keyId) => api.delete('/projects/$projectId/pull-keys/$keyId');

  // Session history
  Future<({List<StreamSession> sessions, int total})> getSessionHistory({
    String? projectId,
    int? days,
    int? limit,
    int? offset,
  }) async {
    final qs = _query({'project_id': projectId, 'days': days, 'limit': limit, 'offset': offset});
    final j = await api.get('/sessions/history$qs') as Json;
    return (sessions: j.list('sessions', StreamSession.fromJson), total: j.integer('total'));
  }

  Future<SessionDetail> getSessionDetail(String id) async =>
      SessionDetail.fromJson(await api.get('/sessions/history/$id/detail') as Json);

  // Recordings
  Future<({List<Recording> recordings, int total, int storageUsedBytes})> getRecordings([int limit = 50]) async {
    final j = await api.get('/recordings?limit=$limit') as Json;
    return (
      recordings: j.list('recordings', Recording.fromJson),
      total: j.integer('total'),
      storageUsedBytes: j.integer('storage_used_bytes'),
    );
  }

  Future<PlanInfo> getPlanInfo() async => PlanInfo.fromJson(await api.get('/users/me/plan') as Json);

  /// Hands the presigned URL to the system browser. It carries a
  /// Content-Disposition: attachment override, so the browser saves the file.
  Future<void> downloadRecording(String id) async {
    final url = (await api.get('/recordings/$id/download') as Json).str('url');
    if (!await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication)) {
      throw StateError('download did not open');
    }
  }

  Future<void> deleteRecording(String id) => api.delete('/recordings/$id');

  // VOD assets
  Future<List<VodAsset>> getVods({String? projectId, String? purpose}) async => listOf(
    (await api.get('/vods${_query({'project_id': projectId, 'purpose': purpose})}') as Json)['assets'],
    VodAsset.fromJson,
  );

  Future<void> deleteVod(String id) => api.delete('/vods/$id');

  Future<String> getVodPreview(String id) async => (await api.get('/vods/$id/preview') as Json).str('url');

  // Disconnect protection
  Future<DisconnectProtection> getDisconnectProtection(String projectId) async =>
      DisconnectProtection.fromJson(await api.get('/projects/$projectId/disconnect-protection') as Json);

  Future<DisconnectProtection> updateDisconnectProtection(
    String projectId, {
    required String mode,
    required int holdSeconds,
    String? fallbackAssetId,
  }) async => DisconnectProtection.fromJson(
    await api.put('/projects/$projectId/disconnect-protection', {
      'mode': mode,
      'holdSeconds': holdSeconds,
      'fallbackAssetId': ?fallbackAssetId,
    }) as Json,
  );

  // Stream delay
  Future<int> getStreamDelay(String projectId) async =>
      (await api.get('/projects/$projectId/stream-delay') as Json).integer('delaySeconds');

  Future<int> updateStreamDelay(String projectId, int delaySeconds) async =>
      (await api.put('/projects/$projectId/stream-delay', {'delaySeconds': delaySeconds}) as Json).integer(
        'delaySeconds',
        delaySeconds,
      );

  Future<List<VodAsset>> listFallbackAssets(String projectId) async =>
      listOf((await api.get('/projects/$projectId/fallback-assets') as Json)['assets'], VodAsset.fromJson);

  Future<String> getFallbackAssetPreview(String projectId, String assetId) async =>
      (await api.get('/projects/$projectId/fallback-assets/$assetId/preview') as Json).str('url');

  // Playouts
  Future<List<VodPlayout>> listPlayouts(String projectId, [String? status]) async => listOf(
    (await api.get('/projects/$projectId/playouts${_query({'status': status})}') as Json)['playouts'],
    VodPlayout.fromJson,
  );

  Future<void> cancelPlayout(String projectId, String playoutId) =>
      api.delete('/projects/$projectId/playouts/$playoutId');

  Future<void> createPlayout(
    String projectId, {
    required String vodId,
    required String loopMode,
    int? loopDurationSeconds,
    String? scheduledStartAt,
    String? dataplaneId,
  }) => api.post('/projects/$projectId/playouts', {
    'vodId': vodId,
    'loopMode': loopMode,
    'loopDurationSeconds': ?loopDurationSeconds,
    'scheduledStartAt': ?scheduledStartAt,
    'dataplaneId': ?dataplaneId,
  });

  /// Create, PUT to storage, confirm. [projectId] is null for uploads made from
  /// the Storage screen, which belong to the user rather than a project.
  Future<VodAsset> uploadVodAsset(
    String? projectId,
    UploadFile file,
    String purpose, [
    void Function(int pct)? onProgress,
  ]) async {
    // 1. Create the asset record and get a presigned PUT URL.
    final created = await api.post('/vods', {
      'name': file.name,
      'filename': file.name,
      'sizeBytes': file.size,
      'projectId': ?projectId,
      'purpose': purpose,
    }) as Json;
    final asset = created['asset'] as Json;

    // 2. PUT the file directly to storage. No bearer token: the URL is signed.
    final req = http.StreamedRequest('PUT', Uri.parse(created.str('uploadUrl')))
      ..headers['Content-Type'] = file.contentType
      ..contentLength = file.size;
    final sending = api.client.send(req);
    var sent = 0;
    unawaited(
      req.sink
          .addStream(
            file.openRead().map((chunk) {
              sent += chunk.length;
              if (file.size > 0) onProgress?.call((sent / file.size * 100).round());
              return chunk;
            }),
          )
          .then((_) => req.sink.close())
          .catchError((Object _) => req.sink.close()),
    );
    final res = await sending;
    unawaited(res.stream.drain<void>().catchError((Object _) {}));
    if (res.statusCode >= 400) throw HttpException('Upload failed: ${res.statusCode}');

    // 3. Confirm, or the asset stays stuck in 'uploading' forever.
    await api.post('/vods/${asset.str('id')}/confirm', {'sizeBytes': file.size});
    return VodAsset.fromJson({...asset, 'status': 'ready'});
  }

  Future<VodAsset> createFallbackAsset(String projectId, UploadFile file, [void Function(int pct)? onProgress]) =>
      uploadVodAsset(projectId, file, 'fallback', onProgress);

  // Project members
  Future<List<ProjectMember>> getProjectMembers(String projectId) async =>
      listOf(await api.get('/projects/$projectId/members'), ProjectMember.fromJson);

  Future<void> addProjectMember(String projectId, {required String userId, required String role}) =>
      api.post('/projects/$projectId/members', {'target_user_id': userId, 'role': role});

  Future<List<({String id, String username, String displayName})>> searchUsersByUsername(
    String projectId,
    String q,
  ) async => listOf(
    await api.get('/projects/$projectId/members/search?q=${Uri.encodeComponent(q)}'),
    (j) => (id: j.str('id'), username: j.str('username'), displayName: j.str('display_name')),
  );

  Future<void> addProjectMemberByEmail(String projectId, {required String email, required String role}) =>
      api.post('/projects/$projectId/members/email', {'email': email, 'role': role});

  Future<void> updateProjectMemberRole(String projectId, String userId, String role) =>
      api.put('/projects/$projectId/members/$userId', {'role': role});

  Future<void> removeProjectMember(String projectId, String userId) =>
      api.delete('/projects/$projectId/members/$userId');

  Future<void> leaveProject(String projectId) => api.post('/projects/$projectId/leave');

  Future<List<ProjectMember>> getProjectPendingInvites(String projectId) async =>
      listOf(await api.get('/projects/$projectId/pending-invites'), ProjectMember.fromJson);

  Future<void> cancelProjectPendingInvite(String projectId, String userId) =>
      api.delete('/projects/$projectId/pending-invites/$userId');

  // Invite links
  /// Returns the raw token, which the server shows only once.
  Future<String> createInviteLink(String projectId, String role) async =>
      (await api.post('/projects/$projectId/invites', {'role': role}) as Json).str('token');

  Future<List<InviteLink>> listInviteLinks(String projectId) async =>
      listOf(await api.get('/projects/$projectId/invites'), InviteLink.fromJson);

  Future<void> revokeInviteLink(String projectId, String inviteId) =>
      api.delete('/projects/$projectId/invites/$inviteId');

  Future<InvitePreview> previewInvite(String token) async =>
      InvitePreview.fromJson(await api.get('/invites/${Uri.encodeComponent(token)}/preview') as Json);

  /// Returns the joined project's id.
  Future<String> acceptInvite(String token) async =>
      (await api.post('/invites/${Uri.encodeComponent(token)}/accept', <String, Object?>{}) as Json).str('projectId');

  // My invitations
  Future<List<PendingInvitation>> getMyInvitations() async =>
      listOf(await api.get('/my-invitations'), PendingInvitation.fromJson);

  Future<void> acceptMyInvitation(String projectId) =>
      api.post('/my-invitations/$projectId/accept', <String, Object?>{});

  Future<void> declineMyInvitation(String projectId) =>
      api.post('/my-invitations/$projectId/decline', <String, Object?>{});

  Future<void> transferProjectOwnership(String projectId, String newOwnerId) =>
      api.post('/projects/$projectId/transfer', {'newOwnerId': newOwnerId});

  // Admin: users
  Future<({List<AdminUser> users, int total})> adminListUsers({
    int? limit,
    String? email,
    String? plan,
    bool? isActive,
  }) async {
    final qs = _query({'limit': limit, 'email': _blank(email), 'plan': _blank(plan), 'is_active': isActive});
    final j = await api.get('/admin/users$qs') as Json;
    return (users: j.list('users', AdminUser.fromJson), total: j.integer('total'));
  }

  String? _blank(String? s) => s == null || s.isEmpty ? null : s;

  Future<AdminUserDetail> adminGetUser(String id) async =>
      AdminUserDetail.fromJson(await api.get('/admin/users/$id') as Json);

  Future<void> adminUpdateUserPlan(String id, String plan, String reason) =>
      api.patch('/admin/users/$id/plan', {'plan': plan, 'reason': reason});

  Future<void> adminGrantUserQuota(String id, {required num gb, required String reason}) =>
      api.post('/admin/users/$id/quota-grants', {'gb': gb, 'reason': reason});

  Future<void> adminGrantStreamPass(
    String id, {
    required String tier,
    required String length,
    required String reason,
  }) => api.post('/admin/users/$id/passes', {'tier': tier, 'length': length, 'reason': reason});

  Future<void> adminRevokeStreamPass(String id, String passId, String reason) =>
      api.post('/admin/users/$id/passes/$passId/revoke', {'reason': reason});

  Future<void> adminChangeUserRole(String id, String role, String reason) =>
      api.patch('/admin/users/$id/role', {'role': role, 'reason': reason});

  // Admin: BreadPlay
  Future<List<AdminBreadPlayPlan>> adminListBreadPlayPlans() async =>
      listOf((await api.get('/admin/breadplay/plans') as Json)['plans'], AdminBreadPlayPlan.fromJson);

  Future<({List<AdminBreadPlayRow> users, int total})> adminListBreadPlayUsers({
    String? email,
    String? plan,
    int? limit,
  }) async {
    final qs = _query({'email': _blank(email), 'plan': _blank(plan), 'limit': limit});
    final j = await api.get('/admin/breadplay/users$qs') as Json;
    return (users: j.list('users', AdminBreadPlayRow.fromJson), total: j.integer('total'));
  }

  Future<AdminBreadPlayUser> adminGetBreadPlayUser(String id) async =>
      AdminBreadPlayUser.fromJson(await api.get('/admin/breadplay/users/$id') as Json);

  Future<void> adminUpdateBreadPlayPlan(String id, {required String plan, String? expiresAt, required String reason}) =>
      api.patch('/admin/breadplay/users/$id/plan', {'plan': plan, 'expires_at': ?expiresAt, 'reason': reason});

  Future<void> adminGrantBreadPlayHours(String id, {required num hours, required String reason}) =>
      api.post('/admin/breadplay/users/$id/hours', {'hours': hours, 'reason': reason});

  Future<void> adminGrantBreadPlayPass(
    String id, {
    required String tier,
    required String length,
    required String reason,
  }) => api.post('/admin/breadplay/users/$id/passes', {'tier': tier, 'length': length, 'reason': reason});

  Future<void> adminRevokeBreadPlayPass(String id, String passId, String reason) =>
      api.post('/admin/breadplay/users/$id/passes/$passId/revoke', {'reason': reason});

  // Admin: data planes
  Future<List<AdminDataPlane>> adminListDataplanes() async =>
      listOf(await api.get('/admin/dataplanes'), AdminDataPlane.fromJson);

  /// The response carries enroll_url, expires_at and an optional
  /// install_command; they are shown once and never returned again.
  Future<Json> adminCreateDataplane(Json body) async => await api.post('/admin/dataplanes', body) as Json;

  Future<Json> adminIssueDataplaneEnrollToken(String id) async =>
      await api.post('/admin/dataplanes/$id/enroll-tokens', <String, Object?>{}) as Json;

  Future<void> adminUpdateDataplane(String id, Json updates) => api.put('/admin/dataplanes/$id', updates);

  Future<void> adminDeleteDataplane(String id, String reason) =>
      api.delete('/admin/dataplanes/$id?reason=${Uri.encodeComponent(reason)}');

  Future<DataPlaneAnalysis> adminGetDataplaneAnalysis(String id) async =>
      DataPlaneAnalysis.fromJson(await api.get('/admin/dataplanes/$id/analysis') as Json);

  Future<List<AutoscalePool>> adminListAutoscalePools() async =>
      listOf(await api.get('/admin/autoscale-pools'), AutoscalePool.fromJson);

  Future<void> adminUpsertAutoscalePool(String region, Json pool) => api.put('/admin/autoscale-pools/$region', pool);

  Future<void> adminDeleteAutoscalePool(String region) => api.delete('/admin/autoscale-pools/$region');

  /// Returns the new server's name.
  Future<String> adminProvisionDataplane(String region) async =>
      (await api.post('/admin/dataplanes/provision', {'region': region}) as Json).str('name');

  Future<void> adminSetDataplaneLimits(String id, int netLimitMbps, int monthlyTransferGb) => api.put(
    '/admin/dataplanes/$id/limits',
    {'net_limit_mbps': netLimitMbps, 'monthly_transfer_gb': monthlyTransferGb},
  );

  Future<MetricsSnapshot> adminGetMetrics() async => MetricsSnapshot.fromJson(await api.get('/admin/metrics') as Json);

  Future<List<AuditEntry>> adminListAuditLog({int? limit}) async =>
      listOf((await api.get('/admin/audit-log${_query({'limit': limit})}') as Json)['entries'], AuditEntry.fromJson);

  // Admin: storage
  Future<({List<AdminVod> vods, int total})> adminListVods({
    int? limit,
    int? offset,
    String? purpose,
    String? status,
  }) async {
    final qs = _query({'limit': limit, 'offset': offset, 'purpose': _blank(purpose), 'status': _blank(status)});
    final j = await api.get('/admin/vods$qs') as Json;
    return (vods: j.list('vods', AdminVod.fromJson), total: j.integer('total'));
  }

  /// The reason is mandatory server-side and written to the audit log.
  Future<void> adminDeleteVod(String id, String reason) =>
      api.delete('/admin/vods/$id?reason=${Uri.encodeComponent(reason)}');

  Future<({List<AdminRecording> recordings, int total})> adminListRecordings({
    int? limit,
    int? offset,
    String? status,
  }) async {
    final j = await api.get(
      '/admin/recordings${_query({'limit': limit, 'offset': offset, 'status': _blank(status)})}',
    ) as Json;
    return (recordings: j.list('recordings', AdminRecording.fromJson), total: j.integer('total'));
  }

  Future<void> adminDeleteRecording(String id, String reason) =>
      api.delete('/admin/recordings/$id?reason=${Uri.encodeComponent(reason)}');

  // Admin: payments
  Future<List<AdminPaymentOrder>> getAdminPayments([int? limit]) async =>
      listOf(await api.get('/admin/payments${_query({'limit': limit})}'), AdminPaymentOrder.fromJson);

  Future<void> revokePayment(String id) => api.post('/admin/payments/$id/revoke');

  // Admin: settings
  Future<List<AdminSetting>> adminListSettings() async =>
      listOf((await api.get('/admin/settings') as Json)['settings'], AdminSetting.fromJson);

  Future<void> adminUpdateSetting(String key, {required String value, required bool isSecret}) =>
      api.patch('/admin/settings/$key', {'value': value, 'is_secret': isSecret});

  Future<void> adminRevertSetting(String key) => api.delete('/admin/settings/$key');

  // Admin: plans and regions
  Future<List<AdminPlan>> adminListPlans() async =>
      listOf((await api.get('/admin/plans') as Json)['plans'], AdminPlan.fromJson);

  Future<List<AdminRegion>> adminListRegions() async =>
      listOf((await api.get('/admin/regions') as Json)['regions'], AdminRegion.fromJson);

  Future<void> adminCreateRegion({
    required String id,
    required String label,
    required String flag,
    required String minPlanTier,
  }) => api.post('/admin/regions', {'id': id, 'label': label, 'flag': flag, 'min_plan_tier': minPlanTier});

  Future<void> adminUpdateRegion(String id, Json body) => api.put('/admin/regions/$id', body);

  Future<void> adminDeleteRegion(String id) => api.delete('/admin/regions/$id');
}
