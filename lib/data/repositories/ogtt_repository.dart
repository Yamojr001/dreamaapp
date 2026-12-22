import 'package:uuid/uuid.dart';
import '../../core/notifications/ogtt_notification_service.dart';
import '../../domain/drid/glucose_unit.dart';
import '../local/dreama_crypto.dart';
import '../local/dreama_database.dart';
import '../models/api_models.dart';
import '../remote/dreama_api_client.dart';
import 'rules_cache_repository.dart';

/// Persisted OGTT repository backed by encrypted Drift SQLite + Laravel /v1/ogtt/* API
/// + pure-Dart OgttInterpreter offline fallback + local 2-hour reminder scheduling.
class OgttRepository {
  OgttRepository({
    required this.db,
    required this.crypto,
    required this.api,
    required this.rulesCache,
    required this.notifications,
    DateTime Function()? clock,
    Uuid? uuid,
  })  : _clock = clock ?? DateTime.now,
        _uuid = uuid ?? const Uuid();

  final DreamaDatabase db;
  final DreamaCrypto crypto;
  final DreamaApi api;
  final RulesCacheRepository rulesCache;
  final OgttNotificationService notifications;
  final DateTime Function() _clock;
  final Uuid _uuid;

  Future<OgttRecord?> loadActiveOgtt() async {
    final row = await db.getActiveOgtt();
    if (row == null) return null;
    return _rowToRecord(row);
  }

  Future<List<OgttRecord>> loadLocalOgttTests() async {
    final rows = await db.listOgttTests();
    final out = <OgttRecord>[];
    for (final r in rows) {
      out.add(await _rowToRecord(r));
    }
    return out;
  }

  Future<List<OgttRecord>> refreshFromServer(String token) async {
    try {
      final serverList = await api.listOgtt(token);
      final localRows = await db.listOgttTests();
      final byRef = {
        for (final r in localRows)
          if (r.serverReferenceId != null) r.serverReferenceId!: r.localId,
      };
      for (final rec in serverList) {
        final localId = byRef[rec.referenceId] ?? rec.localId;
        await _persistRecord(
          OgttRecord(
            localId: localId,
            referenceId: rec.referenceId,
            status: rec.status,
            baselineMgdl: rec.baselineMgdl,
            baselineOriginalValue: rec.baselineOriginalValue,
            baselineOriginalUnit: rec.baselineOriginalUnit,
            baselineSource: rec.baselineSource,
            baselineCategory: rec.baselineCategory,
            secondMgdl: rec.secondMgdl,
            secondOriginalValue: rec.secondOriginalValue,
            secondOriginalUnit: rec.secondOriginalUnit,
            secondSource: rec.secondSource,
            secondCategory: rec.secondCategory,
            drinkStartedAt: rec.drinkStartedAt,
            late: rec.late,
            meterSourced: rec.meterSourced,
            overallCategory: rec.overallCategory,
            stopAlertType: rec.stopAlertType,
            abandonReason: rec.abandonReason,
            engineVersion: rec.engineVersion,
            pendingSync: false,
            createdAt: rec.createdAt,
          ),
        );
      }
    } catch (_) {
      // Fall back cleanly to local encrypted Drift cache when offline.
    }
    return loadLocalOgttTests();
  }

  Future<OgttRecord> startOgtt({
    required String? token,
    required bool pregnant,
    required bool diagnosed,
    required bool unwellToday,
    required bool prepConfirmed,
  }) async {
    if (pregnant || diagnosed || unwellToday) {
      throw const DreamaApiException(
        'OGTT cannot be started right now. Speak with a nurse or doctor first.',
      );
    }
    if (!prepConfirmed) {
      throw const DreamaApiException(
        'Confirm all preparation steps (8 to 14 hours fasting, 75 g glucose drink ready, and 2 hours rest) before starting.',
      );
    }

    final localId = _uuid.v4();
    final now = _clock().toUtc();
    final eligibilityMap = {
      'pregnant': pregnant,
      'diagnosed': diagnosed,
      'unwell_today': unwellToday,
      'prep_confirmed': prepConfirmed,
    };
    final eligibilityCipher = await crypto.encryptJson(eligibilityMap);

    if (token != null && token.isNotEmpty) {
      try {
        final serverRec = await api.startOgtt(
          token,
          pregnant: pregnant,
          diagnosed: diagnosed,
          unwellToday: unwellToday,
          prepConfirmed: prepConfirmed,
        );
        final persisted = OgttRecord(
          localId: localId,
          referenceId: serverRec.referenceId,
          status: serverRec.status,
          engineVersion: serverRec.engineVersion,
          pendingSync: false,
          createdAt: serverRec.createdAt,
        );
        await _persistRecord(persisted, eligibilityCiphertext: eligibilityCipher);
        return persisted;
      } on DreamaApiException catch (e) {
        if (!e.isNetworkError) rethrow;
      }
    }

    final rules = await rulesCache.loadLocal();
    final offlineRec = OgttRecord(
      localId: localId,
      referenceId: 'OG-OFF-${localId.substring(0, 6).toUpperCase()}',
      status: 'eligible',
      engineVersion: rules.ruleSet.version,
      pendingSync: true,
      createdAt: now,
    );
    await _persistRecord(offlineRec, eligibilityCiphertext: eligibilityCipher);
    return offlineRec;
  }

