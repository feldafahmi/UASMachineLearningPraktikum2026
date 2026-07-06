import 'dart:typed_data';

import '../models/driver_input.dart';
import 'preprocessing_contract.dart';

/// Turns raw [DriverInput] into the exact 56-length float vector the model was
/// trained on. This MUST mirror `src/train_eval.py` step-for-step, otherwise
/// predictions are silently wrong. Pure Dart (no Flutter) so it is unit-tested
/// against Python-generated golden fixtures.
///
/// Order of operations (identical to the Python pipeline):
///   1. Cleaning     — `Car.age` negatives clipped to 0.
///   2. Assemble     — walk `feature_order`; numeric vs one-hot decided by the
///                     contract's `numeric_features` set.
///   3. Scale        — numeric features only: `(x - mean) / scale`.
///   4. One-hot      — column `Col_Value` → 1.0 if input[Col] == Value, else 0.0
///                     (NEVER scaled).
class Preprocessor {
  final PreprocessingContract contract;

  const Preprocessor(this.contract);

  /// Builds the model input as a `[1, 56]` float32 tensor buffer.
  Float32List buildVector(DriverInput input) {
    final order = contract.featureOrder;
    final vec = Float32List(order.length);

    for (var i = 0; i < order.length; i++) {
      final feature = order[i];
      if (contract.numericFeatures.contains(feature)) {
        vec[i] = _scaledNumeric(feature, input);
      } else {
        vec[i] = _oneHot(feature, input);
      }
    }
    return vec;
  }

  double _scaledNumeric(String feature, DriverInput input) {
    var x = input.numeric[feature] ?? contract.scalerMean[feature] ?? 0.0;

    // Cleaning rule from the pipeline: car age cannot be negative.
    if (feature == 'Car.age' && x < 0) x = 0.0;

    final mean = contract.scalerMean[feature]!;
    final scale = contract.scalerScale[feature]!;
    return (x - mean) / scale;
  }

  /// One-hot column names look like `Region_Urban` / `Car.use_Commercial`:
  /// everything before the first `_` is the source column, the rest is the value.
  double _oneHot(String column, DriverInput input) {
    final sep = column.indexOf('_');
    final sourceCol = column.substring(0, sep);
    final value = column.substring(sep + 1);
    return input.categorical[sourceCol] == value ? 1.0 : 0.0;
  }
}
