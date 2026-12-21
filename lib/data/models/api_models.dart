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
