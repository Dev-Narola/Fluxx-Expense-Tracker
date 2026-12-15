import 'package:dio/dio.dart';
import 'package:get/get.dart' show Get, Inst;
import 'package:flux/app/core/services/settings_service.dart';

class AuthApiService {
  final Dio dio;

  AuthApiService(this.dio);

  /// Country, currency and time zone for a new account: numbers, amounts and reminder
  /// times then work for people outside India too.
  Map<String, dynamic> _locale() {
    if (!Get.isRegistered<SettingsService>()) return {};
    final settings = Get.find<SettingsService>();
    return {'country': settings.country, 'currency': settings.code, 'timezone': ?settings.timeZone};
  }

  Future<Map<String, dynamic>> register(
    String name,
    String email,
    String password,
    String phone,
  ) async {
    final response = await dio.post(
      '/v1/auth/register',
      data: {
        'name': name,
        'email': email,
        'password': password,
        'phone': phone,
        'auth_provider': 'email',
        ..._locale(),
        // The sign-up form can't be sent without ticking the Terms and Privacy box.
        'accepted_terms': true,
      },
    );
    return response.data;
  }

  Future<Map<String, dynamic>> verifyEmail(String email, String otp) async {
    final response = await dio.post(
      '/v1/auth/verify-email',
      data: {'email': email, 'otp': otp},
    );
    return response.data;
  }

  Future<Map<String, dynamic>> login(String email, String password) async {
    final response = await dio.post(
      '/v1/auth/login',
      data: {'email': email, 'password': password},
    );
    return response.data;
  }

  Future<Map<String, dynamic>> refreshToken(String refreshToken) async {
    // Body, not query string, so the token never lands in server access logs.
    final response = await dio.post(
      '/v1/auth/refresh',
      data: {'refresh_token': refreshToken},
    );
    return response.data;
  }

  Future<void> logout(String refreshToken) async {
    await dio.post(
      '/v1/auth/logout',
      data: {'refresh_token': refreshToken},
    );
  }

  Future<void> resendOtp(String email) async {
    await dio.post(
      '/v1/auth/resend-otp',
      data: {'email': email},
    );
  }

  Future<Map<String, dynamic>> verifyPin(String pin) async {
    final response = await dio.post(
      '/v1/auth/verify-pin',
      data: {'pin': pin}, // Body, not query: URLs end up in server logs.
    );
    return response.data;
  }

  Future<Map<String, dynamic>> googleSignIn(String idToken) async {
    final response = await dio.post(
      '/v1/auth/google/token',
      // Body, not query: URLs end up in server logs. The sign-in screen says continuing
      // means agreeing to the Terms and Privacy Policy.
      data: {'id_token': idToken, ..._locale(), 'accepted_terms': true},
    );
    return response.data;
  }

  Future<Map<String, dynamic>> getMe() async {
    final response = await dio.get('/v1/auth/me');
    return response.data;
  }

  Future<Map<String, dynamic>> updateProfile({
    String? name,
    String? phone,
    double? lowBalanceThreshold,
    String? currency,
    String? timezone,
  }) async {
    final response = await dio.put(
      '/v1/auth/update-profile',
      data: {
        'name': ?name,
        'phone': ?phone,
        'low_balance_threshold': ?lowBalanceThreshold,
        'currency': ?currency,
        'timezone': ?timezone,
      },
    );
    return response.data;
  }

  Future<Map<String, dynamic>> uploadAvatar(String filePath) async {
    final formData = FormData.fromMap({
      'file': await MultipartFile.fromFile(
        filePath,
        filename: filePath.split('/').last,
      ),
    });

    final response = await dio.post(
      '/v1/auth/upload-avatar',
      data: formData,
    );
    return response.data;
  }

  Future<void> forgotPassword(String email) async {
    await dio.post('/v1/auth/forgot-password', data: {'email': email});
  }

  Future<void> resetPassword(String email, String otp, String newPassword) async {
    await dio.post(
      '/v1/auth/reset-password',
      data: {'email': email, 'otp': otp, 'new_password': newPassword},
    );
  }

  Future<void> changePassword(String currentPassword, String newPassword) async {
    await dio.post(
      '/v1/auth/change-password',
      data: {'current_password': currentPassword, 'new_password': newPassword},
    );
  }

  Future<void> deleteAccount({String? password, String? refreshToken}) async {
    await dio.delete(
      '/v1/auth/account',
      data: {'password': ?password, 'refresh_token': ?refreshToken},
    );
  }
}
