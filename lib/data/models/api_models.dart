import '../../domain/drid/screening_models.dart';

class UserProfile {
  const UserProfile({
    required this.id,
    this.name,
    this.email,
    this.phone,
    this.language = 'en',
    this.state,
    this.lga,
    this.status = 'active',
    this.consentVersion,
    this.consentedAt,
  });

  final int id;
  final String? name;
  final String? email;
  final String? phone;
  final String language;
  final String? state;
  final String? lga;
  final String status;
  final String? consentVersion;
  final String? consentedAt;

  bool get hasConsent => consentVersion != null && consentVersion!.isNotEmpty;

  UserProfile copyWith({
    String? name,
    String? language,
    String? state,
    String? lga,
    String? consentVersion,
    String? consentedAt,
  }) =>
      UserProfile(
        id: id,
        name: name ?? this.name,
        email: email,
        phone: phone,
        language: language ?? this.language,
        state: state ?? this.state,
        lga: lga ?? this.lga,
        status: status,
        consentVersion: consentVersion ?? this.consentVersion,
        consentedAt: consentedAt ?? this.consentedAt,
      );

  factory UserProfile.fromJson(Map<String, dynamic> json) => UserProfile(
        id: (json['id'] as num?)?.toInt() ?? 0,
        name: json['name'] as String?,
        email: json['email'] as String?,
        phone: json['phone'] as String?,
        language: (json['language'] as String?) ?? 'en',
        state: json['state'] as String?,
        lga: json['lga'] as String?,
        status: (json['status'] as String?) ?? 'active',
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

class ScreeningRecord {
  const ScreeningRecord({
    required this.referenceId,
    required this.result,
    required this.createdAt,
    this.provisionalMismatch = false,
  });

  final String referenceId;
  final ScreeningResult result;
  final DateTime createdAt;
  final bool provisionalMismatch;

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

class GlucoseLogEntry {
  const GlucoseLogEntry({
    required this.id,
    required this.valueMgdl,
    required this.originalValue,
    required this.originalUnit,
    required this.context,
    required this.loggedAt,
    required this.flagged,
  });

  final int id;
  final double valueMgdl;
  final double originalValue;
  final String originalUnit; // 'mmol' | 'mgdl'
  final String context; // 'fasting' | 'after_meal' | 'random' | 'bedtime'
  final DateTime loggedAt;
  final String flagged; // 'normal' | 'high' | 'low' | 'very_high'

  /// Display-only mmol/L equivalent derived from whole mg/dL (rounded to 1 decimal).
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
