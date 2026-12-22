import 'dart:convert';
import 'dreama_crypto.dart';

enum CheckupUnit { days, weeks, months }

enum CheckupPreset { daily, weekly, monthly, custom }

/// Persistent user checkup schedule supporting Daily, Weekly, Monthly, or
/// Custom (1..30 Days / Weeks / Months) with reminder time and next due timestamp.
class CheckupSchedule {
  const CheckupSchedule({
    this.enabled = false,
    this.preset = CheckupPreset.weekly,
    this.intervalValue = 1,
    this.intervalUnit = CheckupUnit.weeks,
    this.hour = 8,
    this.minute = 0,
    this.nextDueAt,
    this.lastCompletedAt,
  });

  final bool enabled;
  final CheckupPreset preset;
  final int intervalValue; // 1..30
  final CheckupUnit intervalUnit;
  final int hour; // 0..23
  final int minute; // 0..59
  final DateTime? nextDueAt;
  final DateTime? lastCompletedAt;

  static int clampInterval(int v) => v.clamp(1, 30);

  static CheckupSchedule fromPreset(
    CheckupPreset preset, {
    int customValue = 2,
    CheckupUnit customUnit = CheckupUnit.weeks,
    int hour = 8,
    int minute = 0,
    bool enabled = true,
    DateTime? now,
  }) {
    final (val, unit) = switch (preset) {
      CheckupPreset.daily => (1, CheckupUnit.days),
      CheckupPreset.weekly => (1, CheckupUnit.weeks),
      CheckupPreset.monthly => (1, CheckupUnit.months),
      CheckupPreset.custom => (clampInterval(customValue), customUnit),
    };
    final draft = CheckupSchedule(
      enabled: enabled,
      preset: preset,
      intervalValue: val,
      intervalUnit: unit,
      hour: hour.clamp(0, 23),
      minute: minute.clamp(0, 59),
    );
    final base = now ?? DateTime.now();
    return draft.copyWith(nextDueAt: enabled ? draft.computeNextDue(base) : null);
  }

  /// Computes the next scheduled checkup timestamp after [from] (in local wall time).
  DateTime computeNextDue(DateTime from) {
    final local = from.toLocal();
    final safeVal = clampInterval(intervalValue);
    switch (intervalUnit) {
      case CheckupUnit.days:
        return DateTime(local.year, local.month, local.day + safeVal, hour, minute);
      case CheckupUnit.weeks:
        return DateTime(local.year, local.month, local.day + (safeVal * 7), hour, minute);
      case CheckupUnit.months:
        final totalMonths = (local.year * 12 + (local.month - 1)) + safeVal;
        final targetYear = totalMonths ~/ 12;
        final targetMonth = (totalMonths % 12) + 1;
        final lastDayOfMonth = DateTime(targetYear, targetMonth + 1, 0).day;
        final targetDay = local.day > lastDayOfMonth ? lastDayOfMonth : local.day;
        return DateTime(targetYear, targetMonth, targetDay, hour, minute);
    }
  }

  bool isDue(DateTime now) => enabled && nextDueAt != null && !now.isBefore(nextDueAt!);

  String formattedTime() =>
      '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';

  CheckupSchedule copyWith({
    bool? enabled,
    CheckupPreset? preset,
    int? intervalValue,
    CheckupUnit? intervalUnit,
    int? hour,
    int? minute,
    DateTime? nextDueAt,
    bool clearNextDueAt = false,
    DateTime? lastCompletedAt,
  }) =>
      CheckupSchedule(
        enabled: enabled ?? this.enabled,
        preset: preset ?? this.preset,
        intervalValue: intervalValue != null ? clampInterval(intervalValue) : this.intervalValue,
        intervalUnit: intervalUnit ?? this.intervalUnit,
        hour: hour ?? this.hour,
        minute: minute ?? this.minute,
        nextDueAt: clearNextDueAt ? null : (nextDueAt ?? this.nextDueAt),
        lastCompletedAt: lastCompletedAt ?? this.lastCompletedAt,
      );

  Map<String, dynamic> toJson() => {
        'enabled': enabled,
        'preset': preset.name,
        'interval_value': clampInterval(intervalValue),
        'interval_unit': intervalUnit.name,
        'hour': hour,
        'minute': minute,
        'next_due_at': nextDueAt?.toUtc().toIso8601String(),
        'last_completed_at': lastCompletedAt?.toUtc().toIso8601String(),
      };

  factory CheckupSchedule.fromJson(Map<String, dynamic> json) {
    final presetStr = (json['preset'] as String?) ?? 'weekly';
    final unitStr = (json['interval_unit'] as String?) ?? 'weeks';
    return CheckupSchedule(
      enabled: json['enabled'] == true,
      preset: CheckupPreset.values.firstWhere(
        (e) => e.name == presetStr,
        orElse: () => CheckupPreset.custom,
      ),
      intervalValue: clampInterval((json['interval_value'] as num?)?.toInt() ?? 1),
      intervalUnit: CheckupUnit.values.firstWhere(
        (e) => e.name == unitStr,
        orElse: () => CheckupUnit.weeks,
      ),
      hour: ((json['hour'] as num?)?.toInt() ?? 8).clamp(0, 23),
      minute: ((json['minute'] as num?)?.toInt() ?? 0).clamp(0, 59),
      nextDueAt: json['next_due_at'] is String ? DateTime.tryParse(json['next_due_at'] as String)?.toLocal() : null,
      lastCompletedAt:
          json['last_completed_at'] is String ? DateTime.tryParse(json['last_completed_at'] as String)?.toLocal() : null,
    );
  }
}

class CheckupScheduleStore {
  CheckupScheduleStore(this._store);

  static const _storageKey = 'dreama_checkup_schedule_v1';
  final DreamaKeyStore _store;

  Future<CheckupSchedule> load() async {
    try {
      final raw = await _store.read(_storageKey);
      if (raw == null || raw.isEmpty) return const CheckupSchedule();
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return CheckupSchedule.fromJson(decoded);
      }
    } catch (_) {}
    return const CheckupSchedule();
  }

  Future<void> save(CheckupSchedule schedule) async {
    await _store.write(_storageKey, jsonEncode(schedule.toJson()));
  }

  Future<void> clear() async {
    await _store.delete(_storageKey);
  }
}
