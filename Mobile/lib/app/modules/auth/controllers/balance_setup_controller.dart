import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:flux/app/core/network/wallet_api_service.dart';
import 'package:flux/app/routes/app_pages.dart';

class BalanceSetupController extends GetxController with GetSingleTickerProviderStateMixin {
  final WalletApiService walletApiService;

  BalanceSetupController({required this.walletApiService});

  final amount = "".obs;
  final isLoading = false.obs;
  
  late AnimationController blinkController;
  final focusNode = FocusNode();
  final textController = TextEditingController();

  @override
  void onInit() {
    super.onInit();
    blinkController = AnimationController(
      duration: const Duration(milliseconds: 500),
      vsync: this,
    )..repeat(reverse: true);

    textController.addListener(() {
      String text = textController.text;
      if (text.length > 10) {
        text = text.substring(0, 10);
        textController.value = TextEditingValue(
          text: text,
          selection: TextSelection.collapsed(offset: text.length),
        );
      }
      amount.value = text;
    });

    // After the page transition, or the keyboard request can be lost mid-animation.
    Future.delayed(const Duration(milliseconds: 400), () {
      if (!isClosed) showKeyboard();
    });
  }

  /// The amount field is hidden, so a tap must open the keyboard itself:
  /// requestFocus() does nothing when the field already has focus but the
  /// keyboard was closed (back button) or never appeared.
  void showKeyboard() {
    if (focusNode.hasFocus) {
      SystemChannels.textInput.invokeMethod<void>('TextInput.show');
    } else {
      focusNode.requestFocus();
    }
  }

  @override
  void onClose() {
    blinkController.dispose();
    focusNode.dispose();
    textController.dispose();
    super.onClose();
  }

  String get formattedAmount {
    if (amount.value.isEmpty) return "0";

    final parts = amount.value.split(".");
    String integerPart = parts[0];

    String formattedInteger = "";
    int length = integerPart.length;

    if (length <= 3) {
      formattedInteger = integerPart;
    } else {
      String lastThree = integerPart.substring(length - 3);
      String rest = integerPart.substring(0, length - 3);

      while (rest.length > 2) {
        formattedInteger = ",${rest.substring(rest.length - 2)}$formattedInteger";
        rest = rest.substring(0, rest.length - 2);
      }
      formattedInteger = "$rest$formattedInteger,$lastThree";
    }

    if (parts.length > 1) {
      return "$formattedInteger.${parts[1]}";
    }

    if (amount.value.endsWith(".")) {
      return "$formattedInteger.";
    }

    return formattedInteger;
  }

  Future<void> confirmBalance() async {
    if (amount.value.isEmpty || isLoading.value) return;

    final double val = double.tryParse(amount.value) ?? 0.0;
    isLoading.value = true;

    try {
      await walletApiService.setInitialBalance(val);
      Get.offAllNamed(Routes.DASHBOARD);
    } catch (e) {
      Get.snackbar(
        'Error',
        'Failed to save balance: ${e.toString()}',
      );
    } finally {
      isLoading.value = false;
    }
  }
}
