import 'dart:convert';
import 'dart:io';

import 'package:driver_risk_app/ml/preprocessing_contract.dart';
import 'package:driver_risk_app/ui/feature_meta.dart';
import 'package:flutter_test/flutter_test.dart';

/// Guards the form against a regression where the input set was derived from
/// `feature_order` (one-hot names) instead of the human inputs
/// (numericFeatures ∪ categoricalColumns). If that happens, the categorical
/// dropdowns silently disappear from the form. Here we assert that, for every
/// deployed contract, every human input is placed in exactly one section with a
/// known (non-fallback) label.
void main() {
  final manifest = jsonDecode(File('assets/model/modes.json').readAsStringSync())
      as Map<String, dynamic>;
  final modes = (manifest['modes'] as List).cast<Map<String, dynamic>>();

  for (final mode in modes) {
    final id = mode['id'] as String;
    final contract = PreprocessingContract.fromJson(
      jsonDecode(File(mode['contract'] as String).readAsStringSync())
          as Map<String, dynamic>,
    );

    test('mode "$id": every input appears in exactly one section', () {
      final inputs = {
        ...contract.numericFeatures,
        ...contract.categoricalColumns,
      };
      final sections = groupFeatures(inputs);
      final placed = [for (final s in sections) ...s.keys];

      // No duplicates, and the set of placed keys equals the input set.
      expect(placed.toSet().length, placed.length, reason: 'duplicate field');
      expect(placed.toSet(), inputs);
    });

    test('mode "$id": categorical dropdowns are present in the form', () {
      final inputs = {
        ...contract.numericFeatures,
        ...contract.categoricalColumns,
      };
      final placed = {for (final s in groupFeatures(inputs)) ...s.keys};
      for (final col in contract.categoricalColumns) {
        expect(placed.contains(col), isTrue,
            reason: 'categorical "$col" missing from form');
      }
    });

    test('mode "$id": every input has a friendly (non-fallback) label', () {
      final inputs = {
        ...contract.numericFeatures,
        ...contract.categoricalColumns,
      };
      for (final key in inputs) {
        expect(featureLabel(key), isNot(equals(key)),
            reason: 'no friendly label for "$key"');
      }
    });
  }
}
