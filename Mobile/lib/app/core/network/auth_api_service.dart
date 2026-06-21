import 'package:dio/dio.dart';

class AuthApiService {
  final Dio dio;

  AuthApiService(this.dio);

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
      },
    );
    return response.data;
  }

  Future<Map<String, dynamic>> verifyEmail(String email, String otp) async {
    final response = await dio.post(
      '/v1/auth/verify-email',
      queryParameters: {'email': email, 'otp': otp},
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
    final response = await dio.post(
      '/v1/auth/refresh',
      queryParameters: {'refresh_token': refreshToken},
    );
    return response.data;
  }

  Future<void> logout(String refreshToken) async {
    await dio.post(
      '/v1/auth/logout',
      queryParameters: {'refresh_token': refreshToken},
    );
  }

  Future<void> resendOtp(String email) async {
    await dio.post(
      '/v1/auth/resend-otp',
      queryParameters: {'email': email},
    );
  }

  Future<Map<String, dynamic>> verifyPin(String pin) async {
    final response = await dio.post(
      '/v1/auth/verify-pin',
      queryParameters: {'pin': pin},
    );
    return response.data;
  }

  Future<Map<String, dynamic>> googleSignIn(String idToken) async {
    final response = await dio.post(
      '/v1/auth/google/token',
      queryParameters: {'id_token': idToken},
    );
    return response.data;
  }

  Future<Map<String, dynamic>> getMe() async {
    final response = await dio.get('/v1/auth/me');
    return response.data;
  }

  Future<Map<String, dynamic>> updateProfile({String? name, String? phone}) async {
    final response = await dio.put(
      '/v1/auth/update-profile',
      data: {
        'name': ?name,
        'phone': ?phone,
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
}

