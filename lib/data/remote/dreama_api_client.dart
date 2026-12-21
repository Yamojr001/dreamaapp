import 'package:dio/dio.dart';
import '../../domain/drid/screening_models.dart';
import '../models/api_models.dart';

/// Clean, human-actionable API exception (never exposes raw stack traces or health payloads).
class DreamaApiException implements Exception {
  const DreamaApiException(this.message, {this.statusCode, this.fieldErrors = const {}});

  final String message;
  final int? statusCode;
  final Map<String, String> fieldErrors;

  @override
  String toString() => message;
}

abstract class DreamaApi {
  Future<int> requestOtp({required String email, String language = 'en'});
  Future<AuthSession> verifyOtp({required String email, required String code, String language = 'en'});
  Future<void> logout(String token);
  Future<void> recordConsent(String token, {required String policyVersion});
  Future<Map<String, dynamic>> getCurrentRules();
  Future<ScreeningRecord> createScreening(String token, ScreeningInput input);
  Future<List<ScreeningRecord>> listScreenings(String token);
  Future<GlucoseLogEntry> createGlucoseLog(
    String token, {
    required double value,
    required String unit,
    required String context,
    required DateTime loggedAt,
  });
  Future<List<GlucoseLogEntry>> listGlucoseLogs(String token);
  Future<UserProfile> getProfile(String token);
  Future<UserProfile> updateProfile(
    String token, {
    String? name,
    String? language,
    String? state,
    String? lga,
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
                      defaultValue: 'http://127.0.0.1:8000/v1',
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
        e.type == DioExceptionType.connectionError) {
      return const DreamaApiException(
        'Could not connect to Dreama right now. Check your internet connection and try again.',
      );
    }
    return DreamaApiException(
      'Unable to complete that request right now. Please try again.',
      statusCode: status,
    );
  }

  @override
  Future<int> requestOtp({required String email, String language = 'en'}) async {
    try {
      final body = <String, dynamic>{
        'email': email.trim(),
        'language': language,
      };
      final res = await _dio.post<Map<String, dynamic>>('/auth/request-otp', data: body);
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
      final body = <String, dynamic>{
        'email': email.trim(),
        'code': code,
        'language': language,
      };
      final res = await _dio.post<Map<String, dynamic>>('/auth/verify-otp', data: body);
      final data = res.data ?? const <String, dynamic>{};
      final token = data['token'] as String? ?? '';
      final userMap = _unwrapObject(data['user']);
      return AuthSession(token: token, user: UserProfile.fromJson(userMap));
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
  Future<void> recordConsent(String token, {required String policyVersion}) async {
    try {
      await _dio.post<Map<String, dynamic>>(
        '/consents',
        data: {'policy_version': policyVersion, 'accepted': true},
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
    required DateTime loggedAt,
  }) async {
    try {
      final res = await _dio.post<Map<String, dynamic>>(
        '/glucose-logs',
        data: {
          'value': value,
          'unit': unit,
          'context': context,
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
  Future<List<GlucoseLogEntry>> listGlucoseLogs(String token) async {
    try {
      final res = await _dio.get<dynamic>('/glucose-logs', options: _auth(token));
      return _unwrapList(res.data).map(GlucoseLogEntry.fromApiJson).toList();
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
    String? language,
    String? state,
    String? lga,
  }) async {
    try {
      final body = <String, dynamic>{};
      if (name != null) body['name'] = name;
      if (language != null) body['language'] = language;
      if (state != null) body['state'] = state;
      if (lga != null) body['lga'] = lga;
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
