import 'dart:convert';
import 'package:flutter/services.dart';
import '../../domain/drid/rule_set.dart';
import '../../domain/drid/scoring_engine.dart';
import '../local/dreama_database.dart';
import '../remote/dreama_api_client.dart';

class CachedRulesState {
  const CachedRulesState({
    required this.ruleSet,
    required this.fetchedAt,
    required this.isStale,
    required this.fromBundleFallback,
  });

  final RuleSet ruleSet;
  final DateTime? fetchedAt;
  final bool isStale;
  final bool fromBundleFallback;

  ScoringEngine get engine => ScoringEngine(ruleSet);
}

/// Manages fetching /v1/rules/current into Drift SQLite, serving cached rules offline,
/// and flagging when cached rules exceed the clinician-approved age limit.
class RulesCacheRepository {
  RulesCacheRepository({
    required this.db,
    required this.api,
    this.maxCacheAgeDays = 30,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final DreamaDatabase db;
  final DreamaApi api;
  final int maxCacheAgeDays;
  final DateTime Function() _clock;

  static Map<String, dynamic>? _bundledJsonCache;

  /// Attempts to refresh from GET /v1/rules/current and persist in Drift.
  /// Always falls back cleanly to cached Drift rules or bundled drid-2.0.0.json.
  Future<CachedRulesState> refreshOrLoad() async {
    try {
      final remote = await api.getCurrentRules();
      if (remote.containsKey('version') && remote.containsKey('weights')) {
        final now = _clock().toUtc();
        await db.upsertCachedRules(
          version: remote['version'] as String,
          rulesJson: jsonEncode(remote),
          fetchedAt: now,
        );
        return CachedRulesState(
          ruleSet: RuleSet.fromJson(remote),
          fetchedAt: now,
          isStale: false,
          fromBundleFallback: false,
        );
      }
    } catch (_) {
      // Offline or unreachable — fall back to local cache.
    }
    return loadLocal();
  }

  Future<CachedRulesState> loadLocal() async {
    final cached = await db.getLatestCachedRules();
    if (cached != null) {
      final map = jsonDecode(cached.rulesJson) as Map<String, dynamic>;
      final ageDays = _clock().toUtc().difference(cached.fetchedAt.toUtc()).inDays;
      return CachedRulesState(
        ruleSet: RuleSet.fromJson(map),
        fetchedAt: cached.fetchedAt,
        isStale: ageDays > maxCacheAgeDays,
        fromBundleFallback: false,
      );
    }

    final bundled = await _loadBundledJson();
    return CachedRulesState(
      ruleSet: RuleSet.fromJson(bundled),
      fetchedAt: null,
      isStale: false,
      fromBundleFallback: true,
    );
  }

  Future<Map<String, dynamic>> _loadBundledJson() async {
    if (_bundledJsonCache != null) return _bundledJsonCache!;
    final raw = await rootBundle.loadString('assets/rules/drid-2.0.0.json');
    _bundledJsonCache = jsonDecode(raw) as Map<String, dynamic>;
    return _bundledJsonCache!;
  }
}
