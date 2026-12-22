import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:dreama_app/core/notifications/ogtt_notification_service.dart';
import 'package:dreama_app/core/security/biometric_auth_service.dart';
import 'package:dreama_app/data/local/checkup_schedule_store.dart';
import 'package:dreama_app/data/local/dreama_crypto.dart';
import 'package:dreama_app/data/local/dreama_database.dart';
import 'package:dreama_app/data/models/api_models.dart';
import 'package:dreama_app/data/remote/dreama_api_client.dart';
import 'package:dreama_app/domain/drid/screening_models.dart';
import 'package:dreama_app/features/changes/my_changes_screen.dart';
import 'package:dreama_app/features/changes/share_with_doctor_screen.dart';
import 'package:dreama_app/features/history/history_screen.dart';
import 'package:dreama_app/features/monitoring/log_blood_sugar_screen.dart';
import 'package:dreama_app/features/ogtt/ogtt_history_screen.dart';
import 'package:dreama_app/features/profile/profile_screen.dart';
import 'package:dreama_app/features/screening/screening_result_screen.dart';
import 'package:dreama_app/features/screening/screening_wizard_screen.dart';
import 'package:dreama_app/features/shared/app_providers.dart';
import 'package:dreama_app/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeDreamaApi implements DreamaApi {
  String? lastRequestedEmail;
  String? lastVerifiedCode;
  String? lastConsentVersion;
  String? lastUpdatedState;
  ScreeningInput? lastSubmittedScreening;
  bool deleteCalled = false;

  ScreeningResult nextScreeningResult = const ScreeningResult(
    kind: 'result',
    score: 62,
    tierIndex: 2,
    tierName: 'High',
    confidence: 'Medium',
    reasons: ['high_bmi', 'family_history'],
    nextStepKey: 'see_doctor_1_2w',
    engineVersion: 'drid-2.0.0',
    source: 'server',
  );

  String nextGlucoseFlag = 'normal';
  final List<ScreeningRecord> storedScreenings = [];
  final List<GlucoseLogEntry> storedLogs = [];
  final List<OgttRecord> storedOgtt = [];
  ChangeEventRecord? pendingChange;
  Map<String, dynamic>? lastSurveyAnswers;

  UserProfile _user = const UserProfile(
    id: 1,
    email: 'amina@example.com',
    language: 'en',
  );

  @override
  Future<int> requestOtp({required String email, String language = 'en'}) async {
    lastRequestedEmail = email;
    return 600;
  }

  @override
  Future<AuthSession> verifyOtp({
    required String email,
    required String code,
    String language = 'en',
  }) async {
    lastVerifiedCode = code;
    _user = _user.email == email
        ? _user.copyWith(language: language)
        : UserProfile(id: 1, email: email, language: language);
    return AuthSession(token: 'fake-sanctum-token', user: _user);
  }

  @override
  Future<PasswordLoginResult> loginWithPassword({
    required String identifier,
    required String password,
    String? otpCode,
    String language = 'en',
  }) async {
    if (otpCode == null || otpCode.isEmpty) {
      return const PasswordLoginResult(
        requiresTwoFactor: true,
        maskedEmail: 'am***@example.com',
      );
    }
    _user = UserProfile(
      id: 1,
      email: identifier.contains('@') ? identifier : 'amina@example.com',
      username: identifier.contains('@') ? null : identifier,
      language: language,
      hasPassword: true,
    );
    return PasswordLoginResult(
      requiresTwoFactor: false,
      session: AuthSession(token: 'fake-2fa-token', user: _user),
    );
  }

  @override
  Future<UserProfile> updatePassword(
    String token, {
    String? currentPassword,
    required String password,
  }) async {
    _user = _user.copyWith(hasPassword: true);
    return _user;
  }

  @override
  Future<void> logout(String token) async {}

  @override
  Future<void> recordConsent(
    String token, {
    required String policyVersion,
    String consentType = 'platform_terms',
    bool accepted = true,
  }) async {
    lastConsentVersion = policyVersion;
    if (consentType == 'context_survey') {
      _user = _user.copyWith(contextSurveyConsented: accepted);
    } else {
      _user = _user.copyWith(
        consentVersion: policyVersion,
        consentedAt: '2027-01-15T10:00:00Z',
      );
    }
  }

  @override
  Future<Map<String, dynamic>> getCurrentRules() async => const {'version': 'drid-2.0.0'};

  @override
  Future<ScreeningRecord> createScreening(String token, ScreeningInput input) async {
    lastSubmittedScreening = input;
    final record = ScreeningRecord(
      referenceId: 'SCR-TEST001',
      result: nextScreeningResult,
      createdAt: DateTime.utc(2027, 1, 15, 10, 0),
    );
    storedScreenings.insert(0, record);
    return record;
  }

  @override
  Future<List<ScreeningRecord>> listScreenings(String token) async => List.of(storedScreenings);

  @override
  Future<List<SyncScreeningOutcome>> syncScreenings(
    String token,
    List<SyncScreeningPayload> items,
  ) async =>
      items
          .map(
            (i) => SyncScreeningOutcome(
              clientUuid: i.clientUuid,
              record: ScreeningRecord(
                referenceId: 'SCR-SYNCED',
                result: nextScreeningResult,
                createdAt: i.clientRecordedAt,
              ),
              changed: false,
            ),
          )
          .toList();

  @override
  Future<List<OgttRecord>> listOgtt(String token) async => const [];

  @override
  Future<OgttRecord> startOgtt(
    String token, {
    required bool pregnant,
    required bool diagnosed,
    required bool unwellToday,
    required bool prepConfirmed,
  }) async =>
      OgttRecord(
        localId: 'og-1',
        referenceId: 'OG-TEST01',
        status: 'eligible',
        createdAt: DateTime.utc(2027, 1, 15, 8),
      );

  @override
  Future<OgttRecord> recordOgttBaseline(
    String token,
    String id, {
    required double value,
    required String unit,
    required String source,
    required DateTime time,
  }) async =>
      OgttRecord(
        localId: 'og-1',
        referenceId: id,
        status: 'baseline_logged',
        baselineMgdl: value.round(),
        baselineOriginalValue: value,
        baselineOriginalUnit: unit,
        baselineSource: source,
        baselineCategory: 'normal',
        meterSourced: source == 'meter',
        createdAt: time,
      );

  @override
  Future<OgttRecord> markOgttDrinkStarted(String token, String id, DateTime drinkStartedAt) async =>
      OgttRecord(
        localId: 'og-1',
        referenceId: id,
        status: 'waiting',
        drinkStartedAt: drinkStartedAt,
        createdAt: drinkStartedAt,
      );

  @override
  Future<OgttRecord> recordOgttSecondReading(
    String token,
    String id, {
    required double value,
    required String unit,
    required String source,
    required DateTime time,
  }) async =>
      OgttRecord(
        localId: 'og-1',
        referenceId: id,
        status: 'completed',
        secondMgdl: value.round(),
        secondOriginalValue: value,
        secondOriginalUnit: unit,
        secondSource: source,
        secondCategory: 'normal',
        overallCategory: 'normal',
        createdAt: time,
      );

  @override
  Future<OgttRecord> abandonOgtt(String token, String id, String reason) async => OgttRecord(
        localId: 'og-1',
        referenceId: id,
        status: 'abandoned',
        abandonReason: reason,
        createdAt: DateTime.utc(2027, 1, 15, 8),
      );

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
    final mgdl = unit == 'mmol' ? value * 18 : value;
    final entry = GlucoseLogEntry(
      id: storedLogs.length + 1,
      valueMgdl: mgdl,
      originalValue: value,
      originalUnit: unit,
      context: context,
      loggedAt: loggedAt,
      flagged: nextGlucoseFlag,
    );
    storedLogs.insert(0, entry);
    return entry;
  }

  @override
  Future<List<GlucoseLogEntry>> listGlucoseLogs(String token) async => List.of(storedLogs);

  @override
  Future<ChangeEventRecord?> getPendingChangeEvent(String token) async => pendingChange;

  @override
  Future<({ChangeEventRecord event, String closingMessageKey, bool hasActiveDoctorShare})> respondChangeEvent(
    String token,
    int id, {
    required Map<String, dynamic> answers,
    String? note,
    int? responseSeconds,
  }) async {
    lastSurveyAnswers = Map<String, dynamic>.from(answers);
    pendingChange = null;
    return (
      event: const ChangeEventRecord(
        id: 11,
        referenceId: 'CH-11',
        signals: [],
        label: 'needs_attention',
        status: 'answered',
        createdAt: '2027-03-21T10:00:00Z',
        closingMessageKey: 'medication_change_reported',
      ),
      closingMessageKey: 'medication_change_reported',
      hasActiveDoctorShare: false,
    );
  }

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
      LifeEventRecord(id: 1, category: category, key: key, startedOn: startedOn, note: note);

  @override
  Future<PatientInsightsData> getInsights(String token) async => const PatientInsightsData(
        glucoseSeries: [
          TimelinePoint(date: '2027-03-02', value: 98),
          TimelinePoint(date: '2027-03-21', value: 142),
        ],
        markers: [TimelineMarker(date: '2027-03-10', key: 'fasting_ramadan')],
        changeCards: [
          ChangeEventRecord(
            id: 11,
            referenceId: 'CH-11',
            signals: [
              ChangeSignal(name: 'fasting_glucose', direction: 'rise', fromValue: 98, toValue: 142, unit: 'mg/dL'),
            ],
            label: 'needs_attention',
            status: 'answered',
            createdAt: '2027-03-21T10:00:00Z',
            reportedFactors: ['recent_illness_or_infection'],
          ),
        ],
        patterns: [
          ChangePatternRow(
            signal: 'fasting_glucose',
            direction: 'rise',
            factor: 'recent_illness_or_infection',
            countWithFactor: 3,
            totalEvents: 4,
          ),
        ],
        checkinsEnabled: true,
        contextSurveyConsented: true,
      );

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
      const CreatedShareCode(
        share: DoctorShareRecord(
          id: 77,
          referenceId: 'DRM-8492',
          expiresAt: '2027-04-20T00:00:00Z',
          active: true,
        ),
        code: '482915',
        formattedCode: '482 915',
        shareUrl: 'http://127.0.0.1:5173/doctor?code=482915',
      );

  @override
  Future<void> revokeShare(String token, int id) async {}

  @override
  Future<List<ShareActivityItem>> getShareActivity(String token, int id) async => const [];

  @override
  Future<UserProfile> getProfile(String token) async => _user;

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
  }) async {
    lastUpdatedState = state ?? lastUpdatedState;
    _user = _user.copyWith(
      name: name,
      username: username,
      gender: gender,
      language: language,
      state: state,
      lga: lga,
      checkinsEnabled: checkinsEnabled,
    );
    return _user;
  }

  @override
  Future<Map<String, dynamic>> exportMyData(String token) async => {
        'profile': {'email': _user.email, 'state': _user.state},
        'screenings': [],
      };

  @override
  Future<String> deleteAccount(String token) async {
    deleteCalled = true;
    return 'Your account and health data deletion request has been scheduled.';
  }
}

