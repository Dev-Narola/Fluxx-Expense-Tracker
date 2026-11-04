import 'package:dio/dio.dart';

import 'package:flux/app/core/network/auth_api_service.dart';

class AuthRepository {
  AuthRepository({required this.apiService, required this.dio});

  final AuthApiService apiService;
  final Dio dio;

  Future<Map<String, dynamic>> register(
    String name,
    String email,
    String password,
    String phone,
  ) {
    return apiService.register(name, email, password, phone);
  }

  Future<Map<String, dynamic>> verifyEmail(String email, String otp) {
    return apiService.verifyEmail(email, otp);
  }

  Future<Map<String, dynamic>> login(String email, String password) {
    return apiService.login(email, password);
  }

  Future<Map<String, dynamic>> refreshToken(String refreshToken) {
    return apiService.refreshToken(refreshToken);
  }

  Future<void> logout(String refreshToken) {
    return apiService.logout(refreshToken);
  }

  Future<void> resendOtp(String email) {
    return apiService.resendOtp(email);
  }

  Future<Map<String, dynamic>> verifyPin(String pin) {
    return apiService.verifyPin(pin);
  }

  Future<Map<String, dynamic>> googleSignIn(String idToken) {
    return apiService.googleSignIn(idToken);
  }

  Future<void> setupPin(String pin) async {
    // Body, not query: URLs end up in server logs.
    await dio.post('/v1/auth/setup-pin', data: {'pin': pin});
  }

  Future<Map<String, dynamic>> getMe() {
    return apiService.getMe();
  }

  Future<Map<String, dynamic>> updateProfile({String? name, String? phone}) {
    return apiService.updateProfile(name: name, phone: phone);
  }

  Future<Map<String, dynamic>> uploadAvatar(String filePath) {
    return apiService.uploadAvatar(filePath);
  }

  Future<void> forgotPassword(String email) => apiService.forgotPassword(email);

  Future<void> resetPassword(String email, String otp, String newPassword) =>
      apiService.resetPassword(email, otp, newPassword);

  Future<void> changePassword(String currentPassword, String newPassword) =>
      apiService.changePassword(currentPassword, newPassword);

  Future<void> deleteAccount({String? password, String? refreshToken}) =>
      apiService.deleteAccount(password: password, refreshToken: refreshToken);
}
