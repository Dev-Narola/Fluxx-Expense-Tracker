import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

/// Salted, slow hash for the PIN stored on the phone (B5). An unsalted SHA-256 of
/// a 4-digit PIN can be reversed by trying all 10,000 values in a blink.
const pinHashIterations = 100000;

String hashPinV2(String pin, List<int> salt, {int iterations = pinHashIterations}) {
  final hmac = Hmac(sha256, salt);
  List<int> digest = utf8.encode(pin);
  for (var i = 0; i < iterations; i++) {
    digest = hmac.convert(digest).bytes;
  }
  return base64Encode(digest);
}

/// `v2:<salt>:<hash>`, ready to store.
String encodePin(String pin, {Random? random, int iterations = pinHashIterations}) {
  final rng = random ?? Random.secure();
  final salt = List<int>.generate(16, (_) => rng.nextInt(256));
  return 'v2:${base64Encode(salt)}:${hashPinV2(pin, salt, iterations: iterations)}';
}

/// Older installs stored a plain SHA-256; [verifyStoredPin] still accepts those.
bool isLegacyPinHash(String stored) => !stored.startsWith('v2:');

bool verifyStoredPin(String stored, String pin, {int iterations = pinHashIterations}) {
  if (isLegacyPinHash(stored)) {
    return stored == sha256.convert(utf8.encode(pin)).toString();
  }
  final parts = stored.split(':');
  if (parts.length != 3) return false;
  final expected = parts[2];
  final actual = hashPinV2(pin, base64Decode(parts[1]), iterations: iterations);
  // Constant-time compare, so timing doesn't reveal how much of the hash matched.
  if (expected.length != actual.length) return false;
  var diff = 0;
  for (var i = 0; i < expected.length; i++) {
    diff |= expected.codeUnitAt(i) ^ actual.codeUnitAt(i);
  }
  return diff == 0;
}

/// Offline PIN lockout, matching the server: 5 wrong tries give a 30-second wait,
/// and 3 rounds of that lock the PIN until it's reset by email.
class PinLockoutRules {
  static const attemptsPerRound = 5;
  static const maxRounds = 3;
  static const cooldown = Duration(seconds: 30);

  /// What happens after the [failedAttempts]-th wrong PIN in a row.
  static PinFailureOutcome afterFailure(int failedAttempts) {
    if (failedAttempts >= attemptsPerRound * maxRounds) return PinFailureOutcome.locked;
    if (failedAttempts % attemptsPerRound == 0) return PinFailureOutcome.cooldown;
    return PinFailureOutcome.tryAgain;
  }

  static int attemptsLeftInRound(int failedAttempts) =>
      attemptsPerRound - failedAttempts % attemptsPerRound;
}

enum PinFailureOutcome { tryAgain, cooldown, locked }
