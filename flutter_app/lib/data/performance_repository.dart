import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

import '../models/performance.dart';

/// Loads the bundled ML results for the Model tab.
class PerformanceRepository {
  static const _asset = 'assets/model/performance.json';

  static Future<Performance> load() async {
    final json = jsonDecode(await rootBundle.loadString(_asset))
        as Map<String, dynamic>;
    return Performance.fromJson(json);
  }
}
