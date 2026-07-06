import 'dart:convert';
import 'dart:io';

import 'package:driver_risk_app/models/performance.dart';
import 'package:driver_risk_app/ui/dataset_screen.dart';
import 'package:driver_risk_app/ui/model_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Builds the Model tab headlessly with the real bundled data — catches build
/// exceptions, missing fields, and layout overflow (which surface as test
/// failures), and asserts the key content renders.
void main() {
  final performance = Performance.fromJson(
    jsonDecode(File('assets/model/performance.json').readAsStringSync())
        as Map<String, dynamic>,
  );

  testWidgets('renders comparison, modes, features and notes', (tester) async {
    // Tall viewport so the whole ListView lays out (lazy lists skip off-screen
    // children); this way overflow in any card would surface as a failure.
    tester.view.physicalSize = const Size(1080, 3600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(MaterialApp(
      home: ModelScreen(performance: performance),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Performa Model'), findsOneWidget);
    expect(find.text('Perbandingan Metode'), findsOneWidget);
    expect(find.text('Mode Deployment'), findsOneWidget);
    expect(find.text('Fitur Paling Berpengaruh'), findsOneWidget);

    // Both models appear in the legend.
    expect(find.text('MLP'), findsWidgets);
    expect(find.text('TabNet-Inspired'), findsWidgets);

    // Top feature and both deployment modes are present.
    expect(find.text(performance.topFeatures.first.name), findsOneWidget);
    for (final m in performance.modes) {
      expect(find.text(m.label), findsOneWidget);
    }

    // No render overflow / exceptions were thrown while building.
    expect(tester.takeException(), isNull);
  });

  testWidgets('dataset tab renders source, target, split and steps',
      (tester) async {
    tester.view.physicalSize = const Size(1080, 3600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(MaterialApp(
      home: DatasetScreen(performance: performance),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Dataset'), findsOneWidget);
    expect(find.text('Sumber & Skala'), findsOneWidget);
    expect(find.text('Target & Kebocoran'), findsOneWidget);
    expect(find.text('Pembagian Data'), findsOneWidget);
    expect(find.text('Langkah Preprocessing'), findsOneWidget);
    for (final c in performance.dataset.leakageDropped) {
      expect(find.text(c), findsWidgets);
    }
    expect(tester.takeException(), isNull);
  });

  test('performance.json parsed into the expected shape', () {
    expect(performance.models.containsKey('MLP'), isTrue);
    expect(performance.models.containsKey('TabNet'), isTrue);
    expect(performance.metricKeys, isNotEmpty);
    expect(performance.topFeatures.length, greaterThanOrEqualTo(5));
    expect(performance.modes.length, 2);
    expect(performance.dataset.rows, greaterThan(0));
    expect(performance.dataset.nFeatures, 56);
    expect(performance.dataset.steps, isNotEmpty);
  });
}
