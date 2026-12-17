import 'package:gempire_sync/gempire_sync.dart';

/// Kept separate from data decoding so even a response with a non-list body
/// can still signal that the shell should hide the protected page.
bool suppressFinanceBody(ApiResult? result) =>
    result?.kind == ApiResultKind.locked ||
    result?.kind == ApiResultKind.unauthorized ||
    result?.status == 403;

Map<String, Object?> financeObject(Object? json) {
  if (json is! Map<String, Object?>) {
    throw const FormatException('Expected an object');
  }
  return json;
}

List<Map<String, Object?>> financeRows(Object? json) {
  if (json is! List) throw const FormatException('Expected a list');
  return List.unmodifiable(json.map(financeObject));
}

T financeValue<T>(Map<String, Object?> row, String key) {
  final value = row[key];
  if (value is! T) throw FormatException('Invalid $key');
  return value;
}
