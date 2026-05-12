import 'package:flutter/material.dart';
import 'package:get/get.dart';

class DashboardController extends GetxController {
  final currentIndex = 0.obs;
  final homePageCurrentIndex = 0.obs;
  late PageController pageController;

  @override
  void onInit() {
    debugPrint('⚡ DashboardController: onInit');
    super.onInit();
    pageController = PageController();
  }

  @override
  void onReady() {
    debugPrint('✨ DashboardController: onReady');
    super.onReady();
  }

  void changeTab(int index) {
    debugPrint('DashboardController: Changing tab to $index');
    currentIndex.value = index;
  }

  void changeHomePage(int index) {
    homePageCurrentIndex.value = index;
  }

  @override
  void onClose() {
    debugPrint('🗑️ DashboardController: onClose');
    pageController.dispose();
    super.onClose();
  }
}