  Future<OgttRecord> recordBaseline({
    required String? token,
    required OgttRecord current,
    required double value,
    required String unit,
    required String source,
    required DateTime time,
  }) async {
    if (token != null && token.isNotEmpty && !current.pendingSync) {
      try {
        final serverRec = await api.recordOgttBaseline(
          token,
          current.referenceId,
          value: value,
          unit: unit,
          source: source,
          time: time,
        );
        final merged = OgttRecord(
          localId: current.localId,
          referenceId: serverRec.referenceId,
          status: serverRec.status,
          baselineMgdl: serverRec.baselineMgdl,
          baselineOriginalValue: serverRec.baselineOriginalValue ?? value,
          baselineOriginalUnit: serverRec.baselineOriginalUnit ?? unit,
          baselineSource: source,
          baselineCategory: serverRec.baselineCategory,
          meterSourced: serverRec.meterSourced,
          stopAlertType: serverRec.stopAlertType,
          engineVersion: serverRec.engineVersion,
          pendingSync: false,
          createdAt: current.createdAt,
        );
        await _persistRecord(merged);
        return merged;
      } on DreamaApiException catch (e) {
        if (!e.isNetworkError) rethrow;
      }
    }

    // Offline evaluation via pure-Dart OgttInterpreter
    final rules = await rulesCache.loadLocal();
    final unitType = GlucoseUnit.parseUnit(unit) ?? GlucoseUnitType.mgdl;
    final mgdl = GlucoseUnit.toMgdl(value, unitType);
    final eval = rules.ruleSet.ogttInterpreter.evaluateValues(
      baselineValue: value,
      baselineUnit: unitType,
      baselineSource: source,
    );
    final stopAlert = eval.stop == 'low'
        ? (mgdl < rules.ruleSet.severeLowAlertMgdl ? 'severe_hypoglycemia' : 'hypoglycemia')
        : (eval.stop == 'high' ? 'severe_hyperglycemia' : null);

    final updated = OgttRecord(
      localId: current.localId,
      referenceId: current.referenceId,
      status: stopAlert != null ? 'stopped' : 'baseline_logged',
      baselineMgdl: mgdl,
      baselineOriginalValue: value,
      baselineOriginalUnit: unit,
      baselineSource: source,
      baselineCategory: eval.fasting?.wireValue,
      meterSourced: eval.indicativeOnly,
      stopAlertType: stopAlert,
      engineVersion: rules.ruleSet.version,
      pendingSync: true,
      createdAt: current.createdAt,
    );
    await _persistRecord(updated);
    return updated;
  }

  Future<OgttRecord> markDrinkStarted({
    required String? token,
    required OgttRecord current,
    DateTime? startedAt,
    String reminderTitle = 'Time for your 2-hour OGTT reading',
    String reminderBody = 'Take your second blood sugar reading now and enter it in Dreama.',
  }) async {
    final drinkStart = (startedAt ?? _clock()).toUtc();
    var updated = OgttRecord(
      localId: current.localId,
      referenceId: current.referenceId,
      status: 'waiting',
      baselineMgdl: current.baselineMgdl,
      baselineOriginalValue: current.baselineOriginalValue,
      baselineOriginalUnit: current.baselineOriginalUnit,
      baselineSource: current.baselineSource,
      baselineCategory: current.baselineCategory,
      drinkStartedAt: drinkStart,
      meterSourced: current.meterSourced,
      engineVersion: current.engineVersion,
      pendingSync: current.pendingSync,
      createdAt: current.createdAt,
    );

    // Persist timestamp immediately so even sudden app kill preserves the 2-hour countdown!
    await _persistRecord(updated);

    if (token != null && token.isNotEmpty && !current.pendingSync) {
      try {
        final serverRec = await api.markOgttDrinkStarted(token, current.referenceId, drinkStart);
        updated = OgttRecord(
          localId: current.localId,
          referenceId: serverRec.referenceId,
          status: serverRec.status,
          baselineMgdl: serverRec.baselineMgdl ?? current.baselineMgdl,
          baselineOriginalValue: serverRec.baselineOriginalValue ?? current.baselineOriginalValue,
          baselineOriginalUnit: serverRec.baselineOriginalUnit ?? current.baselineOriginalUnit,
          baselineSource: current.baselineSource,
          baselineCategory: serverRec.baselineCategory ?? current.baselineCategory,
          drinkStartedAt: serverRec.drinkStartedAt ?? drinkStart,
          meterSourced: serverRec.meterSourced,
          engineVersion: serverRec.engineVersion,
          pendingSync: false,
          createdAt: current.createdAt,
        );
        await _persistRecord(updated);
      } on DreamaApiException catch (e) {
        if (!e.isNetworkError) rethrow;
      }
    }

    await notifications.scheduleTwoHourReminder(
      testId: updated.localId,
      dueAt: drinkStart.add(const Duration(minutes: 120)),
      title: reminderTitle,
      body: reminderBody,
    );

    return updated;
  }

