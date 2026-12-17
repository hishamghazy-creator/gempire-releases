import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:gempire_desktop/src/screens/finance/finance_reader.dart';

void main() {
  test('clears old figures while refreshing and on failure', () async {
    final reader = FinanceReader<String>();
    addTearDown(reader.dispose);
    await reader.load(() async => 'server amount');
    expect(reader.value, 'server amount');
    final pending = Completer<String>();
    final load = reader.load(() => pending.future);
    expect(reader.status, FinanceReadStatus.loading);
    expect(reader.value, isNull);
    pending.completeError(StateError('private response'));
    await load;
    expect(reader.status, FinanceReadStatus.unavailable);
    expect(reader.value, isNull);
  });

  test('late answer cannot overwrite a newer filter', () async {
    final reader = FinanceReader<String>();
    addTearDown(reader.dispose);
    final pending = Completer<String>();
    final first = reader.load(() => pending.future);
    await reader.load(() async => 'new');
    pending.complete('old');
    await first;
    expect(reader.value, 'new');
  });

  test('clear and dispose invalidate in-flight private data', () async {
    final reader = FinanceReader<String>();
    final pending = Completer<String>();
    final first = reader.load(() => pending.future);
    reader.clear();
    pending.complete('previous account');
    await first;
    expect(reader.status, FinanceReadStatus.idle);
    expect(reader.value, isNull);
    final later = Completer<String>();
    final second = reader.load(() => later.future);
    reader.dispose();
    later.complete('disposed view');
    await second;
    expect(reader.value, isNull);
  });
}
