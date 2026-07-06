import 'package:driver_risk_app/data/proportions.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('already-normalised group needs no change', () {
    expect(needsNormalization([0.75, 0.25]), isFalse);
    expect(needsNormalization([0.2, 0.2, 0.2, 0.2, 0.2]), isFalse);
  });

  test('detects a group that does not sum to 1', () {
    expect(needsNormalization([0.5, 0.5, 0.5]), isTrue);
    expect(needsNormalization([0.9, 0.9]), isTrue);
  });

  test('detects negative entries', () {
    expect(needsNormalization([-0.1, 0.6, 0.5]), isTrue);
  });

  test('all-zero group is not normalisable', () {
    expect(needsNormalization([0, 0, 0]), isFalse);
    expect(normalizeProportions([0, 0, 0]), isNull);
  });

  test('rescales to sum 1', () {
    final r = normalizeProportions([1, 1, 2])!;
    expect(r, [0.25, 0.25, 0.5]);
    expect(r.reduce((a, b) => a + b), closeTo(1.0, 1e-9));
  });

  test('clamps negatives before rescaling', () {
    final r = normalizeProportions([-1, 1, 3])!;
    expect(r, [0.0, 0.25, 0.75]);
    expect(r.reduce((a, b) => a + b), closeTo(1.0, 1e-9));
  });

  test('the two day/week groups are configured', () {
    expect(proportionGroups.length, 2);
    expect(proportionGroups[0].keys.length, 7); // days of week
    expect(proportionGroups[1].keys.length, 2); // weekday / weekend
  });
}
