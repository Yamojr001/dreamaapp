import 'package:dio/dio.dart';
import '../../domain/drid/screening_models.dart';
import '../models/api_models.dart';

/// Clean, human-actionable API exception (never exposes raw stack traces or health payloads).
class DreamaApiException implements Exception {
  const DreamaApiException(
    this.message, {
    this.statusCode,
    this.fieldErrors = const {},
    this.isNetworkError = false,
  });

  final String message;
  final int? statusCode;
  final Map<String, String> fieldErrors;
  final bool isNetworkError;

  @override
  String toString() => message;
}

abstract class DreamaApi {
  Future<int> requestOtp({required String email, String language = 'en'});
  Future<AuthSession> verifyOtp({required String email, required String code, String language = 'en'});
  Future<PasswordLoginResult> loginWithPassword({
    required String identifier,
    required String password,
    String? otpCode,
    String language = 'en',
  });
  Future<UserProfile> updatePassword(
    String token, {
    String? currentPassword,
    required String password,
  });
  Future<void> logout(String token);
  Future<void> recordConsent(
    String token, {
    required String policyVersion,
    String consentType = 'platform_terms',
    bool accepted = true,
  });
  Future<Map<String, dynamic>> getCurrentRules();
  Future<ScreeningRecord> createScreening(String token, ScreeningInput input);
  Future<List<SyncScreeningOutcome>> syncScreenings(String token, List<SyncScreeningPayload> items);
  Future<List<ScreeningRecord>> listScreenings(String token);
  Future<GlucoseLogEntry> createGlucoseLog(
    String token, {
    required double value,
    required String unit,
    required String context,
    String readingSource = 'meter',
    List<String> contextChips = const [],
    required DateTime loggedAt,
  });
  Future<List<GlucoseLogEntry>> listGlucoseLogs(String token);
  Future<ChangeEventRecord?> getPendingChangeEvent(String token);
  Future<({ChangeEventRecord event, String closingMessageKey, bool hasActiveDoctorShare})> respondChangeEvent(
    String token,
    int id, {
    required Map<String, dynamic> answers,
    String? note,
    int? responseSeconds,
  });
  Future<void> snoozeChangeEvent(String token, int id);
  Future<void> dismissChangeEvent(String token, int id, {bool turnOff = false});
  Future<LifeEventRecord> createLifeEvent(
    String token, {
    required String category,
    required String key,
    required String startedOn,
    String? note,
  });
  Future<PatientInsightsData> getInsights(String token);
  Future<List<DoctorShareRecord>> listShares(String token);
  Future<CreatedShareCode> createShare(
    String token, {
    required Map<String, bool> scope,
    required int durationDays,
    required bool allowExport,
    required bool notifyBigChanges,
  });
  Future<void> revokeShare(String token, int id);
  Future<List<ShareActivityItem>> getShareActivity(String token, int id);
  Future<List<OgttRecord>> listOgtt(String token);
  Future<OgttRecord> startOgtt(
    String token, {
    required bool pregnant,
    required bool diagnosed,
    required bool unwellToday,
    required bool prepConfirmed,
  });
  Future<OgttRecord> recordOgttBaseline(
    String token,
    String id, {
    required double value,
    required String unit,
    required String source,
    required DateTime time,
  });
  Future<OgttRecord> markOgttDrinkStarted(String token, String id, DateTime drinkStartedAt);
  Future<OgttRecord> recordOgttSecondReading(
    String token,
    String id, {
    required double value,
    required String unit,
    required String source,
    required DateTime time,
  });
  Future<OgttRecord> abandonOgtt(String token, String id, String reason);
  Future<UserProfile> getProfile(String token);
  Future<UserProfile> updateProfile(
    String token, {
    String? name,
    String? username,
    String? gender,
    String? language,
    String? state,
    String? lga,
    bool? checkinsEnabled,
  });
  Future<Map<String, dynamic>> exportMyData(String token);
  Future<String> deleteAccount(String token);
}

