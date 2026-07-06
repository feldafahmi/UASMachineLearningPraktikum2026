import 'package:driver_risk_app/data/telematics_import.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('parses a JSON object', () {
    final r = TelematicsImport.parse(
      '{"Total.miles.driven": 4800, "Region": "Urban"}',
      extension: 'json',
    );
    expect(r.values['Total.miles.driven'], '4800');
    expect(r.values['Region'], 'Urban');
  });

  test('parses feature,value CSV rows', () {
    final r = TelematicsImport.parse(
      'Total.miles.driven,4800\nPct.drive.mon,0.14\n',
      extension: 'csv',
    );
    expect(r.values['Total.miles.driven'], '4800');
    expect(r.values['Pct.drive.mon'], '0.14');
  });

  test('parses header + values CSV', () {
    final r = TelematicsImport.parse(
      'Total.miles.driven,Annual.pct.driven,Pct.drive.mon\n4800,0.5,0.14',
      extension: 'csv',
    );
    expect(r.values['Total.miles.driven'], '4800');
    expect(r.values['Annual.pct.driven'], '0.5');
    expect(r.values['Pct.drive.mon'], '0.14');
  });

  test('empty content yields no values', () {
    expect(TelematicsImport.parse('   ').values, isEmpty);
  });

  test('non-object JSON throws FormatException', () {
    expect(() => TelematicsImport.parse('[1,2,3]', extension: 'json'),
        throwsFormatException);
  });
}
