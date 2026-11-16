import 'package:get/get.dart' hide Response;
import 'package:hive_ce/hive.dart';
import 'package:dio/dio.dart';
import 'connectivity_service.dart';
import 'package:flux/data/models/sync_operation.dart';
import 'package:flux/app/core/services/hive_crypto.dart';

class SyncService extends GetxService {
  static const _boxName = 'pending_sync';
  late Box<SyncOperation> _box;
  final _connectivity = Get.find<ConnectivityService>();
  final _dio = Get.find<Dio>();

  final isSyncing = false.obs;
  final syncingIds = <String>{}.obs;
  final failedOperations = <SyncOperation>[].obs;

  Future<SyncService> init() async {
    _box = await Hive.openBox<SyncOperation>(_boxName, encryptionCipher: hiveCipher);
    
    // Listen for connectivity changes to trigger sync
    ever(_connectivity.isConnected, (bool connected) {
      if (connected) {
        processQueue();
      }
    });
    
    return this;
  }

  Future<void> enqueue(SyncOperation operation) async {
    await _box.put(operation.id, operation);
    if (_connectivity.isConnected.value) {
      processQueue();
    }
  }

  Future<void> retryFailedOperation(SyncOperation op) async {
    failedOperations.remove(op);
    final success = await _executeOperation(op);
    if (success) {
      // Operation succeeded
    } else {
      op.retryCount = 0; // Reset for another set of retries?
      failedOperations.add(op);
    }
  }

  Future<void> processQueue() async {
    if (_box.isEmpty) return;
    if (!_connectivity.isConnected.value) return;
    if (isSyncing.value) return;

    isSyncing.value = true;
    try {
      final operations = _box.values.toList()
        ..sort((a, b) => a.createdAt.compareTo(b.createdAt));

      for (final op in operations) {
        syncingIds.add(op.id);
        final success = await _executeOperation(op);
        syncingIds.remove(op.id);
        
        if (success) {
          await _box.delete(op.id);
          failedOperations.removeWhere((e) => e.id == op.id);
          await _updateTargetSynced(op);
        } else {
          op.retryCount++;
          if (op.retryCount > 5) {
            // Permanent failure or too many retries
            failedOperations.add(op);
            await _box.delete(op.id);
          } else {
            await op.save();
            break; // Stop and retry later
          }
        }
      }
    } finally {
      isSyncing.value = false;
    }
  }

  Future<void> _updateTargetSynced(SyncOperation op) async {
    if (op.targetBox != null && op.targetId != null) {
      try {
        if (!Hive.isBoxOpen(op.targetBox!)) {
          await Hive.openBox(op.targetBox!, encryptionCipher: hiveCipher);
        }
        final box = Hive.box(op.targetBox!);
        final item = box.get(op.targetId);
        if (item != null) {
          try {
            (item as dynamic).synced = true;
            if (item is HiveObject) {
              await item.save();
            } else {
              await box.put(op.targetId, item);
            }
          } catch (_) {}
        }
      } catch (e) {
        Get.log('Error updating target synced state: $e');
      }
    }
  }

  Future<bool> _executeOperation(SyncOperation op) async {
    try {
      Response response;
      final options = Options(
        headers: {
          'X-Sync-ID': op.id,
          'X-Offline-Created-At': op.createdAt.toIso8601String(),
        },
      );

      switch (op.method.toUpperCase()) {
        case 'POST':
          response = await _dio.post(op.path, data: op.body, options: options);
          break;
        case 'PUT':
          response = await _dio.put(op.path, data: op.body, options: options);
          break;
        case 'PATCH':
          response = await _dio.patch(op.path, data: op.body, options: options);
          break;
        case 'DELETE':
          response = await _dio.delete(op.path, data: op.body, options: options);
          break;
        default:
          return true;
      }
      return response.statusCode != null && response.statusCode! < 300;
    } on DioException catch (e) {
      // If it's a validation error (400, 422), we shouldn't retry indefinitely
      if (e.response?.statusCode == 400 || e.response?.statusCode == 422) {
        return false; // Will increment retry count and eventually drop
      }
      return false; // Network error, retry later
    } catch (e) {
      return false;
    }
  }
  
  bool get hasPending => _box.isNotEmpty;
}
