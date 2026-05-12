import 'package:dio/dio.dart';

import '../../../data/services/expense_category_api_service.dart';

class BudgetProvider extends ExpenseCategoryApiService {
  BudgetProvider(Dio dio) : super(dio);
}
