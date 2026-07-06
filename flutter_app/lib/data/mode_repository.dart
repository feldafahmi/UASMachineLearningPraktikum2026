import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

import '../ml/risk_classifier.dart';
import '../models/app_mode.dart';

/// Loads the deployment variants declared in `modes.json`. Each entry names a
/// model + contract pair plus its user-facing framing (label, F1, feature
/// count). Adding a mode is a manifest edit — no Dart change.
class ModeRepository {
  static const _manifest = 'assets/model/modes.json';

  static Future<List<AppMode>> load() async {
    final json =
        jsonDecode(await rootBundle.loadString(_manifest)) as Map<String, dynamic>;
    final entries = (json['modes'] as List).cast<Map<String, dynamic>>();

    final modes = <AppMode>[];
    for (final e in entries) {
      final classifier = await RiskClassifier.loadFrom(
        modelAsset: e['model'] as String,
        contractAsset: e['contract'] as String,
      );
      modes.add(AppMode(
        id: e['id'] as String,
        label: e['label'] as String,
        description: e['desc'] as String,
        f1: (e['f1'] as num).toDouble(),
        nFeatures: (e['n_features'] as num).toInt(),
        classifier: classifier,
      ));
    }
    return modes;
  }
}
