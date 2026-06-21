import 'dart:io';
import 'package:dio/dio.dart';
import 'package:get/get.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

class AdsService extends GetxService {
  final Dio dio;
  
  final showAds = false.obs;
  final androidBannerId = ''.obs;
  final iosBannerId = ''.obs;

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
    } catch (e) {
      showAds.value = false;
    }
  }

  String get currentBannerId {
    if (Platform.isAndroid) return androidBannerId.value;
    if (Platform.isIOS) return iosBannerId.value;
    return '';
  }
}
