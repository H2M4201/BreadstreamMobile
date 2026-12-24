// Plan capability helpers, mirroring the backend's plan_limits seed:
// free/starter have SRT off; standard/pro/business have it on.
const _srtTiers = {'standard', 'pro', 'business'};

/// Whether the plan tier includes SRT (ingest and outbound). Used to lock SRT
/// options in the UI before the server rejects them.
bool planSupportsSRT(String? planTier) => _srtTiers.contains((planTier ?? '').toLowerCase());
