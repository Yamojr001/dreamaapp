import '../../domain/drid/screening_models.dart';

class UserProfile {
  const UserProfile({
    required this.id,
    this.name,
    this.username,
    this.email,
    this.phone,
    this.language = 'en',
    this.gender,
    this.state,
    this.lga,
    this.status = 'active',
    this.hasPassword = false,
    this.consentVersion,
    this.consentedAt,
    this.checkinsEnabled = true,
    this.contextSurveyConsented = false,
  });

  final int id;
  final String? name;
  final String? username;
  final String? email;
  final String? phone;
  final String language;
  final String? gender; // 'male' | 'female'
  final String? state;
  final String? lga;
  final String status;
  final bool hasPassword;
  final String? consentVersion;
  final String? consentedAt;
  final bool checkinsEnabled;
  final bool contextSurveyConsented;

  bool get hasConsent => consentVersion != null && consentVersion!.isNotEmpty;

  String get displayName {
    if (name != null && name!.trim().isNotEmpty) return name!.trim();
    if (username != null && username!.trim().isNotEmpty) return '@${username!.trim()}';
    return email ?? '';
  }

  UserProfile copyWith({
    String? name,
    String? username,
    String? language,
    String? gender,
    String? state,
    String? lga,
    bool? hasPassword,
    String? consentVersion,
    String? consentedAt,
    bool? checkinsEnabled,
    bool? contextSurveyConsented,
  }) =>
      UserProfile(
        id: id,
        name: name ?? this.name,
        username: username ?? this.username,
        email: email,
        phone: phone,
        language: language ?? this.language,
        gender: gender ?? this.gender,
        state: state ?? this.state,
        lga: lga ?? this.lga,
        status: status,
        hasPassword: hasPassword ?? this.hasPassword,
        consentVersion: consentVersion ?? this.consentVersion,
        consentedAt: consentedAt ?? this.consentedAt,
        checkinsEnabled: checkinsEnabled ?? this.checkinsEnabled,
        contextSurveyConsented: contextSurveyConsented ?? this.contextSurveyConsented,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'username': username,
        'email': email,
        'phone': phone,
        'language': language,
        'gender': gender,
        'state': state,
        'lga': lga,
        'status': status,
        'has_password': hasPassword,
        'consent_version': consentVersion,
        'consented_at': consentedAt,
        'checkins_enabled': checkinsEnabled,
        'context_survey_consented': contextSurveyConsented,
      };

  factory UserProfile.fromJson(Map<String, dynamic> json) => UserProfile(
        id: (json['id'] as num?)?.toInt() ?? 0,
        name: json['name'] as String?,
        username: json['username'] as String?,
        email: json['email'] as String?,
        phone: json['phone'] as String?,
        language: (json['language'] as String?) ?? 'en',
        gender: json['gender'] as String?,
        state: json['state'] as String?,
        lga: json['lga'] as String?,
        status: (json['status'] as String?) ?? 'active',
        hasPassword: json['has_password'] == true,
        consentVersion: json['consent_version'] as String?,
        consentedAt: json['consented_at'] as String?,
        checkinsEnabled: json['checkins_enabled'] != false,
        contextSurveyConsented: json['context_survey_consented'] == true,
      );
}

class AuthSession {
  const AuthSession({
    required this.token,
    required this.user,
  });

  final String token;
  final UserProfile user;
}

class PasswordLoginResult {
  const PasswordLoginResult({
    required this.requiresTwoFactor,
    this.maskedEmail,
    this.expiresInSeconds = 600,
    this.session,
  });

  final bool requiresTwoFactor;
  final String? maskedEmail;
  final int expiresInSeconds;
  final AuthSession? session;
}

class ScreeningRecord {
  const ScreeningRecord({
    required this.referenceId,
    required this.result,
    required this.createdAt,
    this.clientUuid,
    this.pendingSync = false,
    this.provisionalMismatch = false,
    this.previousTier,
    this.mismatchDismissed = false,
  });

  final String referenceId;
  final String? clientUuid;
  final ScreeningResult result;
  final DateTime createdAt;
  final bool pendingSync;
  final bool provisionalMismatch;
  final String? previousTier;
  final bool mismatchDismissed;

