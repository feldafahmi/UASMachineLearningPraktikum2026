/// Deployment contract parsed from `preprocessing.json`.
///
/// This is the single source of truth that couples the Flutter app to the model
/// trained in Python. It is intentionally free of any Flutter imports so it can
/// be unit-tested on the plain Dart VM.
class PreprocessingContract {
  /// Exact order of the 56 features the model expects.
  final List<String> featureOrder;

  /// The 46 features that are StandardScaler-normalised. One-hot columns are NOT.
  final Set<String> numericFeatures;

  /// The 10 one-hot column names, e.g. `Region_Urban`.
  final List<String> categoricalOnehot;

  /// StandardScaler parameters (per numeric feature): `(x - mean) / scale`.
  final Map<String, double> scalerMean;
  final Map<String, double> scalerScale;

  /// Allowed raw values per categorical column (drives the form dropdowns).
  final Map<String, List<String>> categoricalValues;

  /// The winning model key (e.g. `MLP`).
  final String bestModel;

  /// F1-optimal decision thresholds chosen on the validation set, per model.
  final Map<String, double> thresholds;

  const PreprocessingContract({
    required this.featureOrder,
    required this.numericFeatures,
    required this.categoricalOnehot,
    required this.scalerMean,
    required this.scalerScale,
    required this.categoricalValues,
    required this.bestModel,
    required this.thresholds,
  });

  /// Decision threshold for the deployed (best) model.
  double get threshold => thresholds[bestModel]!;

  /// The four raw categorical column names, e.g. `Insured.sex`, `Region`.
  List<String> get categoricalColumns => categoricalValues.keys.toList();

  factory PreprocessingContract.fromJson(Map<String, dynamic> json) {
    Map<String, double> toDoubleMap(dynamic m) => (m as Map<String, dynamic>)
        .map((k, v) => MapEntry(k, (v as num).toDouble()));

    return PreprocessingContract(
      featureOrder: List<String>.from(json['feature_order'] as List),
      numericFeatures:
          Set<String>.from(json['numeric_features'] as List),
      categoricalOnehot:
          List<String>.from(json['categorical_onehot'] as List),
      scalerMean: toDoubleMap(json['scaler_mean']),
      scalerScale: toDoubleMap(json['scaler_scale']),
      categoricalValues: (json['categorical_values'] as Map<String, dynamic>)
          .map((k, v) => MapEntry(k, List<String>.from(v as List))),
      bestModel: json['best_model'] as String,
      thresholds: toDoubleMap(json['thresholds']),
    );
  }
}
