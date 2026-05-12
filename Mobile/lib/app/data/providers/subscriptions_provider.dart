import 'package:dio/dio.dart';

import '../../../data/services/subscription_api_service.dart';

class SubscriptionsProvider extends SubscriptionApiService {
  SubscriptionsProvider(Dio dio) : super(dio);
}