class DioDreamaApiClient implements DreamaApi {
  DioDreamaApiClient({String? baseUrl, Dio? dio})
      : _dio = dio ??
            Dio(
              BaseOptions(
                baseUrl: baseUrl ??
                    const String.fromEnvironment(
                      'API_BASE_URL',
                      defaultValue: 'https://dreama.phronixai.app/v1',
                    ),
                connectTimeout: const Duration(seconds: 12),
                receiveTimeout: const Duration(seconds: 15),
                headers: const {
                  'Accept': 'application/json',
                  'Content-Type': 'application/json',
                },
              ),
            );

  final Dio _dio;

  Options _auth(String token) => Options(
        headers: {'Authorization': 'Bearer $token'},
      );

  Map<String, dynamic> _unwrapObject(dynamic raw) {
    if (raw is Map<String, dynamic>) {
      if (raw['data'] is Map<String, dynamic>) {
        return raw['data'] as Map<String, dynamic>;
      }
      return raw;
    }
    return const {};
  }

  List<Map<String, dynamic>> _unwrapList(dynamic raw) {
    if (raw is List) {
      return raw.whereType<Map<String, dynamic>>().toList();
    }
    if (raw is Map<String, dynamic> && raw['data'] is List) {
      return (raw['data'] as List).whereType<Map<String, dynamic>>().toList();
    }
    return const [];
  }

  DreamaApiException _mapError(DioException e) {
    final status = e.response?.statusCode;
    final data = e.response?.data;
    if (data is Map<String, dynamic>) {
      final fieldErrors = <String, String>{};
      final rawErrors = data['errors'];
      if (rawErrors is Map<String, dynamic>) {
        rawErrors.forEach((key, value) {
          if (value is List && value.isNotEmpty) {
            fieldErrors[key] = value.first.toString();
          } else if (value is String) {
            fieldErrors[key] = value;
          }
        });
      }
      final msg = (data['message'] as String?) ??
          (fieldErrors.isNotEmpty ? fieldErrors.values.first : null) ??
          'Something went wrong. Please check your entries and try again.';
      return DreamaApiException(msg, statusCode: status, fieldErrors: fieldErrors);
    }
    if (e.type == DioExceptionType.connectionTimeout ||
        e.type == DioExceptionType.receiveTimeout ||
        e.type == DioExceptionType.sendTimeout ||
        e.type == DioExceptionType.connectionError) {
      return const DreamaApiException(
        'Could not connect to Dreama right now. Check your internet connection and try again.',
        isNetworkError: true,
      );
    }
    return DreamaApiException(
      'Unable to complete that request right now. Please try again.',
      statusCode: status,
      isNetworkError: status == null,
    );
  }

