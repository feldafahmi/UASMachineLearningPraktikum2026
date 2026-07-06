import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:tflite_flutter/tflite_flutter.dart';

import '../models/driver_input.dart';
import '../models/risk_result.dart';
import 'preprocessing_contract.dart';
import 'preprocessor.dart';

/// Owns the model lifecycle: loads the contract + TFLite interpreter once,
/// reuses them for every prediction, and disposes the interpreter at the end.
///
/// Assets are loaded from the bundle so retraining only requires swapping the
/// `.tflite` + contract JSON — no Dart changes. [loadFrom] supports multiple
/// deployed variants (e.g. a full and a lean model).
class RiskClassifier {
  final Interpreter _interpreter;
  final PreprocessingContract contract;
  final Preprocessor _preprocessor;

  RiskClassifier._(this._interpreter, this.contract)
      : _preprocessor = Preprocessor(contract);

  /// Loads the default (full) model.
  static Future<RiskClassifier> load() => loadFrom(
        modelAsset: 'assets/model/MLP.tflite',
        contractAsset: 'assets/model/preprocessing.json',
      );

  /// Loads a specific model + contract pair. Call once per variant, then reuse.
  static Future<RiskClassifier> loadFrom({
    required String modelAsset,
    required String contractAsset,
  }) async {
    final contractJson = await rootBundle.loadString(contractAsset);
    final contract = PreprocessingContract.fromJson(
      jsonDecode(contractJson) as Map<String, dynamic>,
    );

    final options = InterpreterOptions()..threads = 2;
    final interpreter =
        await Interpreter.fromAsset(modelAsset, options: options);
    interpreter.allocateTensors();

    return RiskClassifier._(interpreter, contract);
  }

  /// Runs preprocessing + inference for a single driver. Cheap (one 56-wide row).
  RiskResult predict(DriverInput input) {
    final features = _preprocessor.buildVector(input);

    // Model I/O: input [1, 56] float32, output [1, 1] sigmoid.
    final inputTensor = features.reshape([1, contract.featureOrder.length]);
    final outputTensor = List.filled(1, List.filled(1, 0.0));

    _interpreter.run(inputTensor, outputTensor);

    final prob = (outputTensor[0][0] as num).toDouble();
    return RiskResult(probability: prob, threshold: contract.threshold);
  }

  void dispose() => _interpreter.close();
}
