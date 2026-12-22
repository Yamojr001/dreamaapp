import 'dart:convert';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:dreama_app/core/notifications/ogtt_notification_service.dart';
import 'package:dreama_app/data/local/dreama_crypto.dart';
import 'package:dreama_app/data/local/dreama_database.dart';
import 'package:dreama_app/data/models/api_models.dart';
import 'package:dreama_app/data/remote/dreama_api_client.dart';
import 'package:dreama_app/data/repositories/offline_sync_repository.dart';
import 'package:dreama_app/data/repositories/rules_cache_repository.dart';
import 'package:dreama_app/domain/drid/glucose_unit.dart';
import 'package:dreama_app/domain/drid/screening_models.dart';
import 'package:dreama_app/features/home/home_screen.dart';
import 'package:dreama_app/features/ogtt/ogtt_flow_screen.dart';
import 'package:dreama_app/features/shared/app_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class ToggleableNetworkApi implements DreamaApi {
  ToggleableNetworkApi(this.rulesMap);

  final Map<String, dynamic> rulesMap;
  bool offline = true;
  bool forceMismatchOnSync = false;
  int syncCalls = 0;
  int glucoseLogCalls = 0;

  @override
  Future<Map<String, dynamic>> getCurrentRules() async {
    if (offline) throw const DreamaApiException('Offline', isNetworkError: true);
    return rulesMap;
  }

  @override
  Future<ScreeningRecord> createScreening(String token, ScreeningInput input) async {
    if (offline) throw const DreamaApiException('Offline', isNetworkError: true);
    return ScreeningRecord(
      referenceId: 'SCR-ONLINE01',
      result: const ScreeningResult(
        kind: 'result',
        score: 40,
        tierIndex: 1,
        tierName: 'Moderate',
        confidence: 'Medium',
        nextStepKey: 'clinic_check_next_visit',
        engineVersion: 'drid-2.0.0',
        source: 'server',
      ),
      createdAt: DateTime.utc(2027, 1, 15, 9),
    );
  }

  @override
  Future<List<SyncScreeningOutcome>> syncScreenings(
    String token,
    List<SyncScreeningPayload> items,
  ) async {
    if (offline) throw const DreamaApiException('Offline', isNetworkError: true);
    syncCalls += 1;
    return items.map((item) {
      final deviceTier = item.deviceResult['tier'] as String?;
      final serverTier = forceMismatchOnSync ? 'High' : (deviceTier ?? 'Low');
      final serverScore = forceMismatchOnSync ? 68 : ((item.deviceResult['score'] as num?)?.toInt() ?? 0);
      return SyncScreeningOutcome(
        clientUuid: item.clientUuid,
        record: ScreeningRecord(
          referenceId: 'SCR-SYNC-${item.clientUuid.substring(0, 6)}',
          result: ScreeningResult(
            kind: 'result',
            score: serverScore,
            tierName: serverTier,
            confidence: 'High',
            reasons: forceMismatchOnSync ? const ['diagnostic_range'] : const [],
            nextStepKey: forceMismatchOnSync ? 'see_doctor_1_2w' : 'screen_again_12m',
            engineVersion: 'drid-2.0.0',
            source: 'server',
          ),
          provisionalMismatch: forceMismatchOnSync,
          createdAt: item.clientRecordedAt,
        ),
        changed: forceMismatchOnSync,
        previousTier: deviceTier,
      );
    }).toList();
  }

  @override
  Future<List<ScreeningRecord>> listScreenings(String token) async {
    if (offline) throw const DreamaApiException('Offline', isNetworkError: true);
    return const [];
  }

  @override
  Future<GlucoseLogEntry> createGlucoseLog(
    String token, {
    required double value,
    required String unit,
    required String context,
    String readingSource = 'meter',
    List<String> contextChips = const [],
    required DateTime loggedAt,
  }) async {
    if (offline) throw const DreamaApiException('Offline', isNetworkError: true);
    glucoseLogCalls += 1;
    final mgdl = unit == 'mmol' ? value * 18 : value;
    return GlucoseLogEntry(
      id: glucoseLogCalls,
      valueMgdl: mgdl,
      originalValue: value,
      originalUnit: unit,
      context: context,
      loggedAt: loggedAt,
      flagged: mgdl < 70 ? 'low' : 'normal',
    );
  }

  @override
  Future<List<GlucoseLogEntry>> listGlucoseLogs(String token) async {
    if (offline) throw const DreamaApiException('Offline', isNetworkError: true);
    return const [];
  }

  @override
  Future<List<OgttRecord>> listOgtt(String token) async => const [];

  @override
  Future<OgttRecord> startOgtt(
    String token, {
    required bool pregnant,
    required bool diagnosed,
    required bool unwellToday,
    required bool prepConfirmed,
  }) async {
    if (offline) throw const DreamaApiException('Offline', isNetworkError: true);
    return OgttRecord(
      localId: 'srv-og',
      referenceId: 'OG-SRV01',
      status: 'eligible',
      createdAt: DateTime.utc(2027, 1, 15, 8),
    );
  }

  @override
  Future<OgttRecord> recordOgttBaseline(
    String token,
    String id, {
    required double value,
    required String unit,
    required String source,
    required DateTime time,
  }) async {
    if (offline) throw const DreamaApiException('Offline', isNetworkError: true);
    throw const DreamaApiException('Offline', isNetworkError: true);
  }

  @override
  Future<OgttRecord> markOgttDrinkStarted(String token, String id, DateTime drinkStartedAt) async {
    throw const DreamaApiException('Offline', isNetworkError: true);
  }

  @override
  Future<OgttRecord> recordOgttSecondReading(
    String token,
    String id, {
    required double value,
    required String unit,
    required String source,
    required DateTime time,
  }) async {
    throw const DreamaApiException('Offline', isNetworkError: true);
  }

  @override
  Future<OgttRecord> abandonOgtt(String token, String id, String reason) async {
    throw const DreamaApiException('Offline', isNetworkError: true);
  }

  @override
  Future<int> requestOtp({required String email, String language = 'en'}) async => 600;

  @override
  Future<AuthSession> verifyOtp({required String email, required String code, String language = 'en'}) async =>
      AuthSession(token: 'tok', user: UserProfile(id: 1, email: email));

  @override
  Future<PasswordLoginResult> loginWithPassword({
    required String identifier,
    required String password,
    String? otpCode,
    String language = 'en',
  }) async =>
      const PasswordLoginResult(requiresTwoFactor: true, maskedEmail: 'a***@b.com');

  @override
  Future<UserProfile> updatePassword(
    String token, {
    String? currentPassword,
    required String password,
  }) async =>
      const UserProfile(id: 1, email: 'a@b.com', hasPassword: true);

  @override
  Future<void> logout(String token) async {}

  @override
  Future<void> recordConsent(
    String token, {
    required String policyVersion,
    String consentType = 'platform_terms',
    bool accepted = true,
  }) async {}

  @override
  Future<ChangeEventRecord?> getPendingChangeEvent(String token) async => null;

  @override
  Future<({ChangeEventRecord event, String closingMessageKey, bool hasActiveDoctorShare})> respondChangeEvent(
    String token,
    int id, {
    required Map<String, dynamic> answers,
    String? note,
    int? responseSeconds,
  }) async =>
      throw const DreamaApiException('Offline', isNetworkError: true);

  @override
  Future<void> snoozeChangeEvent(String token, int id) async {}

  @override
  Future<void> dismissChangeEvent(String token, int id, {bool turnOff = false}) async {}

  @override
  Future<LifeEventRecord> createLifeEvent(
    String token, {
    required String category,
    required String key,
    required String startedOn,
    String? note,
  }) async =>
      throw const DreamaApiException('Offline', isNetworkError: true);

  @override
  Future<PatientInsightsData> getInsights(String token) async => const PatientInsightsData();

  @override
  Future<List<DoctorShareRecord>> listShares(String token) async => const [];

  @override
  Future<CreatedShareCode> createShare(
    String token, {
    required Map<String, bool> scope,
    required int durationDays,
    required bool allowExport,
    required bool notifyBigChanges,
  }) async =>
      throw const DreamaApiException('Offline', isNetworkError: true);

  @override
  Future<void> revokeShare(String token, int id) async {}

  @override
  Future<List<ShareActivityItem>> getShareActivity(String token, int id) async => const [];

  @override
  Future<UserProfile> getProfile(String token) async => const UserProfile(id: 1, email: 'a@b.com');

  @override
  Future<UserProfile> updateProfile(
    String token, {
    String? name,
    String? username,
    String? gender,
    String? language,
    String? state,
    String? lga,
    bool? checkinsEnabled,
  }) async =>
      const UserProfile(id: 1, email: 'a@b.com');

  @override
  Future<Map<String, dynamic>> exportMyData(String token) async => const {};

  @override
  Future<String> deleteAccount(String token) async => 'Deleted';
}

