import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flux/app/core/utils/pin_hash.dart';

void main() {
  // Fewer rounds keep the test fast; the format and checks are the same.
  const rounds = 1000;

  test('a saved PIN verifies and a wrong one does not', () {
    final stored = encodePin('1234', iterations: rounds);
    expect(stored, startsWith('v2:'));
    expect(verifyStoredPin(stored, '1234', iterations: rounds), isTrue);
    expect(verifyStoredPin(stored, '1235', iterations: rounds), isFalse);
    expect(verifyStoredPin(stored, '', iterations: rounds), isFalse);
  });

  test('each save uses a new salt', () {
    final a = encodePin('1234', random: Random(1), iterations: rounds);
    final b = encodePin('1234', random: Random(2), iterations: rounds);
    expect(a, isNot(b));
  });

  test('an old unsalted hash still verifies and is marked for upgrade', () {
    final legacy = sha256.convert(utf8.encode('4321')).toString();
    expect(isLegacyPinHash(legacy), isTrue);
    expect(verifyStoredPin(legacy, '4321'), isTrue);
    expect(verifyStoredPin(legacy, '1111'), isFalse);
    expect(isLegacyPinHash(encodePin('4321', iterations: rounds)), isFalse);
  });

  test('a damaged value never verifies', () {
    expect(verifyStoredPin('v2:only-two-parts', '1234', iterations: rounds), isFalse);
  });

  test('lockout matches the server: 5 tries a round, 3 rounds', () {
    expect(PinLockoutRules.afterFailure(1), PinFailureOutcome.tryAgain);
    expect(PinLockoutRules.afterFailure(4), PinFailureOutcome.tryAgain);
    expect(PinLockoutRules.afterFailure(5), PinFailureOutcome.cooldown);
    expect(PinLockoutRules.afterFailure(10), PinFailureOutcome.cooldown);
    expect(PinLockoutRules.afterFailure(14), PinFailureOutcome.tryAgain);
    expect(PinLockoutRules.afterFailure(15), PinFailureOutcome.locked);
    expect(PinLockoutRules.attemptsLeftInRound(1), 4);
    expect(PinLockoutRules.attemptsLeftInRound(6), 4);
  });
}
