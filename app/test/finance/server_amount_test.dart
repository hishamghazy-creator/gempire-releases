import 'package:flutter_test/flutter_test.dart';
import 'package:gempire_desktop/src/screens/finance/server_amount.dart';

void main() {
  String? display(Object? value) =>
      ServerAmount.read(value)?.displayTwoDecimals();

  test('uses the supplied decimal without binary double conversion', () {
    expect(display('9007199254740993.01'), '9,007,199,254,740,993.01');
    expect(display('1500.05'), '1,500.05');
    expect(display(4.1), '4.10');
    expect(display('0001.20'), '1.20');
    expect(display(0), '0.00');
  });

  test('display-only formatting handles sign and decimal carry', () {
    expect(display('-1999.9950'), '-2,000.00');
    expect(display('9.99499'), '9.99');
    expect(display('1e3'), '1,000.00');
    expect(display('-12.5E-2'), '-0.13');
  });

  test('does not turn an absent or malformed amount into zero', () {
    for (final value in [
      null,
      '',
      '1,200.00',
      'NaN',
      '1e999',
      <String, int>{},
      double.infinity,
    ]) {
      expect(display(value), isNull);
    }
  });
}
