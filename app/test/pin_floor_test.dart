/// Makes the PIN floor a decision recorded in code instead of a number
/// somebody can quietly edit.
///
/// The floor is four because the owner said so, twice, on 2026-12-17. The cost
/// is written beside it in `engine/lib/src/policy.dart`: four digits is 10,000
/// guesses, which the attempt limiter slows for a person at the keyboard and
/// does not slow at all for someone holding the file. These tests do not argue
/// with the number. They stop it moving without him.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:gempire_desktop/src/strings.dart';
import 'package:gempire_sync/gempire_sync.dart';

void main() {
  test('the PIN floor is four, because that is his decision and not a default', () {
    expect(
      kPinFloor,
      4,
      reason: 'The owner set the floor at four on 2026-12-17, stated twice, with '
          'the cost known: 10,000 guesses, slowed only by the attempt limiter. '
          'If this fails, someone changed his decision. Get his word again, then '
          'change policy.dart and this test together, in one commit.',
    );
  });

  test('the app has no second copy of the floor that can drift from the engine', () {
    expect(
      Ar.minPinDigits,
      kPinFloor,
      reason: 'Ar.minPinDigits is the number the gate and the key store actually '
          'enforce; kPinFloor is the number the phone and the web are told. Two '
          'numbers is how one surface refuses a PIN another surface accepts.',
    );
  });

  test('the sentence he is shown carries the same number the code enforces', () {
    expect(
      Ar.pinTooShort,
      contains('$kPinFloor'),
      reason: 'A refusal that names a different length than the code enforces '
          'sends him to type a PIN that will still be refused.',
    );
  });
}
