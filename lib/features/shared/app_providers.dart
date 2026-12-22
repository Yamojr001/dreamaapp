import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/l10n/dreama_strings.dart';
import '../../core/notifications/ogtt_notification_service.dart';
import '../../core/security/biometric_auth_service.dart';
import '../../data/local/checkup_schedule_store.dart';
import '../../data/local/device_pin_auth_store.dart';
import '../../data/local/dreama_crypto.dart';
import '../../data/local/dreama_database.dart';
import '../../data/models/api_models.dart';
import '../../data/reference/nigeria_locations.dart';
import '../../data/remote/dreama_api_client.dart';
import '../../data/repositories/offline_sync_repository.dart';
import '../../data/repositories/ogtt_repository.dart';
import '../../data/repositories/rules_cache_repository.dart';
import '../../domain/drid/screening_models.dart';
import '../../domain/drid/scoring_engine.dart';

/// Injectable clock for deterministic timer & rule-age testing.
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// Inactivity auto-lock duration (default: 5 minutes; overridable in tests).
final inactivityLockDurationProvider = Provider<Duration>((ref) => const Duration(minutes: 5));

/// Device biometric authentication service (Face ID / Fingerprint via local_auth; overridable in tests).
final biometricAuthServiceProvider = Provider<BiometricAuthService>(
  (ref) => LocalAuthBiometricService(),
);

/// Hardware & enrollment biometric capability check.
final biometricCapabilityProvider = FutureProvider<BiometricCapability>(
  (ref) => ref.watch(biometricAuthServiceProvider).checkCapability(),
);

/// Active API client — defaults to live Laravel v1 API via Dio; overridable in tests.
final dreamaApiProvider = Provider<DreamaApi>((ref) => DioDreamaApiClient());

/// Secure storage for AES-256-GCM local encryption key (overridable with InMemoryKeyStore in tests).
final dreamaKeyStoreProvider = Provider<DreamaKeyStore>((ref) => FlutterSecureKeyStore());

/// Persisted device session & salted SHA-256 quick re-login PIN store.
final devicePinAuthStoreProvider = Provider<DevicePinAuthStore>(
  (ref) => DevicePinAuthStore(ref.watch(dreamaKeyStoreProvider)),
);

/// Persisted user checkup schedule (Daily / Weekly / Monthly / Custom 1..30 days/weeks/months).
final checkupScheduleStoreProvider = Provider<CheckupScheduleStore>(
  (ref) => CheckupScheduleStore(ref.watch(dreamaKeyStoreProvider)),
);

/// AES-256-GCM local payload cipher.
final dreamaCryptoProvider = Provider<DreamaCrypto>(
  (ref) => DreamaCrypto(ref.watch(dreamaKeyStoreProvider)),
);

/// Encrypted Drift SQLite database (overridable with DreamaDatabase.inMemory() in tests).
final dreamaDatabaseProvider = Provider<DreamaDatabase>((ref) {
  final db = DreamaDatabase.openFile();
  ref.onDispose(db.close);
  return db;
});

/// Local OGTT notification scheduler (overridable with InMemoryOgttNotificationService in tests).
final ogttNotificationServiceProvider = Provider<OgttNotificationService>(
  (ref) => FlutterLocalOgttNotificationService(),
);

/// Cached DRID v2 rules repository (fetches GET /v1/rules/current into Drift with staleness tracking).
final rulesCacheRepositoryProvider = Provider<RulesCacheRepository>(
  (ref) => RulesCacheRepository(
    db: ref.watch(dreamaDatabaseProvider),
    api: ref.watch(dreamaApiProvider),
    clock: ref.watch(clockProvider),
  ),
);

/// Offline-first screening & glucose log repository + sync reconciler.
final offlineSyncRepositoryProvider = Provider<OfflineSyncRepository>(
  (ref) => OfflineSyncRepository(
    db: ref.watch(dreamaDatabaseProvider),
    crypto: ref.watch(dreamaCryptoProvider),
    api: ref.watch(dreamaApiProvider),
    rulesCache: ref.watch(rulesCacheRepositoryProvider),
    clock: ref.watch(clockProvider),
  ),
);

