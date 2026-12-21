import 'package:uuid/uuid.dart';
import '../../domain/drid/glucose_unit.dart';
import '../../domain/drid/screening_models.dart';
import '../local/dreama_crypto.dart';
import '../local/dreama_database.dart';
import '../models/api_models.dart';
import '../remote/dreama_api_client.dart';
import 'rules_cache_repository.dart';

class SyncRunSummary {
  const SyncRunSummary({
    required this.syncedScreenings,
    required this.syncedGlucoseLogs,
    required this.mismatchCount,
    required this.changedRecords,
  });

  final int syncedScreenings;
  final int syncedGlucoseLogs;
  final int mismatchCount;
  final List<ScreeningRecord> changedRecords;
}

/// Offline-first repository for screenings & monitoring glucose logs.
/// - All local health payloads are encrypted at rest with AES-256-GCM before writing to Drift SQLite.
/// - Online submissions use Laravel as the authoritative source of truth.
/// - Airplane-mode submissions run the pure-Dart DRID engine locally with source='device' and pendingSync=true.
/// - Sync sends pending items to POST /v1/screenings/sync; server always wins and mismatches are logged without PHI.
class OfflineSyncRepository {
  OfflineSyncRepository({
    required this.db,
    required this.crypto,
    required this.api,
    required this.rulesCache,
    DateTime Function()? clock,
    Uuid? uuid,
  })  : _clock = clock ?? DateTime.now,
        _uuid = uuid ?? const Uuid();

  final DreamaDatabase db;
  final DreamaCrypto crypto;
  final DreamaApi api;
  final RulesCacheRepository rulesCache;
  final DateTime Function() _clock;
  final Uuid _uuid;

  Future<ScreeningRecord> submitScreening({
    required String? token,
    required ScreeningInput input,
  }) async {
    final now = _clock().toUtc();
    final clientUuid = _uuid.v4();
    final answersMap = input.toJson();

    if (token != null && token.isNotEmpty) {
      try {
        final serverRecord = await api.createScreening(token, input);
        await _persistScreening(
          clientUuid: clientUuid,
          serverReferenceId: serverRecord.referenceId,
          answers: answersMap,
          result: serverRecord.result,
          source: 'server',
          pendingSync: false,
          provisionalMismatch: serverRecord.provisionalMismatch,
          previousTier: null,
          recordedAt: serverRecord.createdAt,
        );
        return serverRecord.copyWith(clientUuid: clientUuid, pendingSync: false);
      } on DreamaApiException catch (e) {
        if (!e.isNetworkError) rethrow;
        // Network error -> fall through cleanly to offline provisional mode.
      }
    }

    // Offline / airplane-mode evaluation using cached DRID v2 rules
    final cachedRules = await rulesCache.loadLocal();
    final provisionalResult = cachedRules.engine.evaluate(input, now, source: 'device');

    await _persistScreening(
      clientUuid: clientUuid,
      serverReferenceId: null,
      answers: answersMap,
      result: provisionalResult,
      source: 'device',
      pendingSync: true,
      provisionalMismatch: false,
      previousTier: null,
      recordedAt: now,
    );

    return ScreeningRecord(
      referenceId: 'OFFLINE-${clientUuid.substring(0, 8).toUpperCase()}',
      clientUuid: clientUuid,
      result: provisionalResult,
      createdAt: now,
      pendingSync: true,
    );
  }

  Future<List<ScreeningRecord>> loadLocalScreenings() async {
    final rows = await db.listScreenings();
    final records = <ScreeningRecord>[];
    for (final row in rows) {
      final resultMap = await crypto.decryptJson(row.resultCiphertext);
      final res = ScreeningResult.fromApiJson(resultMap);
      records.add(
        ScreeningRecord(
          referenceId: row.serverReferenceId ?? 'OFFLINE-${row.clientUuid.substring(0, 8).toUpperCase()}',
          clientUuid: row.clientUuid,
          result: res,
          createdAt: row.recordedAt,
          pendingSync: row.pendingSync,
          provisionalMismatch: row.provisionalMismatch,
          previousTier: row.previousTier,
          mismatchDismissed: row.mismatchDismissed,
        ),
      );
    }
    return records;
  }