Future<void> settleAsync(WidgetTester tester) async {
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
}

Future<void> scrollAndTap(WidgetTester tester, Finder finder, {bool settle = true}) async {
  final listScrollable = find.descendant(
    of: find.byType(ListView),
    matching: find.byType(Scrollable),
  );
  await tester.scrollUntilVisible(finder, 200, scrollable: listScrollable.first);
  await tester.pump();
  await tester.tap(finder);
  await settleAsync(tester);
  if (settle) {
    await tester.pumpAndSettle();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late Map<String, dynamic> bundledRulesMap;
  late String bundledRulesRaw;

  setUpAll(() async {
    bundledRulesRaw = await rootBundle.loadString('assets/rules/drid-2.0.0.json');
    bundledRulesMap = jsonDecode(bundledRulesRaw) as Map<String, dynamic>;
  });

  test('Phase 4: Airplane-mode screening encrypts at rest in Drift, syncs when online, and reconciles mismatch with zero-PHI log',
      () async {
    final db = DreamaDatabase.inMemory();
    addTearDown(db.close);
    final crypto = DreamaCrypto(InMemoryKeyStore());
    final api = ToggleableNetworkApi(bundledRulesMap)
      ..offline = true
      ..forceMismatchOnSync = true;
    final clockNow = DateTime.utc(2027, 1, 15, 9, 0);
    final rulesCache = RulesCacheRepository(db: db, api: api, clock: () => clockNow);
    final repo = OfflineSyncRepository(
      db: db,
      crypto: crypto,
      api: api,
      rulesCache: rulesCache,
      clock: () => clockNow,
    );

    // 1. Submit screening while offline (airplane mode) — exact DRID v2 score 43 -> Moderate
    const input = ScreeningInput(
      diagnosed: false,
      emergencySymptoms: false,
      ageYears: 36,
      sex: 'male',
      heightCm: 175,
      weightKg: 82,
      familyHistory: 'other_relative',
      activityBand: '150_plus',
      glucoseValue: 112,
      glucoseUnit: GlucoseUnitType.mgdl,
      fasted8h: true,
    );

    final offlineRecord = await repo.submitScreening(token: 'tok-123', input: input);
    expect(offlineRecord.pendingSync, isTrue);
    expect(offlineRecord.result.source, 'device');
    expect(offlineRecord.result.tierName, 'Moderate');

    // 2. Verify raw SQLite storage contains ONLY AES-256-GCM ciphertext (zero plaintext health answers)
    final rawRows = await db.customSelect('SELECT answers_ciphertext, result_ciphertext FROM local_screenings').get();
    expect(rawRows.length, 1);
    final rawAnswers = rawRows.first.read<String>('answers_ciphertext');
    final rawResult = rawRows.first.read<String>('result_ciphertext');
    expect(rawAnswers, startsWith('enc:v1:'));
    expect(rawResult, startsWith('enc:v1:'));
    expect(rawAnswers.contains('other_relative'), isFalse);
    expect(rawAnswers.contains('112'), isFalse);
    expect(rawResult.contains('Moderate'), isFalse);

    // 3. Also log an offline low glucose reading in airplane mode
    final offlineLog = await repo.logGlucose(
      token: 'tok-123',
      value: 62,
      unit: 'mgdl',
      context: 'fasting',
      loggedAt: clockNow,
    );
    expect(offlineLog.pendingSync, isTrue);
    expect(offlineLog.flagged, 'low');

    // 4. Come back online and sync: server recomputes and overrides Moderate -> High
    api.offline = false;
    final summary = await repo.syncAllPending('tok-123');
    expect(summary.syncedScreenings, 1);
    expect(summary.syncedGlucoseLogs, 1);
    expect(summary.mismatchCount, 1);
    expect(api.syncCalls, 1);
    expect(api.glucoseLogCalls, 1);

    // 5. Verify local Drift DB now holds authoritative server result + mismatch flag + zero-PHI telemetry row
    final localAfter = await repo.loadLocalScreenings();
    expect(localAfter.first.pendingSync, isFalse);
    expect(localAfter.first.result.source, 'server');
    expect(localAfter.first.result.tierName, 'High');
    expect(localAfter.first.provisionalMismatch, isTrue);
    expect(localAfter.first.previousTier, 'Moderate');

    final mismatchEvents = await db.listMismatchEvents();
    expect(mismatchEvents.length, 1);
    expect(mismatchEvents.first.deviceKind, 'result');
    expect(mismatchEvents.first.serverKind, 'result');
    expect(mismatchEvents.first.engineVersion, 'drid-2.0.0');
  });

  test('Phase 4: RulesCacheRepository detects stale rules older than 30 days and refreshes from API', () async {
    final db = DreamaDatabase.inMemory();
    addTearDown(db.close);
    final api = ToggleableNetworkApi(bundledRulesMap)..offline = true;

    await db.upsertCachedRules(
      version: 'drid-2.0.0',
      rulesJson: bundledRulesRaw,
      fetchedAt: DateTime.utc(2026, 11, 1),
    );

    final rulesCache = RulesCacheRepository(
      db: db,
      api: api,
      maxCacheAgeDays: 30,
      clock: () => DateTime.utc(2027, 1, 15),
    );

    final staleState = await rulesCache.loadLocal();
    expect(staleState.isStale, isTrue);

    api.offline = false;
    final refreshed = await rulesCache.refreshOrLoad();
    expect(refreshed.isStale, isFalse);
    expect(refreshed.ruleSet.version, 'drid-2.0.0');
  });

  testWidgets('Phase 4 UI: HomeScreen displays pending sync banner and mismatch update after Sync now',
      (tester) async {
    final db = DreamaDatabase.inMemory();
    final api = ToggleableNetworkApi(bundledRulesMap)
      ..offline = true
      ..forceMismatchOnSync = true;

    final container = ProviderContainer(
      overrides: [
        dreamaApiProvider.overrideWithValue(api),
        dreamaKeyStoreProvider.overrideWithValue(InMemoryKeyStore()),
        dreamaDatabaseProvider.overrideWithValue(db),
        ogttNotificationServiceProvider.overrideWithValue(InMemoryOgttNotificationService()),
        clockProvider.overrideWithValue(() => DateTime.utc(2027, 1, 15, 9)),
      ],
    );

    container.read(sessionProvider.notifier).setAuthenticated(
          const AuthSession(
            token: 'tok-123',
            user: UserProfile(id: 1, email: 'amina@example.com', consentVersion: '1.0'),
          ),
        );

    await tester.runAsync(() async {
      await container.read(sessionProvider.notifier).submitScreening(
            const ScreeningInput(
              diagnosed: false,
              emergencySymptoms: false,
              ageYears: 36,
              sex: 'male',
              heightCm: 175,
              weightKg: 82,
              familyHistory: 'other_relative',
              activityBand: '150_plus',
              glucoseValue: 112,
              glucoseUnit: GlucoseUnitType.mgdl,
              fasted8h: true,
            ),
          );
    });

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: Scaffold(
            body: HomeScreen(onStartScreening: () {}, onOpenOgtt: () {}),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('home_pending_sync_banner')), findsOneWidget);
    expect(find.text('Estimated, will be checked when you are online.'), findsOneWidget);

    // Go online and tap Sync now
    api.offline = false;
    await tester.tap(find.byKey(const Key('home_sync_now_button')));
    await settleAsync(tester);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('home_pending_sync_banner')), findsNothing);
    expect(find.textContaining('Moderate risk → High risk'), findsOneWidget);
    expect(find.text('High risk'), findsOneWidget);

    await tester.runAsync(() async {
      container.dispose();
      await db.close();
    });
  });

  testWidgets('Phase 5: Full OGTT completes across closed/reopened app with late reading and meter note',
      (tester) async {
    final db = DreamaDatabase.inMemory();
    final api = ToggleableNetworkApi(bundledRulesMap)..offline = true;
    final notif = InMemoryOgttNotificationService();
    var currentTime = DateTime.utc(2027, 1, 15, 8, 0);

    final keyStore = InMemoryKeyStore();
    ProviderContainer makePersistentContainer() => ProviderContainer(
          overrides: [
            dreamaApiProvider.overrideWithValue(api),
            dreamaKeyStoreProvider.overrideWithValue(keyStore),
            dreamaDatabaseProvider.overrideWithValue(db),
            ogttNotificationServiceProvider.overrideWithValue(notif),
            clockProvider.overrideWithValue(() => currentTime),
          ],
        );

    final c1 = makePersistentContainer();

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: c1,
        child: const MaterialApp(home: OgttFlowScreen()),
      ),
    );
    await settleAsync(tester);

    // O1 eligibility (all No) + O2 prep (all checked)
    await scrollAndTap(tester, find.byKey(const Key('ogtt_preg_no')), settle: false);
    await scrollAndTap(tester, find.byKey(const Key('ogtt_diag_no')), settle: false);
    await scrollAndTap(tester, find.byKey(const Key('ogtt_unwell_no')), settle: false);
    await scrollAndTap(tester, find.byKey(const Key('ogtt_prep_fasted')), settle: false);
    await scrollAndTap(tester, find.byKey(const Key('ogtt_prep_drink')), settle: false);
    await scrollAndTap(tester, find.byKey(const Key('ogtt_prep_rest')), settle: false);
    await scrollAndTap(tester, find.byKey(const Key('ogtt_start_button')), settle: false);

    expect(notif.permissionsRequested, isTrue);

    // O3 Reading 1: 95 mg/dL via meter -> indicative-only note appears
    await tester.enterText(find.byKey(const Key('ogtt_baseline_input')), '95');
    await scrollAndTap(tester, find.byKey(const Key('ogtt_base_meter')), settle: false);
    expect(find.text('Indicative only. Confirm in a laboratory.'), findsOneWidget);
    await scrollAndTap(tester, find.byKey(const Key('ogtt_save_baseline_button')), settle: false);

    // O4 Start 2-hour timer at 08:00 UTC
    await scrollAndTap(tester, find.byKey(const Key('ogtt_start_timer_button')), settle: false);
    expect(find.byKey(const Key('ogtt_due_time_label')), findsOneWidget);
    expect(notif.scheduledReminders.length, 1);
    expect(notif.scheduledReminders.values.first, DateTime.utc(2027, 1, 15, 10, 0));

    // Simulate closing the app completely and reopening 135 minutes later (late!)
    await tester.pumpWidget(const SizedBox.shrink());
    await settleAsync(tester);

    currentTime = DateTime.utc(2027, 1, 15, 10, 15); // 135 min elapsed -> late (>130)
    final c2 = makePersistentContainer();

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: c2,
        child: const MaterialApp(key: ValueKey('reopened_ogtt'), home: OgttFlowScreen()),
      ),
    );
    await settleAsync(tester);

    // Resumed straight into waiting timer with late warning visible
    expect(find.textContaining('elapsed: 135 min'), findsOneWidget);
    expect(find.textContaining('more than 10 minutes after the 2-hour mark'), findsOneWidget);

    // O5 Reading 2: 210 mg/dL (Diabetes range) -> overall Diabetes range + late note + meter note
    await scrollAndTap(tester, find.byKey(const Key('ogtt_open_second_reading_button')), settle: false);
    await tester.enterText(find.byKey(const Key('ogtt_second_input')), '210');
    await scrollAndTap(tester, find.byKey(const Key('ogtt_finish_button')), settle: false);

    expect(notif.cancelledIds.length, 1);
    expect(find.text('Your OGTT result'), findsOneWidget);
    expect(find.text('Diabetes range'), findsWidgets);
    expect(find.textContaining('more than 10 minutes after the 2-hour mark'), findsOneWidget);
    expect(find.text('Indicative only. Confirm in a laboratory.'), findsOneWidget);

    await tester.runAsync(() async {
      c1.dispose();
      c2.dispose();
      await db.close();
    });
  });

  testWidgets('Phase 5: OGTT baseline below 70 mg/dL stops test before drink with hypoglycemia alert',
      (tester) async {
    final db = DreamaDatabase.inMemory();
    final api = ToggleableNetworkApi(bundledRulesMap)..offline = true;
    final notif = InMemoryOgttNotificationService();

    final container = ProviderContainer(
      overrides: [
        dreamaApiProvider.overrideWithValue(api),
        dreamaKeyStoreProvider.overrideWithValue(InMemoryKeyStore()),
        dreamaDatabaseProvider.overrideWithValue(db),
        ogttNotificationServiceProvider.overrideWithValue(notif),
        clockProvider.overrideWithValue(() => DateTime.utc(2027, 1, 15, 8, 0)),
      ],
    );

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: OgttFlowScreen()),
      ),
    );
    await settleAsync(tester);

    await scrollAndTap(tester, find.byKey(const Key('ogtt_preg_no')), settle: false);
    await scrollAndTap(tester, find.byKey(const Key('ogtt_diag_no')), settle: false);
    await scrollAndTap(tester, find.byKey(const Key('ogtt_unwell_no')), settle: false);
    await scrollAndTap(tester, find.byKey(const Key('ogtt_prep_fasted')), settle: false);
    await scrollAndTap(tester, find.byKey(const Key('ogtt_prep_drink')), settle: false);
    await scrollAndTap(tester, find.byKey(const Key('ogtt_prep_rest')), settle: false);
    await scrollAndTap(tester, find.byKey(const Key('ogtt_start_button')), settle: false);

    await tester.enterText(find.byKey(const Key('ogtt_baseline_input')), '65');
    await scrollAndTap(tester, find.byKey(const Key('ogtt_save_baseline_button')), settle: false);

    expect(find.text('Low blood sugar — treat and recheck.'), findsOneWidget);
    expect(notif.scheduledReminders, isEmpty);

    await tester.runAsync(() async {
      container.dispose();
      await db.close();
    });
  });
}
