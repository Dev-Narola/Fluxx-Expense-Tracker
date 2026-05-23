import 'package:dio/dio.dart';
import 'package:get/get.dart';

import '../../data/services/auth_api_service.dart';
import '../../data/services/auth_interceptor.dart';
import '../data/providers/auth_provider.dart';
import '../data/repositories/auth_repository.dart';
import '../modules/auth/controllers/auth_controller.dart';
import '../core/services/export_service.dart';

/// AppBinding loads all permanent/global controllers on app start.
/// This runs BEFORE any page is shown.
/// Add any controller here that must exist for the full app lifecycle.
class AppBinding extends Bindings {
  static const _baseUrl = 'http://192.168.139.35:8000';

  static void init() {
    if (!Get.isRegistered<Dio>()) {
      final dio = Dio(
        BaseOptions(
          baseUrl: _baseUrl,
          connectTimeout: const Duration(seconds: 30),
          receiveTimeout: const Duration(seconds: 30),
          headers: {'Content-Type': 'application/json'},
        ),
      );

      dio.interceptors.add(
        LogInterceptor(
          request: true,
          requestHeader: true,
          requestBody: true,
          responseHeader: true,
          responseBody: true,
          error: true,
        ),
      );
      dio.interceptors.add(AuthInterceptor(dio));

      Get.put<Dio>(dio, permanent: true);
    }
  }

  @override
  void dependencies() {
    init();

    if (!Get.isRegistered<AuthProvider>()) {
      Get.lazyPut<AuthProvider>(
        () => AuthProvider(Get.find<Dio>()),
        fenix: true,
      );
      Get.lazyPut<AuthApiService>(() => Get.find<AuthProvider>(), fenix: true);
    }

    if (!Get.isRegistered<AuthRepository>()) {
      Get.lazyPut<AuthRepository>(
        () => AuthRepository(
          provider: Get.find<AuthProvider>(),
          dio: Get.find<Dio>(),
        ),
        fenix: true,
      );
    }

    if (!Get.isRegistered<AuthController>()) {
      Get.put<AuthController>(
        AuthController(repository: Get.find<AuthRepository>()),
        permanent: true,
      );
    }

    if (!Get.isRegistered<ExportService>()) {
      Get.lazyPut<ExportService>(() => ExportService(), fenix: true);
    }
  }
}
