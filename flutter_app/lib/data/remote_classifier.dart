import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/driver_input.dart';
import '../models/risk_result.dart';

/// Cloud-mode scorer: POSTs raw features to the Flask backend, which runs the
/// same preprocessing + model server-side and returns the probability. Used as
/// an alternative to on-device inference; results are identical.
class RemoteClassifier {
  final String baseUrl;
  final http.Client _client;

  RemoteClassifier(this.baseUrl, {http.Client? client})
      : _client = client ?? http.Client();

  Future<RiskResult> predict({
    required String mode,
    required DriverInput input,
    Duration timeout = const Duration(seconds: 10),
  }) async {
    final uri = Uri.parse('$baseUrl/api/predict');
    final resp = await _client
        .post(
          uri,
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'mode': mode,
            'numeric': input.numeric,
            'categorical': input.categorical,
          }),
        )
        .timeout(timeout);

    if (resp.statusCode != 200) {
      throw RemoteException('Server membalas ${resp.statusCode}: ${resp.body}');
    }
    final json = jsonDecode(resp.body) as Map<String, dynamic>;
    return RiskResult(
      probability: (json['probability'] as num).toDouble(),
      threshold: (json['threshold'] as num).toDouble(),
    );
  }
}

class RemoteException implements Exception {
  final String message;
  const RemoteException(this.message);
  @override
  String toString() => message;
}