  Future<SyncRunSummary> syncAllPending(String token) async {
    var syncedScreenings = 0;
    var mismatchCount = 0;
    final changedRecords = <ScreeningRecord>[];

    // 1. Sync pending offline screenings in batch
    final pendingRows = await db.listPendingScreenings();
    if (pendingRows.isNotEmpty) {
      final payloads = <SyncScreeningPayload>[];
      final rowByUuid = <String, StoredScreeningRow>{};
      final answersByUuid = <String, Map<String, dynamic>>{};
      final deviceResultByUuid = <String, Map<String, dynamic>>{};

      for (final row in pendingRows) {
        final answers = await crypto.decryptJson(row.answersCiphertext);
        final deviceRes = await crypto.decryptJson(row.resultCiphertext);
        rowByUuid[row.clientUuid] = row;
        answersByUuid[row.clientUuid] = answers;
        deviceResultByUuid[row.clientUuid] = deviceRes;
        payloads.add(
          SyncScreeningPayload(
            clientUuid: row.clientUuid,
            clientRecordedAt: row.recordedAt,
            answers: answers,
            deviceResult: {
              'kind': deviceRes['kind'] ?? 'result',
              'tier': deviceRes['tier'],
              'score': deviceRes['score'],
            },
          ),
        );
      }

      final outcomes = await api.syncScreenings(token, payloads);
      for (final outcome in outcomes) {
        final original = rowByUuid[outcome.clientUuid];
        final answers = answersByUuid[outcome.clientUuid] ?? const <String, dynamic>{};
        final deviceRes = deviceResultByUuid[outcome.clientUuid] ?? const <String, dynamic>{};
        final serverRecord = outcome.record;

        await _persistScreening(
          clientUuid: outcome.clientUuid,
          serverReferenceId: serverRecord.referenceId,
          answers: answers,
          result: serverRecord.result,
          source: 'server',
          pendingSync: false,
          provisionalMismatch: outcome.changed,
          previousTier: outcome.previousTier ?? (deviceRes['tier'] as String?),
          recordedAt: original?.recordedAt ?? serverRecord.createdAt,
        );

        syncedScreenings += 1;
        if (outcome.changed) {
          mismatchCount += 1;
          // Log strictly zero-PHI mismatch telemetry locally
          await db.insertMismatchEvent(
            clientUuid: outcome.clientUuid,
            referenceId: serverRecord.referenceId,
            engineVersion: serverRecord.result.engineVersion,
            deviceKind: deviceRes['kind'] as String?,
            serverKind: serverRecord.result.kind,
            loggedAt: _clock().toUtc(),
          );
          changedRecords.add(
            serverRecord.copyWith(
              clientUuid: outcome.clientUuid,
              pendingSync: false,
              provisionalMismatch: true,
              previousTier: outcome.previousTier ?? (deviceRes['tier'] as String?),
            ),
          );
        }
      }
    }

    // 2. Sync pending offline glucose logs
    var syncedGlucoseLogs = 0;
    final pendingLogs = await db.listPendingGlucoseLogs();
    for (final row in pendingLogs) {
      final serverLog = await api.createGlucoseLog(
        token,
        value: row.originalValue,
        unit: row.originalUnit,
        context: row.context,
        loggedAt: row.loggedAt,
      );
      await db.upsertGlucoseLog(
        StoredGlucoseLogRow(
          localId: row.localId,
          serverId: serverLog.id,
          valueMgdl: serverLog.valueMgdl,
          originalValue: serverLog.originalValue,
          originalUnit: serverLog.originalUnit,
          context: serverLog.context,
          flagged: serverLog.flagged,
          pendingSync: false,
          loggedAt: serverLog.loggedAt,
        ),
      );
      syncedGlucoseLogs += 1;
    }

    return SyncRunSummary(
      syncedScreenings: syncedScreenings,
      syncedGlucoseLogs: syncedGlucoseLogs,
      mismatchCount: mismatchCount,
      changedRecords: changedRecords,
    );
  }

  /// Refreshes remote history into local Drift cache without overwriting pending offline items.
  Future<List<ScreeningRecord>> refreshScreeningsFromServer(String token) async {
    final remote = await api.listScreenings(token);
    final existingRows = await db.listScreenings();
    final existingByRef = <String, StoredScreeningRow>{};
    for (final r in existingRows) {
      if (r.serverReferenceId != null) {
        existingByRef[r.serverReferenceId!] = r;
      }
    }

    for (final rec in remote) {
      if (existingByRef.containsKey(rec.referenceId)) continue;
      await _persistScreening(
        clientUuid: _uuid.v4(),
        serverReferenceId: rec.referenceId,
        answers: const {},
        result: rec.result,
        source: rec.result.source,
        pendingSync: false,
        provisionalMismatch: rec.provisionalMismatch,
        previousTier: null,
        recordedAt: rec.createdAt,
      );
    }

    return loadLocalScreenings();
  }

