import 'package:dio/dio.dart';

import '../../../data/services/expense_category_api_service.dart';

class TransactionsProvider extends ExpenseApiService {
  TransactionsProvider(Dio dio) : super(dio);
}
