import 'package:dio/dio.dart';

class AnalyticsApiService {
  final Dio dio;

  AnalyticsApiService(this.dio);

  Future<Map<String, dynamic>> getOverview({int? month, int? year}) async {
    try {
      final params = <String, dynamic>{};
      if (month != null) params['month'] = month;
      if (year != null) params['year'] = year;
      final response = await dio.get('/v1/analytics/overview', queryParameters: params);
      return response.data as Map<String, dynamic>;
    } catch (e) {
      throw Exception('Failed to load analytics overview: $e');
    }
  }

  Future<Map<String, dynamic>> getByCategory({int? month, int? year}) async {
    try {
      final params = <String, dynamic>{};
      if (month != null) params['month'] = month;
      if (year != null) params['year'] = year;
      final response = await dio.get('/v1/analytics/by-category', queryParameters: params);
      return response.data as Map<String, dynamic>;
    } catch (e) {
      throw Exception('Failed to load category analytics: $e');
    }
  }

  Future<Map<String, dynamic>> getDaily({int? month, int? year}) async {
    try {
      final params = <String, dynamic>{};
      if (month != null) params['month'] = month;
      if (year != null) params['year'] = year;
      final response = await dio.get('/v1/analytics/daily', queryParameters: params);
      return response.data as Map<String, dynamic>;
    } catch (e) {
      throw Exception('Failed to load daily analytics: $e');
    }
  }

  Future<Map<String, dynamic>> getTrends() async {
    try {
      final response = await dio.get('/v1/analytics/trends');
      return response.data as Map<String, dynamic>;
    } catch (e) {
      throw Exception('Failed to load trends: $e');
    }
  }

  Future<List<dynamic>> getInsights() async {
    try {
      final response = await dio.get('/v1/analytics/insights');
      return response.data as List<dynamic>;
    } catch (e) {
      throw Exception('Failed to load insights: $e');
    }
  }

  /// Everything the Home screen shows (G1).
  Future<Map<String, dynamic>> getHome() async {
    final response = await dio.get('/v1/analytics/home');
    return Map<String, dynamic>.from(response.data as Map);
  }

  /// Spending per payment method (G3).
  Future<Map<String, dynamic>> getPaymentMethods({int? month, int? year}) async {
    final response = await dio.get(
      '/v1/analytics/payment-methods',
      queryParameters: {'month': ?month, 'year': ?year},
    );
    return Map<String, dynamic>.from(response.data as Map);
  }

  /// Timeline, by cost and the 60-day renewal calendar (G2).
  Future<Map<String, dynamic>> getSubscriptionAnalytics() async {
    final response = await dio.get('/v1/analytics/subscriptions');
    return Map<String, dynamic>.from(response.data as Map);
  }

  Future<Map<String, dynamic>> getCategoryDetail(String categoryId) async {
    try {
      final response = await dio.get('/v1/analytics/category-detail/$categoryId');
      return response.data as Map<String, dynamic>;
    } catch (e) {
      throw Exception('Failed to load category detail: $e');
    }
  }
}

