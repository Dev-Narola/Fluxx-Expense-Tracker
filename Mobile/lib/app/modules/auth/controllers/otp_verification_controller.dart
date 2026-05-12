import 'dart:async';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../controllers/auth_controller.dart';

class OtpVerificationController extends GetxController {
  final AuthController authController;

  OtpVerificationController({required this.authController});

  final List<TextEditingController> controllers = List.generate(
    6,
    (_) => TextEditingController(),
  );
  final List<FocusNode> focusNodes = List.generate(6, (_) => FocusNode());
  
  final secondsRemaining = 120.obs;
  final isVerifying = false.obs;
  Timer? _timer;

  String get email {
    final args = Get.arguments;
    if (args is Map && args.containsKey('email')) {
      return args['email'];
    }
    return 'your email';
  }

  String get otpCode => controllers.map((c) => c.text).join();

  String get formattedTime {
    final min = (secondsRemaining.value ~/ 60).toString().padLeft(2, '0');
    final sec = (secondsRemaining.value % 60).toString().padLeft(2, '0');
    return '$min:$sec';
  }

  bool get isComplete => controllers.every((c) => c.text.isNotEmpty);

  @override
  void onInit() {
    super.onInit();
    startTimer();
  }

  @override
  void onClose() {
    for (var c in controllers) {
      c.dispose();
    }
    for (var n in focusNodes) {
      n.dispose();
    }
    _timer?.cancel();
    super.onClose();
  }

  void startTimer() {
    _timer?.cancel();
    secondsRemaining.value = 120;
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (secondsRemaining.value > 0) {
        secondsRemaining.value--;
      } else {
        _timer?.cancel();
      }
    });
  }

  void onChanged(String value, int index) {
    if (value.isNotEmpty && index < 5) {
      focusNodes[index + 1].requestFocus();
    }
    if (isComplete) {
      verifyOtp();
    }
    update(); // To trigger UI updates for box colors/states
  }

  Future<void> verifyOtp() async {
    if (isVerifying.value) return;
    final code = otpCode;
    if (code.length < 6) return;

    isVerifying.value = true;
    await authController.verifyOtp(code);
    isVerifying.value = false;
  }

  Future<void> resendCode() async {
    if (secondsRemaining.value > 0) return;
    await authController.resendOtp();
    startTimer();
    for (var c in controllers) {
      c.clear();
    }
    focusNodes[0].requestFocus();
    update();
  }
}