/// Persisted 2-hour OGTT repository.
final ogttRepositoryProvider = Provider<OgttRepository>(
  (ref) => OgttRepository(
    db: ref.watch(dreamaDatabaseProvider),
    crypto: ref.watch(dreamaCryptoProvider),
    api: ref.watch(dreamaApiProvider),
    rulesCache: ref.watch(rulesCacheRepositoryProvider),
    notifications: ref.watch(ogttNotificationServiceProvider),
    clock: ref.watch(clockProvider),
  ),
);

/// Active language code: 'en' (English) or 'ha' (Hausa).
final languageProvider = StateProvider<String>((ref) => 'en');

/// Contract i18n JSON bundle loaded asynchronously when available.
final contractI18nProvider = FutureProvider<Map<String, dynamic>>((ref) async {
  final lang = ref.watch(languageProvider);
  return DreamaStrings.loadContractBundle(lang);
});

/// Resolved synchronous strings accessor for widgets.
final stringsProvider = Provider<DreamaStrings>((ref) {
  final lang = ref.watch(languageProvider);
  final overrides = ref.watch(contractI18nProvider).valueOrNull;
  return DreamaStrings(lang, overrides: overrides);
});

/// Bundled Nigeria 36 states + FCT dataset.
final nigeriaStatesProvider = FutureProvider<List<NigeriaStateEntry>>(
  (ref) => NigeriaLocationsRepository.load(),
);

/// Active cached rules state (engine + staleness flag).
final localScoringEngineProvider = FutureProvider<ScoringEngine>((ref) async {
  final state = await ref.watch(rulesCacheRepositoryProvider).loadLocal();
  return state.engine;
});

/// Application session state (auth token, user profile, offline sync state, history, logs, OGTT).
class DreamaSessionState {
  const DreamaSessionState({
    this.token,
    this.user,
    this.hasDevicePin = false,
    this.biometricEnabled = false,
    this.biometricReady = false,
    this.biometricHasFace = false,
    this.biometricHasFingerprint = false,
    this.pinLocked = false,
    this.lockedByInactivity = false,
    this.monitoringMode = false,
    this.screenings = const [],
    this.glucoseLogs = const [],
    this.ogttTests = const [],
    this.activeOgtt,
    this.pendingChangeEvent,
    this.checkupSchedule = const CheckupSchedule(),
    this.loadingHistory = false,
    this.loadingLogs = false,
    this.syncing = false,
    this.isRulesStale = false,
    this.historyError,
    this.logsError,
    this.syncError,
  });

  final String? token;
  final UserProfile? user;
  final bool hasDevicePin;
  final bool biometricEnabled;
  final bool biometricReady;
  final bool biometricHasFace;
  final bool biometricHasFingerprint;
  final bool pinLocked;
  final bool lockedByInactivity;
  final bool monitoringMode;
  final List<ScreeningRecord> screenings;
  final List<GlucoseLogEntry> glucoseLogs;
  final List<OgttRecord> ogttTests;
  final OgttRecord? activeOgtt;
  final ChangeEventRecord? pendingChangeEvent;
  final CheckupSchedule checkupSchedule;
  final bool loadingHistory;
  final bool loadingLogs;
  final bool syncing;
  final bool isRulesStale;
  final String? historyError;
  final String? logsError;
  final String? syncError;

  bool get isSignedIn => token != null && token!.isNotEmpty && user != null;
  bool get canUseBiometricUnlock => biometricEnabled && biometricReady;

  ScreeningRecord? get latestScreening => screenings.isEmpty ? null : screenings.first;
  GlucoseLogEntry? get latestGlucoseLog => glucoseLogs.isEmpty ? null : glucoseLogs.first;

  int get pendingSyncCount =>
      screenings.where((s) => s.pendingSync).length +
      glucoseLogs.where((g) => g.pendingSync).length;

  List<ScreeningRecord> get activeMismatches =>
      screenings.where((s) => s.provisionalMismatch && !s.mismatchDismissed).toList();

