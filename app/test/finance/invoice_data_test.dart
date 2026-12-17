import 'package:flutter_test/flutter_test.dart';
import 'package:gempire_desktop/src/screens/finance/invoice_data.dart';

void main() {
  final fixture = {
    'invoice_id': 1,
    'invoice_number': 'TEST-1',
    'client_id': 2,
    'project_id': 3,
    'currency': 'EGP',
    'subtotal': '100.00',
    'discount_total': '20.00',
    'adjustment_total': '10.00',
    'total': '89.95',
    'status': 'issued',
    'display_status': 'overdue',
  };

  Map<String, Object?> envelope(List<Object?> items, {int total = 21}) => {
    'items': items,
    'page': 1,
    'page_size': 20,
    'total': total,
  };

  test('keeps server count, supplied total and computed display status', () {
    final result = InvoiceList.fromJson(envelope([fixture]));
    expect(result.items, hasLength(1));
    expect(result.total, 21);
    expect(result.items.single.total.displayTwoDecimals(), '89.95');
    expect(result.items.single.status, 'issued');
    expect(result.items.single.displayStatus, 'overdue');
  });

  test('distinguishes an empty response from a missing or malformed list', () {
    final result = InvoiceList.fromJson(envelope([], total: 0));
    expect(result.items, isEmpty);
    expect(result.total, 0);
    expect(() => InvoiceList.fromJson([]), throwsFormatException);
    expect(() => InvoiceList.fromJson({'items': []}), throwsFormatException);
    expect(() => InvoiceList.fromJson(envelope([null])), throwsFormatException);
  });

  test('does not substitute a subtotal for a missing total', () {
    expect(
      () => InvoiceList.fromJson(
        envelope([
          {...fixture, 'total': null},
        ]),
      ),
      throwsFormatException,
    );
  });
}
