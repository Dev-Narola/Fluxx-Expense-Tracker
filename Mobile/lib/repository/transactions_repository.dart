import 'package:uuid/uuid.dart';
import 'package:hive_ce/hive.dart';
import 'package:collection/collection.dart';

import 'package:flux/app/core/network/expense_category_api_service.dart';
import 'package:flux/app/core/services/connectivity_service.dart';
import 'package:flux/app/core/services/sync_service.dart';
import 'package:flux/data/models/sync_operation.dart';
import 'package:flux/data/models/transaction.dart';
import 'package:flux/app/core/services/hive_crypto.dart';

class TransactionsRepository {
  static const _boxName = 'cached_transactions';

  TransactionsRepository({
    required this.apiService,
    required this.connectivity,
    required this.syncService,
  });

  final ExpenseApiService apiService;
  final ConnectivityService connectivity;
  final SyncService syncService;

  Future<Box<Transaction>> _getBox() async {
    return await Hive.openBox<Transaction>(_boxName, encryptionCipher: hiveCipher);
  }

  Future<List<dynamic>> getExpenses({int skip = 0, int limit = 20}) async {
    final box = await _getBox();

    if (!connectivity.isConnected.value) {
      final cached = box.values.toList()
        ..sort((a, b) => b.date.compareTo(a.date));
      return cached.map((e) => e.toJson()).toList();
    }

    try {
      final data = await apiService.getExpenses(skip: skip, limit: limit);
      if (skip == 0) {
        await box.clear();
        for (var item in data) {
          try {
            await box.add(Transaction.fromJson(item));
          } catch (e) {
            // Silently ignore malformed items
          }
        }
      }
      return data;
    } catch (e) {
      return box.values.map((e) => e.toJson()).toList();
    }
  }

  Future<List<dynamic>> getExpensesInRange({
    required DateTime start,
    required DateTime end,
    String? categoryId,
  }) {
    return apiService.getExpenses(
      startDate: start.toIso8601String(),
      endDate: end.toIso8601String(),
      categoryId: categoryId,
      limit: 1000,
    );
  }

  Future<Map<String, dynamic>> getExpense(String id) async {
    if (!connectivity.isConnected.value) {
      final box = await _getBox();
      final item = box.values.firstWhereOrNull((e) => e.id == id);
      if (item != null) return item.toJson();
    }
    return apiService.getExpense(id);
  }

  Future<Map<String, dynamic>> createExpense(Map<String, dynamic> data) async {
    if (!connectivity.isConnected.value) {
      final id = const Uuid().v4();
      final operation = SyncOperation(
        id: id,
        path: '/v1/expenses',
        method: 'POST',
        body: data,
        createdAt: DateTime.now(),
        targetBox: 'cached_transactions',
        targetId: id,
      );
      await syncService.enqueue(operation);

      final box = await _getBox();
      try {
        final newTx = Transaction.fromJson({'id': id, ...data, 'synced': false});
        await box.put(id, newTx);
      } catch (e) {
        // Optimistic UI update failed
      }

      return {'id': id, ...data, 'synced': false};
    }
    return apiService.createExpense(data);
  }

  Future<void> createExpenses(List<Map<String, dynamic>> dataList) async {
    for (final data in dataList) {
      await createExpense(data);
    }
  }

  Future<Map<String, dynamic>> updateExpense(
    String id,
    Map<String, dynamic> data,
  ) async {
    if (!connectivity.isConnected.value) {
      final opId = const Uuid().v4();
      final operation = SyncOperation(
        id: opId,
        path: '/v1/expenses/$id',
        method: 'PUT',
        body: data,
        createdAt: DateTime.now(),
        targetBox: _boxName,
        targetId: id,
      );
      await syncService.enqueue(operation);

      final box = await _getBox();
      final existing = box.get(id);
      if (existing != null) {
        final updated = Transaction.fromJson({
          ...existing.toJson(),
          ...data,
          'id': id,
          'synced': false,
        });
        await box.put(id, updated);
      }

      return {'id': id, ...data, 'synced': false};
    }
    return apiService.updateExpense(id, data);
  }

  Future<void> deleteExpense(String id) async {
    if (!connectivity.isConnected.value) {
      final opId = const Uuid().v4();
      final operation = SyncOperation(
        id: opId,
        path: '/v1/expenses/$id',
        method: 'DELETE',
        body: {},
        createdAt: DateTime.now(),
      );
      await syncService.enqueue(operation);
      return;
    }
    return apiService.deleteExpense(id);
  }

  Future<Map<String, dynamic>> uploadBill(String id, String filePath) {
    // Bill upload usually requires online. Queuing large files in Hive is not recommended.
    return apiService.uploadBill(id, filePath);
  }

  Future<void> removeBill(String id) {
    return apiService.removeBill(id);
  }

  Future<List<dynamic>> getCategories() async =>
      (await apiService.dio.get('/v1/categories')).data as List<dynamic>;

  Future<List<dynamic>> getDeletedExpenses() => apiService.getDeletedExpenses();

  Future<void> restoreExpense(String id) => apiService.restoreExpense(id);

  Future<List<dynamic>> getRecurringExpenses() => apiService.getRecurringExpenses();

  Future<Map<String, dynamic>> updateRecurrence(String id, Map<String, dynamic> data) =>
      apiService.updateRecurrence(id, data);

  Future<void> cancelRecurrence(String id) => apiService.cancelRecurrence(id);
}
