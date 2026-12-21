import 'dart:io';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

class CachedRuleRow {
  const CachedRuleRow({
    required this.version,
    required this.rulesJson,
    required this.fetchedAt,
  });

  final String version;
  final String rulesJson;
  final DateTime fetchedAt;
}

class StoredScreeningRow {
  const StoredScreeningRow({
    required this.clientUuid,
    this.serverReferenceId,
    required this.answersCiphertext,
    required this.resultCiphertext,
    required this.source,
    required this.pendingSync,
    required this.provisionalMismatch,
    this.previousTier,
    required this.mismatchDismissed,
    required this.engineVersion,
    required this.recordedAt,
  });

  final String clientUuid;
  final String? serverReferenceId;
  final String answersCiphertext;
  final String resultCiphertext;
  final String source; // 'device' | 'server'
  final bool pendingSync;
  final bool provisionalMismatch;
  final String? previousTier;
  final bool mismatchDismissed;
  final String engineVersion;
  final DateTime recordedAt;
}

class StoredGlucoseLogRow {
  const StoredGlucoseLogRow({
    required this.localId,
    this.serverId,
    required this.valueMgdl,
    required this.originalValue,
    required this.originalUnit,
    required this.context,
    required this.flagged,
    required this.pendingSync,
    required this.loggedAt,
  });

  final String localId;
  final int? serverId;
  final double valueMgdl;
  final double originalValue;
  final String originalUnit;
  final String context;
  final String flagged;
  final bool pendingSync;
  final DateTime loggedAt;
}

class StoredOgttRow {
  const StoredOgttRow({
    required this.localId,
    this.serverReferenceId,
    required this.status,
    this.eligibilityCiphertext,
    this.baselineCiphertext,
    this.drinkStartedAt,
    this.secondCiphertext,
    required this.late,
    required this.meterSourced,
    this.overallCategory,
    this.stopAlertType,
    this.abandonReason,
    required this.engineVersion,
    required this.pendingSync,
    required this.createdAt,
  });

  final String localId;
  final String? serverReferenceId;
  final String status;
  final String? eligibilityCiphertext;
  final String? baselineCiphertext;
  final DateTime? drinkStartedAt;
  final String? secondCiphertext;
  final bool late;
  final bool meterSourced;
  final String? overallCategory;
  final String? stopAlertType;
  final String? abandonReason;
  final String engineVersion;
  final bool pendingSync;
  final DateTime createdAt;
}

class DriftMismatchEventRow {
  const DriftMismatchEventRow({
    required this.id,
    required this.clientUuid,
    this.referenceId,
    required this.engineVersion,
    this.deviceKind,
    this.serverKind,
    required this.loggedAt,
  });

  final int id;
  final String clientUuid;
  final String? referenceId;
  final String engineVersion;
  final String? deviceKind;
  final String? serverKind;
  final DateTime loggedAt;
}

/// Drift-backed SQLite database storing encrypted health payloads, cached DRID rules,
/// offline sync queues, persisted OGTT timestamps, and zero-PHI mismatch telemetry.
class DreamaDatabase extends GeneratedDatabase {
  DreamaDatabase(super.executor);

  factory DreamaDatabase.openFile() {
    return DreamaDatabase(
      LazyDatabase(() async {
        final dir = await getApplicationDocumentsDirectory();
        final file = File(p.join(dir.path, 'dreama_local.sqlite'));
        return NativeDatabase.createInBackground(file);
      }),
    );
  }

  factory DreamaDatabase.inMemory() {
    return DreamaDatabase(NativeDatabase.memory());
  }

  @override
  int get schemaVersion => 1;

