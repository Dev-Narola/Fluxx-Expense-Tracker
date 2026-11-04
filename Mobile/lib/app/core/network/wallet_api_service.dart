import 'package:dio/dio.dart';

class WalletApiService {
  final Dio dio;

  WalletApiService(this.dio);

  Future<List<dynamic>> getWalletsSummary() async {
    try {
      final response = await dio.get('/v1/wallet');
      return response.data as List<dynamic>;
    } catch (e) {
      throw Exception('Failed to load wallets: $e');
    }
  }

  Future<Map<String, dynamic>> createWallet(Map<String, dynamic> data) async {
    try {
      final response = await dio.post('/v1/wallet', data: data);
      return response.data as Map<String, dynamic>;
    } catch (e) {
      throw Exception('Failed to create wallet: $e');
    }
  }

  Future<List<dynamic>> getTransactions({String? walletId, int skip = 0, int limit = 20}) async {
    try {
      final response = await dio.get(
        '/v1/wallet/transactions',
        queryParameters: {
          'wallet_id': ?walletId,
          'skip': skip,
          'limit': limit
        },
      );
      return response.data as List<dynamic>;
    } catch (e) {
      throw Exception('Failed to load transactions: $e');
    }
  }

  Future<List<dynamic>> getWalletHistory({String? walletId}) async {
    try {
      final response = await dio.get(
        '/v1/wallet/history',
        queryParameters: {
          'wallet_id': ?walletId,
        },
      );
      return response.data as List<dynamic>;
    } catch (e) {
      throw Exception('Failed to load wallet history: $e');
    }
  }

  Future<void> addIncome(Map<String, dynamic> data) async {
    try {
      await dio.post('/v1/income/', data: data);
    } catch (e) {
      throw Exception('Failed to add income: $e');
    }
  }

  Future<void> updateIncome(String id, Map<String, dynamic> data) async {
    await dio.put('/v1/income/$id', data: data);
  }

  Future<void> deleteIncome(String id) async {
    await dio.delete('/v1/income/$id');
  }

  Future<void> adjustBalance(Map<String, dynamic> data) async {
    try {
      await dio.put('/v1/wallet/adjust', data: data);
    } catch (e) {
      throw Exception('Failed to adjust balance: $e');
    }
  }

  Future<void> setInitialBalance(double initialBalance) async {
    try {
      await dio.post(
        '/v1/wallet/initial-balance',
        data: {'initial_balance': initialBalance, 'name': 'Main Wallet'},
      );
    } catch (e) {
      throw Exception('Failed to set initial balance: $e');
    }
  }
}

