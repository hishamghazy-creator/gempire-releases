/// Answers a page's read from this PC's own file when there is no line.
///
/// The pages ask for their body by path (`GET /internal/clients`), and the sync
/// engine keeps a mirror of what this person may see. This is the one place
/// that joins the two: a request the network could not answer is answered from
/// the mirror, in the same JSON shape the server would have sent, so a page
/// parser cannot drift between the two sources.
///
/// Three rules it keeps:
///
///  * **Only what is kept.** A path whose records are not in the file is not
///    answered here. The page keeps its own offline answer instead of drawing
///    an empty company, because "we never synced this" and "there is nothing"
///    are different things to a person.
///  * **Only when the line is dead.** The network is asked first and this is
///    used for the `offline` answer only: a page never shows yesterday's copy
///    while the server is reachable.
///  * **Said out loud.** An answered envelope carries `_local: true`, so a
///    screen that wants to say "this is the copy on this PC" can, without
///    asking the file a second time.
library;

import 'package:gempire_sync/gempire_sync.dart';

class OfflineBodies {
  OfflineBodies(this._store);

  /// The open file for the signed-in account, or null before sign-in and after
  /// sign-out. A function, not a store, so a closed file is never read: the
  /// account can be locked between the request and this answer.
  final LocalStore? Function() _store;

  /// The body this PC can answer [request] with, or null when it holds nothing
  /// for that path.
  ApiResult? answer(ApiRequest request) {
    if (request.method != 'GET') return null;
    final store = _store();
    if (store == null) return null;
    try {
      return _answer(store, request);
    } on Object {
      // A file that cannot be read is not an answer. The page keeps the
      // offline result it already has.
      return null;
    }
  }

  ApiResult? _answer(LocalStore store, ApiRequest request) {
    final path = request.path;
    final segments = path.split('/').where((s) => s.isNotEmpty).toList();

    // GET /employees - the board's people list, a bare array.
    if (path == '/employees') {
      if (!store.hasProjectedRows('employee')) return null;
      return ApiResult.ok(_envelope(store.employees(), local: false));
    }

    // GET /internal/employees - the staff page, an envelope.
    if (path == '/internal/employees') {
      if (!store.hasProjectedRows('employee')) return null;
      return ApiResult.ok(_envelope(store.employees()));
    }

    // GET /internal/clients, with the page's own status filter.
    if (path == '/internal/clients') {
      if (!store.hasProjectedRows('client')) return null;
      return ApiResult.ok(_envelope(store.clients(status: request.query['status'])));
    }

    // GET /internal/clients/{id} - one record, the bare object.
    if (segments.length == 3 && segments[0] == 'internal' && segments[1] == 'clients') {
      final id = int.tryParse(segments[2]);
      if (id == null) return null;
      final client = store.client(id);
      return client == null ? null : ApiResult.ok(client);
    }

    // GET /service-lines - the catalogue both client screens read, an array.
    if (path == '/service-lines') {
      if (!store.hasProjectedRows('service')) return null;
      return ApiResult.ok(store.serviceLines());
    }

    return null;
  }

  /// The list envelope every staff endpoint returns. A page that reads `items`
  /// gets the rows; a page that reads the total gets the number it has here.
  Map<String, dynamic> _envelope(List<Map<String, dynamic>> rows, {bool local = true}) => {
        'items': rows,
        'page': 1,
        'page_size': rows.length,
        'total': rows.length,
        if (local) '_local': true,
      };
}
