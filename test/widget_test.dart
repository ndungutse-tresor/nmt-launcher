import 'package:flutter_test/flutter_test.dart';
import 'package:nmt_launcher/core/calc.dart';

void main() {
  test('calculator basics', () {
    expect(Calc.tryEval('2+3*4'), 14);
    expect(Calc.tryEval('(2+3)*4'), 20);
    expect(Calc.tryEval('15000 x 12'), 180000);
    expect(Calc.tryEval('2^10'), 1024);
    expect(Calc.tryEval('whatsapp'), isNull);
    expect(Calc.format(0.1 + 0.2), '0.3');
  });
}