  DreamaSessionState copyWith({
    String? token,
    UserProfile? user,
    bool? hasDevicePin,
    bool? biometricEnabled,
    bool? biometricReady,
    bool? biometricHasFace,
    bool? biometricHasFingerprint,
    bool? pinLocked,
    bool? lockedByInactivity,
    bool? monitoringMode,
    List<ScreeningRecord>? screenings,
    List<GlucoseLogEntry>? glucoseLogs,
    List<OgttRecord>? ogttTests,
    OgttRecord? activeOgtt,
    bool clearActiveOgtt = false,
    ChangeEventRecord? pendingChangeEvent,
    bool clearPendingChangeEvent = false,
    CheckupSchedule? checkupSchedule,
    bool? loadingHistory,
    bool? loadingLogs,
    bool? syncing,
    bool? isRulesStale,
    String? historyError,
    String? logsError,
    String? syncError,
    bool clearHistoryError = false,
    bool clearLogsError = false,
    bool clearSyncError = false,
  }) =>
      DreamaSessionState(
        token: token ?? this.token,
        user: user ?? this.user,
        hasDevicePin: hasDevicePin ?? this.hasDevicePin,
        biometricEnabled: biometricEnabled ?? this.biometricEnabled,
        biometricReady: biometricReady ?? this.biometricReady,
        biometricHasFace: biometricHasFace ?? this.biometricHasFace,
        biometricHasFingerprint: biometricHasFingerprint ?? this.biometricHasFingerprint,
        pinLocked: pinLocked ?? this.pinLocked,
        lockedByInactivity: lockedByInactivity ?? this.lockedByInactivity,
        monitoringMode: monitoringMode ?? this.monitoringMode,
        screenings: screenings ?? this.screenings,
        glucoseLogs: glucoseLogs ?? this.glucoseLogs,
        ogttTests: ogttTests ?? this.ogttTests,
        activeOgtt: clearActiveOgtt ? null : (activeOgtt ?? this.activeOgtt),
        pendingChangeEvent:
            clearPendingChangeEvent ? null : (pendingChangeEvent ?? this.pendingChangeEvent),
        checkupSchedule: checkupSchedule ?? this.checkupSchedule,
        loadingHistory: loadingHistory ?? this.loadingHistory,
        loadingLogs: loadingLogs ?? this.loadingLogs,
        syncing: syncing ?? this.syncing,
        isRulesStale: isRulesStale ?? this.isRulesStale,
        historyError: clearHistoryError ? null : (historyError ?? this.historyError),
        logsError: clearLogsError ? null : (logsError ?? this.logsError),
        syncError: clearSyncError ? null : (syncError ?? this.syncError),
      );
}

class DreamaSessionNotifier extends StateNotifier<DreamaSessionState> {
  DreamaSessionNotifier(this._ref) : super(const DreamaSessionState());

  final Ref _ref;

  DreamaApi get _api => _ref.read(dreamaApiProvider);
  DevicePinAuthStore get _pinStore => _ref.read(devicePinAuthStoreProvider);
  CheckupScheduleStore get _scheduleStore => _ref.read(checkupScheduleStoreProvider);
  OgttNotificationService get _notifications => _ref.read(ogttNotificationServiceProvider);
  BiometricAuthService get _biometrics => _ref.read(biometricAuthServiceProvider);
  OfflineSyncRepository get _syncRepo => _ref.read(offlineSyncRepositoryProvider);
  RulesCacheRepository get _rulesCache => _ref.read(rulesCacheRepositoryProvider);
  OgttRepository get _ogttRepo => _ref.read(ogttRepositoryProvider);

