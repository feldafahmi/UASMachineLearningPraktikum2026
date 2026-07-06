import 'dart:convert';

/// Parses an imported telematics file into raw `feature -> value` string pairs.
/// Pure Dart (no Flutter / no file IO) so it is unit-testable. The caller maps
/// these onto the model's numeric/categorical features.
///
/// Supported formats:
///   * JSON  — an object: `{"Total.miles.driven": 4800, "Region": "Urban"}`
///   * CSV   — either `feature,value` per line, OR a header row of feature names
///             followed by a single row of values.
class TelematicsImport {
  /// Raw key → value-as-string. Empty if nothing usable was found.
  final Map<String, String> values;

  const TelematicsImport(this.values);

  factory TelematicsImport.parse(String content, {String? extension}) {
    final ext = (extension ?? '').toLowerCase();
    final trimmed = content.trim();
    if (trimmed.isEmpty) return const TelematicsImport({});

    final looksJson =
        ext == 'json' || trimmed.startsWith('{') || trimmed.startsWith('[');
    if (looksJson) return TelematicsImport(_parseJson(trimmed));
    return TelematicsImport(_parseCsv(trimmed));
  }

  static Map<String, String> _parseJson(String content) {
    final decoded = jsonDecode(content);
    if (decoded is! Map) {
      throw const FormatException('JSON harus berupa objek {fitur: nilai}.');
    }
    return decoded.map((k, v) => MapEntry(k.toString(), v.toString()));
  }

  static Map<String, String> _parseCsv(String content) {
    final rows = content
        .split(RegExp(r'\r?\n'))
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .map((l) => l.split(',').map(_clean).toList())
        .toList();
    if (rows.isEmpty) return {};

    // Header + single values row: `name1,name2,...` then `v1,v2,...`.
    if (rows.length == 2 &&
        rows[0].length == rows[1].length &&
        rows[0].length > 2 &&
        double.tryParse(rows[0][1]) == null) {
      final out = <String, String>{};
      for (var i = 0; i < rows[0].length; i++) {
        if (rows[0][i].isNotEmpty) out[rows[0][i]] = rows[1][i];
      }
      return out;
    }

    // Otherwise: one `feature,value` pair per line.
    final out = <String, String>{};
    for (final row in rows) {
      if (row.length >= 2 && row[0].isNotEmpty) out[row[0]] = row[1];
    }
    return out;
  }

  static String _clean(String s) {
    var v = s.trim();
    if (v.length >= 2 && v.startsWith('"') && v.endsWith('"')) {
      v = v.substring(1, v.length - 1);
    }
    return v;
  }
}
