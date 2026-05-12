import 'package:uuid/uuid.dart';
import 'package:hive_ce/hive.dart';
import '../../core/services/connectivity_service.dart';
import '../../core/services/sync_service.dart';
import '../models/sync_operation.dart';
import '../providers/budget_provider.dart';

class BudgetRepository {
  BudgetRepository({
    required this.provider,
    required this.connectivity,
    required this.syncService,
  });

  final BudgetProvider provider;
  final ConnectivityService connectivity;
  final SyncService syncService;

  static const _boxName = 'cached_categories';

  Future<Box> _getBox() async {
    return await Hive.openBox(_boxName);
  }

  Future<List<dynamic>> getCategories({bool summary = false}) async {
    final box = await _getBox();

    if (!connectivity.isConnected.value) {
      return box.get('list', defaultValue: []) as List<dynamic>;
    }

    try {
      final data = await provider.getCategories(summary: summary);
      await box.put('list', data);
      return data;
    } catch (e) {
      return box.get('list', defaultValue: []) as List<dynamic>;
    }
  }

  Future<Map<String, dynamic>> createCategory(Map<String, dynamic> data) async {
    if (!connectivity.isConnected.value) {
      final id = const Uuid().v4();
      final operation = SyncOperation(
        id: id,
        path: '/v1/categories',
        method: 'POST',
        body: data,
        createdAt: DateTime.now(),
      );
      await syncService.enqueue(operation);
      return {'id': id, ...data, 'synced': false};
    }
    return provider.createCategory(data);
  }

  Future<void> updateCategory(String id, Map<String, dynamic> data) async {
    if (!connectivity.isConnected.value) {
      final opId = const Uuid().v4();
      final operation = SyncOperation(
        id: opId,
        path: '/v1/categories/$id',
        method: 'PUT',
        body: data,
        createdAt: DateTime.now(),
      );
      await syncService.enqueue(operation);
      return;
    }
    return provider.updateCategory(id, data);
  }

  Future<void> deleteCategory(String id) async {
    if (!connectivity.isConnected.value) {
      final opId = const Uuid().v4();
      final operation = SyncOperation(
        id: opId,
        path: '/v1/categories/$id',
        method: 'DELETE',
        body: {},
        createdAt: DateTime.now(),
      );
      await syncService.enqueue(operation);
      return;
    }
    return provider.deleteCategory(id);
  }

  Future<void> setBudget(String id, double budget) async {
    if (!connectivity.isConnected.value) {
      final opId = const Uuid().v4();
      final operation = SyncOperation(
        id: opId,
        path: '/v1/categories/$id/budget',
        method: 'PUT',
        body: {'budget': budget},
        createdAt: DateTime.now(),
      );
      await syncService.enqueue(operation);
      return;
    }
    return provider.setBudget(id, budget);
  }
}
