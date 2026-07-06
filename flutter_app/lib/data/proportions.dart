// Groups of features that are shares of a whole and must sum to 1, plus the
// pure math to enforce that. Manual edits can violate the constraint, which
// puts the model out of distribution; normalising restores a valid input.
// Pure Dart (no Flutter) so it is unit-tested directly.

/// A set of proportion features whose values should total 1.
class ProportionGroup {
  final String label;
  final List<String> keys;
  const ProportionGroup(this.label, this.keys);
}

/// Only true simplex groups. Session-length / rush-hour proportions are
/// independent (not mutually exclusive) and are intentionally excluded.
const proportionGroups = <ProportionGroup>[
  ProportionGroup('pola harian', [
    'Pct.drive.mon', 'Pct.drive.tue', 'Pct.drive.wed', 'Pct.drive.thr',
    'Pct.drive.fri', 'Pct.drive.sat', 'Pct.drive.sun',
  ]),
  ProportionGroup('hari kerja/akhir pekan', [
    'Pct.drive.wkday', 'Pct.drive.wkend',
  ]),
];

/// True when [values] need normalising: any negative entry, or the (clamped)
/// sum differs from 1 by more than [tol]. Returns false for an all-zero group
/// (nothing sensible to normalise to).
bool needsNormalization(List<double> values, {double tol = 1e-6}) {
  var sum = 0.0;
  var hasNegative = false;
  for (final v in values) {
    if (v < 0) hasNegative = true;
    if (v > 0) sum += v;
  }
  if (sum <= 0) return false;
  return hasNegative || (sum - 1.0).abs() > tol;
}

/// Clamps negatives to 0 and rescales so the group sums to 1. Returns null if
/// the group sums to <= 0 (cannot be normalised).
List<double>? normalizeProportions(List<double> values) {
  final clamped = [for (final v in values) v < 0 ? 0.0 : v];
  final sum = clamped.fold(0.0, (a, b) => a + b);
  if (sum <= 0) return null;
  return [for (final v in clamped) v / sum];
}
