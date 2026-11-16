import 'package:dio/dio.dart';
import 'package:get/get.dart';

import 'package:flux/app/core/utils/api_error.dart';
import 'package:flux/repository/auth_repository.dart';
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
  final AuthRepository authRepository = Get.find<AuthRepository>();
  final isSaving = false.obs;

  /// The verified current PIN, which the server needs to accept a change.
  String? _currentPin;

  /// Turning on app lock on a new phone when the account already has a PIN:
  /// check that PIN with the server and keep it, rather than setting a new one.
  bool _useExistingServerPin = false;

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
    if (_useExistingServerPin) return '';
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
    if (_useExistingServerPin) {
      await _verifyExistingServerPin();
      return;
    }
    final ok = await securityService.verifyPin(input.value);
    if (ok) {
      _currentPin = input.value;
      step.value = 2;
      input.value = '';
      return;
    }

    _showError('Incorrect PIN');
  }

  Future<void> _verifyExistingServerPin() async {
    final pin = input.value;
    isSaving.value = true;
    try {
      await authRepository.verifyPin(pin); // the server counts wrong tries (B2)
    } catch (e) {
      isSaving.value = false;
      _showError(apiErrorMessage(e, fallback: 'Incorrect PIN'));
      return;
    }
    isSaving.value = false;
    await securityService.savePin(pin);
    if (enableAppLockOnSuccess) await securityService.setAppLock(true);
    Get.back();
    Get.snackbar('Success', 'App lock is on, using your existing PIN.');
  }

  void _captureNewPin() {
    newPinTemp.value = input.value;
    step.value = 3;
    input.value = '';
  }

  Future<void> _confirmAndSave() async {
    if (input.value == newPinTemp.value) {
      isSaving.value = true;
      try {
        // Server first: if it refuses, the phone keeps the old PIN too.
        await authRepository.setupPin(input.value, currentPin: _currentPin);
      } catch (e) {
        isSaving.value = false;
        if (isSetupFlow && e is DioException && e.response?.statusCode == 422) {
          _useExistingServerPin = true;
          newPinTemp.value = '';
          step.value = 1;
          _showError('Your account already has a PIN. Enter it to turn on app lock.');
          return;
        }
        _showError(apiErrorMessage(e, fallback: 'Could not save the PIN. Try again.'));
        step.value = isSetupFlow ? 2 : 1;
        newPinTemp.value = '';
        if (!isSetupFlow) _currentPin = null;
        return;
      }
      isSaving.value = false;
      await securityService.savePin(input.value);
      _currentPin = null;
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

  /// Called when the app goes to the background (S7): nothing typed stays in memory.
  void clearSensitiveInput() {
    input.value = '';
    newPinTemp.value = '';
    _currentPin = null;
    if (!isSetupFlow) step.value = 1;
  }

  void _showError(String message) {
    hasError.value = true;
    errorMessage.value = message;
    input.value = '';
  }
}
