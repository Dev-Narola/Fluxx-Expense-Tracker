import 'package:dio/dio.dart';

class SubscriptionApiService {
  final Dio dio;

  SubscriptionApiService(this.dio);

  Future<List<dynamic>> getSubscriptions() async {
    final response = await dio.get('/v1/subscriptions/');
    return response.data;
  }

  Future<List<dynamic>> getUpcoming() async {
    final response = await dio.get('/v1/subscriptions/upcoming');
    return response.data;
  }

  Future<Map<String, dynamic>> getSummary() async {
    final response = await dio.get('/v1/subscriptions/summary');
    return response.data;
  }

  Future<Map<String, dynamic>> createSubscription(Map<String, dynamic> data) async {
    final response = await dio.post('/v1/subscriptions/', data: data);
    return response.data;
  }

  Future<Map<String, dynamic>> getSubscription(String id) async {
    final response = await dio.get('/v1/subscriptions/$id');
    return response.data;
  }

  Future<void> updateSubscription(String id, Map<String, dynamic> data) async {
    await dio.put('/v1/subscriptions/$id', data: data);
  }

  Future<void> deleteSubscription(String id) async {
    await dio.delete('/v1/subscriptions/$id');
  }

  Future<void> changeStatus(String id, String newStatus) async {
    await dio.patch('/v1/subscriptions/$id/status', data: {'status': newStatus});
  }
}