  ScreeningRecord copyWith({
    String? referenceId,
    String? clientUuid,
    ScreeningResult? result,
    DateTime? createdAt,
    bool? pendingSync,
    bool? provisionalMismatch,
    String? previousTier,
    bool? mismatchDismissed,
  }) =>
      ScreeningRecord(
        referenceId: referenceId ?? this.referenceId,
        clientUuid: clientUuid ?? this.clientUuid,
        result: result ?? this.result,
        createdAt: createdAt ?? this.createdAt,
        pendingSync: pendingSync ?? this.pendingSync,
        provisionalMismatch: provisionalMismatch ?? this.provisionalMismatch,
        previousTier: previousTier ?? this.previousTier,
        mismatchDismissed: mismatchDismissed ?? this.mismatchDismissed,
      );

  factory ScreeningRecord.fromApiJson(Map<String, dynamic> json) {
    final resultMap = (json['result'] is Map<String, dynamic>)
        ? json['result'] as Map<String, dynamic>
        : json;
    final createdRaw = json['created_at'] as String?;
    return ScreeningRecord(
      referenceId: (json['reference_id'] as String?) ?? 'SCR-LOCAL',
      result: ScreeningResult.fromApiJson(resultMap),
      provisionalMismatch: json['provisional_mismatch'] == true,
      createdAt: createdRaw != null ? (DateTime.tryParse(createdRaw) ?? DateTime.now()) : DateTime.now(),
    );
  }
}

class SyncScreeningPayload {
  const SyncScreeningPayload({
    required this.clientUuid,
    required this.clientRecordedAt,
    required this.answers,
    required this.deviceResult,
  });

  final String clientUuid;
  final DateTime clientRecordedAt;
  final Map<String, dynamic> answers;
  final Map<String, dynamic> deviceResult;

  Map<String, dynamic> toJson() => {
        'client_uuid': clientUuid,
        'client_recorded_at': clientRecordedAt.toUtc().toIso8601String(),
        'answers': answers,
        'device_result': deviceResult,
      };
}

class SyncScreeningOutcome {
  const SyncScreeningOutcome({
    required this.clientUuid,
    required this.record,
    required this.changed,
    this.previousTier,
  });

  final String clientUuid;
  final ScreeningRecord record;
  final bool changed;
  final String? previousTier;

  factory SyncScreeningOutcome.fromApiJson(Map<String, dynamic> json) {
    final recRaw = json['record'];
    final recMap = recRaw is Map<String, dynamic>
        ? (recRaw['data'] is Map<String, dynamic> ? recRaw['data'] as Map<String, dynamic> : recRaw)
        : const <String, dynamic>{};
    return SyncScreeningOutcome(
      clientUuid: (json['client_uuid'] as String?) ?? '',
      record: ScreeningRecord.fromApiJson(recMap),
      changed: json['changed'] == true,
      previousTier: json['previous_tier'] as String?,
    );
  }
}

class GlucoseLogEntry {
  const GlucoseLogEntry({
    required this.id,
    this.localId,
    required this.valueMgdl,
    required this.originalValue,
    required this.originalUnit,
    required this.context,
    required this.loggedAt,
    required this.flagged,
    this.pendingSync = false,
  });

  final int id;
  final String? localId;
  final double valueMgdl;
  final double originalValue;
  final String originalUnit; // 'mmol' | 'mgdl'
  final String context; // 'fasting' | 'after_meal' | 'random' | 'bedtime'
  final DateTime loggedAt;
  final String flagged; // 'normal' | 'high' | 'low' | 'very_high'
  final bool pendingSync;

  String get mmolDisplay => (valueMgdl / 18.0).toStringAsFixed(1);
  String get mgdlDisplay => valueMgdl.round().toString();

  factory GlucoseLogEntry.fromApiJson(Map<String, dynamic> json) {
    final loggedRaw = json['logged_at'] as String?;
    return GlucoseLogEntry(
      id: (json['id'] as num?)?.toInt() ?? 0,
      valueMgdl: (json['value_mgdl'] as num).toDouble(),
      originalValue: (json['original_value'] as num).toDouble(),
      originalUnit: (json['original_unit'] as String?) ?? 'mgdl',
      context: (json['context'] as String?) ?? 'random',
      loggedAt: loggedRaw != null ? (DateTime.tryParse(loggedRaw) ?? DateTime.now()) : DateTime.now(),
      flagged: (json['flagged'] as String?) ?? 'normal',
    );
  }
}

