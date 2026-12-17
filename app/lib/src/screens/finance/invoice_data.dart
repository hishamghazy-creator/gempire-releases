import 'server_amount.dart';

/// The fields used by the invoice body, from the server's response model.
/// The live workspace had no invoice rows when the contract was checked.
class InvoiceData {
  InvoiceData._(Map<String, Object?> json)
    : id = _integer(json, 'invoice_id'),
      number = _optionalText(json, 'invoice_number'),
      clientId = _integer(json, 'client_id'),
      projectId = _integer(json, 'project_id'),
      currency = _text(json, 'currency'),
      subtotal = _amount(json, 'subtotal'),
      discountTotal = _amount(json, 'discount_total'),
      adjustmentTotal = _amount(json, 'adjustment_total'),
      total = _amount(json, 'total'),
      status = _text(json, 'status'),
      displayStatus = _text(json, 'display_status');

  final int id;
  final String? number;
  final int clientId;
  final int projectId;
  final String currency;
  final ServerAmount subtotal;
  final ServerAmount discountTotal;
  final ServerAmount adjustmentTotal;
  final ServerAmount total;
  final String status;
  final String displayStatus;
}

class InvoiceList {
  InvoiceList._(Map<String, Object?> json)
    : total = _integer(json, 'total'),
      page = _integer(json, 'page'),
      pageSize = _integer(json, 'page_size'),
      items = _items(json);

  factory InvoiceList.fromJson(Object? json) => InvoiceList._(_object(json));

  final int total;
  final int page;
  final int pageSize;
  final List<InvoiceData> items;

  static List<InvoiceData> _items(Map<String, Object?> json) {
    final items = json['items'];
    if (items is! List) throw const FormatException('items is not an array');
    return List.unmodifiable(items.map((e) => InvoiceData._(_object(e))));
  }
}

Map<String, Object?> _object(Object? json) {
  if (json is! Map<String, Object?>) {
    throw const FormatException('Invoice data is not an object');
  }
  return json;
}

int _integer(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is! int) throw FormatException('$key is not an integer');
  return value;
}

String _text(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is! String) throw FormatException('$key is not text');
  return value;
}

String? _optionalText(Map<String, Object?> json, String key) =>
    json[key] == null ? null : _text(json, key);

ServerAmount _amount(Map<String, Object?> json, String key) {
  final value = ServerAmount.read(_text(json, key));
  if (value == null) throw FormatException('$key is not a decimal');
  return value;
}
