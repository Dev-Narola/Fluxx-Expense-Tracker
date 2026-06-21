import 'package:dio/dio.dart';
import 'package:get/get.dart';

import 'package:flux/app/core/network/expense_category_api_service.dart';
import 'package:flux/app/core/services/connectivity_service.dart';
import 'package:flux/app/core/services/sync_service.dart';
import 'package:flux/repository/budget_repository.dart';
import '../controllers/budget_controller.dart';

class BudgetBinding extends Bindings {
  @override
  void dependencies() {
    if (!Get.isRegistered<ExpenseCategoryApiService>()) {
      Get.lazyPut<ExpenseCategoryApiService>(
        () => ExpenseCategoryApiService(Get.find<Dio>()),
        fenix: true,
      );
    }

    if (!Get.isRegistered<BudgetRepository>()) {
      Get.lazyPut<BudgetRepository>(
        () => BudgetRepository(
          apiService: Get.find<ExpenseCategoryApiService>(),
          connectivity: Get.find<ConnectivityService>(),
          syncService: Get.find<SyncService>(),
        ),
        fenix: true,
      );
    }

    if (!Get.isRegistered<BudgetController>()) {
      Get.lazyPut<BudgetController>(
        () => BudgetController(repository: Get.find<BudgetRepository>()),
        fenix: true,
      );
    }
  }
}
