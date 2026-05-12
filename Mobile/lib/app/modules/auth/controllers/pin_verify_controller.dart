import 'package:get/get.dart';
import '../../../core/services/security_service.dart';
import '../../../routes/app_pages.dart';
import '../controllers/auth_controller.dart';

class PinVerifyController extends GetxController {
  final AuthController authController;

  PinVerifyController({required this.authController});

  final pin = "".obs;
  final pinLength = 6.obs;

  @override
  void onInit() {
    super.onInit();
    pinLength.value = Get.find<SecurityService>().pinLength.value;
  }

  void setPinLength(int length) {
    if (pinLength.value != length) {
      pinLength.value = length;
      pin.value = "";
    }
  }

  void onKeyPress(String digit) {
    if (pin.value.length < pinLength.value) {
      pin.value += digit;
      if (pin.value.length == pinLength.value) {
        verifyPin();
      }
    }
  }

  Future<void> verifyPin() async {
    final success = await authController.verifyPin(pin.value);
    if (!success) {
      pin.value = "";
    }
  }

  void deleteLastPinDigit() {
    if (pin.value.isNotEmpty) {
      pin.value = pin.value.substring(0, pin.value.length - 1);
    }
  }

  void onBiometricTap() {
    Get.find<SecurityService>()
        .authenticateWithBiometric(
          localizedReason: 'Authenticate to access the app',
        )
        .then((authenticated) {
          if (authenticated) {
            Get.offAllNamed(Routes.DASHBOARD);
          }
        });
  }
}
