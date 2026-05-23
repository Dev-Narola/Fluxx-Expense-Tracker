import 'package:get/get.dart';
import '../controllers/auth_controller.dart';

class PinSetupController extends GetxController {
  final AuthController authController;

  PinSetupController({required this.authController});

  final pin = "".obs;
  final confirmPin = "".obs;
  final isConfirming = false.obs;
  final pinLength = 6.obs;

  void setPinLength(int length) {
    if (pinLength.value != length) {
      pinLength.value = length;
      pin.value = "";
      confirmPin.value = "";
      isConfirming.value = false;
    }
  }

  void onKeyPress(String digit) {
    if (!isConfirming.value) {
      if (pin.value.length < pinLength.value) {
        pin.value += digit;
        if (pin.value.length == pinLength.value) {
          isConfirming.value = true;
        }
      }
    } else {
      if (confirmPin.value.length < pinLength.value) {
        confirmPin.value += digit;
        if (confirmPin.value.length == pinLength.value) {
          setupPin();
        }
      }
    }
  }

  Future<void> setupPin() async {
    if (pin.value != confirmPin.value) {
      Get.snackbar('Error', 'PINs do not match');
      pin.value = "";
      confirmPin.value = "";
      isConfirming.value = false;
      return;
    }

    await authController.setupPin(pin.value);
  }

  void deleteLastPinDigit() {
    if (!isConfirming.value) {
      if (pin.value.isNotEmpty) {
        pin.value = pin.value.substring(0, pin.value.length - 1);
      }
    } else {
      if (confirmPin.value.isNotEmpty) {
        confirmPin.value = confirmPin.value.substring(
          0,
          confirmPin.value.length - 1,
        );
      } else {
        isConfirming.value = false;
        pin.value = pin.value.substring(0, pin.value.length - 1);
      }
    }
  }

  void handleDelete() => deleteLastPinDigit();
}