  /// Hydrates an existing signed-in device session from secure storage.
  /// If a quick re-login PIN or Biometric unlock is set on this device, marks [pinLocked] = true.
  Future<void> hydratePersistedSession() async {
    final cap = await _biometrics.checkCapability();
    if (!mounted) return;
    if (state.isSignedIn) {
      state = state.copyWith(
        biometricReady: cap.isReady,
        biometricHasFace: cap.hasFace,
        biometricHasFingerprint: cap.hasFingerprint,
      );
      return;
    }
    final persisted = await _pinStore.loadPersistedAuth();
    if (!mounted) return;
    if (persisted == null) {
      state = state.copyWith(
        biometricReady: cap.isReady,
        biometricHasFace: cap.hasFace,
        biometricHasFingerprint: cap.hasFingerprint,
      );
      return;
    }
    final bioActive = persisted.biometricEnabled && cap.isReady;
    state = state.copyWith(
      token: persisted.session.token,
      user: persisted.session.user,
      hasDevicePin: persisted.hasPin,
      biometricEnabled: persisted.biometricEnabled,
      biometricReady: cap.isReady,
      biometricHasFace: cap.hasFace,
      biometricHasFingerprint: cap.hasFingerprint,
      pinLocked: persisted.hasPin || bioActive,
      lockedByInactivity: false,
    );
    _ref.read(languageProvider.notifier).state = persisted.session.user.language;
  }

  Future<void> refreshBiometricCapability() async {
    final cap = await _biometrics.checkCapability();
    if (!mounted) return;
    state = state.copyWith(
      biometricReady: cap.isReady,
      biometricHasFace: cap.hasFace,
      biometricHasFingerprint: cap.hasFingerprint,
    );
  }

  void setAuthenticated(AuthSession session) {
    state = state.copyWith(
      token: session.token,
      user: session.user,
      pinLocked: false,
      lockedByInactivity: false,
    );
    _ref.read(languageProvider.notifier).state = session.user.language;
    _pinStore.saveSession(session).then((_) async {
      final hasPin = await _pinStore.hasPin();
      final bioEnabled = await _pinStore.isBiometricEnabled();
      final cap = await _biometrics.checkCapability();
      if (mounted) {
        state = state.copyWith(
          hasDevicePin: hasPin,
          biometricEnabled: bioEnabled,
          biometricReady: cap.isReady,
          biometricHasFace: cap.hasFace,
          biometricHasFingerprint: cap.hasFingerprint,
        );
      }
    }).catchError((_) {});
  }

  Future<void> setDevicePin(String pin) async {
    await _pinStore.setPin(pin);
    if (state.token != null && state.user != null) {
      await _pinStore.saveSession(AuthSession(token: state.token!, user: state.user!));
    }
    state = state.copyWith(hasDevicePin: true, pinLocked: false, lockedByInactivity: false);
  }

  Future<void> removeDevicePin() async {
    await _pinStore.clearPin();
    state = state.copyWith(hasDevicePin: false, pinLocked: false, lockedByInactivity: false);
  }

  /// Enables or disables Face ID / Fingerprint unlock (verifies hardware + live biometric prompt before enabling).
  Future<bool> setBiometricEnabled(bool enabled, {required String reason}) async {
    if (!enabled) {
      await _pinStore.setBiometricEnabled(false);
      state = state.copyWith(biometricEnabled: false);
      return true;
    }
    final cap = await _biometrics.checkCapability();
    if (!cap.isReady) {
      state = state.copyWith(biometricReady: false, biometricEnabled: false);
      return false;
    }
    final ok = await _biometrics.authenticate(reason: reason);
    if (!ok) return false;
    await _pinStore.setBiometricEnabled(true);
    if (state.token != null && state.user != null) {
      await _pinStore.saveSession(AuthSession(token: state.token!, user: state.user!));
    }
    state = state.copyWith(
      biometricEnabled: true,
      biometricReady: true,
      biometricHasFace: cap.hasFace,
      biometricHasFingerprint: cap.hasFingerprint,
    );
    return true;
  }

  Future<bool> unlockWithBiometrics({required String reason}) async {
    if (!state.canUseBiometricUnlock) return false;
    final ok = await _biometrics.authenticate(reason: reason);
    if (ok && mounted) {
      state = state.copyWith(pinLocked: false, lockedByInactivity: false);
    }
    return ok;
  }

  void lockWithPin() {
    if (state.isSignedIn && (state.hasDevicePin || state.canUseBiometricUnlock)) {
      state = state.copyWith(pinLocked: true, lockedByInactivity: false);
    }
  }

