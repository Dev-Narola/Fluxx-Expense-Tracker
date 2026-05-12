import 'package:uuid/uuid.dart';
import 'package:hive_ce/hive.dart';
import '../../core/services/connectivity_service.dart';
import '../../core/services/sync_service.dart';
import '../models/sync_operation.dart';
import '../providers/wallets_provider.dart';
import '../../modules/wallets/controllers/wallets_controller.dart';
import 'package:get/get.dart';
import 'package:collection/collection.dart';

class WalletsRepository {
  static const _boxName = 'cached_wallets';

  WalletsRepository({
    required this.provider,
    required this.connectivity,
    required this.syncService,
  });

  final WalletsProvider provider;
  final ConnectivityService connectivity;
  final SyncService syncService;

  Future<Box> _getBox() async {
    return await Hive.openBox(_boxName);
  }

  Future<List<dynamic>> getWalletsSummary() async {
    final box = await _getBox();

    if (!connectivity.isConnected.value) {
      return box.get('summary', defaultValue: []) as List<dynamic>;
    }

    try {
      final data = await provider.getWalletsSummary();
      await box.put('summary', data);
      return data;
    } catch (e) {
      return box.get('summary', defaultValue: []) as List<dynamic>;
    }
  }

  Future<Map<String, dynamic>> createWallet(Map<String, dynamic> data) async {
    if (!connectivity.isConnected.value) {
      final id = const Uuid().v4();
      final operation = SyncOperation(
        id: id,
        path: '/v1/wallet',
        method: 'POST',
        body: data,
        createdAt: DateTime.now(),
      );
      await syncService.enqueue(operation);
      
      // Update local cache optimistically
      final box = await _getBox();
      final current = box.get('summary', defaultValue: []) as List<dynamic>;
      current.add({'id': id, ...data, 'synced': false});
      await box.put('summary', current);
      
      return {'id': id, ...data, 'synced': false};
    }
    return provider.createWallet(data);
  }

  Future<List<dynamic>> getTransactions({String? walletId, int skip = 0, int limit = 20}) {
    return provider.getTransactions(walletId: walletId, skip: skip, limit: limit);
  }

  Future<List<dynamic>> getWalletHistory({String? walletId}) {
    return provider.getWalletHistory(walletId: walletId);
  }

  Future<void> addIncome(Map<String, dynamic> data) async {
    if (!connectivity.isConnected.value) {
      final opId = const Uuid().v4();
      final operation = SyncOperation(
        id: opId,
        path: '/wallet/income',
        method: 'POST',
        body: data,
        createdAt: DateTime.now(),
      );
      await syncService.enqueue(operation);
      return;
    }
    return provider.addIncome(data);
  }

  Future<void> adjustBalance(Map<String, dynamic> data) async {
    if (!connectivity.isConnected.value) {
      final opId = const Uuid().v4();
      final operation = SyncOperation(
        id: opId,
        path: '/wallet/adjust',
        method: 'PUT',
        body: data,
        createdAt: DateTime.now(),
      );
      await syncService.enqueue(operation);
      return;
    }
    return provider.adjustBalance(data);
  }

  Future<void> setInitialBalance(double initialBalance) {
    return provider.setInitialBalance(initialBalance);
  }
}

typedef WalletController = WalletsController;