  @override
  Future<int> requestOtp({required String email, String language = 'en'}) async {
    try {
      final cleaned = email.trim().toLowerCase();
      final payload = cleaned.contains('@')
          ? {'email': cleaned, 'language': language}
          : {'username': cleaned, 'language': language};
      final res = await _dio.post<Map<String, dynamic>>(
        '/auth/request-otp',
        data: payload,
      );
      return (res.data?['expires_in_seconds'] as num?)?.toInt() ?? 600;
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  @override
  Future<AuthSession> verifyOtp({
    required String email,
    required String code,
    String language = 'en',
  }) async {
    try {
      final cleaned = email.trim().toLowerCase();
      final payload = cleaned.contains('@')
          ? {'email': cleaned, 'code': code, 'language': language}
          : {'username': cleaned, 'code': code, 'language': language};
      final res = await _dio.post<Map<String, dynamic>>(
        '/auth/verify-otp',
        data: payload,
      );
      final data = res.data ?? const <String, dynamic>{};
      final token = data['token'] as String? ?? '';
      final userMap = _unwrapObject(data['user']);
      return AuthSession(token: token, user: UserProfile.fromJson(userMap));
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  @override
  Future<PasswordLoginResult> loginWithPassword({
    required String identifier,
    required String password,
    String? otpCode,
    String language = 'en',
  }) async {
    try {
      final cleaned = identifier.trim().toLowerCase();
      final data = <String, dynamic>{
        if (cleaned.contains('@')) 'email': cleaned else 'username': cleaned,
        'password': password,
        'language': language,
        if (otpCode != null && otpCode.isNotEmpty) 'otp_code': otpCode,
      };
      final res = await _dio.post<Map<String, dynamic>>('/auth/login', data: data);
      final body = res.data ?? const <String, dynamic>{};
      final requires2fa = body['requires_two_factor'] == true;
      if (requires2fa) {
        return PasswordLoginResult(
          requiresTwoFactor: true,
          maskedEmail: body['masked_email'] as String?,
          expiresInSeconds: (body['expires_in_seconds'] as num?)?.toInt() ?? 600,
        );
      }
      final token = body['token'] as String? ?? '';
      final userMap = _unwrapObject(body['user']);
      return PasswordLoginResult(
        requiresTwoFactor: false,
        session: AuthSession(token: token, user: UserProfile.fromJson(userMap)),
      );
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  @override
  Future<UserProfile> updatePassword(
    String token, {
    String? currentPassword,
    required String password,
  }) async {
    try {
      final res = await _dio.post<Map<String, dynamic>>(
        '/me/password',
        data: {
          if (currentPassword != null && currentPassword.isNotEmpty)
            'current_password': currentPassword,
          'password': password,
        },
        options: _auth(token),
      );
      final userMap = _unwrapObject(res.data?['user']);
      return UserProfile.fromJson(userMap);
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  @override
  Future<void> logout(String token) async {
    try {
      await _dio.post<void>('/auth/logout', options: _auth(token));
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  @override
  Future<void> recordConsent(
    String token, {
    required String policyVersion,
    String consentType = 'platform_terms',
    bool accepted = true,
  }) async {
    try {
      await _dio.post<Map<String, dynamic>>(
        '/consents',
        data: {
          'policy_version': policyVersion,
          'consent_type': consentType,
          'accepted': accepted,
        },
        options: _auth(token),
      );
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  @override
  Future<Map<String, dynamic>> getCurrentRules() async {
    try {
      final res = await _dio.get<Map<String, dynamic>>('/rules/current');
      return _unwrapObject(res.data);
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  @override
  Future<ScreeningRecord> createScreening(String token, ScreeningInput input) async {
    try {
      final res = await _dio.post<Map<String, dynamic>>(
        '/screenings',
        data: input.toJson(),
        options: _auth(token),
      );
      return ScreeningRecord.fromApiJson(_unwrapObject(res.data));
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  @override
  Future<List<SyncScreeningOutcome>> syncScreenings(
    String token,
    List<SyncScreeningPayload> items,
  ) async {
    try {
      final res = await _dio.post<Map<String, dynamic>>(
        '/screenings/sync',
        data: {'items': items.map((e) => e.toJson()).toList()},
        options: _auth(token),
      );
      final results = (res.data?['results'] as List?) ?? const [];
      return results
          .whereType<Map<String, dynamic>>()
          .map(SyncScreeningOutcome.fromApiJson)
          .toList();
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  @override
  Future<List<ScreeningRecord>> listScreenings(String token) async {
    try {
      final res = await _dio.get<dynamic>('/screenings', options: _auth(token));
      return _unwrapList(res.data).map(ScreeningRecord.fromApiJson).toList();
    } on DioException catch (e) {
      throw _mapError(e);
    }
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
    try {
      final res = await _dio.post<Map<String, dynamic>>(
        '/glucose-logs',
        data: {
          'value': value,
          'unit': unit,
          'context': context,
          'reading_source': readingSource,
          if (contextChips.isNotEmpty) 'context_chips': contextChips,
          'logged_at': loggedAt.toUtc().toIso8601String(),
        },
        options: _auth(token),
      );
      return GlucoseLogEntry.fromApiJson(_unwrapObject(res.data));
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  @override
  Future<ChangeEventRecord?> getPendingChangeEvent(String token) async {
    try {
      final res = await _dio.get<Map<String, dynamic>>('/change-events/pending', options: _auth(token));
      final raw = res.data?['data'];
      if (raw is Map<String, dynamic>) {
        return ChangeEventRecord.fromJson(raw);
      }
      return null;
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  @override
  Future<({ChangeEventRecord event, String closingMessageKey, bool hasActiveDoctorShare})> respondChangeEvent(
    String token,
    int id, {
    required Map<String, dynamic> answers,
    String? note,
    int? responseSeconds,
  }) async {
    try {
      final res = await _dio.post<Map<String, dynamic>>(
        '/change-events/$id/respond',
        data: {
          'answers': answers,
          if (note != null && note.isNotEmpty) 'note': note,
          'response_seconds': ?responseSeconds,
        },
        options: _auth(token),
      );
      final data = res.data ?? const <String, dynamic>{};
      return (
        event: ChangeEventRecord.fromJson((data['event'] as Map<String, dynamic>?) ?? const {}),
        closingMessageKey: (data['closing_message_key'] as String?) ?? 'default_added_to_history',
        hasActiveDoctorShare: data['has_active_doctor_share'] == true,
      );
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  @override
  Future<void> snoozeChangeEvent(String token, int id) async {
    try {
      await _dio.post<void>('/change-events/$id/snooze', options: _auth(token));
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  @override
  Future<void> dismissChangeEvent(String token, int id, {bool turnOff = false}) async {
    try {
      await _dio.post<void>(
        '/change-events/$id/dismiss',
        data: {'turn_off': turnOff},
        options: _auth(token),
      );
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  @override
  Future<LifeEventRecord> createLifeEvent(
    String token, {
    required String category,
    required String key,
    required String startedOn,
    String? note,
  }) async {
    try {
      final res = await _dio.post<Map<String, dynamic>>(
        '/life-events',
        data: {
          'category': category,
          'key': key,
          'started_on': startedOn,
          if (note != null && note.isNotEmpty) 'note': note,
        },
        options: _auth(token),
      );
      return LifeEventRecord.fromJson(res.data ?? const {});
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  @override
  Future<PatientInsightsData> getInsights(String token) async {
    try {
      final res = await _dio.get<Map<String, dynamic>>('/insights', options: _auth(token));
      return PatientInsightsData.fromJson(res.data ?? const {});
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  @override
  Future<List<DoctorShareRecord>> listShares(String token) async {
    try {
      final res = await _dio.get<dynamic>('/shares', options: _auth(token));
      return _unwrapList(res.data).map(DoctorShareRecord.fromJson).toList();
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  @override
  Future<CreatedShareCode> createShare(
    String token, {
    required Map<String, bool> scope,
    required int durationDays,
    required bool allowExport,
    required bool notifyBigChanges,
  }) async {
    try {
      final res = await _dio.post<Map<String, dynamic>>(
        '/shares',
        data: {
          'scope': scope,
          'duration_days': durationDays,
          'allow_export': allowExport,
          'notify_big_changes': notifyBigChanges,
        },
        options: _auth(token),
      );
      return CreatedShareCode.fromJson(res.data ?? const {});
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  @override
  Future<void> revokeShare(String token, int id) async {
    try {
      await _dio.delete<void>('/shares/$id', options: _auth(token));
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  @override
  Future<List<ShareActivityItem>> getShareActivity(String token, int id) async {
    try {
      final res = await _dio.get<dynamic>('/shares/$id/activity', options: _auth(token));
      return _unwrapList(res.data).map(ShareActivityItem.fromJson).toList();
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  @override
  Future<List<GlucoseLogEntry>> listGlucoseLogs(String token) async {
    try {
      final res = await _dio.get<dynamic>('/glucose-logs', options: _auth(token));
      return _unwrapList(res.data).map(GlucoseLogEntry.fromApiJson).toList();
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  @override
  Future<List<OgttRecord>> listOgtt(String token) async {
    try {
      final res = await _dio.get<dynamic>('/ogtt', options: _auth(token));
      return _unwrapList(res.data).map(OgttRecord.fromApiJson).toList();
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  @override
  Future<OgttRecord> startOgtt(
    String token, {
    required bool pregnant,
    required bool diagnosed,
    required bool unwellToday,
    required bool prepConfirmed,
  }) async {
    try {
      final res = await _dio.post<Map<String, dynamic>>(
        '/ogtt',
        data: {
          'pregnant': pregnant,
          'diagnosed': diagnosed,
          'unwell_today': unwellToday,
          'prep_confirmed': prepConfirmed,
        },
        options: _auth(token),
      );
      return OgttRecord.fromApiJson(_unwrapObject(res.data));
    } on DioException catch (e) {
      throw _mapError(e);
    }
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
    try {
      final res = await _dio.patch<Map<String, dynamic>>(
        '/ogtt/$id/baseline',
        data: {
          'baseline_value': value,
          'baseline_unit': unit,
          'baseline_source': source,
          'baseline_time': time.toUtc().toIso8601String(),
        },
        options: _auth(token),
      );
      return OgttRecord.fromApiJson(_unwrapObject(res.data));
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  @override
  Future<OgttRecord> markOgttDrinkStarted(
    String token,
    String id,
    DateTime drinkStartedAt,
  ) async {
    try {
      final res = await _dio.patch<Map<String, dynamic>>(
        '/ogtt/$id/drink-started',
        data: {'drink_started_at': drinkStartedAt.toUtc().toIso8601String()},
        options: _auth(token),
      );
      return OgttRecord.fromApiJson(_unwrapObject(res.data));
    } on DioException catch (e) {
      throw _mapError(e);
    }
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
    try {
      final res = await _dio.patch<Map<String, dynamic>>(
        '/ogtt/$id/second-reading',
        data: {
          'second_value': value,
          'second_unit': unit,
          'second_source': source,
          'second_time': time.toUtc().toIso8601String(),
        },
        options: _auth(token),
      );
      return OgttRecord.fromApiJson(_unwrapObject(res.data));
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  @override
  Future<OgttRecord> abandonOgtt(String token, String id, String reason) async {
    try {
      final res = await _dio.post<Map<String, dynamic>>(
        '/ogtt/$id/abandon',
        data: {'abandon_reason': reason},
        options: _auth(token),
      );
      return OgttRecord.fromApiJson(_unwrapObject(res.data));
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  @override
  Future<UserProfile> getProfile(String token) async {
    try {
      final res = await _dio.get<Map<String, dynamic>>('/me', options: _auth(token));
      return UserProfile.fromJson(_unwrapObject(res.data));
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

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
    try {
      final body = <String, dynamic>{};
      if (name != null) body['name'] = name;
      if (username != null) body['username'] = username;
      if (gender != null) body['gender'] = gender;
      if (language != null) body['language'] = language;
      if (state != null) body['state'] = state;
      if (lga != null) body['lga'] = lga;
      if (checkinsEnabled != null) body['checkins_enabled'] = checkinsEnabled;
      final res = await _dio.patch<Map<String, dynamic>>(
        '/me',
        data: body,
        options: _auth(token),
      );
      return UserProfile.fromJson(_unwrapObject(res.data));
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  @override
  Future<Map<String, dynamic>> exportMyData(String token) async {
    try {
      final res = await _dio.get<Map<String, dynamic>>('/me/export', options: _auth(token));
      return res.data ?? const {};
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  @override
  Future<String> deleteAccount(String token) async {
    try {
      final res = await _dio.delete<Map<String, dynamic>>('/me', options: _auth(token));
      return (res.data?['message'] as String?) ??
          'Your account and health data deletion request has been scheduled.';
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }
}