  /// Automatically locks any signed-in session after 5 minutes of inactivity.
  /// User can unlock via Biometric, PIN, Password + OTP, or Email OTP.
  void lockForInactivity() {
    if (state.isSignedIn && !state.pinLocked) {
      state = state.copyWith(pinLocked: true, lockedByInactivity: true);
    }
  }

  Future<PinVerifyResult> unlockWithPin(String pin) async {
    final result = await _pinStore.verifyPin(pin);
    if (result.ok) {
      state = state.copyWith(pinLocked: false, lockedByInactivity: false);
    } else if (result.lockedOut) {
      await signOut();
    }
    return result;
  }

  void unlockWithFreshSession(AuthSession session) {
    setAuthenticated(session);
  }

  /// App startup / shell bootstrap:
  /// 1. Hydrates local Drift history, glucose logs, and active OGTT immediately (offline-first).
  /// 2. Refreshes /v1/rules/current and checks rule staleness.
  /// 3. Syncs any pending offline screenings/logs and merges server history.
  Future<void> bootstrapSessionData() async {
    await _loadLocalState();
    final rulesState = await _rulesCache.refreshOrLoad();
    state = state.copyWith(isRulesStale: rulesState.isStale);

    final token = state.token;
    if (token != null && token.isNotEmpty) {
      await syncPendingAndRefresh();
    }
  }

  Future<void> _loadLocalState() async {
    final localScreenings = await _syncRepo.loadLocalScreenings();
    final localLogs = await _syncRepo.loadLocalGlucoseLogs();
    final activeOgtt = await _ogttRepo.loadActiveOgtt();
    final localOgtt = await _ogttRepo.loadLocalOgttTests();
    final schedule = await _scheduleStore.load();
    state = state.copyWith(
      screenings: localScreenings,
      glucoseLogs: localLogs,
      ogttTests: localOgtt,
      activeOgtt: activeOgtt,
      clearActiveOgtt: activeOgtt == null,
      checkupSchedule: schedule,
    );
  }

  /// Checks server for any pending automatic Change Check-in event.
  /// Never triggers while an urgent clinical alert is active (Spec Section 3).
  Future<ChangeEventRecord?> checkPendingChangeEvent({bool suppressForAlert = false}) async {
    if (suppressForAlert) return null;
    final token = state.token;
    if (token == null || token.isEmpty) return null;
    try {
      final ev = await _api.getPendingChangeEvent(token);
      if (!mounted) return ev;
      state = state.copyWith(
        pendingChangeEvent: ev,
        clearPendingChangeEvent: ev == null,
      );
      return ev;
    } catch (_) {
      return state.pendingChangeEvent;
    }
  }

  void clearPendingChangeEvent() {
    state = state.copyWith(clearPendingChangeEvent: true);
  }

  Future<void> snoozePendingChangeEvent(int eventId) async {
    final token = state.token;
    state = state.copyWith(clearPendingChangeEvent: true);
    if (token != null && token.isNotEmpty) {
      try {
        await _api.snoozeChangeEvent(token, eventId);
      } catch (_) {}
    }
  }

  Future<void> dismissPendingChangeEvent(int eventId, {bool turnOff = false}) async {
    final token = state.token;
    state = state.copyWith(clearPendingChangeEvent: true);
    if (token != null && token.isNotEmpty) {
      try {
        await _api.dismissChangeEvent(token, eventId, turnOff: turnOff);
        if (turnOff && state.user != null) {
          final updated = state.user!.copyWith(checkinsEnabled: false);
          state = state.copyWith(user: updated);
          await _pinStore.updateUser(updated);
        }
      } catch (_) {}
    }
  }

  /// Saves and schedules (or disables) the user's checkup schedule reminder.
  Future<CheckupSchedule> saveCheckupSchedule(CheckupSchedule schedule) async {
    final now = _ref.read(clockProvider)();
    final resolved = schedule.enabled
        ? schedule.copyWith(
            nextDueAt: schedule.nextDueAt ?? schedule.computeNextDue(now),
          )
        : schedule.copyWith(clearNextDueAt: true);

    await _scheduleStore.save(resolved);
    if (mounted) {
      state = state.copyWith(checkupSchedule: resolved);
    }

    final s = _ref.read(stringsProvider);
    if (resolved.enabled && resolved.nextDueAt != null) {
      await _notifications.requestPermissions();
      await _notifications.scheduleCheckupReminder(
        dueAt: resolved.nextDueAt!,
        title: s.scheduleDueTitle,
        body: '${s.scheduleSummaryLabel(resolved.intervalValue, resolved.intervalUnit.name)} — ${s.scheduleDueBody}',
      );
    } else {
      await _notifications.cancelCheckupReminder();
    }
    return resolved;
  }

