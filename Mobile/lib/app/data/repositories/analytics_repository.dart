import '../providers/analytics_provider.dart';

class AnalyticsRepository {
  AnalyticsRepository({required this.provider});

  final AnalyticsProvider provider;

  Future<Map<String, dynamic>> getOverview({int? month, int? year}) {
    return provider.getOverview(month: month, year: year);
  }

  Future<Map<String, dynamic>> getByCategory({int? month, int? year}) {
    return provider.getByCategory(month: month, year: year);
  }

  Future<Map<String, dynamic>> getDaily({int? month, int? year}) {
    return provider.getDaily(month: month, year: year);
  }

  Future<Map<String, dynamic>> getTrends() {
    return provider.getTrends();
  }

  Future<List<dynamic>> getInsights() {
    return provider.getInsights();
  }

  Future<Map<String, dynamic>> getCategoryDetail(String categoryId) {
    return provider.getCategoryDetail(categoryId);
  }
}
