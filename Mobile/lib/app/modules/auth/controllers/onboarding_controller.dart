import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flux/app/routes/app_pages.dart';

class OnboardingController extends GetxController {
  final pageController = PageController();
  final currentPage = 0.obs;

  final pages = [
    OnboardingData(
      headline: 'Know your balance, always.',
      description:
          'Set your starting balance once. Every expense, income, and subscription updates it automatically in real time.',
      imageAsset: 'assets/images/onboarding_balance.png',
      accentColor: const Color(0xFFC6F135),
    ),
    OnboardingData(
      headline: 'Snap a bill, done.',
      description:
          'Photograph any bill and our OCR auto-fills the amount, merchant, and date. No manual entry needed.',
      imageAsset: 'assets/images/onboarding_ocr.png',
      accentColor: const Color(0xFFC6F135),
    ),
    OnboardingData(
      headline: 'Never get surprised again.',
      description:
          'Track every subscription. Get alerts 7, 3, and 1 day before any renewal so you can cancel in time.',
      imageAsset: 'assets/images/onboarding_subs.png',
      accentColor: const Color(0xFFC6F135),
    ),
    OnboardingData(
      headline: 'Friends & money, sorted.',
      description:
          'Record who you lent to and who owes you. Automatic SMS keeps everyone on the same page.',
      imageAsset: 'assets/images/onboarding_lend.png',
      accentColor: const Color(0xFFC6F135),
    ),
  ];

  bool get isLastPage => currentPage.value == pages.length - 1;

  void onPageChanged(int index) {
    currentPage.value = index;
  }

  Future<void> next() async {
    if (isLastPage) {
      await finish();
    } else {
      pageController.nextPage(
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeOutCubic,
      );
    }
  }

  Future<void> finish() async {
    const storage = FlutterSecureStorage();
    await storage.write(key: 'onboarding_completed', value: 'true');
    Get.offNamed(Routes.LOGIN);
  }

  @override
  void onClose() {
    pageController.dispose();
    super.onClose();
  }
}

class OnboardingData {
  final String headline;
  final String description;
  final String imageAsset;
  final Color accentColor;

  OnboardingData({
    required this.headline,
    required this.description,
    required this.imageAsset,
    required this.accentColor,
  });
}
