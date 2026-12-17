import 'package:flutter/foundation.dart';

import 'nav_manifest.dart';

enum NavFetchKind { ok, revoked, unavailable }

typedef NavFetch = Future<({NavFetchKind kind, Object? payload})> Function();

/// Tied to ONE unlocked, encrypted account/store and server origin by the
/// caller. Dispose it on lock or account change; in-flight reads then cannot
/// hydrate or write into the next session. Web version is public data, not an
/// input to the permission model.
class NavSession extends ChangeNotifier {
  NavSession({
    required String origin,
    required this.fetch,
    required this.read,
    required this.write,
    required this.clear,
    this.onRevoked,
  }) : _key = 'shell.nav.v3:${Uri.parse(origin).origin}';

  final String _key;
  final NavFetch fetch;
  final Object? Function(String key) read;
  final void Function(String key, Object value) write;
  final void Function(String key) clear;
  final VoidCallback? onRevoked;

  NavManifest? manifest;
  bool _disposed = false;
  bool _refreshing = false;

  void restore() {
    if (_disposed) return;
    manifest = NavManifest.tryRead(read(_key));
    notifyListeners();
  }

  Future<void> refresh() async {
    if (_disposed || _refreshing) return;
    _refreshing = true;
    try {
      final result = await fetch();
      if (_disposed) return;
      switch (result.kind) {
        case NavFetchKind.ok:
          final latest = NavManifest.tryRead(result.payload);
          if (latest == null) return;
          write(_key, latest.json);
          manifest = latest;
          notifyListeners();
        case NavFetchKind.revoked:
          clear(_key);
          manifest = null;
          notifyListeners();
          onRevoked?.call();
        case NavFetchKind.unavailable:
          break;
      }
    } finally {
      _refreshing = false;
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
