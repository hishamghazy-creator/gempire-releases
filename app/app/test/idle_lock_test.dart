/// The two rules that put the app back behind the PIN, with a clock instead of
/// a five-minute wait.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:gempire_desktop/src/idle_lock.dart';

void main() {
  final t0 = DateTime.utc(2026, 12, 17, 9);

  /// The real app ticks every 20 seconds, so the tests tick the same way: a
  /// single jump of five minutes is indistinguishable from a suspended machine
  /// and would test the wrong rule.
  bool tickFor(IdleLock lock, Duration span, {Duration step = const Duration(seconds: 20)}) {
    var locked = false;
    for (var t = step; t <= span; t += step) {
      locked = lock.tick(t0.add(t));
      if (locked) return true;
    }
    return locked;
  }

  test('nothing happens before the timeout, and the app locks at it', () {
    final lock = IdleLock()..start(t0);
    expect(tickFor(lock, const Duration(minutes: 4, seconds: 40)), isFalse);
    expect(lock.tick(t0.add(const Duration(minutes: 5))), isTrue);
  });

  test('activity resets the clock', () {
    final lock = IdleLock()..start(t0);
    tickFor(lock, const Duration(minutes: 4));
    lock.noteActivity(t0.add(const Duration(minutes: 4)));

    var locked = false;
    for (var t = const Duration(minutes: 4, seconds: 20);
        t <= const Duration(minutes: 8);
        t += const Duration(seconds: 20)) {
      locked = lock.tick(t0.add(t));
    }
    expect(locked, isFalse, reason: 'four minutes since the last touch, not five');
    expect(lock.tick(t0.add(const Duration(minutes: 9))), isTrue);
  });

  test('a gap much longer than a tick means the machine slept, so lock at once', () {
    final lock = IdleLock()..start(t0);
    expect(lock.tick(t0.add(const Duration(seconds: 20))), isFalse);
    // the lid was closed for an hour: the next tick arrives an hour late
    expect(lock.tick(t0.add(const Duration(hours: 1))), isTrue);
  });

  test('an unarmed lock never fires', () {
    expect(IdleLock().tick(t0.add(const Duration(days: 1))), isFalse);
  });
}