  /// Marks the current due checkup done and advances nextDueAt by the configured interval.
  Future<CheckupSchedule> completeCurrentCheckup() async {
    final now = _ref.read(clockProvider)();
    final cur = state.checkupSchedule;
    if (!cur.enabled) return cur;
    final next = cur.copyWith(
      lastCompletedAt: now,
      nextDueAt: cur.computeNextDue(now),
    );
    return saveCheckupSchedule(next);
  }

  /// Snoozes a due checkup pop-up by 1 day at the user's preferred reminder time.
  Future<CheckupSchedule> snoozeCheckupOneDay() async {
    final now = _ref.read(clockProvider)().toLocal();
    final cur = state.checkupSchedule;
    if (!cur.enabled) return cur;
    final tomorrow = DateTime(now.year, now.month, now.day + 1, cur.hour, cur.minute);
    return saveCheckupSchedule(cur.copyWith(nextDueAt: tomorrow));
  }

  Future<void> recordConsent({String policyVersion = '1.0'}) async {
    final token = state.token;
    if (token == null) return;
    await _api.recordConsent(token, policyVersion: policyVersion);
    final updated = state.user?.copyWith(
      consentVersion: policyVersion,
      consentedAt: DateTime.now().toUtc().toIso8601String(),
    );
    state = state.copyWith(user: updated);
    if (updated != null) {
      await _pinStore.updateUser(updated);
    }
  }

  Future<void> recordContextConsent({required bool accepted}) async {
    final token = state.token;
    if (token == null) return;
    await _api.recordConsent(
      token,
      policyVersion: '2026-12-context-v1',
      consentType: 'context_survey',
      accepted: accepted,
    );
    final updated = state.user?.copyWith(contextSurveyConsented: accepted);
    state = state.copyWith(user: updated);
    if (updated != null) {
      await _pinStore.updateUser(updated);
    }
  }

  Future<void> updateProfile({
    String? name,
    String? username,
    String? gender,
    String? language,
    String? stateName,
    String? lga,
    bool? checkinsEnabled,
  }) async {
    final token = state.token;
    if (language != null) {
      _ref.read(languageProvider.notifier).state = language;
    }
    if (token == null) return;
    final updated = await _api.updateProfile(
      token,
      name: name,
      username: username,
      gender: gender,
      language: language,
      state: stateName,
      lga: lga,
      checkinsEnabled: checkinsEnabled,
    );
    state = state.copyWith(user: updated);
    await _pinStore.updateUser(updated);
  }

  Future<void> updatePassword({
    String? currentPassword,
    required String password,
  }) async {
    final token = state.token;
    if (token == null) return;
    final updated = await _api.updatePassword(
      token,
      currentPassword: currentPassword,
      password: password,
    );
    state = state.copyWith(user: updated);
    await _pinStore.updateUser(updated);
  }

  void setMonitoringMode(bool enabled) {
    state = state.copyWith(monitoringMode: enabled);
  }

  Future<ScreeningRecord> submitScreening(ScreeningInput input) async {
    final record = await _syncRepo.submitScreening(
      token: state.token,
      input: input,
    );
    final rulesState = await _rulesCache.loadLocal();
    final updatedList = await _syncRepo.loadLocalScreenings();
    state = state.copyWith(
      screenings: updatedList,
      isRulesStale: rulesState.isStale,
      monitoringMode: record.result.kind == 'monitoring' ? true : state.monitoringMode,
    );
    // Auto-check for detected sudden change (suppressed during urgent clinical alerts)
    if (record.result.kind != 'alert') {
      await checkPendingChangeEvent();
    }
    return record;
  }

