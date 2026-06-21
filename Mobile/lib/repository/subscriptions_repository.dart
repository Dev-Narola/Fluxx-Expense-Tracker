import 'package:uuid/uuid.dart';

import 'package:flux/app/core/network/subscription_api_service.dart';
import 'package:flux/app/core/services/connectivity_service.dart';
import 'package:flux/app/core/services/sync_service.dart';
import 'package:flux/data/models/sync_operation.dart';

class SubscriptionsRepository {
  SubscriptionsRepository({
    required this.apiService,
    required this.connectivity,
    required this.syncService,
  });

  final SubscriptionApiService apiService;
  final ConnectivityService connectivity;
  final SyncService syncService;

  Future<List<dynamic>> getSubscriptions() {
    return apiService.getSubscriptions();
  }

  Future<List<dynamic>> getUpcoming() {
    return apiService.getUpcoming();
  }

  Future<Map<String, dynamic>> getSummary() {
    return apiService.getSummary();
  }

  Future<Map<String, dynamic>> createSubscription(Map<String, dynamic> data) async {
    if (!connectivity.isConnected.value) {
      final id = const Uuid().v4();
      final operation = SyncOperation(
        id: id,
        path: '/v1/subscriptions/',
        method: 'POST',
        body: data,
        createdAt: DateTime.now(),
      );
      await syncService.enqueue(operation);
      return {'id': id, ...data, 'synced': false};
    }
    return apiService.createSubscription(data);
  }

  Future<Map<String, dynamic>> getSubscription(String id) {
    return apiService.getSubscription(id);
  }

  Future<void> updateSubscription(String id, Map<String, dynamic> data) async {
    if (!connectivity.isConnected.value) {
      final opId = const Uuid().v4();
      final operation = SyncOperation(
        id: opId,
        path: '/v1/subscriptions/$id',
        method: 'PUT',
        body: data,
        createdAt: DateTime.now(),
      );
      await syncService.enqueue(operation);
      return;
    }
    return apiService.updateSubscription(id, data);
  }

  Future<void> deleteSubscription(String id) async {
    if (!connectivity.isConnected.value) {
      final opId = const Uuid().v4();
      final operation = SyncOperation(
        id: opId,
        path: '/v1/subscriptions/$id',
        method: 'DELETE',
        body: {},
        createdAt: DateTime.now(),
      );
      await syncService.enqueue(operation);
      return;
    }
    return apiService.deleteSubscription(id);
  }

  Future<void> changeStatus(String id, String newStatus) async {
    if (!connectivity.isConnected.value) {
      final opId = const Uuid().v4();
      final operation = SyncOperation(
        id: opId,
        path: '/v1/subscriptions/$id/status',
        method: 'PATCH',
        body: {'status': newStatus},
        createdAt: DateTime.now(),
      );
      await syncService.enqueue(operation);
      return;
    }
    return apiService.changeStatus(id, newStatus);
  }
}
