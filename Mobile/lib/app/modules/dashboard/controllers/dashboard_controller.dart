import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:flux/app/core/network/analytics_api_service.dart';
import 'package:flux/app/modules/wallets/controllers/wallets_controller.dart';
import '../../../core/services/sms_service.dart' as flux_sms;

class DashboardController extends GetxController {
  final currentIndex = 0.obs;
  final homePageCurrentIndex = 0.obs;
  late PageController pageController;
  /// GET /v1/analytics/home: budget bar, top categories, borrow/lend (G1).
  final homeSummary = Rxn<Map<String, dynamic>>();

  @override
  void onInit() {
    super.onInit();
    pageController = PageController();
  }

  @override
  void onReady() {
    super.onReady();
    fetchHome();
    // Any change to the wallet's transactions changes these numbers too.
    if (Get.isRegistered<WalletsController>()) {
      debounce(Get.find<WalletsController>().transactions, (_) => fetchHome(),
          time: const Duration(milliseconds: 500));
    }
    _offerSmsDetection();
  }

  Future<void> fetchHome() async {
    try {
      homeSummary.value = await AnalyticsApiService(Get.find<Dio>()).getHome();
    } catch (_) {
      // The rest of Home still works; these cards just stay hidden.
    }
  }

  /// Explain why before Android's permission prompt, and only ask once (K2 step 7).
  Future<void> _offerSmsDetection() async {
    final sms = Get.find<flux_sms.SmsService>();
    if (!sms.enabled || sms.hasPermission.value || sms.askedForPermission) return;

    final allow = await Get.dialog<bool>(
      AlertDialog(
        title: const Text('Add bank payments automatically?'),
        content: const Text(
          'Flux can read new bank and UPI SMS to suggest expenses for you to add.\n\n'
          'Each bank message is sent to your Flux server to be read, and isn\'t stored there. '
          'Messages from personal numbers and one-time codes (OTP) never leave your phone.\n\n'
          'You can change this later in your phone\'s app settings.',
        ),
        actions: [
          TextButton(onPressed: () => Get.back(result: false), child: const Text('Not now')),
          FilledButton(onPressed: () => Get.back(result: true), child: const Text('Allow')),
        ],
      ),
      barrierDismissible: false,
    );
    if (allow == true) {
      await sms.requestPermissionAndStart();
    } else {
      await sms.markAskedForPermission();
    }
  }

  void changeTab(int index) {
    currentIndex.value = index;
  }

  void changeHomePage(int index) {
    homePageCurrentIndex.value = index;
  }

  @override
  void onClose() {
    pageController.dispose();
    super.onClose();
  }
}
