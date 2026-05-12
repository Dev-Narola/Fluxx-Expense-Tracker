import 'package:uuid/uuid.dart';
import 'package:hive_ce/hive.dart';
import '../../core/services/connectivity_service.dart';
import '../../core/services/sync_service.dart';
import '../models/sync_operation.dart';
import '../models/transaction.dart';
import '../providers/transactions_provider.dart';
import 'package:get/get.dart';
import 'package:collection/collection.dart';

class TransactionsRepository {
  static const _boxName = 'cached_transactions';
  
  TransactionsRepository({
    required this.provider,
    required this.connectivity,
    required this.syncService,
  });

  final TransactionsProvider provider;
  final ConnectivityService connectivity;
  final SyncService syncService;

  Future<Box<Transaction>> _getBox() async {
    return await Hive.openBox<Transaction>(_boxName);
  }

  Future<List<dynamic>> getExpenses({int skip = 0, int limit = 20}) async {
    final box = await _getBox();
    
    if (!connectivity.isConnected.value) {
      final cached = box.values.toList()
        ..sort((a, b) => b.date.compareTo(a.date));
      return cached.map((e) => e.toJson()).toList();
    }

    try {
      final data = await provider.getExpenses(skip: skip, limit: limit);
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
    return provider.getExpenses(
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
    return provider.getExpense(id);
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
        final newTx = Transaction.fromJson({
          ...data,
          'id': id,
          'synced': false,
        });
        await box.put(id, newTx); // Use put with ID for consistency
      } catch (e) {
        // Optimistic UI update failed
      }
      
      return {'id': id, ...data, 'synced': false};
    }
    return provider.createExpense(data);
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
    return provider.updateExpense(id, data);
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
    return provider.deleteExpense(id);
  }

  Future<Map<String, dynamic>> uploadBill(String id, String filePath) {
    // Bill upload usually requires online. Queuing large files in Hive is not recommended.
    return provider.uploadBill(id, filePath);
  }

  Future<void> removeBill(String id) {
    return provider.removeBill(id);
  }
}
