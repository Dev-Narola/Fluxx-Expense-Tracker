import 'package:dio/dio.dart';
import 'package:get/get.dart';

import 'package:flux/app/core/network/analytics_api_service.dart';
import 'package:flux/repository/analytics_repository.dart';
import '../controllers/analytics_controller.dart';

class AnalyticsBinding extends Bindings {
  @override
  void dependencies() {
    if (!Get.isRegistered<AnalyticsApiService>()) {
      Get.lazyPut<AnalyticsApiService>(
        () => AnalyticsApiService(Get.find<Dio>()),
        fenix: true,
      );
    }

    if (!Get.isRegistered<AnalyticsRepository>()) {
      Get.lazyPut<AnalyticsRepository>(
        () => AnalyticsRepository(apiService: Get.find<AnalyticsApiService>()),
        fenix: true,
      );
    }

    if (!Get.isRegistered<AnalyticsController>()) {
      Get.lazyPut<AnalyticsController>(
        () => AnalyticsController(repository: Get.find<AnalyticsRepository>()),
        fenix: true,
      );
    }
  }
}