  Future<OgttRecord> recordSecondReading({
    required String? token,
    required OgttRecord current,
    required double value,
    required String unit,
    required String source,
    required DateTime time,
  }) async {
    await notifications.cancelReminder(current.localId);

    if (token != null && token.isNotEmpty && !current.pendingSync) {
      try {
        final serverRec = await api.recordOgttSecondReading(
          token,
          current.referenceId,
          value: value,
          unit: unit,
          source: source,
          time: time,
        );
        final merged = OgttRecord(
          localId: current.localId,
          referenceId: serverRec.referenceId,
          status: serverRec.status,
          baselineMgdl: serverRec.baselineMgdl ?? current.baselineMgdl,
          baselineOriginalValue: serverRec.baselineOriginalValue ?? current.baselineOriginalValue,
          baselineOriginalUnit: serverRec.baselineOriginalUnit ?? current.baselineOriginalUnit,
          baselineSource: current.baselineSource,
          baselineCategory: serverRec.baselineCategory ?? current.baselineCategory,
          secondMgdl: serverRec.secondMgdl,
          secondOriginalValue: serverRec.secondOriginalValue ?? value,
          secondOriginalUnit: serverRec.secondOriginalUnit ?? unit,
          secondSource: source,
          secondCategory: serverRec.secondCategory,
          drinkStartedAt: serverRec.drinkStartedAt ?? current.drinkStartedAt,
          late: serverRec.late,
          meterSourced: serverRec.meterSourced,
          overallCategory: serverRec.overallCategory,
          engineVersion: serverRec.engineVersion,
          pendingSync: false,
          createdAt: current.createdAt,
        );
        await _persistRecord(merged);
        return merged;
      } on DreamaApiException catch (e) {
        if (!e.isNetworkError) rethrow;
      }
    }

    // Offline evaluation via pure-Dart OgttInterpreter
    final rules = await rulesCache.loadLocal();
    final baselineUnit = GlucoseUnit.parseUnit(current.baselineOriginalUnit) ?? GlucoseUnitType.mgdl;
    final secondUnit = GlucoseUnit.parseUnit(unit) ?? GlucoseUnitType.mgdl;
    final elapsedMinutes = current.drinkStartedAt != null
        ? time.toUtc().difference(current.drinkStartedAt!.toUtc()).inMinutes
        : 120;
    final eval = rules.ruleSet.ogttInterpreter.evaluateValues(
      baselineValue: current.baselineOriginalValue ?? current.baselineMgdl ?? 90,
      baselineUnit: baselineUnit,
      secondValue: value,
      secondUnit: secondUnit,
      minutesAfterDrink: elapsedMinutes < 0 ? 0 : elapsedMinutes,
      baselineSource: current.baselineSource,
      secondSource: source,
    );
    final secondMgdl = GlucoseUnit.toMgdl(value, secondUnit);

    final completed = OgttRecord(
      localId: current.localId,
      referenceId: current.referenceId,
      status: 'completed',
      baselineMgdl: current.baselineMgdl,
      baselineOriginalValue: current.baselineOriginalValue,
      baselineOriginalUnit: current.baselineOriginalUnit,
      baselineSource: current.baselineSource,
      baselineCategory: eval.fasting?.wireValue,
      secondMgdl: secondMgdl,
      secondOriginalValue: value,
      secondOriginalUnit: unit,
      secondSource: source,
      secondCategory: eval.twoHour?.wireValue,
      drinkStartedAt: current.drinkStartedAt,
      late: eval.late,
      meterSourced: eval.indicativeOnly,
      overallCategory: eval.overall?.wireValue,
      engineVersion: rules.ruleSet.version,
      pendingSync: true,
      createdAt: current.createdAt,
    );
    await _persistRecord(completed);
    return completed;
  }

