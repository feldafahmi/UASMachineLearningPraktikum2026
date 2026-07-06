import 'dart:convert';

import 'package:driver_risk_app/data/remote_classifier.dart';
import 'package:driver_risk_app/models/driver_input.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  const input = DriverInput(numeric: {'Duration': 300}, categorical: {'Region': 'Urban'});

  test('sends mode + raw features and parses the score', () async {
    late Map<String, dynamic> sentBody;
    final mock = MockClient((req) async {
      sentBody = jsonDecode(req.body) as Map<String, dynamic>;
      expect(req.url.path, '/api/predict');
      return http.Response(
        jsonEncode({'probability': 0.73, 'threshold': 0.84, 'label': 'Tidak Berisiko'}),
        200,
      );
    });

    final remote = RemoteClassifier('http://x', client: mock);
    final result = await remote.predict(mode: 'cepat', input: input);

    expect(sentBody['mode'], 'cepat');
    expect(sentBody['numeric'], {'Duration': 300});
    expect(sentBody['categorical'], {'Region': 'Urban'});
    expect(result.probability, closeTo(0.73, 1e-9));
    expect(result.threshold, closeTo(0.84, 1e-9));
    expect(result.isRisky, isFalse);
  });

  test('throws on non-200', () async {
    final mock = MockClient((req) async => http.Response('boom', 500));
    final remote = RemoteClassifier('http://x', client: mock);
    expect(
      () => remote.predict(mode: 'lengkap', input: input),
      throwsA(isA<RemoteException>()),
    );
  });
}
