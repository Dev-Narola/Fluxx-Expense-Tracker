import 'package:dio/dio.dart';

class ExpenseCategoryApiService {
  final Dio dio;

  ExpenseCategoryApiService(this.dio);

  Future<List<dynamic>> getCategories({bool summary = false}) async {
    final response = await dio.get('/v1/categories', queryParameters: {'summary': summary});
    return response.data;
  }

  Future<Map<String, dynamic>> createCategory(Map<String, dynamic> data) async {
    final response = await dio.post('/v1/categories', data: data);
    return response.data;
  }

  Future<void> updateCategory(String id, Map<String, dynamic> data) async {
    await dio.put('/v1/categories/$id', data: data);
  }

  Future<void> deleteCategory(String id) async {
    await dio.delete('/v1/categories/$id');
  }

  Future<void> setBudget(String id, double budget) async {
    await dio.put('/v1/categories/$id/budget', data: {'budget': budget});
  }
}

class ExpenseApiService {
  final Dio dio;

  ExpenseApiService(this.dio);

  Future<List<dynamic>> getExpenses({
    int skip = 0,
    int limit = 20,
    String? categoryId,
    String? startDate,
    String? endDate,
  }) async {
    final Map<String, dynamic> query = {
      'skip': skip,
      'limit': limit,
    };
    if (categoryId != null) query['category_id'] = categoryId;
    if (startDate != null) query['start_date'] = startDate;
    if (endDate != null) query['end_date'] = endDate;

    final response = await dio.get('/v1/expenses', queryParameters: query);
    return response.data;
  }

  Future<Map<String, dynamic>> getExpense(String id) async {
    final response = await dio.get('/v1/expenses/$id');
    return response.data;
  }

  Future<List<dynamic>> getDeletedExpenses() async {
    final response = await dio.get('/v1/expenses/deleted');
    return response.data;
  }

  Future<Map<String, dynamic>> createExpense(Map<String, dynamic> data) async {
    final response = await dio.post('/v1/expenses', data: data);
    return response.data;
  }

  Future<Map<String, dynamic>> updateExpense(String id, Map<String, dynamic> data) async {
    final response = await dio.put('/v1/expenses/$id', data: data);
    return response.data;
  }

  Future<void> deleteExpense(String id) async {
    await dio.delete('/v1/expenses/$id');
  }

  Future<void> restoreExpense(String id) async {
    await dio.post('/v1/expenses/$id/restore');
  }

  Future<List<dynamic>> getRecurringExpenses() async {
    final response = await dio.get('/v1/expenses/recurring');
    return response.data;
  }

  /// Pause/resume with `{'is_active': false}`, or change `cycle` / `next_date`.
  Future<Map<String, dynamic>> updateRecurrence(String id, Map<String, dynamic> data) async {
    final response = await dio.patch('/v1/expenses/$id/recurrence', data: data);
    return Map<String, dynamic>.from(response.data);
  }

  Future<void> cancelRecurrence(String id) async {
    await dio.delete('/v1/expenses/$id/recurrence');
  }

  Future<Map<String, dynamic>> uploadBill(String id, String filePath) async {
    final normalizedSegments = filePath.split(RegExp(r'[\\/]'));
    final filename = normalizedSegments.isNotEmpty
        ? normalizedSegments.last
        : 'bill.jpg';

    final formData = FormData.fromMap({
      'file': await MultipartFile.fromFile(filePath, filename: filename),
    });
    final response = await dio.post('/v1/expenses/$id/bill', data: formData);
    return response.data;
  }

  Future<void> removeBill(String id) async {
    await dio.delete('/v1/expenses/$id/bill');
  }
}

