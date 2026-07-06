import 'dart:convert';
import 'dart:io';

import 'package:driver_risk_app/ml/preprocessing_contract.dart';
import 'package:driver_risk_app/ml/preprocessor.dart';
import 'package:driver_risk_app/models/driver_input.dart';
import 'package:flutter_test/flutter_test.dart';

/// Guarantees the Dart preprocessing is faithful to the Python pipeline for
/// EVERY deployed variant (full + fast). Fixtures are generated in Python: each
/// holds raw inputs and the exact scaled vector Python fed to the model. If this
/// passes, on-device predictions match the offline evaluation.
void main() {
  final manifest = jsonDecode(File('assets/model/modes.json').readAsStringSync())
      as Map<String, dynamic>;
  final modes = (manifest['modes'] as List).cast<Map<String, dynamic>>();

  for (final mode in modes) {
    final id = mode['id'] as String;
    final contract = PreprocessingContract.fromJson(
      jsonDecode(File(_asset(mode['contract'])).readAsStringSync())
          as Map<String, dynamic>,
    );
    final golden = jsonDecode(File(_asset(mode['fixtures'])).readAsStringSync())
        as Map<String, dynamic>;
    final preprocessor = Preprocessor(contract);

    group('mode "$id"', () {
      test('contract shape matches manifest', () {
        expect(contract.featureOrder.length, mode['n_features']);
        expect(
          contract.numericFeatures.length + contract.categoricalOnehot.length,
          contract.featureOrder.length,
        );
      });

      test('Car.age negative is clipped to 0 before scaling', () {
        if (!contract.numericFeatures.contains('Car.age')) return;
        final defaults = DriverInput.defaults(contract);
        final clipped = preprocessor.buildVector(
          defaults.copyWith(numeric: {...defaults.numeric, 'Car.age': -5}),
        );
        final atZero = preprocessor.buildVector(
          defaults.copyWith(numeric: {...defaults.numeric, 'Car.age': 0}),
        );
        final idx = contract.featureOrder.indexOf('Car.age');
        expect(clipped[idx], closeTo(atZero[idx], 1e-9));
      });

      final fixtures = (golden['fixtures'] as List).cast<Map<String, dynamic>>();
      for (final fx in fixtures) {
        test('preprocessor matches Python for row ${fx['row_index']}', () {
          final rawNum = (fx['inputs']['numeric'] as Map<String, dynamic>)
              .map((k, v) => MapEntry(k, (v as num).toDouble()));
          final rawCat = (fx['inputs']['categorical'] as Map<String, dynamic>)
              .map((k, v) => MapEntry(k, v as String));
          final expected = (fx['expected_vector'] as List)
              .map((v) => (v as num).toDouble())
              .toList();

          final vec = preprocessor
              .buildVector(DriverInput(numeric: rawNum, categorical: rawCat));

          expect(vec.length, expected.length);
          for (var i = 0; i < expected.length; i++) {
            expect(vec[i], closeTo(expected[i], 1e-4),
                reason: 'mismatch at "${contract.featureOrder[i]}"');
          }
        });
      }
    });
  }
}

/// Maps an `assets/...` manifest path to the on-disk test path.
String _asset(dynamic p) => (p as String);
