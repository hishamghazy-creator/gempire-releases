import 'package:flutter/foundation.dart';

/// Authenticated reads are supplied by the current account's application
/// state. Pages never handle a token or build a host URL.
typedef FinanceJsonGet =
    Future<Object?> Function(String path, {Map<String, String> query});

enum FinanceReadStatus { idle, loading, ready, unavailable }

/// A screen-local read. No persistence, write queue, or guessed replacement
/// values. A refresh clears prior data immediately; a delayed answer from an
/// older filter/selection cannot overwrite a newer one.
class FinanceReader<T> extends ChangeNotifier {
  FinanceReadStatus _status = FinanceReadStatus.idle;
  T? _value;
  int _revision = 0;
  bool _disposed = false;

  FinanceReadStatus get status => _status;
  T? get value => _value;

  Future<void> load(Future<T> Function() fetch) async {
    if (_disposed) return;
    final revision = ++_revision;
    _value = null;
    _status = FinanceReadStatus.loading;
    notifyListeners();
    try {
      final result = await fetch();
      if (_disposed || revision != _revision) return;
      _value = result;
      _status = FinanceReadStatus.ready;
    } catch (_) {
      if (_disposed || revision != _revision) return;
      // Error text from a server is not displayed. It can contain private
      // field values; report only a known screen error or typed status.
      _status = FinanceReadStatus.unavailable;
    }
    notifyListeners();
  }

  void clear() {
    if (_disposed) return;
    ++_revision;
    _value = null;
    _status = FinanceReadStatus.idle;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _value = null;
    super.dispose();
  }
}
