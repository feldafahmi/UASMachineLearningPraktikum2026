/// Outcome of a single inference: raw probability plus the thresholded label.
class RiskResult {
  /// Model sigmoid output in [0, 1].
  final double probability;

  /// The decision threshold applied (F1-optimal, from the contract).
  final double threshold;

  const RiskResult({required this.probability, required this.threshold});

  /// True when probability meets/exceeds the deployed threshold.
  bool get isRisky => probability >= threshold;

  String get label => isRisky ? 'Berisiko' : 'Tidak Berisiko';

  /// Probability as a percentage string, e.g. `87.1%`.
  String get percentText => '${(probability * 100).toStringAsFixed(1)}%';
}
