import 'package:flux/app/core/network/analytics_api_service.dart';

class AnalyticsRepository {
  AnalyticsRepository({required this.apiService});

  final AnalyticsApiService apiService;

  Future<Map<String, dynamic>> getOverview({int? month, int? year}) {
    return apiService.getOverview(month: month, year: year);
  }

  Future<Map<String, dynamic>> getByCategory({int? month, int? year}) {
    return apiService.getByCategory(month: month, year: year);
  }

  Future<Map<String, dynamic>> getDaily({int? month, int? year}) {
    return apiService.getDaily(month: month, year: year);
  }

  Future<Map<String, dynamic>> getTrends() {
    return apiService.getTrends();
  }

  Future<List<dynamic>> getInsights() {
    return apiService.getInsights();
  }

  Future<Map<String, dynamic>> getHome() => apiService.getHome();

  Future<Map<String, dynamic>> getPaymentMethods({int? month, int? year}) =>
      apiService.getPaymentMethods(month: month, year: year);

  Future<Map<String, dynamic>> getSubscriptionAnalytics() => apiService.getSubscriptionAnalytics();

  Future<Map<String, dynamic>> getCategoryDetail(String categoryId) {
    return apiService.getCategoryDetail(categoryId);
  }
}
