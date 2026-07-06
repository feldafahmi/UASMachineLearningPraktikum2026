import '../ml/preprocessing_contract.dart';

/// Raw, human-facing input a form collects — the values a user actually types
/// or selects, BEFORE any cleaning / one-hot encoding / scaling.
class DriverInput {
  /// Keyed by numeric feature name (e.g. `Total.miles.driven`) → raw value.
  final Map<String, double> numeric;

  /// Keyed by categorical column (e.g. `Region`) → raw string (e.g. `Urban`).
  final Map<String, String> categorical;

  const DriverInput({required this.numeric, required this.categorical});

  /// A ready-to-edit input pre-filled with training means (numeric) and the
  /// first allowed value (categorical). Practical default for a 46-field form.
  factory DriverInput.defaults(PreprocessingContract c) {
    return DriverInput(
      numeric: {for (final f in c.numericFeatures) f: c.scalerMean[f] ?? 0.0},
      categorical: {
        for (final col in c.categoricalColumns) col: c.categoricalValues[col]!.first,
      },
    );
  }

  DriverInput copyWith({
    Map<String, double>? numeric,
    Map<String, String>? categorical,
  }) {
    return DriverInput(
      numeric: numeric ?? this.numeric,
      categorical: categorical ?? this.categorical,
    );
  }
}
