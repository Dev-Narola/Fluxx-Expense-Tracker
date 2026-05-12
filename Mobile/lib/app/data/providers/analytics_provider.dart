import 'package:dio/dio.dart';

import '../../../data/services/analytics_api_service.dart';

class AnalyticsProvider extends AnalyticsApiService {
  AnalyticsProvider(Dio dio) : super(dio);
}
