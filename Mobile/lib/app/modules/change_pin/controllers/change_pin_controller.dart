import 'package:get/get.dart';

import '../../../core/services/security_service.dart';

class ChangePinController extends GetxController {
  final pinLength = 4.obs;

  final step = 1.obs;
  final input = ''.obs;
  final newPinTemp = ''.obs;
  final hasError = false.obs;
  final errorMessage = ''.obs;

  void setPinLength(int length) {
    if (pinLength.value != length) {
      pinLength.value = length;
      input.value = '';
      hasError.value = false;
      errorMessage.value = '';
    }
  }

  final SecurityService securityService = Get.find<SecurityService>();

  late final bool isSetupFlow;
  late final bool enableAppLockOnSuccess;
  late final String successMessage;

  @override
  void onInit() {
    super.onInit();

    final args = (Get.arguments as Map<String, dynamic>?) ?? {};
    isSetupFlow = args['skipCurrentPin'] == true;
    enableAppLockOnSuccess = args['enableAppLockOnSuccess'] == true;
    successMessage =
        args['successMessage']?.toString() ??
        (isSetupFlow ? 'PIN created successfully' : 'PIN changed successfully');

    step.value = isSetupFlow ? 2 : 1;
    pinLength.value = securityService.pinLength.value;
  }

  String get title {
    switch (step.value) {
      case 1:
        return 'Enter current PIN';
      case 2:
        return 'Choose new PIN';
      case 3:
        return 'Confirm new PIN';
      default:
        return 'Change PIN';
    }
  }

  String get progressLabel {
    if (isSetupFlow) {
      return step.value == 2 ? '1 of 2' : '2 of 2';
    }
    return '${step.value} of 3';
  }

  void onKeyPress(String digit) {
    if (input.value.length >= pinLength.value) {
      return;
    }

    hasError.value = false;
    errorMessage.value = '';
    input.value += digit;

    if (input.value.length == pinLength.value) {
      _handleStepComplete();
    }
  }

  void onBackspace() {
    if (input.value.isEmpty) {
      return;
    }

    hasError.value = false;
    errorMessage.value = '';
    input.value = input.value.substring(0, input.value.length - 1);
  }

  void cancelFlow() {
    Get.back();
  }

  Future<void> _handleStepComplete() async {
    switch (step.value) {
      case 1:
        await _verifyCurrentPin();
        break;
      case 2:
        _captureNewPin();
        break;
      case 3:
        await _confirmAndSave();
        break;
    }
  }

  Future<void> _verifyCurrentPin() async {
    final ok = await securityService.verifyPin(input.value);
    if (ok) {
      step.value = 2;
      input.value = '';
      return;
    }

    _showError('Incorrect PIN');
  }

  void _captureNewPin() {
    newPinTemp.value = input.value;
    step.value = 3;
    input.value = '';
  }

  Future<void> _confirmAndSave() async {
    if (input.value == newPinTemp.value) {
      await securityService.savePin(input.value);
      if (enableAppLockOnSuccess) {
        await securityService.setAppLock(true);
      }
      Get.back();
      Get.snackbar('Success', successMessage);
      return;
    }

    _showError('PINs do not match');
    step.value = 2;
    newPinTemp.value = '';
    input.value = '';
  }

  void _showError(String message) {
    hasError.value = true;
    errorMessage.value = message;
    input.value = '';
  }
}