  Future<GlucoseLogEntry> logGlucose({
    required double value,
    required String unit,
    required String context,
    String readingSource = 'meter',
    List<String> contextChips = const [],
    required DateTime loggedAt,
  }) async {
    final entry = await _syncRepo.logGlucose(
      token: state.token,
      value: value,
      unit: unit,
      context: context,
      readingSource: readingSource,
      contextChips: contextChips,
      loggedAt: loggedAt,
    );
    final updatedLogs = await _syncRepo.loadLocalGlucoseLogs();
    state = state.copyWith(glucoseLogs: updatedLogs);
    // Auto-check for detected sudden change (never during urgent hypoglycemia/severe hyperglycemia alerts)
    if (entry.flagged != 'low' && entry.flagged != 'very_high') {
      await checkPendingChangeEvent();
    }
    return entry;
  }

  Future<SyncRunSummary?> syncPendingAndRefresh() async {
    final token = state.token;
    if (token == null || token.isEmpty) return null;
    state = state.copyWith(syncing: true, clearSyncError: true, clearHistoryError: true);
    try {
      final summary = await _syncRepo.syncAllPending(token);
      final refreshedScreenings = await _syncRepo.refreshScreeningsFromServer(token);
      final refreshedLogs = await _syncRepo.refreshGlucoseLogsFromServer(token);
      final rulesState = await _rulesCache.refreshOrLoad();
      state = state.copyWith(
        screenings: refreshedScreenings,
        glucoseLogs: refreshedLogs,
        isRulesStale: rulesState.isStale,
        syncing: false,
      );
      await checkPendingChangeEvent();
      return summary;
    } catch (e) {
      // Keep local Drift data visible even when offline/erroring
      await _loadLocalState();
      state = state.copyWith(syncing: false, syncError: e.toString());
      return null;
    }
  }

  Future<void> dismissMismatch(String clientUuid) async {
    await _syncRepo.dismissMismatch(clientUuid);
    final updated = await _syncRepo.loadLocalScreenings();
    state = state.copyWith(screenings: updated);
  }

  Future<void> refreshOgttState({bool syncServer = false}) async {
    final token = state.token;
    final all = (syncServer && token != null && token.isNotEmpty)
        ? await _ogttRepo.refreshFromServer(token)
        : await _ogttRepo.loadLocalOgttTests();
    final active = await _ogttRepo.loadActiveOgtt();
    if (!mounted) return;
    state = state.copyWith(
      activeOgtt: active,
      clearActiveOgtt: active == null,
      ogttTests: all,
    );
  }

  Future<void> refreshScreenings() async {
    await _loadLocalState();
    final token = state.token;
    if (token == null || token.isEmpty) return;
    state = state.copyWith(loadingHistory: true, clearHistoryError: true);
    try {
      await _syncRepo.syncAllPending(token);
      final list = await _syncRepo.refreshScreeningsFromServer(token);
      state = state.copyWith(screenings: list, loadingHistory: false);
    } catch (e) {
      state = state.copyWith(loadingHistory: false, historyError: e.toString());
    }
  }

  Future<void> refreshGlucoseLogs() async {
    await _loadLocalState();
    final token = state.token;
    if (token == null || token.isEmpty) return;
    state = state.copyWith(loadingLogs: true, clearLogsError: true);
    try {
      await _syncRepo.syncAllPending(token);
      final list = await _syncRepo.refreshGlucoseLogsFromServer(token);
      state = state.copyWith(glucoseLogs: list, loadingLogs: false);
    } catch (e) {
      state = state.copyWith(loadingLogs: false, logsError: e.toString());
    }
  }

  Future<void> signOut() async {
    final token = state.token;
    if (token != null) {
      try {
        await _api.logout(token);
      } catch (_) {
        // Proceed with local cleanup even if network fails.
      }
    }
    await _ref.read(dreamaDatabaseProvider).clearUserData();
    await _pinStore.clearAll();
    state = const DreamaSessionState();
  }
}

final sessionProvider =
    StateNotifierProvider<DreamaSessionNotifier, DreamaSessionState>(
  (ref) => DreamaSessionNotifier(ref),
);
