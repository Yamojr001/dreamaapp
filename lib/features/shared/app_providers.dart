import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/l10n/dreama_strings.dart';
import '../../data/models/api_models.dart';
import '../../data/reference/nigeria_locations.dart';
import '../../data/remote/dreama_api_client.dart';
import '../../domain/drid/rule_set.dart';
import '../../domain/drid/scoring_engine.dart';

/// Active API client — defaults to live Laravel v1 API via Dio; overridable in tests.
final dreamaApiProvider = Provider<DreamaApi>((ref) => DioDreamaApiClient());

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

ScoringEngine? _cachedLocalEngine;

/// Bundled DRID v2.0.0 RuleSet + ScoringEngine (used in Phase 3 ONLY for local safety gates G1/G2/alerts).
final localScoringEngineProvider = FutureProvider<ScoringEngine>((ref) async {
  if (_cachedLocalEngine != null) return _cachedLocalEngine!;
  final raw = await rootBundle.loadString('assets/rules/drid-2.0.0.json');
  final map = jsonDecode(raw) as Map<String, dynamic>;
  _cachedLocalEngine = ScoringEngine(RuleSet.fromJson(map));
  return _cachedLocalEngine!;
});

/// Application session state (auth token, user profile, monitoring mode, history, logs).
class DreamaSessionState {
  const DreamaSessionState({
    this.token,
    this.user,
    this.monitoringMode = false,
    this.screenings = const [],
    this.glucoseLogs = const [],
    this.loadingHistory = false,
    this.loadingLogs = false,
    this.historyError,
    this.logsError,
  });

  final String? token;
  final UserProfile? user;
  final bool monitoringMode;
  final List<ScreeningRecord> screenings;
  final List<GlucoseLogEntry> glucoseLogs;
  final bool loadingHistory;
  final bool loadingLogs;
  final String? historyError;
  final String? logsError;

  bool get isSignedIn => token != null && token!.isNotEmpty && user != null;

  ScreeningRecord? get latestScreening => screenings.isEmpty ? null : screenings.first;
  GlucoseLogEntry? get latestGlucoseLog => glucoseLogs.isEmpty ? null : glucoseLogs.first;

  DreamaSessionState copyWith({
    String? token,
    UserProfile? user,
    bool? monitoringMode,
    List<ScreeningRecord>? screenings,
    List<GlucoseLogEntry>? glucoseLogs,
    bool? loadingHistory,
    bool? loadingLogs,
    String? historyError,
    String? logsError,
    bool clearHistoryError = false,
    bool clearLogsError = false,
  }) =>
      DreamaSessionState(
        token: token ?? this.token,
        user: user ?? this.user,
        monitoringMode: monitoringMode ?? this.monitoringMode,
        screenings: screenings ?? this.screenings,
        glucoseLogs: glucoseLogs ?? this.glucoseLogs,
        loadingHistory: loadingHistory ?? this.loadingHistory,
        loadingLogs: loadingLogs ?? this.loadingLogs,
        historyError: clearHistoryError ? null : (historyError ?? this.historyError),
        logsError: clearLogsError ? null : (logsError ?? this.logsError),
      );
}

class DreamaSessionNotifier extends StateNotifier<DreamaSessionState> {
  DreamaSessionNotifier(this._ref) : super(const DreamaSessionState());

  final Ref _ref;

  DreamaApi get _api => _ref.read(dreamaApiProvider);

  void setAuthenticated(AuthSession session) {
    state = state.copyWith(token: session.token, user: session.user);
    _ref.read(languageProvider.notifier).state = session.user.language;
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
  }

  Future<void> updateProfile({
    String? name,
    String? language,
    String? stateName,
    String? lga,
  }) async {
    final token = state.token;
    if (language != null) {
      _ref.read(languageProvider.notifier).state = language;
    }
    if (token == null) return;
    final updated = await _api.updateProfile(
      token,
      name: name,
      language: language,
      state: stateName,
      lga: lga,
    );
    state = state.copyWith(user: updated);
  }

  void setMonitoringMode(bool enabled) {
    state = state.copyWith(monitoringMode: enabled);
  }

  void prependScreening(ScreeningRecord record) {
    state = state.copyWith(
      screenings: [record, ...state.screenings],
      monitoringMode: record.result.kind == 'monitoring' ? true : state.monitoringMode,
    );
  }

  void prependGlucoseLog(GlucoseLogEntry entry) {
    state = state.copyWith(glucoseLogs: [entry, ...state.glucoseLogs]);
  }

  Future<void> refreshScreenings() async {
    final token = state.token;
    if (token == null) return;
    state = state.copyWith(loadingHistory: true, clearHistoryError: true);
    try {
      final list = await _api.listScreenings(token);
      state = state.copyWith(screenings: list, loadingHistory: false);
    } catch (e) {
      state = state.copyWith(loadingHistory: false, historyError: e.toString());
    }
  }

  Future<void> refreshGlucoseLogs() async {
    final token = state.token;
    if (token == null) return;
    state = state.copyWith(loadingLogs: true, clearLogsError: true);
    try {
      final list = await _api.listGlucoseLogs(token);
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
        // Proceed with local session clear even if network fails on logout.
      }
    }
    state = const DreamaSessionState();
  }
}

final sessionProvider =
    StateNotifierProvider<DreamaSessionNotifier, DreamaSessionState>(
  (ref) => DreamaSessionNotifier(ref),
);
