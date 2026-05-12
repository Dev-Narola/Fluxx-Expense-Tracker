import 'package:dio/dio.dart';

import '../../../data/services/auth_api_service.dart';

class AuthProvider extends AuthApiService {
  AuthProvider(Dio dio) : super(dio);
}
