import 'package:uuid/uuid.dart';
import 'package:hive_ce/hive.dart';

import 'package:flux/app/core/network/expense_category_api_service.dart';
import 'package:flux/app/core/services/connectivity_service.dart';
import 'package:flux/app/core/services/sync_service.dart';
import 'package:flux/data/models/sync_operation.dart';
import 'package:flux/app/core/services/hive_crypto.dart';

class BudgetRepository {
  BudgetRepository({
    required this.apiService,
    required this.connectivity,
    required this.syncService,
  });

  final ExpenseCategoryApiService apiService;
  final ConnectivityService connectivity;
  final SyncService syncService;

  static const _boxName = 'cached_categories';

  Future<Box> _getBox() async {
    return await Hive.openBox(_boxName, encryptionCipher: hiveCipher);
  }

  Future<List<dynamic>> getCategories({bool summary = false}) async {
    final box = await _getBox();

    if (!connectivity.isConnected.value) {
      return box.get('list', defaultValue: []) as List<dynamic>;
    }

    try {
      final data = await apiService.getCategories(summary: summary);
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
    return apiService.createCategory(data);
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
    return apiService.updateCategory(id, data);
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
    return apiService.deleteCategory(id);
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
    return apiService.setBudget(id, budget);
  }
}
