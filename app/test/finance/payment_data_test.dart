import 'package:flutter_test/flutter_test.dart';
import 'package:gempire_desktop/src/screens/finance/payment_data.dart';

void main() {
  final fixture = {
    'payment_id': 1,
    'client_id': 2,
    'payment_date': '2026-12-01',
    'amount': '100.00',
    'currency': 'EGP',
    'method': 'cash',
    'status': 'posted',
    'allocated_amount': '50.00',
    'remaining_amount': '49.99',
  };
  Map<String, Object?> envelope(List<Object?> items) => {
    'items': items,
    'page': 1,
    'page_size': 25,
    'total': 1,
  };

  test('presents the remaining amount from the server, not subtraction', () {
    final item = PaymentList.fromJson(envelope([fixture])).items.single;
    expect(item.amount.displayTwoDecimals(), '100.00');
    expect(item.allocatedAmount.displayTwoDecimals(), '50.00');
    expect(item.remainingAmount.displayTwoDecimals(), '49.99');
  });

  test('missing or malformed server totals are not defaulted', () {
    expect(() => PaymentList.fromJson([]), throwsFormatException);
    expect(
      () => PaymentList.fromJson(
        envelope([
          {...fixture, 'remaining_amount': null},
        ]),
      ),
      throwsFormatException,
    );
  });
}
