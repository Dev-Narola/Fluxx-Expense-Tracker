import 'package:dio/dio.dart';
import 'package:flux/app/core/network/pinned_dio.dart';
import 'package:flux/bootstrap.dart';
import 'package:flux/app/core/services/notification_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:get/get.dart';

import 'package:flux/app/core/network/auth_api_service.dart';
import '../../../core/services/security_service.dart';
import '../../../routes/app_pages.dart';
import '../../auth/controllers/auth_controller.dart';

class SplashController extends GetxController
    with GetTickerProviderStateMixin {
  final isReady = false.obs;
  final FlutterSecureStorage _storage = const FlutterSecureStorage();
  final AuthController _authController = Get.find<AuthController>();
  final SecurityService _securityService = Get.find<SecurityService>();

  late AnimationController logoController;
  late AnimationController contentController;
  late Animation<double> logoScale;
  late Animation<double> logoOpacity;
  late Animation<double> glowOpacity;
  late Animation<double> titleOpacity;
  late Animation<Offset> titleSlide;
  late Animation<double> taglineOpacity;
  late Animation<Offset> taglineSlide;
  late Animation<double> accentLineWidth;

  @override
  void onInit() {
    super.onInit();

    logoController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );

    logoScale = Tween<double>(begin: 0.6, end: 1.0).animate(
      CurvedAnimation(parent: logoController, curve: Curves.easeOutBack),
    );
    logoOpacity = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(parent: logoController, curve: Curves.easeIn));
    glowOpacity = Tween<double>(
      begin: 0.0,
      end: 0.6,
    ).animate(CurvedAnimation(parent: logoController, curve: Curves.easeIn));

    contentController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    );

    titleOpacity = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: contentController,
        curve: const Interval(0.0, 0.5, curve: Curves.easeIn),
      ),
    );
    titleSlide = Tween<Offset>(begin: const Offset(0, 0.3), end: Offset.zero)
        .animate(
          CurvedAnimation(
            parent: contentController,
            curve: const Interval(0.0, 0.5, curve: Curves.easeOutCubic),
          ),
        );

    taglineOpacity = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: contentController,
        curve: const Interval(0.3, 0.7, curve: Curves.easeIn),
      ),
    );
    taglineSlide = Tween<Offset>(begin: const Offset(0, 0.4), end: Offset.zero)
        .animate(
          CurvedAnimation(
            parent: contentController,
            curve: const Interval(0.3, 0.7, curve: Curves.easeOutCubic),
          ),
        );

    accentLineWidth = Tween<double>(begin: 0, end: 48).animate(
      CurvedAnimation(
        parent: contentController,
        curve: const Interval(0.5, 1.0, curve: Curves.easeOut),
      ),
    );

    logoController.forward().then((_) {
      contentController.forward();
    });
  }

  @override
  void onClose() {
    logoController.dispose();
    contentController.dispose();
    super.onClose();
  }

  @override
  void onReady() async {
    super.onReady();
    isReady.value = true;
    await Future.delayed(const Duration(seconds: 2));
    await _handleLaunchFlow();
  }

  // ---------------------------------------------------------------------------
  // Launch flow: decides where to navigate after splash
  // ---------------------------------------------------------------------------

  Future<void> _handleLaunchFlow() async {
    if (AppBootstrap.isRooted) {
      Get.offAllNamed(Routes.ROOT_WARNING);
      return;
    }
    try {
      // Step 1: Check onboarding
      final hasOnboarded = await _readStorage('onboarding_completed');
      if (hasOnboarded != 'true') {
        Get.offAllNamed(Routes.ONBOARDING);
        return;
      }

      // Step 2: Check if any session exists (access OR refresh token)
      final accessToken = await _readStorage('access_token');
      final refreshToken = await _readStorage('refresh_token');
      final hasAnyToken = accessToken != null || refreshToken != null;

      if (!hasAnyToken) {
        // No session at all — go to login
        await _authController.clearSession();
        Get.offAllNamed(Routes.LOGIN);
        return;
      }

      // Step 3: We have at least one token. Try to ensure a valid access token.
      // If access token is missing but refresh exists, try a silent refresh.
      if (accessToken == null && refreshToken != null) {
        final refreshed = await _trySilentRefresh(refreshToken);
        if (!refreshed) {
          // Refresh token is also invalid — truly expired session
          await _authController.clearSession();
          Get.offAllNamed(Routes.LOGIN);
          return;
        }
      }

      // Step 4: We have a valid session. Navigate based on security state.
      _authController.isAuthenticated.value = true;
      _navigateToSecureScreen();

      // Step 5: Fire-and-forget profile sync (won't hijack navigation)
      _authController.fetchUserProfile();
    } catch (e) {
      // Critical error — fallback to login
      Get.offAllNamed(Routes.LOGIN);
    }
  }

  // ---------------------------------------------------------------------------
  // Navigation after session is validated
  // ---------------------------------------------------------------------------

  void _navigateToSecureScreen() {
    final hasPin = _securityService.hasPin.value;
    final isLockOn = _securityService.isAppLockEnabled.value;

    if (hasPin && isLockOn) {
      Get.offAllNamed(Routes.APP_LOCK);
    } else {
      Get.offAllNamed(Routes.DASHBOARD);
      // No lock to pass, so open a tapped notification now (I2).
      if (Get.isRegistered<NotificationService>()) Get.find<NotificationService>().openPendingTap();
    }
  }

  // ---------------------------------------------------------------------------
  // Silent token refresh during splash
  // ---------------------------------------------------------------------------

  Future<bool> _trySilentRefresh(String refreshToken) async {
    try {
      final dio = Get.find<Dio>();
      // Pinned too: this request carries the refresh token.
      final refreshDio = createApiDio(BaseOptions(
        baseUrl: dio.options.baseUrl,
        connectTimeout: dio.options.connectTimeout,
        receiveTimeout: dio.options.receiveTimeout,
      ));
      final authService = AuthApiService(refreshDio);

      final response = await authService.refreshToken(refreshToken);
      final newAccessToken = response['access_token'] as String?;
      final newRefreshToken = response['refresh_token'] as String?;

      if (newAccessToken == null || newRefreshToken == null) {
        return false;
      }

      await _storage.write(key: 'access_token', value: newAccessToken);
      await _storage.write(key: 'refresh_token', value: newRefreshToken);
      return true;
    } catch (e) {
      return false;
    }
  }

  // ---------------------------------------------------------------------------
  // Helpers
  // ---------------------------------------------------------------------------

  Future<String?> _readStorage(String key) async {
    return _storage
        .read(key: key)
        .timeout(const Duration(seconds: 5), onTimeout: () => null);
  }
}
