import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

import '../models/driver_input.dart';
import '../models/driver_preset.dart';

/// Loads example drivers from the bundled fixtures (real rows from the test
/// set, each with a known model score). Picks the lowest / median / highest
/// scoring rows so the demo spans the risk range.
class PresetRepository {
  static const _asset = 'assets/model/golden_fixtures.json';

  static Future<List<DriverPreset>> load() async {
    final json = jsonDecode(await rootBundle.loadString(_asset))
        as Map<String, dynamic>;
    final fixtures = (json['fixtures'] as List).cast<Map<String, dynamic>>()
      ..sort((a, b) => (a['expected_prob'] as num)
          .compareTo(b['expected_prob'] as num));

    if (fixtures.isEmpty) return const [];

    final picks = <int, String>{
      0: 'Skor Rendah',
      fixtures.length ~/ 2: 'Skor Sedang',
      fixtures.length - 1: 'Skor Tinggi',
    };

    return picks.entries.map((e) {
      final fx = fixtures[e.key];
      return DriverPreset(
        name: 'Contoh: ${e.value}',
        input: _inputFrom(fx['inputs'] as Map<String, dynamic>),
      );
    }).toList();
  }

  static DriverInput _inputFrom(Map<String, dynamic> inputs) {
    final numeric = (inputs['numeric'] as Map<String, dynamic>)
        .map((k, v) => MapEntry(k, (v as num).toDouble()));
    final categorical = (inputs['categorical'] as Map<String, dynamic>)
        .map((k, v) => MapEntry(k, v as String));
    return DriverInput(numeric: numeric, categorical: categorical);
  }
}
