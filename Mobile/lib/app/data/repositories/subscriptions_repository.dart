import 'package:uuid/uuid.dart';
import '../../core/services/connectivity_service.dart';
import '../../core/services/sync_service.dart';
import '../models/sync_operation.dart';
import '../providers/subscriptions_provider.dart';

class SubscriptionsRepository {
  SubscriptionsRepository({
    required this.provider,
    required this.connectivity,
    required this.syncService,
  });

  final SubscriptionsProvider provider;
  final ConnectivityService connectivity;
  final SyncService syncService;

  Future<List<dynamic>> getSubscriptions() {
    return provider.getSubscriptions();
  }

  Future<List<dynamic>> getUpcoming() {
    return provider.getUpcoming();
  }

  Future<Map<String, dynamic>> getSummary() {
    return provider.getSummary();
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
    return provider.createSubscription(data);
  }

  Future<Map<String, dynamic>> getSubscription(String id) {
    return provider.getSubscription(id);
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
    return provider.updateSubscription(id, data);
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
    return provider.deleteSubscription(id);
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
    return provider.changeStatus(id, newStatus);
  }
}
