import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:get/get.dart' hide Response;

import 'auth_api_service.dart';
import 'pinned_dio.dart';
import '../../modules/auth/controllers/auth_controller.dart';
import '../../routes/app_pages.dart';

/// Intercepts all HTTP requests to:
/// 1. Attach the access token to outgoing requests.
/// 2. Silently refresh expired tokens on 401 responses.
/// 3. Retry the original request with the new token.
/// 4. Only force-logout when both tokens are truly invalid.
///
/// Navigation rules:
/// - NEVER navigate away from splash or app_lock screens.
/// - Only redirect to login as an absolute last resort.
/// - Preserve the user's current navigation state during refresh.
class AuthInterceptor extends Interceptor {
  static const _kRetryFlag = 'auth_retry_attempted';

  final Dio dio;
  final FlutterSecureStorage _storage = const FlutterSecureStorage();

  /// Coalesces concurrent refresh requests into a single network call.
  Completer<bool>? _refreshCompleter;

  AuthInterceptor(this.dio);

  // ---------------------------------------------------------------------------
  // Request: attach access token
  // ---------------------------------------------------------------------------

  @override
  void onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    if (_isPublicRoute(options.path)) {
      return handler.next(options);
    }

    final token = await _storage.read(key: 'access_token');
    if (token != null) {
      options.headers['Authorization'] = 'Bearer $token';
    }

    return handler.next(options);
  }

  // ---------------------------------------------------------------------------
  // Error: handle 401 with silent refresh + retry
  // ---------------------------------------------------------------------------

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) async {
    final options = err.requestOptions;
    final isUnauthorized = err.response?.statusCode == 401;
    final hasRetried = options.extra[_kRetryFlag] == true;

    // Only intercept 401s on non-public routes that haven't been retried.
    if (!isUnauthorized ||
        _isPublicRoute(options.path) ||
        hasRetried ||
        _isWrongPin(err)) {
      return handler.next(err);
    }

    // Attempt silent token refresh.
    final isRefreshed = await _silentRefresh();

    if (!isRefreshed) {
      // Both tokens are invalid. Handle expired session gracefully.
      _handleFullyExpiredSession();
      return handler.next(err);
    }

    // Token refreshed — retry the original request transparently.
    try {
      final response = await _retryRequest(options);
      return handler.resolve(response);
    } on DioException catch (retryError) {
      return handler.next(retryError);
    } catch (_) {
      return handler.next(err);
    }
  }

  // ---------------------------------------------------------------------------
  // Silent token refresh (coalesced)
  // ---------------------------------------------------------------------------

  Future<bool> _silentRefresh() async {
    // If another request is already refreshing, wait for that result.
    if (_refreshCompleter != null) {
      return _refreshCompleter!.future;
    }

    final completer = Completer<bool>();
    _refreshCompleter = completer;

    try {
      final refreshToken = await _storage.read(key: 'refresh_token');
      if (refreshToken == null) {
        completer.complete(false);
        return false;
      }

      // Use a clean Dio instance so refresh itself is never intercepted.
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
        completer.complete(false);
        return false;
      }

      // Persist new tokens.
      await _storage.write(key: 'access_token', value: newAccessToken);
      await _storage.write(key: 'refresh_token', value: newRefreshToken);

      // Sync the AuthController state if it's available.
      if (Get.isRegistered<AuthController>()) {
        final authController = Get.find<AuthController>();
        authController.isAuthenticated.value = true;
      }

      completer.complete(true);
      return true;
    } catch (e) {
      completer.complete(false);
      return false;
    } finally {
      _refreshCompleter = null;
    }
  }

  // ---------------------------------------------------------------------------
  // Retry the original request with the refreshed token
  // ---------------------------------------------------------------------------

  Future<Response<dynamic>> _retryRequest(RequestOptions original) async {
    final token = await _storage.read(key: 'access_token');
    final headers = Map<String, dynamic>.from(original.headers);

    if (token != null) {
      headers['Authorization'] = 'Bearer $token';
    }

    final extra = Map<String, dynamic>.from(original.extra);
    extra[_kRetryFlag] = true;

    return dio.request<dynamic>(
      original.path,
      data: original.data,
      queryParameters: original.queryParameters,
      cancelToken: original.cancelToken,
      options: Options(
        method: original.method,
        headers: headers,
        extra: extra,
        responseType: original.responseType,
        contentType: original.contentType,
        sendTimeout: original.sendTimeout,
        receiveTimeout: original.receiveTimeout,
        followRedirects: original.followRedirects,
        receiveDataWhenStatusError: original.receiveDataWhenStatusError,
        validateStatus: original.validateStatus,
        requestEncoder: original.requestEncoder,
        responseDecoder: original.responseDecoder,
        listFormat: original.listFormat,
      ),
      onSendProgress: original.onSendProgress,
      onReceiveProgress: original.onReceiveProgress,
    );
  }

  // ---------------------------------------------------------------------------
  // Expired session handling
  // ---------------------------------------------------------------------------

  /// Called when BOTH access token and refresh token are invalid.
  /// Only navigates to login if the user is NOT on splash or app_lock.
  void _handleFullyExpiredSession() {
    final currentRoute = Get.currentRoute;

    // Never hijack navigation on these screens:
    // - Splash: it handles its own routing
    // - App lock: user is authenticating locally; token refresh will happen
    //   once they reach the dashboard
    // - Login/Register/OTP: user is already in the auth flow
    final protectedRoutes = {
      '/splash',
      '/app-lock',
      '/login',
      '/register',
      '/otp',
      '/pin-setup',
      '/pin-verify',
      '/balance-setup',
      '/onboarding',
    };

    if (currentRoute.isEmpty || protectedRoutes.contains(currentRoute)) {
      // Silently clear tokens; let the current screen's controller decide.
      _storage.delete(key: 'access_token');
      return;
    }

    // User is on an active app screen and both tokens are dead.
    // Clear session and navigate to login.
    if (Get.isRegistered<AuthController>()) {
      Get.find<AuthController>().clearSession(navigateToLogin: true);
    } else {
      _storage.delete(key: 'access_token');
      _storage.delete(key: 'refresh_token');
      Get.offAllNamed(Routes.LOGIN);
    }
  }

  // ---------------------------------------------------------------------------
  // Helpers
  // ---------------------------------------------------------------------------

  /// A wrong PIN is also a 401. Retrying it would count one mistake twice
  /// towards the lockout, and the login itself is fine.
  bool _isWrongPin(DioException err) {
    final data = err.response?.data;
    return data is Map && (data['detail']?.toString().startsWith('Invalid PIN') ?? false);
  }

  bool _isPublicRoute(String path) {
    return path.contains('/auth/login') ||
        path.contains('/auth/register') ||
        path.contains('/auth/refresh') ||
        path.contains('/auth/logout') ||
        path.contains('/auth/verify-email') ||
        path.contains('/auth/resend-otp') ||
        path.contains('/auth/google/token');
  }
}