class OgttRecord {
  const OgttRecord({
    required this.localId,
    required this.referenceId,
    required this.status,
    this.baselineMgdl,
    this.baselineOriginalValue,
    this.baselineOriginalUnit,
    this.baselineSource,
    this.baselineCategory,
    this.secondMgdl,
    this.secondOriginalValue,
    this.secondOriginalUnit,
    this.secondSource,
    this.secondCategory,
    this.drinkStartedAt,
    this.late = false,
    this.meterSourced = false,
    this.overallCategory,
    this.stopAlertType,
    this.abandonReason,
    this.engineVersion = 'drid-2.0.0',
    this.pendingSync = false,
    required this.createdAt,
  });

  final String localId;
  final String referenceId;
  final String status; // eligible | baseline_logged | waiting | completed | stopped | abandoned
  final int? baselineMgdl;
  final double? baselineOriginalValue;
  final String? baselineOriginalUnit;
  final String? baselineSource;
  final String? baselineCategory;
  final int? secondMgdl;
  final double? secondOriginalValue;
  final String? secondOriginalUnit;
  final String? secondSource;
  final String? secondCategory;
  final DateTime? drinkStartedAt;
  final bool late;
  final bool meterSourced;
  final String? overallCategory; // normal | prediabetes | diabetes
  final String? stopAlertType; // hypoglycemia | severe_hyperglycemia
  final String? abandonReason;
  final String engineVersion;
  final bool pendingSync;
  final DateTime createdAt;

  DateTime? get dueAt => drinkStartedAt?.add(const Duration(minutes: 120));

  bool get isActive => status == 'eligible' || status == 'baseline_logged' || status == 'waiting';

  int elapsedMinutes(DateTime now) {
    if (drinkStartedAt == null) return 0;
    final diff = now.toUtc().difference(drinkStartedAt!.toUtc()).inMinutes;
    return diff < 0 ? 0 : diff;
  }

  factory OgttRecord.fromApiJson(Map<String, dynamic> json, {String? localId}) {
    final ref = (json['reference_id'] as String?) ?? localId ?? 'OG-LOCAL';
    final startedRaw = json['drink_started_at'] as String?;
    final createdRaw = json['created_at'] as String?;
    return OgttRecord(
      localId: localId ?? ref,
      referenceId: ref,
      status: (json['status'] as String?) ?? 'eligible',
      baselineMgdl: (json['baseline_mgdl'] as num?)?.round(),
      baselineOriginalValue: (json['baseline_original_value'] as num?)?.toDouble(),
      baselineOriginalUnit: json['baseline_original_unit'] as String?,
      baselineCategory: json['baseline_category'] as String?,
      secondMgdl: (json['second_mgdl'] as num?)?.round(),
      secondOriginalValue: (json['second_original_value'] as num?)?.toDouble(),
      secondOriginalUnit: json['second_original_unit'] as String?,
      secondCategory: json['second_category'] as String?,
      drinkStartedAt: startedRaw != null ? DateTime.tryParse(startedRaw) : null,
      late: json['late'] == true,
      meterSourced: json['meter_sourced'] == true,
      overallCategory: json['overall_category'] as String?,
      stopAlertType: json['stop_alert_type'] as String?,
      abandonReason: json['abandon_reason'] as String?,
      engineVersion: (json['engine_version'] as String?) ?? 'drid-2.0.0',
      pendingSync: false,
      createdAt: createdRaw != null ? (DateTime.tryParse(createdRaw) ?? DateTime.now()) : DateTime.now(),
    );
  }
}

class ChangeSignal {
  const ChangeSignal({
    required this.name,
    required this.direction,
    required this.fromValue,
    required this.toValue,
    this.fromDate,
    this.toDate,
    this.fromTier,
    this.toTier,
    this.unit,
  });

  final String name;
  final String direction;
  final double fromValue;
  final double toValue;
  final String? fromDate;
  final String? toDate;
  final String? fromTier;
  final String? toTier;
  final String? unit;