  Future<OgttRecord> abandon({
    required String? token,
    required OgttRecord current,
    required String reason,
  }) async {
    await notifications.cancelReminder(current.localId);

    if (token != null && token.isNotEmpty && !current.pendingSync) {
      try {
        final serverRec = await api.abandonOgtt(token, current.referenceId, reason);
        final updated = OgttRecord(
          localId: current.localId,
          referenceId: serverRec.referenceId,
          status: serverRec.status,
          baselineMgdl: current.baselineMgdl,
          baselineOriginalValue: current.baselineOriginalValue,
          baselineOriginalUnit: current.baselineOriginalUnit,
          baselineSource: current.baselineSource,
          baselineCategory: current.baselineCategory,
          drinkStartedAt: current.drinkStartedAt,
          meterSourced: current.meterSourced,
          abandonReason: serverRec.abandonReason ?? reason,
          engineVersion: serverRec.engineVersion,
          pendingSync: false,
          createdAt: current.createdAt,
        );
        await _persistRecord(updated);
        return updated;
      } on DreamaApiException catch (e) {
        if (!e.isNetworkError) rethrow;
      }
    }

    final abandoned = OgttRecord(
      localId: current.localId,
      referenceId: current.referenceId,
      status: 'abandoned',
      baselineMgdl: current.baselineMgdl,
      baselineOriginalValue: current.baselineOriginalValue,
      baselineOriginalUnit: current.baselineOriginalUnit,
      baselineSource: current.baselineSource,
      baselineCategory: current.baselineCategory,
      drinkStartedAt: current.drinkStartedAt,
      meterSourced: current.meterSourced,
      abandonReason: reason,
      engineVersion: current.engineVersion,
      pendingSync: true,
      createdAt: current.createdAt,
    );
    await _persistRecord(abandoned);
    return abandoned;
  }

  Future<void> _persistRecord(
    OgttRecord rec, {
    String? eligibilityCiphertext,
  }) async {
    String? baselineCipher;
    if (rec.baselineMgdl != null || rec.baselineOriginalValue != null) {
      baselineCipher = await crypto.encryptJson({
        'value_mgdl': rec.baselineMgdl,
        'original_value': rec.baselineOriginalValue,
        'original_unit': rec.baselineOriginalUnit,
        'source': rec.baselineSource,
        'category': rec.baselineCategory,
      });
    }
    String? secondCipher;
    if (rec.secondMgdl != null || rec.secondOriginalValue != null) {
      secondCipher = await crypto.encryptJson({
        'value_mgdl': rec.secondMgdl,
        'original_value': rec.secondOriginalValue,
        'original_unit': rec.secondOriginalUnit,
        'source': rec.secondSource,
        'category': rec.secondCategory,
      });
    }
    await db.upsertOgtt(
      StoredOgttRow(
        localId: rec.localId,
        serverReferenceId: rec.pendingSync ? null : rec.referenceId,
        status: rec.status,
        eligibilityCiphertext: eligibilityCiphertext,
        baselineCiphertext: baselineCipher,
        drinkStartedAt: rec.drinkStartedAt,
        secondCiphertext: secondCipher,
        late: rec.late,
        meterSourced: rec.meterSourced,
        overallCategory: rec.overallCategory,
        stopAlertType: rec.stopAlertType,
        abandonReason: rec.abandonReason,
        engineVersion: rec.engineVersion,
        pendingSync: rec.pendingSync,
        createdAt: rec.createdAt,
      ),
    );
  }

  Future<OgttRecord> _rowToRecord(StoredOgttRow row) async {
    final baseline = row.baselineCiphertext != null
        ? await crypto.decryptJson(row.baselineCiphertext!)
        : null;
    final second = row.secondCiphertext != null
        ? await crypto.decryptJson(row.secondCiphertext!)
        : null;

    return OgttRecord(
      localId: row.localId,
      referenceId: row.serverReferenceId ?? 'OG-OFF-${row.localId.substring(0, 6).toUpperCase()}',
      status: row.status,
      baselineMgdl: (baseline?['value_mgdl'] as num?)?.round(),
      baselineOriginalValue: (baseline?['original_value'] as num?)?.toDouble(),
      baselineOriginalUnit: baseline?['original_unit'] as String?,
      baselineSource: baseline?['source'] as String?,
      baselineCategory: baseline?['category'] as String?,
      secondMgdl: (second?['value_mgdl'] as num?)?.round(),
      secondOriginalValue: (second?['original_value'] as num?)?.toDouble(),
      secondOriginalUnit: second?['original_unit'] as String?,
      secondSource: second?['source'] as String?,
      secondCategory: second?['category'] as String?,
      drinkStartedAt: row.drinkStartedAt,
      late: row.late,
      meterSourced: row.meterSourced,
      overallCategory: row.overallCategory,
      stopAlertType: row.stopAlertType,
      abandonReason: row.abandonReason,
      engineVersion: row.engineVersion,
      pendingSync: row.pendingSync,
      createdAt: row.createdAt,
    );
  }
}
