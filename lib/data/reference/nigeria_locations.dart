import 'dart:convert';
import 'package:flutter/services.dart';

class NigeriaStateEntry {
  const NigeriaStateEntry({
    required this.code,
    required this.name,
    required this.lgas,
  });

  final String code;
  final String name;
  final List<String> lgas;

  factory NigeriaStateEntry.fromJson(Map<String, dynamic> json) => NigeriaStateEntry(
        code: json['code'] as String,
        name: json['name'] as String,
        lgas: ((json['lgas'] as List?) ?? const []).map((e) => e.toString()).toList(),
      );
}

class NigeriaLocationsRepository {
  static List<NigeriaStateEntry>? _cache;

  static Future<List<NigeriaStateEntry>> load() async {
    if (_cache != null) return _cache!;
    final raw = await rootBundle.loadString('assets/data/nigeria_states_lgas.json');
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    final states = ((decoded['states'] as List?) ?? const [])
        .map((e) => NigeriaStateEntry.fromJson(e as Map<String, dynamic>))
        .toList();
    _cache = states;
    return states;
  }
}