  factory ChangeSignal.fromJson(Map<String, dynamic> json) => ChangeSignal(
        name: (json['name'] as String?) ?? 'fasting_glucose',
        direction: (json['direction'] as String?) ?? 'rise',
        fromValue: (json['from_value'] as num?)?.toDouble() ?? 0,
        toValue: (json['to_value'] as num?)?.toDouble() ?? 0,
        fromDate: json['from_date'] as String?,
        toDate: json['to_date'] as String?,
        fromTier: json['from_tier'] as String?,
        toTier: json['to_tier'] as String?,
        unit: json['unit'] as String?,
      );
}

class ChangeEventRecord {
  const ChangeEventRecord({
    required this.id,
    required this.referenceId,
    required this.signals,
    required this.label,
    required this.status,
    required this.createdAt,
    this.reportedFactors = const [],
    this.closingMessageKey,
    this.askKeepCheckinsOn = false,
  });

  final int id;
  final String referenceId;
  final List<ChangeSignal> signals;
  final String label; // improved | needs_attention | neutral
  final String status; // pending | answered | skipped | snoozed | dismissed
  final String createdAt;
  final List<String> reportedFactors;
  final String? closingMessageKey;
  final bool askKeepCheckinsOn;

  factory ChangeEventRecord.fromJson(Map<String, dynamic> json) => ChangeEventRecord(
        id: (json['id'] as num?)?.toInt() ?? 0,
        referenceId: (json['reference_id'] as String?) ?? '',
        signals: ((json['signals'] as List?) ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(ChangeSignal.fromJson)
            .toList(),
        label: (json['label'] as String?) ?? 'neutral',
        status: (json['status'] as String?) ?? 'pending',
        createdAt: (json['created_at'] as String?) ?? '',
        reportedFactors: ((json['reported_factors'] as List?) ?? const [])
            .whereType<String>()
            .toList(),
        closingMessageKey: json['closing_message_key'] as String?,
        askKeepCheckinsOn: json['ask_keep_checkins_on'] == true,
      );
}

class LifeEventRecord {
  const LifeEventRecord({
    required this.id,
    required this.category,
    required this.key,
    required this.startedOn,
    this.note,
  });

  final int id;
  final String category;
  final String key;
  final String startedOn;
  final String? note;

  factory LifeEventRecord.fromJson(Map<String, dynamic> json) => LifeEventRecord(
        id: (json['id'] as num?)?.toInt() ?? 0,
        category: (json['category'] as String?) ?? 'other',
        key: (json['key'] as String?) ?? '',
        startedOn: (json['started_on'] as String?) ?? '',
        note: json['note'] as String?,
      );
}

class ChangePatternRow {
  const ChangePatternRow({
    required this.signal,
    required this.direction,
    required this.factor,
    required this.countWithFactor,
    required this.totalEvents,
  });

  final String signal;
  final String direction;
  final String factor;
  final int countWithFactor;
  final int totalEvents;

  factory ChangePatternRow.fromJson(Map<String, dynamic> json) => ChangePatternRow(
        signal: (json['signal'] as String?) ?? 'fasting_glucose',
        direction: (json['direction'] as String?) ?? 'rise',
        factor: (json['factor'] as String?) ?? '',
        countWithFactor: (json['count_with_factor'] as num?)?.toInt() ?? 0,
        totalEvents: (json['total_events'] as num?)?.toInt() ?? 0,
      );
}

class TimelinePoint {
  const TimelinePoint({required this.date, required this.value});
  final String date;
  final double value;
}

class TimelineMarker {
  const TimelineMarker({required this.date, required this.key, this.note});
  final String date;
  final String key;
  final String? note;
}

class PatientInsightsData {
  const PatientInsightsData({
    this.glucoseSeries = const [],
    this.weightSeries = const [],
    this.bpSeries = const [],
    this.markers = const [],
    this.changeCards = const [],
    this.lifeEvents = const [],
    this.patterns = const [],
    this.checkinsEnabled = true,
    this.contextSurveyConsented = false,
  });

  final List<TimelinePoint> glucoseSeries;
  final List<TimelinePoint> weightSeries;
  final List<TimelinePoint> bpSeries;
  final List<TimelineMarker> markers;
  final List<ChangeEventRecord> changeCards;
  final List<LifeEventRecord> lifeEvents;
  final List<ChangePatternRow> patterns;
  final bool checkinsEnabled;
  final bool contextSurveyConsented;

