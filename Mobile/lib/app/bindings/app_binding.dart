import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:get/get.dart';

import 'package:flux/app/core/network/auth_api_service.dart';
import 'package:flux/app/core/network/auth_interceptor.dart';
import 'package:flux/app/core/network/pinned_dio.dart';
import 'package:flux/app/core/network/offline_cache_interceptor.dart';
import 'package:flux/repository/auth_repository.dart';
import '../modules/auth/controllers/auth_controller.dart';

/// AppBinding loads all permanent/global controllers on app start.
/// This runs BEFORE any page is shown.
/// Add any controller here that must exist for the full app lifecycle.
class AppBinding extends Bindings {
  static String get _baseUrl =>
      dotenv.env['API_BASE_URL'] ?? 'https://flux-api-4vx2.onrender.com';

  static void init() {
    if (!Get.isRegistered<Dio>()) {
      final dio = createApiDio(
        BaseOptions(
          baseUrl: _baseUrl,
          // Render's Free plan sleeps when idle and takes about a minute to wake.
          connectTimeout: const Duration(seconds: 90),
          receiveTimeout: const Duration(seconds: 90),
          headers: {'Content-Type': 'application/json'},
        ),
      );

      // Debug only: this prints bearer tokens, passwords and balances, and
      // print() still reaches logcat in release builds.
      if (kDebugMode) {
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
      }
      dio.interceptors.add(AuthInterceptor(dio));
      dio.interceptors.add(OfflineCacheInterceptor()); // S6

      Get.put<Dio>(dio, permanent: true);
    }
  }

  @override
  void dependencies() {
    init();

    if (!Get.isRegistered<AuthApiService>()) {
      Get.lazyPut<AuthApiService>(
        () => AuthApiService(Get.find<Dio>()),
        fenix: true,
      );
    }

    if (!Get.isRegistered<AuthRepository>()) {
      Get.lazyPut<AuthRepository>(
        () => AuthRepository(
          apiService: Get.find<AuthApiService>(),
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
  }
}
