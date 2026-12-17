import 'package:gempire_sync/gempire_sync.dart';

/// One request, one row.
///
/// A queued write and a pulled row can be the same request seen twice. Once
/// the server has a row for it, that row is the truth: the queued copy stops
/// being shown, so a person is never told a request is both waiting and
/// decided. The match is on the operation id the queue carries, with the
/// request's own dates and reason as the fallback for rows that predate it.
List<OutboxOp> reconcileRequests(
  List<OutboxOp> ops,
  List<Map<String, dynamic>> serverRows, {
  required String Function(Map<String, dynamic> row) rowKey,
  required String Function(OutboxOp op) opKey,
}) {
  final serverOpIds = {
    for (final row in serverRows)
      if (row['client_operation_id'] is String) row['client_operation_id'] as String,
  };
  final serverKeys = {for (final row in serverRows) rowKey(row)};
  return [
    for (final op in ops)
      if (op.state != 'applied' &&
          op.state != 'duplicate' &&
          !serverOpIds.contains(op.operationId) &&
          !serverKeys.contains(opKey(op)))
        op,
  ];
}

/// The key a leave request is recognised by when it has no operation id.
String leaveKey(String? start, String? end, String? reason) => '$start|$end|${reason ?? ''}';

/// The key an attendance correction is recognised by when it has no
/// operation id.
String correctionKey(String? workDate, String? reason) => '$workDate|${reason ?? ''}';