  @override
  Iterable<TableInfo<Table, Object?>> get allTables => const [];

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) async {
          await customStatement('''
            CREATE TABLE IF NOT EXISTS cached_rules (
              version TEXT PRIMARY KEY,
              rules_json TEXT NOT NULL,
              fetched_at TEXT NOT NULL
            );
          ''');
          await customStatement('''
            CREATE TABLE IF NOT EXISTS local_screenings (
              client_uuid TEXT PRIMARY KEY,
              server_reference_id TEXT,
              answers_ciphertext TEXT NOT NULL,
              result_ciphertext TEXT NOT NULL,
              source TEXT NOT NULL,
              pending_sync INTEGER NOT NULL DEFAULT 0,
              provisional_mismatch INTEGER NOT NULL DEFAULT 0,
              previous_tier TEXT,
              mismatch_dismissed INTEGER NOT NULL DEFAULT 0,
              engine_version TEXT NOT NULL,
              recorded_at TEXT NOT NULL
            );
          ''');
          await customStatement('''
            CREATE TABLE IF NOT EXISTS local_glucose_logs (
              local_id TEXT PRIMARY KEY,
              server_id INTEGER,
              value_mgdl REAL NOT NULL,
              original_value REAL NOT NULL,
              original_unit TEXT NOT NULL,
              context TEXT NOT NULL,
              flagged TEXT NOT NULL,
              pending_sync INTEGER NOT NULL DEFAULT 0,
              logged_at TEXT NOT NULL
            );
          ''');
          await customStatement('''
            CREATE TABLE IF NOT EXISTS local_ogtt_tests (
              local_id TEXT PRIMARY KEY,
              server_reference_id TEXT,
              status TEXT NOT NULL,
              eligibility_ciphertext TEXT,
              baseline_ciphertext TEXT,
              drink_started_at TEXT,
              second_ciphertext TEXT,
              late INTEGER NOT NULL DEFAULT 0,
              meter_sourced INTEGER NOT NULL DEFAULT 0,
              overall_category TEXT,
              stop_alert_type TEXT,
              abandon_reason TEXT,
              engine_version TEXT NOT NULL,
              pending_sync INTEGER NOT NULL DEFAULT 0,
              created_at TEXT NOT NULL
            );
          ''');
          await customStatement('''
            CREATE TABLE IF NOT EXISTS drift_mismatch_events (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              client_uuid TEXT NOT NULL,
              reference_id TEXT,
              engine_version TEXT NOT NULL,
              device_kind TEXT,
              server_kind TEXT,
              logged_at TEXT NOT NULL
            );
          ''');
        },
      );

  // ---------------- Cached Rules ----------------

  Future<void> upsertCachedRules({
    required String version,
    required String rulesJson,
    required DateTime fetchedAt,
  }) async {
    await customStatement(
      '''
      INSERT INTO cached_rules (version, rules_json, fetched_at)
      VALUES (?, ?, ?)
      ON CONFLICT(version) DO UPDATE SET
        rules_json = excluded.rules_json,
        fetched_at = excluded.fetched_at
      ''',
      [version, rulesJson, fetchedAt.toUtc().toIso8601String()],
    );
  }

  Future<CachedRuleRow?> getLatestCachedRules() async {
    final rows = await customSelect(
      'SELECT version, rules_json, fetched_at FROM cached_rules ORDER BY fetched_at DESC LIMIT 1',
    ).get();
    if (rows.isEmpty) return null;
    final r = rows.first;
    return CachedRuleRow(
      version: r.read<String>('version'),
      rulesJson: r.read<String>('rules_json'),
      fetchedAt: DateTime.parse(r.read<String>('fetched_at')),
    );
  }

  // ---------------- Screenings ----------------

  Future<void> upsertScreening(StoredScreeningRow row) async {
    await customStatement(
      '''
      INSERT INTO local_screenings (
        client_uuid, server_reference_id, answers_ciphertext, result_ciphertext,
        source, pending_sync, provisional_mismatch, previous_tier,
        mismatch_dismissed, engine_version, recorded_at
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
      ON CONFLICT(client_uuid) DO UPDATE SET
        server_reference_id = excluded.server_reference_id,
        answers_ciphertext = excluded.answers_ciphertext,
        result_ciphertext = excluded.result_ciphertext,
        source = excluded.source,
        pending_sync = excluded.pending_sync,
        provisional_mismatch = excluded.provisional_mismatch,
        previous_tier = excluded.previous_tier,
        mismatch_dismissed = excluded.mismatch_dismissed,
        engine_version = excluded.engine_version,
        recorded_at = excluded.recorded_at
      ''',
      [
        row.clientUuid,
        row.serverReferenceId,
        row.answersCiphertext,
        row.resultCiphertext,
        row.source,
        row.pendingSync ? 1 : 0,
        row.provisionalMismatch ? 1 : 0,
        row.previousTier,
        row.mismatchDismissed ? 1 : 0,
        row.engineVersion,
        row.recordedAt.toUtc().toIso8601String(),
      ],
    );
  }

  Future<List<StoredScreeningRow>> listScreenings() async {
    final rows = await customSelect(
      'SELECT * FROM local_screenings ORDER BY recorded_at DESC',
    ).get();
    return rows.map(_mapScreeningRow).toList();
  }

  Future<List<StoredScreeningRow>> listPendingScreenings() async {
    final rows = await customSelect(
      'SELECT * FROM local_screenings WHERE pending_sync = 1 ORDER BY recorded_at ASC',
    ).get();
    return rows.map(_mapScreeningRow).toList();
  }

  Future<void> dismissScreeningMismatch(String clientUuid) async {
    await customStatement(
      'UPDATE local_screenings SET mismatch_dismissed = 1 WHERE client_uuid = ?',
      [clientUuid],
    );
  }

  StoredScreeningRow _mapScreeningRow(QueryRow r) => StoredScreeningRow(
        clientUuid: r.read<String>('client_uuid'),
        serverReferenceId: r.readNullable<String>('server_reference_id'),
        answersCiphertext: r.read<String>('answers_ciphertext'),
        resultCiphertext: r.read<String>('result_ciphertext'),
        source: r.read<String>('source'),
        pendingSync: r.read<int>('pending_sync') == 1,
        provisionalMismatch: r.read<int>('provisional_mismatch') == 1,
        previousTier: r.readNullable<String>('previous_tier'),
        mismatchDismissed: r.read<int>('mismatch_dismissed') == 1,
        engineVersion: r.read<String>('engine_version'),
        recordedAt: DateTime.parse(r.read<String>('recorded_at')),
      );

  // ---------------- Zero-PHI Drift Mismatch Telemetry ----------------

  Future<void> insertMismatchEvent({
    required String clientUuid,
    String? referenceId,
    required String engineVersion,
    String? deviceKind,
    String? serverKind,
    required DateTime loggedAt,
  }) async {
    await customStatement(
      '''
      INSERT INTO drift_mismatch_events (
        client_uuid, reference_id, engine_version, device_kind, server_kind, logged_at
      ) VALUES (?, ?, ?, ?, ?, ?)
      ''',
      [
        clientUuid,
        referenceId,
        engineVersion,
        deviceKind,
        serverKind,
        loggedAt.toUtc().toIso8601String(),
      ],
    );
  }

  Future<List<DriftMismatchEventRow>> listMismatchEvents() async {
    final rows = await customSelect(
      'SELECT * FROM drift_mismatch_events ORDER BY id DESC',
    ).get();
    return rows
        .map(
          (r) => DriftMismatchEventRow(
            id: r.read<int>('id'),
            clientUuid: r.read<String>('client_uuid'),
            referenceId: r.readNullable<String>('reference_id'),
            engineVersion: r.read<String>('engine_version'),
            deviceKind: r.readNullable<String>('device_kind'),
            serverKind: r.readNullable<String>('server_kind'),
            loggedAt: DateTime.parse(r.read<String>('logged_at')),
          ),
        )
        .toList();
  }

  // ---------------- Glucose Logs ----------------

  Future<void> upsertGlucoseLog(StoredGlucoseLogRow row) async {
    await customStatement(
      '''
      INSERT INTO local_glucose_logs (
        local_id, server_id, value_mgdl, original_value, original_unit,
        context, flagged, pending_sync, logged_at
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
      ON CONFLICT(local_id) DO UPDATE SET
        server_id = excluded.server_id,
        value_mgdl = excluded.value_mgdl,
        original_value = excluded.original_value,
        original_unit = excluded.original_unit,
        context = excluded.context,
        flagged = excluded.flagged,
        pending_sync = excluded.pending_sync,
        logged_at = excluded.logged_at
      ''',
      [
        row.localId,
        row.serverId,
        row.valueMgdl,
        row.originalValue,
        row.originalUnit,
        row.context,
        row.flagged,
        row.pendingSync ? 1 : 0,
        row.loggedAt.toUtc().toIso8601String(),
      ],
    );
  }

  Future<List<StoredGlucoseLogRow>> listGlucoseLogs() async {
    final rows = await customSelect(
      'SELECT * FROM local_glucose_logs ORDER BY logged_at DESC',
    ).get();
    return rows.map(_mapGlucoseLogRow).toList();
  }

  Future<List<StoredGlucoseLogRow>> listPendingGlucoseLogs() async {
    final rows = await customSelect(
      'SELECT * FROM local_glucose_logs WHERE pending_sync = 1 ORDER BY logged_at ASC',
    ).get();
    return rows.map(_mapGlucoseLogRow).toList();
  }

  StoredGlucoseLogRow _mapGlucoseLogRow(QueryRow r) => StoredGlucoseLogRow(
        localId: r.read<String>('local_id'),
        serverId: r.readNullable<int>('server_id'),
        valueMgdl: r.read<double>('value_mgdl'),
        originalValue: r.read<double>('original_value'),
        originalUnit: r.read<String>('original_unit'),
        context: r.read<String>('context'),
        flagged: r.read<String>('flagged'),
        pendingSync: r.read<int>('pending_sync') == 1,
        loggedAt: DateTime.parse(r.read<String>('logged_at')),
      );

  // ---------------- OGTT Tests ----------------

  Future<void> upsertOgtt(StoredOgttRow row) async {
    await customStatement(
      '''
      INSERT INTO local_ogtt_tests (
        local_id, server_reference_id, status, eligibility_ciphertext,
        baseline_ciphertext, drink_started_at, second_ciphertext,
        late, meter_sourced, overall_category, stop_alert_type,
        abandon_reason, engine_version, pending_sync, created_at
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
      ON CONFLICT(local_id) DO UPDATE SET
        server_reference_id = excluded.server_reference_id,
        status = excluded.status,
        eligibility_ciphertext = excluded.eligibility_ciphertext,
        baseline_ciphertext = excluded.baseline_ciphertext,
        drink_started_at = excluded.drink_started_at,
        second_ciphertext = excluded.second_ciphertext,
        late = excluded.late,
        meter_sourced = excluded.meter_sourced,
        overall_category = excluded.overall_category,
        stop_alert_type = excluded.stop_alert_type,
        abandon_reason = excluded.abandon_reason,
        engine_version = excluded.engine_version,
        pending_sync = excluded.pending_sync,
        created_at = excluded.created_at
      ''',
      [
        row.localId,
        row.serverReferenceId,
        row.status,
        row.eligibilityCiphertext,
        row.baselineCiphertext,
        row.drinkStartedAt?.toUtc().toIso8601String(),
        row.secondCiphertext,
        row.late ? 1 : 0,
        row.meterSourced ? 1 : 0,
        row.overallCategory,
        row.stopAlertType,
        row.abandonReason,
        row.engineVersion,
        row.pendingSync ? 1 : 0,
        row.createdAt.toUtc().toIso8601String(),
      ],
    );
  }

  Future<StoredOgttRow?> getActiveOgtt() async {
    final rows = await customSelect(
      '''
      SELECT * FROM local_ogtt_tests
      WHERE status IN ('eligible', 'baseline_logged', 'waiting')
      ORDER BY created_at DESC LIMIT 1
      ''',
    ).get();
    if (rows.isEmpty) return null;
    return _mapOgttRow(rows.first);
  }

  Future<List<StoredOgttRow>> listOgttTests() async {
    final rows = await customSelect(
      'SELECT * FROM local_ogtt_tests ORDER BY created_at DESC',
    ).get();
    return rows.map(_mapOgttRow).toList();
  }

  StoredOgttRow _mapOgttRow(QueryRow r) {
    final startedRaw = r.readNullable<String>('drink_started_at');
    return StoredOgttRow(
      localId: r.read<String>('local_id'),
      serverReferenceId: r.readNullable<String>('server_reference_id'),
      status: r.read<String>('status'),
      eligibilityCiphertext: r.readNullable<String>('eligibility_ciphertext'),
      baselineCiphertext: r.readNullable<String>('baseline_ciphertext'),
      drinkStartedAt: startedRaw != null ? DateTime.parse(startedRaw) : null,
      secondCiphertext: r.readNullable<String>('second_ciphertext'),
      late: r.read<int>('late') == 1,
      meterSourced: r.read<int>('meter_sourced') == 1,
      overallCategory: r.readNullable<String>('overall_category'),
      stopAlertType: r.readNullable<String>('stop_alert_type'),
      abandonReason: r.readNullable<String>('abandon_reason'),
      engineVersion: r.read<String>('engine_version'),
      pendingSync: r.read<int>('pending_sync') == 1,
      createdAt: DateTime.parse(r.read<String>('created_at')),
    );
  }

  /// Clears all user health records on sign-out or NDPR account deletion (keeps cached_rules).
  Future<void> clearUserData() async {
    await customStatement('DELETE FROM local_screenings');
    await customStatement('DELETE FROM local_glucose_logs');
    await customStatement('DELETE FROM local_ogtt_tests');
    await customStatement('DELETE FROM drift_mismatch_events');
  }
}
