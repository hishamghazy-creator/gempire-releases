import '../app_state.dart';
import '../page_api.dart';
import '../screens/board_data.dart';

/// The factory creates a new, owned adapter for this unlocked workspace.
/// The mount does not derive any board rows, filters, or mutation authority.
typedef BoardDataFactory = BoardData Function(AppState app);
typedef _BoardScope = ({int user, String origin, PageApi? api});

/// Holds one adapter across rebuilds and route changes in the same scope.
/// Invalidates it synchronously on lock, account change or board revocation,
/// before the next widget frame can see the previous account's instance.
class BoardMount {
  BoardMount(this.app, this.create) {
    app.addListener(_invalidateStale);
  }

  final AppState app;
  final BoardDataFactory create;
  _BoardScope? _scope;
  BoardData? _data;
  bool _disposed = false;

  _BoardScope? get _currentScope {
    final id = app.account?['user_id'];
    if (app.locked ||
        id is! int ||
        app.navRail.rowFor('/production-board') == null)
      return null;
    return (user: id, origin: app.server, api: app.pageApi);
  }

  BoardData? acquire() {
    if (_disposed) return null;
    _invalidateStale();
    final scope = _currentScope;
    if (scope == null) return null;
    if (_data != null) return _data;
    final data = create(app);
    if (_disposed || scope != _currentScope) {
      data.dispose();
      return null;
    }
    _scope = scope;
    return _data = data;
  }

  void updateExisting(void Function(BoardData) update) {
    _invalidateStale();
    final data = _data;
    if (!_disposed && data != null) update(data);
  }

  void _invalidateStale() {
    if (_scope == _currentScope) return;
    _release();
  }

  void _release() {
    final data = _data;
    _scope = null;
    _data = null;
    data?.dispose();
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    app.removeListener(_invalidateStale);
    _release();
  }
}
