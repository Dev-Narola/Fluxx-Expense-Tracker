import 'package:dio/dio.dart';
import 'package:get/get.dart';

import '../../../../data/services/expense_category_api_service.dart';
import '../../../data/providers/budget_provider.dart';
import '../../../data/repositories/budget_repository.dart';
import '../controllers/budget_controller.dart';

import '../../../core/services/connectivity_service.dart';
import '../../../core/services/sync_service.dart';

class BudgetBinding extends Bindings {
  @override
  void dependencies() {
    if (!Get.isRegistered<BudgetProvider>()) {
      Get.lazyPut<BudgetProvider>(
        () => BudgetProvider(Get.find<Dio>()),
        fenix: true,
      );
      Get.lazyPut<ExpenseCategoryApiService>(
        () => Get.find<BudgetProvider>(),
        fenix: true,
      );
    }

    if (!Get.isRegistered<BudgetRepository>()) {
      Get.lazyPut<BudgetRepository>(
        () => BudgetRepository(
          provider: Get.find<BudgetProvider>(),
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
