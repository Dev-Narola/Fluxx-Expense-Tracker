import 'package:uuid/uuid.dart';
import 'package:hive_ce/hive.dart';

import 'package:flux/app/core/network/wallet_api_service.dart';
import 'package:flux/app/core/services/connectivity_service.dart';
import 'package:flux/app/core/services/sync_service.dart';
import 'package:flux/data/models/sync_operation.dart';
import 'package:flux/app/core/services/hive_crypto.dart';

class WalletsRepository {
  static const _boxName = 'cached_wallets';

  WalletsRepository({
    required this.apiService,
    required this.connectivity,
    required this.syncService,
  });

  final WalletApiService apiService;
  final ConnectivityService connectivity;
  final SyncService syncService;

  Future<Box> _getBox() async {
    return await Hive.openBox(_boxName, encryptionCipher: hiveCipher);
  }

  Future<List<dynamic>> getWalletsSummary() async {
    final box = await _getBox();

    if (!connectivity.isConnected.value) {
      return box.get('summary', defaultValue: []) as List<dynamic>;
    }

    try {
      final data = await apiService.getWalletsSummary();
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
    return apiService.createWallet(data);
  }

  Future<Map<String, dynamic>> updateWallet(String id, Map<String, dynamic> data) =>
      apiService.updateWallet(id, data);

  Future<List<dynamic>> getTransactions({
    String? walletId,
    int skip = 0,
    int limit = 20,
    Map<String, dynamic> filters = const {},
  }) {
    return apiService.getTransactions(
      walletId: walletId,
      skip: skip,
      limit: limit,
      filters: filters,
    );
  }

  Future<List<dynamic>> getWalletHistory({String? walletId}) {
    return apiService.getWalletHistory(walletId: walletId);
  }

  Future<void> addIncome(Map<String, dynamic> data) async {
    if (!connectivity.isConnected.value) {
      final opId = const Uuid().v4();
      final operation = SyncOperation(
        id: opId,
        path: '/v1/income/',
        method: 'POST',
        body: data,
        createdAt: DateTime.now(),
      );
      await syncService.enqueue(operation);
      return;
    }
    await apiService.addIncome(data);
  }

  Future<Map<String, dynamic>> getIncome(String id) => apiService.getIncome(id);

  Future<List<dynamic>> listIncome({bool? recurring}) =>
      apiService.listIncome(recurring: recurring);

  Future<Map<String, dynamic>> updateIncome(String id, Map<String, dynamic> data) {
    return apiService.updateIncome(id, data);
  }

  Future<void> deleteIncome(String id) {
    return apiService.deleteIncome(id);
  }

  Future<void> adjustBalance(Map<String, dynamic> data) async {
    if (!connectivity.isConnected.value) {
      final opId = const Uuid().v4();
      final operation = SyncOperation(
        id: opId,
        path: '/v1/wallet/adjust',
        method: 'PUT',
        body: data,
        createdAt: DateTime.now(),
      );
      await syncService.enqueue(operation);
      return;
    }
    return apiService.adjustBalance(data);
  }

  Future<void> setInitialBalance(double initialBalance) {
    return apiService.setInitialBalance(initialBalance);
  }
}
