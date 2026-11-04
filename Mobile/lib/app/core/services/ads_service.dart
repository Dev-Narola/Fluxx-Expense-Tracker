import 'dart:async';
import 'dart:io';
import 'package:dio/dio.dart';
import 'package:get/get.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

class AdsService extends GetxService {
  final Dio dio;
  
  final showAds = false.obs;
  final androidBannerId = ''.obs;
  final iosBannerId = ''.obs;
  final androidRewardedId = ''.obs;
  final iosRewardedId = ''.obs;

  AdsService({required this.dio});

  Future<AdsService> init() async {
    try {
      await MobileAds.instance.initialize();
      await fetchAdConfig();
    } catch (e) {
      // Fail silently
      showAds.value = false;
    }
    return this;
  }

  Future<void> fetchAdConfig() async {
    try {
      final response = await dio.get('/v1/config/ads');
      final data = response.data;
      showAds.value = data['show_ads'] ?? false;
      androidBannerId.value = data['android_banner_id'] ?? '';
      iosBannerId.value = data['ios_banner_id'] ?? '';
      androidRewardedId.value = data['android_rewarded_id'] ?? '';
      iosRewardedId.value = data['ios_rewarded_id'] ?? '';
    } catch (e) {
      showAds.value = false;
    }
  }

  /// Shows a rewarded ad. Returns false only when the user closed the ad before
  /// earning the reward; if ads are off or fail to load, the feature unlocks anyway
  /// (PRD 4.10.1 graceful failure).
  Future<bool> showRewarded() async {
    final id = Platform.isAndroid ? androidRewardedId.value : iosRewardedId.value;
    if (!showAds.value || id.isEmpty) return true;

    final done = Completer<bool>();
    var earned = false;
    void finish(bool result) {
      if (!done.isCompleted) done.complete(result);
    }

    await RewardedAd.load(
      adUnitId: id,
      request: const AdRequest(),
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: (ad) {
          ad.fullScreenContentCallback = FullScreenContentCallback(
            onAdDismissedFullScreenContent: (ad) {
              ad.dispose();
              finish(earned);
            },
            onAdFailedToShowFullScreenContent: (ad, _) {
              ad.dispose();
              finish(true);
            },
          );
          ad.show(onUserEarnedReward: (_, _) => earned = true);
        },
        onAdFailedToLoad: (_) => finish(true),
      ),
    );
    return done.future.timeout(const Duration(seconds: 30), onTimeout: () => true);
  }

  String get currentBannerId {
    if (Platform.isAndroid) return androidBannerId.value;
    if (Platform.isIOS) return iosBannerId.value;
    return '';
  }
}
