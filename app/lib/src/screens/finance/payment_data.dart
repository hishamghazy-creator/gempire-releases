import 'server_amount.dart';

/// Fields used by the payments screen, from the response model. There were
/// no live payment rows when the server contract was checked.
class PaymentData {
  PaymentData._(Map<String, Object?> json)
    : id = _require<int>(json, 'payment_id'),
      clientId = _require<int>(json, 'client_id'),
      paymentDate = _require<String>(json, 'payment_date'),
      amount = _amount(json, 'amount'),
      currency = _require<String>(json, 'currency'),
      method = _require<String>(json, 'method'),
      status = _require<String>(json, 'status'),
      allocatedAmount = _amount(json, 'allocated_amount'),
      remainingAmount = _amount(json, 'remaining_amount');

  final int id;
  final int clientId;
  final String paymentDate;
  final ServerAmount amount;
  final String currency;
  final String method;
  final String status;
  final ServerAmount allocatedAmount;
  final ServerAmount remainingAmount;
}

class PaymentList {
  PaymentList._(Map<String, Object?> json)
    : total = _require<int>(json, 'total'),
      page = _require<int>(json, 'page'),
      pageSize = _require<int>(json, 'page_size'),
      items = List.unmodifiable(
        _require<List<Object?>>(json, 'items').map((item) {
          if (item is! Map<String, Object?>) {
            throw const FormatException('Payment item is not an object');
          }
          return PaymentData._(item);
        }),
      );

  factory PaymentList.fromJson(Object? json) {
    if (json is! Map<String, Object?>) {
      throw const FormatException('Payment list is not an object');
    }
    return PaymentList._(json);
  }

  final int total;
  final int page;
  final int pageSize;
  final List<PaymentData> items;
}

T _require<T>(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is! T) throw FormatException('$key has an unexpected type');
  return value;
}

ServerAmount _amount(Map<String, Object?> json, String key) {
  final amount = ServerAmount.read(_require<String>(json, key));
  if (amount == null) throw FormatException('$key is not a decimal');
  return amount;
}
