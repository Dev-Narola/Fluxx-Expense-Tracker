import 'package:flutter_test/flutter_test.dart';
import 'package:flux/app/core/services/sms_service.dart';

void main() {
  test('bank senders go to the server', () {
    expect(shouldSendSmsToServer('VM-HDFCBK', 'Rs 649.00 debited from a/c XX1234 to SWIGGY'), isTrue);
    expect(shouldSendSmsToServer('AX-ICICIT', 'INR 1,200 credited to your account'), isTrue);
    expect(shouldSendSmsToServer('72166', 'Chase: You made a \$42.50 transaction'), isTrue); // US short code
  });

  test('personal numbers never leave the phone', () {
    expect(shouldSendSmsToServer('+919876543210', 'Paid you 500 for dinner'), isFalse);
    expect(shouldSendSmsToServer('9876543210', 'Paid you 500 for dinner'), isFalse);
    expect(shouldSendSmsToServer('  ', 'anything'), isFalse);
  });

  test('one-time codes never leave the phone', () {
    expect(shouldSendSmsToServer('VM-HDFCBK', '123456 is your OTP for a txn of Rs 500'), isFalse);
    expect(shouldSendSmsToServer('AD-SBIINB', 'Your otp is 4321'), isFalse);
    expect(shouldSendSmsToServer('AD-SBIINB', 'Use this one-time password to log in'), isFalse);
    expect(shouldSendSmsToServer('AD-SBIINB', 'Your One Time Password is 1234'), isFalse);
  });
}
