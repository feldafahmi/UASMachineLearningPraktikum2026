import '../ml/risk_classifier.dart';

/// A selectable deployment variant (e.g. "Lengkap" 56-feature vs "Cepat"
/// 28-feature), pairing a loaded classifier with its user-facing framing.
class AppMode {
  final String id;
  final String label;
  final String description;
  final double f1;
  final int nFeatures;
  final RiskClassifier classifier;

  const AppMode({
    required this.id,
    required this.label,
    required this.description,
    required this.f1,
    required this.nFeatures,
    required this.classifier,
  });
}
