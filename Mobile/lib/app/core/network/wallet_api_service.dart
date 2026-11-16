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

  /// [filters] can hold type, start_date, end_date, category_id, payment_method,
  /// min_amount, max_amount, search and sort (D2).
  /// Only the fields sent change: name, wallet_type, include_in_net_worth.
  Future<Map<String, dynamic>> updateWallet(String id, Map<String, dynamic> data) async {
    final response = await dio.put('/v1/wallet/$id', data: data);
    return Map<String, dynamic>.from(response.data as Map);
  }

  Future<List<dynamic>> getTransactions({
    String? walletId,
    int skip = 0,
    int limit = 20,
    Map<String, dynamic> filters = const {},
  }) async {
    final response = await dio.get(
      '/v1/wallet/transactions',
      queryParameters: {
        'wallet_id': ?walletId,
        'skip': skip,
        'limit': limit,
        ...filters,
      },
    );
    return response.data as List<dynamic>;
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

  Future<Map<String, dynamic>> addIncome(Map<String, dynamic> data) async {
    final response = await dio.post('/v1/income/', data: data);
    return Map<String, dynamic>.from(response.data as Map);
  }

  Future<Map<String, dynamic>> getIncome(String id) async {
    final response = await dio.get('/v1/income/$id');
    return Map<String, dynamic>.from(response.data as Map);
  }

  Future<List<dynamic>> listIncome({bool? recurring}) async {
    final response = await dio.get('/v1/income/', queryParameters: {'recurring': ?recurring});
    return response.data as List<dynamic>;
  }

  Future<Map<String, dynamic>> updateIncome(String id, Map<String, dynamic> data) async {
    final response = await dio.put('/v1/income/$id', data: data);
    return Map<String, dynamic>.from(response.data as Map);
  }

  Future<void> deleteIncome(String id) async {
    await dio.delete('/v1/income/$id');
  }

  Future<void> adjustBalance(Map<String, dynamic> data) async {
    await dio.put('/v1/wallet/adjust', data: data);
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

