import 'package:flutter_test/flutter_test.dart';
import 'package:flux/app/core/utils/validators.dart';

void main() {
  group('passwordError', () {
    test('accepts a password meeting the PRD rule', () {
      expect(passwordError('secret12!'), isNull);
    });

    test('rejects short, digit-less and symbol-less passwords', () {
      expect(passwordError('a1!'), contains('8 characters'));
      expect(passwordError('password!'), contains('number'));
      expect(passwordError('password1'), contains('special'));
    });
  });
}