  Future<GlucoseLogEntry> logGlucose({
    required String? token,
    required double value,
    required String unit,
    required String context,
    String readingSource = 'meter',
    List<String> contextChips = const [],
    required DateTime loggedAt,
  }) async {
    final localId = _uuid.v4();
    if (token != null && token.isNotEmpty) {
      try {
        final serverLog = await api.createGlucoseLog(
          token,
          value: value,
          unit: unit,
          context: context,
          readingSource: readingSource,
          contextChips: contextChips,
          loggedAt: loggedAt,
        );
        await db.upsertGlucoseLog(
          StoredGlucoseLogRow(
            localId: localId,
            serverId: serverLog.id,
            valueMgdl: serverLog.valueMgdl,
            originalValue: serverLog.originalValue,
            originalUnit: serverLog.originalUnit,
            context: serverLog.context,
            flagged: serverLog.flagged,
            pendingSync: false,
            loggedAt: serverLog.loggedAt,
          ),
        );
        return GlucoseLogEntry(
          id: serverLog.id,
          localId: localId,
          valueMgdl: serverLog.valueMgdl,
          originalValue: serverLog.originalValue,
          originalUnit: serverLog.originalUnit,
          context: serverLog.context,
          loggedAt: serverLog.loggedAt,
          flagged: serverLog.flagged,
          pendingSync: false,
        );
      } on DreamaApiException catch (e) {
        if (!e.isNetworkError) rethrow;
      }
    }

    // Offline glucose log: derive alert flag strictly via domain rules (no hardcoded thresholds)
    final cachedRules = await rulesCache.loadLocal();
    final unitType = GlucoseUnit.parseUnit(unit) ?? GlucoseUnitType.mgdl;
    final mgdl = GlucoseUnit.toMgdl(value, unitType);
    final alert = cachedRules.engine.checkGlucoseAlert(value, unitType);
    final flagged = switch (alert?.alertType) {
      'hypoglycemia' => 'low',
      'severe_hyperglycemia' => 'very_high',
      _ => (context == 'fasting' && mgdl > cachedRules.ruleSet.diagnosticFastingMgdl) ? 'high' : 'normal',
    };

    await db.upsertGlucoseLog(
      StoredGlucoseLogRow(
        localId: localId,
        serverId: null,
        valueMgdl: mgdl.toDouble(),
        originalValue: value,
        originalUnit: unit,
        context: context,
        flagged: flagged,
        pendingSync: true,
        loggedAt: loggedAt,
      ),
    );

    return GlucoseLogEntry(
      id: 0,
      localId: localId,
      valueMgdl: mgdl.toDouble(),
      originalValue: value,
      originalUnit: unit,
      context: context,
      loggedAt: loggedAt,
      flagged: flagged,
      pendingSync: true,
    );
  }

  Future<List<GlucoseLogEntry>> loadLocalGlucoseLogs() async {
    final rows = await db.listGlucoseLogs();
    return rows
        .map(
          (r) => GlucoseLogEntry(
            id: r.serverId ?? 0,
            localId: r.localId,
            valueMgdl: r.valueMgdl,
            originalValue: r.originalValue,
            originalUnit: r.originalUnit,
            context: r.context,
            loggedAt: r.loggedAt,
            flagged: r.flagged,
            pendingSync: r.pendingSync,
          ),
        )
        .toList();
  }

  Future<List<GlucoseLogEntry>> refreshGlucoseLogsFromServer(String token) async {
    final remote = await api.listGlucoseLogs(token);
    final existing = await db.listGlucoseLogs();
    final existingIds = existing.map((e) => e.serverId).whereType<int>().toSet();

    for (final entry in remote) {
      if (existingIds.contains(entry.id)) continue;
      await db.upsertGlucoseLog(
        StoredGlucoseLogRow(
          localId: 'srv-${entry.id}',
          serverId: entry.id,
          valueMgdl: entry.valueMgdl,
          originalValue: entry.originalValue,
          originalUnit: entry.originalUnit,
          context: entry.context,
          flagged: entry.flagged,
          pendingSync: false,
          loggedAt: entry.loggedAt,
        ),
      );
    }

    return loadLocalGlucoseLogs();
  }

  Future<void> dismissMismatch(String clientUuid) => db.dismissScreeningMismatch(clientUuid);

  Future<void> _persistScreening({
    required String clientUuid,
    required String? serverReferenceId,
    required Map<String, dynamic> answers,
    required ScreeningResult result,
    required String source,
    required bool pendingSync,
    required bool provisionalMismatch,
    required String? previousTier,
    required DateTime recordedAt,
  }) async {
    final answersCipher = await crypto.encryptJson(answers);
    final resultCipher = await crypto.encryptJson(result.toApiJson());
    await db.upsertScreening(
      StoredScreeningRow(
        clientUuid: clientUuid,
        serverReferenceId: serverReferenceId,
        answersCiphertext: answersCipher,
        resultCiphertext: resultCipher,
        source: source,
        pendingSync: pendingSync,
        provisionalMismatch: provisionalMismatch,
        previousTier: previousTier,
        mismatchDismissed: false,
        engineVersion: result.engineVersion,
        recordedAt: recordedAt,
      ),
    );
  }
}