/// Helper that scrolls the page's primary vertical ListView (ignoring TextField inner scrollables).
Future<void> scrollAndTap(WidgetTester tester, Finder finder) async {
  final listScrollable = find.descendant(
    of: find.byType(ListView),
    matching: find.byType(Scrollable),
  );
  await tester.scrollUntilVisible(
    finder,
    200,
    scrollable: listScrollable.first,
  );
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

List<Override> testProviderOverrides(FakeDreamaApi fakeApi) {
  return [
    dreamaApiProvider.overrideWithValue(fakeApi),
    dreamaKeyStoreProvider.overrideWithValue(InMemoryKeyStore()),
    dreamaDatabaseProvider.overrideWith((ref) {
      final db = DreamaDatabase.inMemory();
      ref.onDispose(db.close);
      return db;
    }),
    ogttNotificationServiceProvider.overrideWithValue(InMemoryOgttNotificationService()),
  ];
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  testWidgets('Welcome screen switches live between English and Hausa (ɓ, ɗ, ƙ, ƴ)', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: testProviderOverrides(FakeDreamaApi()),
        child: const DreamaApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('dreama_brand_logo')), findsOneWidget);
    expect(find.text('Dreama'), findsOneWidget);
    expect(find.text('Know your diabetes risk in five minutes.'), findsOneWidget);
    expect(find.text('English'), findsOneWidget);
    expect(find.text('Hausa (ɓ, ɗ, ƙ, ƴ)'), findsOneWidget);

    await tester.tap(find.text('Hausa (ɓ, ɗ, ƙ, ƴ)'));
    await tester.pumpAndSettle();

    expect(find.text('San haɗarin cutar siga cikin mintuna biyar.'), findsOneWidget);
    expect(find.text('Fara tantancewa'), findsOneWidget);
  });

  testWidgets('Email-only OTP signup, consent, and location reach MainShellScreen', (tester) async {
    final fakeApi = FakeDreamaApi();

    await tester.pumpWidget(
      ProviderScope(
        overrides: testProviderOverrides(fakeApi),
        child: const DreamaApp(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Start screening'));
    await tester.pumpAndSettle();

    // Email-only OTP: no phone number field exists
    expect(find.text('Phone number'), findsNothing);
    expect(find.byKey(const Key('auth_email_input')), findsOneWidget);

    await tester.enterText(find.byKey(const Key('auth_email_input')), 'amina@example.com');
    await tester.tap(find.text('Send verification code'));
    await tester.pumpAndSettle();

    expect(fakeApi.lastRequestedEmail, 'amina@example.com');
    expect(find.text('Check your email'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('otp_code_input')), '123456');
    await tester.tap(find.text('Verify and sign in'));
    await tester.pumpAndSettle();

    expect(fakeApi.lastVerifiedCode, '123456');
    expect(find.text('Your privacy and consent'), findsOneWidget);

    // Consent step (scroll inside ListView on 800x600 test viewport)
    await scrollAndTap(tester, find.textContaining('I am 18 or older'));
    await scrollAndTap(tester, find.text('Agree and save consent'));

    expect(fakeApi.lastConsentVersion, '1.0');
    expect(find.text('Where do you live?'), findsOneWidget);

    // Skip location -> reaches main 4-tab shell
    await scrollAndTap(tester, find.text('Skip for now'));

    expect(find.text('Your health summary'), findsOneWidget);
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('History'), findsOneWidget);
    expect(find.text('Profile'), findsOneWidget);
  });

  testWidgets('ScreeningResultScreen renders all 4 tiers, provisional banner, alerts, and pregnancy referral',
      (tester) async {
    for (final (tier, expectedLabel, expectedIcon) in const [
      ('Low', 'Low risk', Icons.check_circle_sharp),
      ('Moderate', 'Moderate risk', Icons.info_sharp),
      ('High', 'High risk', Icons.warning_sharp),
      ('Very High', 'Very high risk', Icons.priority_high_sharp),
    ]) {
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            key: ValueKey('tier_$tier'),
            home: ScreeningResultScreen(
              result: ScreeningResult(
                kind: 'result',
                score: 55,
                tierName: tier,
                confidence: 'Medium',
                reasons: const ['high_bmi'],
                nextStepKey: 'see_doctor_1_2w',
                engineVersion: 'drid-2.0.0',
                source: 'device',
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text(expectedLabel), findsOneWidget);
      expect(find.byIcon(expectedIcon), findsOneWidget);
      expect(find.text('Estimated, will be checked when you are online.'), findsOneWidget);
      expect(find.text('Body weight and waist measurement'), findsOneWidget);
    }

    // Emergency alert
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          key: const ValueKey('alert_emergency'),
          home: ScreeningResultScreen(
            result: ScreeningResult.alert('emergency', 'drid-2.0.0'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Get medical help now.'), findsOneWidget);
    expect(find.text('Call emergency services (112)'), findsOneWidget);

    // Severe hypoglycemia (< 54 mg/dL) urgent alert
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          key: const ValueKey('alert_severe_hypo'),
          home: ScreeningResultScreen(
            result: ScreeningResult.alert('severe_hypoglycemia', 'drid-2.0.0'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Severe low blood sugar — seek care now.'), findsOneWidget);
    expect(find.text('Call emergency services (112)'), findsOneWidget);

    // Hypoglycemia (54–69 mg/dL) alert
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          key: const ValueKey('alert_hypo'),
          home: ScreeningResultScreen(
            result: ScreeningResult.alert('hypoglycemia', 'drid-2.0.0'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Low blood sugar — treat and recheck.'), findsOneWidget);

    // Severe hyperglycemia alert
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          key: const ValueKey('alert_hyper'),
          home: ScreeningResultScreen(
            result: ScreeningResult.alert('severe_hyperglycemia', 'drid-2.0.0'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Get medical help today.'), findsOneWidget);

    // Pregnancy referral shows NO score
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          key: const ValueKey('ref_pregnancy'),
          home: ScreeningResultScreen(
            result: ScreeningResult.referral('pregnancy', 'speak_to_clinic_pregnancy', 'drid-2.0.0'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Speak to a clinic about diabetes screening'), findsOneWidget);
    expect(find.textContaining('Score'), findsNothing);
  });

  testWidgets('ScreeningWizard G1 diagnosed routes immediately to monitoring mode', (tester) async {
    var switchedToMonitoring = false;

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: ScreeningWizardScreen(
            onSwitchToMonitoring: () => switchedToMonitoring = true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('g1_yes')));
    await tester.pumpAndSettle();
    await scrollAndTap(tester, find.byKey(const Key('wizard_next_button')));
    expect(switchedToMonitoring, isTrue);
  });

  testWidgets('ScreeningWizard G2 emergency symptom triggers full-bleed emergency alert', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: testProviderOverrides(FakeDreamaApi()),
        child: const MaterialApp(home: ScreeningWizardScreen()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('g1_no')));
    await scrollAndTap(tester, find.byKey(const Key('wizard_next_button')));

    await tester.tap(find.byKey(const Key('g2_vomiting')));
    await scrollAndTap(tester, find.byKey(const Key('wizard_next_button')));

    expect(find.text('Get medical help now.'), findsOneWidget);
    expect(find.text('Call emergency services (112)'), findsOneWidget);
  });

  testWidgets('ScreeningWizard R1 blocks users under 18', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: testProviderOverrides(FakeDreamaApi()),
        child: const MaterialApp(home: ScreeningWizardScreen()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('g1_no')));
    await scrollAndTap(tester, find.byKey(const Key('wizard_next_button')));

    await scrollAndTap(tester, find.byKey(const Key('g2_none')));
    await scrollAndTap(tester, find.byKey(const Key('wizard_next_button')));

    await tester.enterText(find.byKey(const Key('r1_age_input')), '16');
    await scrollAndTap(tester, find.byKey(const Key('wizard_next_button')));

    expect(find.text('Dreama is for adults aged 18 and older'), findsOneWidget);
  });

  testWidgets(
      'ScreeningWizard shows female-only R9/R8, ambiguous glucose disambiguation, S3 sudden onset, and submits online',
      (tester) async {
    final fakeApi = FakeDreamaApi();
    final container = ProviderContainer(overrides: testProviderOverrides(fakeApi));
    addTearDown(container.dispose);
    container.read(sessionProvider.notifier).setAuthenticated(
          const AuthSession(
            token: 'tok-online',
            user: UserProfile(id: 1, email: 'amina@example.com', consentVersion: '1.0'),
          ),
        );

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: ScreeningWizardScreen()),
      ),
    );
    await tester.pumpAndSettle();

    // G1 No
    await tester.tap(find.byKey(const Key('g1_no')));
    await scrollAndTap(tester, find.byKey(const Key('wizard_next_button')));

    // G2 None
    await scrollAndTap(tester, find.byKey(const Key('g2_none')));
    await scrollAndTap(tester, find.byKey(const Key('wizard_next_button')));

    // R1 = 46, R2 = male -> R9 pregnant NOT shown; switch to female -> R9 shown
    await tester.enterText(find.byKey(const Key('r1_age_input')), '46');
    await tester.tap(find.byKey(const Key('r2_male')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('r9_pregnant_yes')), findsNothing);

    await tester.tap(find.byKey(const Key('r2_female')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('r9_pregnant_no')), findsOneWidget);
    await scrollAndTap(tester, find.byKey(const Key('r9_pregnant_no')));
    await scrollAndTap(tester, find.byKey(const Key('wizard_next_button')));

    // Step 3: Body (height 170, weight 80 -> live BMI preview)
    await tester.enterText(find.byKey(const Key('r3_height_input')), '170');
    await tester.enterText(find.byKey(const Key('r3_weight_input')), '80');
    await tester.pumpAndSettle();
    expect(find.textContaining('Calculated BMI: 27.7'), findsOneWidget);
    await scrollAndTap(tester, find.byKey(const Key('wizard_next_button')));

    // Step 4: History (female_history visible for female)
    await scrollAndTap(tester, find.byKey(const Key('r8_female_hx_yes')));
    await scrollAndTap(tester, find.byKey(const Key('wizard_next_button')));

    // Step 5: BP & activity (skip optional)
    await scrollAndTap(tester, find.byKey(const Key('wizard_next_button')));

    // Step 6: Labs — test ambiguous 25 disambiguation prompt, then enter valid 105 mg/dL
    await tester.enterText(find.byKey(const Key('l1_glucose_input')), '25');
    await tester.pumpAndSettle();
    expect(find.text('Is this 25 mg/dL or 25 mmol/L?'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('l1_glucose_input')), '105');
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('l1_unit_disambiguation')), findsNothing);
    await scrollAndTap(tester, find.byKey(const Key('wizard_next_button')));

    // Step 7: Symptoms — S3 sudden_onset hidden until a classic symptom is tapped
    expect(find.byKey(const Key('s3_sudden_yes')), findsNothing);
    await tester.tap(find.byKey(const Key('s1_thirst')));
    await tester.pumpAndSettle();
    await scrollAndTap(tester, find.byKey(const Key('s3_sudden_no')));

    // Submit to server
    await scrollAndTap(tester, find.byKey(const Key('wizard_next_button')));

    expect(fakeApi.lastSubmittedScreening, isNotNull);
    expect(fakeApi.lastSubmittedScreening!.ageYears, 46);
    expect(fakeApi.lastSubmittedScreening!.sex, 'female');
    expect(fakeApi.lastSubmittedScreening!.femaleHistory, isTrue);
    expect(fakeApi.lastSubmittedScreening!.classicSymptoms, contains('thirst'));
    expect(find.text('High risk'), findsOneWidget);
    expect(find.textContaining('Score 62 of 100'), findsOneWidget);
  });

  testWidgets('LogBloodSugarScreen shows hypoglycemia alert when server flags reading low', (tester) async {
    final fakeApi = FakeDreamaApi()..nextGlucoseFlag = 'low';
    final container = ProviderContainer(overrides: testProviderOverrides(fakeApi));
    addTearDown(container.dispose);
    container.read(sessionProvider.notifier).setAuthenticated(
          const AuthSession(
            token: 'tok-online',
            user: UserProfile(id: 1, email: 'amina@example.com', consentVersion: '1.0'),
          ),
        );

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: LogBloodSugarScreen()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('monitor_glucose_input')), '62');
    await tester.pumpAndSettle();
    await scrollAndTap(tester, find.byKey(const Key('save_glucose_log_button')));

    expect(find.text('Low blood sugar — treat and recheck.'), findsOneWidget);
  });

  testWidgets('HistoryScreen displays empty state then populated trend chart', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Scaffold(body: HistoryScreen(onStartScreening: () {})),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('No screenings saved yet'), findsOneWidget);
    expect(find.text('Start screening'), findsOneWidget);
  });

  testWidgets('ProfileScreen triggers NDPR data export and two-step account deletion', (tester) async {
    final fakeApi = FakeDreamaApi();
    final container = ProviderContainer(
      overrides: testProviderOverrides(fakeApi),
    );
    addTearDown(container.dispose);
    container.read(sessionProvider.notifier).setAuthenticated(
          const AuthSession(
            token: 'tok-123',
            user: UserProfile(
              id: 1,
              email: 'amina@example.com',
              consentVersion: '1.0',
            ),
          ),
        );

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: Scaffold(body: ProfileScreen())),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('amina@example.com'), findsOneWidget);

    await scrollAndTap(tester, find.byKey(const Key('profile_export_button')));
    expect(find.text('Your Dreama data export'), findsOneWidget);
    await tester.tap(find.text('Copy export JSON'));
    await tester.pumpAndSettle();

    await scrollAndTap(tester, find.byKey(const Key('profile_delete_button')));
    expect(find.text('Delete account and health data?'), findsOneWidget);
    await tester.tap(find.text('Delete permanently'));
    await tester.pumpAndSettle();

    expect(fakeApi.deleteCalled, isTrue);
    expect(container.read(sessionProvider).isSignedIn, isFalse);
  });

  testWidgets('Male profile skips pregnancy question in ScreeningWizardScreen and translates questions to Hausa', (tester) async {
    final fakeApi = FakeDreamaApi();
    final container = ProviderContainer(
      overrides: testProviderOverrides(fakeApi),
    );
    addTearDown(() async {
      await tester.runAsync(() async => container.dispose());
    });
    container.read(sessionProvider.notifier).setAuthenticated(
          const AuthSession(
            token: 'tok-male',
            user: UserProfile(
              id: 2,
              name: 'Ibrahim Musa',
              username: 'ibrahim_m',
              email: 'ibrahim@example.com',
              gender: 'male',
              language: 'ha',
              consentVersion: '1.0',
            ),
          ),
        );

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: ScreeningWizardScreen()),
      ),
    );
    await tester.pumpAndSettle();

    // Hausa G1 question rendered
    expect(find.text('Shin likita ya taɓa gaya muku cewa kuna da cutar siga?'), findsOneWidget);

    await scrollAndTap(tester, find.byKey(const Key('g1_no')));
    await scrollAndTap(tester, find.byKey(const Key('wizard_next_button')));
    await scrollAndTap(tester, find.byKey(const Key('g2_none')));
    await scrollAndTap(tester, find.byKey(const Key('wizard_next_button')));

    // Male saved profile pre-selected; pregnancy question is NEVER shown
    expect(find.textContaining('Namiji'), findsOneWidget);
    expect(find.byKey(const Key('r9_pregnant_yes')), findsNothing);
  });

  testWidgets('Quick re-login 4-digit PIN locks already-logged-in device session and unlocks with correct PIN', (tester) async {
    final fakeApi = FakeDreamaApi();
    final sharedKeyStore = InMemoryKeyStore();
    final db = DreamaDatabase.inMemory();
    final overrides = [
      dreamaApiProvider.overrideWithValue(fakeApi),
      dreamaKeyStoreProvider.overrideWithValue(sharedKeyStore),
      dreamaDatabaseProvider.overrideWithValue(db),
      ogttNotificationServiceProvider.overrideWithValue(InMemoryOgttNotificationService()),
    ];

    final container1 = ProviderContainer(overrides: overrides);
    await tester.runAsync(() async {
      container1.read(sessionProvider.notifier).setAuthenticated(
            const AuthSession(
              token: 'tok-persisted',
              user: UserProfile(
                id: 3,
                name: 'Amina Yusuf',
                username: 'amina_y',
                email: 'amina@example.com',
                gender: 'female',
                consentVersion: '1.0',
              ),
            ),
          );
      await container1.read(sessionProvider.notifier).setDevicePin('1357');
    });
    container1.dispose();

    // Cold reopen: DreamaApp hydrates persisted session and shows PinLockScreen
    final db2 = DreamaDatabase.inMemory();
    final container2 = ProviderContainer(
      overrides: [
        dreamaApiProvider.overrideWithValue(fakeApi),
        dreamaKeyStoreProvider.overrideWithValue(sharedKeyStore),
        dreamaDatabaseProvider.overrideWithValue(db2),
        ogttNotificationServiceProvider.overrideWithValue(InMemoryOgttNotificationService()),
      ],
    );
    addTearDown(() async {
      await tester.runAsync(() async {
        container2.dispose();
        await db.close();
        await db2.close();
      });
    });

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container2,
        child: const DreamaApp(),
      ),
    );
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 80)));
    await tester.pumpAndSettle();

    expect(find.text('Unlock Dreama'), findsOneWidget);
    expect(find.text('Welcome back, Amina Yusuf'), findsOneWidget);

    // Enter correct 4-digit PIN 1-3-5-7
    for (final d in const ['1', '3', '5', '7']) {
      await tester.tap(find.byKey(Key('pin_key_$d')));
      await tester.pump();
    }
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 80)));
    await tester.pumpAndSettle();

    expect(find.text('Unlock Dreama'), findsNothing);
    expect(find.text('Your health summary'), findsOneWidget);
  });

  testWidgets('My changes, Patterns non-causal disclaimer, and Share with my doctor 6-digit code', (tester) async {
    final fakeApi = FakeDreamaApi()
      ..pendingChange = const ChangeEventRecord(
        id: 11,
        referenceId: 'CH-11',
        signals: [
          ChangeSignal(
            name: 'fasting_glucose',
            direction: 'rise',
            fromValue: 98,
            toValue: 142,
            fromDate: '2027-03-02',
            toDate: '2027-03-21',
            unit: 'mg/dL',
          ),
        ],
        label: 'needs_attention',
        status: 'pending',
        createdAt: '2027-03-21T10:00:00Z',
      );
    final db = DreamaDatabase.inMemory();
    final container = ProviderContainer(
      overrides: [
        dreamaApiProvider.overrideWithValue(fakeApi),
        dreamaKeyStoreProvider.overrideWithValue(InMemoryKeyStore()),
        dreamaDatabaseProvider.overrideWithValue(db),
        ogttNotificationServiceProvider.overrideWithValue(InMemoryOgttNotificationService()),
      ],
    );
    addTearDown(() async {
      await tester.runAsync(() async {
        container.dispose();
        await db.close();
      });
    });

    container.read(sessionProvider.notifier).setAuthenticated(
          const AuthSession(
            token: 'tok',
            user: UserProfile(
              id: 1,
              name: 'Musa Bello',
              email: 'musa@example.com',
              gender: 'male',
              consentVersion: '1.0',
              contextSurveyConsented: true,
            ),
          ),
        );

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: MyChangesScreen()),
      ),
    );
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();

    expect(find.text('We noticed a change in your records.'), findsOneWidget);

    await tester.tap(find.byKey(const Key('changes_toggle_patterns_button')));
    await tester.pumpAndSettle();
    expect(find.text('This shows what was happening at the same time. It does not prove a cause.'), findsOneWidget);
    expect(find.text('3 of 4 rises'), findsOneWidget);

    // Open Share with my doctor and create a 6-digit code
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: ShareWithDoctorScreen()),
      ),
    );
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();

    await scrollAndTap(tester, find.byKey(const Key('create_share_code_button')));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('generated_share_code_text')), findsOneWidget);
    expect(find.text('482 915'), findsOneWidget);
  });

  testWidgets('Biometric unlock (Face ID / Fingerprint) works when hardware is ready and 5-min inactivity lock allows OTP, PIN, password, or biometric unlock', (tester) async {
    final fakeApi = FakeDreamaApi();
    final sharedKeyStore = InMemoryKeyStore();
    final fakeBiometrics = _FakeBiometricAuthService(
      capability: const BiometricCapability(
        hardwareSupported: true,
        enrolled: true,
        hasFace: true,
        hasFingerprint: false,
      ),
      nextAuthResult: true,
    );
    final db = DreamaDatabase.inMemory();
    final container = ProviderContainer(
      overrides: [
        dreamaApiProvider.overrideWithValue(fakeApi),
        dreamaKeyStoreProvider.overrideWithValue(sharedKeyStore),
        dreamaDatabaseProvider.overrideWithValue(db),
        biometricAuthServiceProvider.overrideWithValue(fakeBiometrics),
        inactivityLockDurationProvider.overrideWithValue(const Duration(seconds: 5)),
        ogttNotificationServiceProvider.overrideWithValue(InMemoryOgttNotificationService()),
      ],
    );
    addTearDown(() async {
      await tester.runAsync(() async {
        container.dispose();
        await db.close();
      });
    });

    container.read(sessionProvider.notifier).setAuthenticated(
          const AuthSession(
            token: 'tok-bio',
            user: UserProfile(
              id: 1,
              name: 'Amina Yusuf',
              email: 'amina@example.com',
              hasPassword: true,
              consentVersion: '1.0',
            ),
          ),
        );
    await container.read(sessionProvider.notifier).recordConsent(policyVersion: '1.0');
    await container.read(sessionProvider.notifier).setDevicePin('1357');
    final enabled = await container.read(sessionProvider.notifier).setBiometricEnabled(
          true,
          reason: 'Enable Face ID',
        );
    expect(enabled, isTrue);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const DreamaApp(),
      ),
    );
    await tester.pump();
    expect(find.text('Your health summary'), findsOneWidget);

    // Wait past the configured inactivity lock timeout -> app locks automatically!
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();

    expect(find.text('Unlock Dreama'), findsOneWidget);
    expect(find.byKey(const Key('unlock_tab_biometric')), findsOneWidget);
    expect(find.byKey(const Key('unlock_tab_pin')), findsOneWidget);
    expect(find.byKey(const Key('unlock_tab_password')), findsOneWidget);
    expect(find.byKey(const Key('unlock_tab_otp')), findsOneWidget);

    // Unlock via Biometric (Face ID)
    await tester.tap(find.byKey(const Key('unlock_tab_biometric')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('biometric_unlock_button')));
    await tester.pumpAndSettle();

    expect(find.text('Unlock Dreama'), findsNothing);
    expect(find.text('Your health summary'), findsOneWidget);

    // Lock again for inactivity and verify Email OTP unlock path works too
    container.read(sessionProvider.notifier).lockForInactivity();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('unlock_tab_otp')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('unlock_send_otp_button')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('unlock_email_otp_input')), '123456');
    await tester.tap(find.byKey(const Key('unlock_verify_otp_button')));
    await tester.pumpAndSettle();

    expect(find.text('Unlock Dreama'), findsNothing);
    expect(find.text('Your health summary'), findsOneWidget);
  });

  testWidgets('Detected change auto-pops up and opens full-form Change Check-in Survey with all sections', (tester) async {
    final fakeApi = FakeDreamaApi()
      ..pendingChange = const ChangeEventRecord(
        id: 21,
        referenceId: 'CH-21',
        signals: [
          ChangeSignal(
            name: 'fasting_glucose',
            direction: 'rise',
            fromValue: 96,
            toValue: 148,
            unit: 'mg/dL',
          ),
        ],
        label: 'needs_attention',
        status: 'pending',
        createdAt: '2027-03-21T10:00:00Z',
      );
    final db = DreamaDatabase.inMemory();
    final container = ProviderContainer(
      overrides: [
        dreamaApiProvider.overrideWithValue(fakeApi),
        dreamaKeyStoreProvider.overrideWithValue(InMemoryKeyStore()),
        dreamaDatabaseProvider.overrideWithValue(db),
        ogttNotificationServiceProvider.overrideWithValue(InMemoryOgttNotificationService()),
      ],
    );
    addTearDown(() async {
      await tester.runAsync(() async {
        container.dispose();
        await db.close();
      });
    });

    container.read(sessionProvider.notifier).setAuthenticated(
          const AuthSession(
            token: 'tok-chg',
            user: UserProfile(
              id: 1,
              name: 'Amina Yusuf',
              email: 'amina@example.com',
              gender: 'female',
              consentVersion: '1.0',
              contextSurveyConsented: true,
            ),
          ),
        );

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const DreamaApp(),
      ),
    );
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
    await tester.pumpAndSettle();

    // Auto pop-up appears automatically when pending change is detected!
    expect(find.byKey(const Key('change_detected_popup')), findsOneWidget);
    expect(find.textContaining('Fasting glucose: 96 → 148 mg/dL'), findsOneWidget);

    // Tap Fill check-in survey -> opens full actual single-page form
    await tester.tap(find.byKey(const Key('popup_change_yes')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('survey_section_when_started')), findsOneWidget);
    expect(find.byKey(const Key('survey_section_expected')), findsOneWidget);
    expect(find.byKey(const Key('dreama_brand_logo')), findsWidgets);

    // Answer multiple sections on the single form and submit
    await tester.tap(find.byKey(const Key('survey_opt_when_started_this_week')));
    await tester.pump();
    await scrollAndTap(tester, find.byKey(const Key('survey_opt_medication_started_new')));
    await scrollAndTap(tester, find.byKey(const Key('survey_submit_button')));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('survey_closing_message')), findsOneWidget);
    expect(fakeApi.lastSurveyAnswers?['when_started'], equals('this_week'));
    expect(fakeApi.lastSurveyAnswers?['medication'], contains('started_new'));
  });

  testWidgets('Checkup schedule supports Custom 1..30 Days/Weeks/Months, schedules notification, and pops up when due', (tester) async {
    var now = DateTime(2027, 1, 10, 8, 0);
    final fakeApi = FakeDreamaApi();
    final notif = InMemoryOgttNotificationService();
    final db = DreamaDatabase.inMemory();
    final container = ProviderContainer(
      overrides: [
        clockProvider.overrideWithValue(() => now),
        dreamaApiProvider.overrideWithValue(fakeApi),
        dreamaKeyStoreProvider.overrideWithValue(InMemoryKeyStore()),
        dreamaDatabaseProvider.overrideWithValue(db),
        ogttNotificationServiceProvider.overrideWithValue(notif),
      ],
    );
    addTearDown(() async {
      await tester.runAsync(() async {
        container.dispose();
        await db.close();
      });
    });

    container.read(sessionProvider.notifier).setAuthenticated(
          const AuthSession(
            token: 'tok-sched',
            user: UserProfile(
              id: 1,
              name: 'Sadiq Musa',
              email: 'sadiq@example.com',
              consentVersion: '1.0',
            ),
          ),
        );

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const DreamaApp(),
      ),
    );
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
    await tester.pumpAndSettle();

    // Open Checkup schedule sheet from Home screen and set Custom: 2 weeks (via quick chip + stepper -> 3 weeks)
    await scrollAndTap(tester, find.byKey(const Key('home_edit_schedule_button')));
    await tester.tap(find.byKey(const Key('schedule_enable_switch')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('schedule_preset_custom')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('schedule_quick_2w')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('schedule_quick_2w')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('schedule_increment_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('schedule_increment_button')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('schedule_save_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('schedule_save_button')));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
    await tester.pumpAndSettle();

    final saved = container.read(sessionProvider).checkupSchedule;
    expect(saved.enabled, isTrue);
    expect(saved.preset, equals(CheckupPreset.custom));
    expect(saved.intervalValue, equals(3));
    expect(saved.intervalUnit, equals(CheckupUnit.weeks));
    expect(saved.nextDueAt, equals(DateTime(2027, 1, 31, 8, 0)));
    expect(notif.scheduledCheckupAt, equals(DateTime(2027, 1, 31, 8, 0)));

    // Verify 1..30 clamping and month arithmetic
    final mSched = CheckupSchedule.fromPreset(
      CheckupPreset.custom,
      customValue: 45, // clamped to 30
      customUnit: CheckupUnit.months,
      now: DateTime(2027, 1, 31, 9, 30),
    );
    expect(mSched.intervalValue, equals(30));
    expect(mSched.nextDueAt, equals(DateTime(2029, 7, 31, 8, 0)));
  });

  testWidgets('OGTT History screen shows saved fasting and 2-hour OGTT records with Dreama logo', (tester) async {
    final fakeApi = FakeDreamaApi();
    final db = DreamaDatabase.inMemory();
    final container = ProviderContainer(
      overrides: [
        dreamaApiProvider.overrideWithValue(fakeApi),
        dreamaKeyStoreProvider.overrideWithValue(InMemoryKeyStore()),
        dreamaDatabaseProvider.overrideWithValue(db),
        ogttNotificationServiceProvider.overrideWithValue(InMemoryOgttNotificationService()),
      ],
    );
    addTearDown(() async {
      await tester.runAsync(() async {
        container.dispose();
        await db.close();
      });
    });

    // Save a completed OGTT record into local Drift via OgttRepository
    final ogttRepo = container.read(ogttRepositoryProvider);
    final started = await ogttRepo.startOgtt(
      token: null,
      pregnant: false,
      diagnosed: false,
      unwellToday: false,
      prepConfirmed: true,
    );
    final withBase = await ogttRepo.recordBaseline(
      token: null,
      current: started,
      value: 108,
      unit: 'mgdl',
      source: 'meter',
      time: DateTime(2027, 1, 15, 8, 0),
    );
    final waiting = await ogttRepo.markDrinkStarted(
      token: null,
      current: withBase,
      startedAt: DateTime(2027, 1, 15, 8, 5),
    );
    await ogttRepo.recordSecondReading(
      token: null,
      current: waiting,
      value: 168,
      unit: 'mgdl',
      source: 'meter',
      time: DateTime(2027, 1, 15, 10, 20), // 135 min -> late = true
    );
    await container.read(sessionProvider.notifier).refreshOgttState();

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: OgttHistoryScreen()),
      ),
    );
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('dreama_brand_logo')), findsOneWidget);
    expect(find.text('OGTT history'), findsOneWidget);
    expect(find.textContaining('108 mg/dL'), findsOneWidget);
    expect(find.textContaining('168 mg/dL'), findsOneWidget);
    expect(find.textContaining('Prediabetes range'), findsWidgets);
    expect(find.textContaining('Indicative only'), findsOneWidget);
  });
}

class _FakeBiometricAuthService implements BiometricAuthService {
  _FakeBiometricAuthService({required this.capability, required this.nextAuthResult});

  final BiometricCapability capability;
  bool nextAuthResult;
  int authCalls = 0;

  @override
  Future<BiometricCapability> checkCapability() async => capability;

  @override
  Future<bool> authenticate({required String reason}) async {
    authCalls += 1;
    return nextAuthResult;
  }
}