  factory PatientInsightsData.fromJson(Map<String, dynamic> json) {
    final tl = (json['timeline'] as Map<String, dynamic>?) ?? const {};
    return PatientInsightsData(
      glucoseSeries: ((tl['glucose'] as List?) ?? const [])
          .whereType<Map<String, dynamic>>()
          .map((e) => TimelinePoint(date: (e['date'] as String?) ?? '', value: (e['value'] as num?)?.toDouble() ?? 0))
          .toList(),
      weightSeries: ((tl['weight'] as List?) ?? const [])
          .whereType<Map<String, dynamic>>()
          .map((e) => TimelinePoint(date: (e['date'] as String?) ?? '', value: (e['value'] as num?)?.toDouble() ?? 0))
          .toList(),
      bpSeries: ((tl['bp'] as List?) ?? const [])
          .whereType<Map<String, dynamic>>()
          .map((e) => TimelinePoint(date: (e['date'] as String?) ?? '', value: (e['systolic'] as num?)?.toDouble() ?? 0))
          .toList(),
      markers: ((tl['markers'] as List?) ?? const [])
          .whereType<Map<String, dynamic>>()
          .map((e) => TimelineMarker(date: (e['date'] as String?) ?? '', key: (e['key'] as String?) ?? '', note: e['note'] as String?))
          .toList(),
      changeCards: ((json['change_cards'] as List?) ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(ChangeEventRecord.fromJson)
          .toList(),
      lifeEvents: ((json['life_events'] as List?) ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(LifeEventRecord.fromJson)
          .toList(),
      patterns: ((json['patterns'] as List?) ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(ChangePatternRow.fromJson)
          .toList(),
      checkinsEnabled: json['checkins_enabled'] != false,
      contextSurveyConsented: json['context_survey_consented'] == true,
    );
  }
}

class DoctorShareRecord {
  const DoctorShareRecord({
    required this.id,
    required this.referenceId,
    required this.expiresAt,
    required this.active,
    this.allowExport = true,
    this.notifyBigChanges = false,
    this.revokedAt,
    this.doctorName,
    this.clinic,
  });

  final int id;
  final String referenceId;
  final String expiresAt;
  final bool active;
  final bool allowExport;
  final bool notifyBigChanges;
  final String? revokedAt;
  final String? doctorName;
  final String? clinic;

  factory DoctorShareRecord.fromJson(Map<String, dynamic> json) {
    final doc = json['doctor'] as Map<String, dynamic>?;
    return DoctorShareRecord(
      id: (json['id'] as num?)?.toInt() ?? 0,
      referenceId: (json['reference_id'] as String?) ?? '',
      expiresAt: (json['expires_at'] as String?) ?? '',
      active: json['active'] == true,
      allowExport: json['allow_export'] != false,
      notifyBigChanges: json['notify_big_changes'] == true,
      revokedAt: json['revoked_at'] as String?,
      doctorName: doc?['name'] as String?,
      clinic: doc?['clinic'] as String?,
    );
  }
}

class CreatedShareCode {
  const CreatedShareCode({
    required this.share,
    required this.code,
    required this.formattedCode,
    required this.shareUrl,
  });

  final DoctorShareRecord share;
  final String code;
  final String formattedCode;
  final String shareUrl;

  factory CreatedShareCode.fromJson(Map<String, dynamic> json) => CreatedShareCode(
        share: DoctorShareRecord.fromJson((json['share'] as Map<String, dynamic>?) ?? const {}),
        code: (json['code'] as String?) ?? '',
        formattedCode: (json['formatted_code'] as String?) ?? '',
        shareUrl: (json['share_url'] as String?) ?? '',
      );
}

class ShareActivityItem {
  const ShareActivityItem({
    required this.id,
    required this.action,
    required this.doctorName,
    required this.createdAt,
    this.clinic,
    this.exportCode,
  });

  final int id;
  final String action;
  final String doctorName;
  final String createdAt;
  final String? clinic;
  final String? exportCode;

  factory ShareActivityItem.fromJson(Map<String, dynamic> json) => ShareActivityItem(
        id: (json['id'] as num?)?.toInt() ?? 0,
        action: (json['action'] as String?) ?? 'view',
        doctorName: (json['doctor_name'] as String?) ?? 'Verified Doctor',
        createdAt: (json['created_at'] as String?) ?? '',
        clinic: json['clinic'] as String?,
        exportCode: json['export_code'] as String?,
      );
}
