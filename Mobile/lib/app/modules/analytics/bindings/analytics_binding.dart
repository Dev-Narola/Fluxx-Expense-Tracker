import 'package:dio/dio.dart';
import 'package:get/get.dart';

import '../../../../data/services/analytics_api_service.dart';
import '../../../data/providers/analytics_provider.dart';
import '../../../data/repositories/analytics_repository.dart';
import '../controllers/analytics_controller.dart';

class AnalyticsBinding extends Bindings {
  @override
  void dependencies() {
    if (!Get.isRegistered<AnalyticsProvider>()) {
      Get.lazyPut<AnalyticsProvider>(
        () => AnalyticsProvider(Get.find<Dio>()),
        fenix: true,
      );
      Get.lazyPut<AnalyticsApiService>(
        () => Get.find<AnalyticsProvider>(),
        fenix: true,
      );
    }

    if (!Get.isRegistered<AnalyticsRepository>()) {
      Get.lazyPut<AnalyticsRepository>(
        () => AnalyticsRepository(provider: Get.find<AnalyticsProvider>()),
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
