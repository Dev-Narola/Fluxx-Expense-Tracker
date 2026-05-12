import 'package:dio/dio.dart';

import '../providers/auth_provider.dart';

class AuthRepository {
  AuthRepository({required this.provider, required this.dio});

  final AuthProvider provider;
  final Dio dio;

  Future<Map<String, dynamic>> register(
    String name,
    String email,
    String password,
  ) {
    return provider.register(name, email, password);
  }

  Future<Map<String, dynamic>> verifyEmail(String email, String otp) {
    return provider.verifyEmail(email, otp);
  }

  Future<Map<String, dynamic>> login(String email, String password) {
    return provider.login(email, password);
  }

  Future<Map<String, dynamic>> refreshToken(String refreshToken) {
    return provider.refreshToken(refreshToken);
  }

  Future<void> logout(String refreshToken) {
    return provider.logout(refreshToken);
  }

  Future<void> resendOtp(String email) {
    return provider.resendOtp(email);
  }

  Future<Map<String, dynamic>> verifyPin(String pin) {
    return provider.verifyPin(pin);
  }

  Future<Map<String, dynamic>> googleSignIn(String idToken) {
    return provider.googleSignIn(idToken);
  }

  Future<void> setupPin(String pin) async {
    await dio.post('/v1/auth/setup-pin', queryParameters: {'pin': pin});
  }

  Future<Map<String, dynamic>> getMe() {
    return provider.getMe();
  }

  Future<Map<String, dynamic>> updateProfile({String? name, String? phone}) {
    return provider.updateProfile(name: name, phone: phone);
  }

  Future<Map<String, dynamic>> uploadAvatar(String filePath) {
    return provider.uploadAvatar(filePath);
  }
}
