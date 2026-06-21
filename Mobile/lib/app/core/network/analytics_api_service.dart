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

  Future<Map<String, dynamic>> getCategoryDetail(String categoryId) async {
    try {
      final response = await dio.get('/v1/analytics/category-detail/$categoryId');
      return response.data as Map<String, dynamic>;
    } catch (e) {
      throw Exception('Failed to load category detail: $e');
    }
  }
}

