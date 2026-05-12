import 'package:dio/dio.dart';
import 'package:get/get.dart';
import '../../../core/services/connectivity_service.dart';
import '../../../core/services/sync_service.dart';

import '../../../../data/services/expense_category_api_service.dart';
import '../../../data/providers/budget_provider.dart';
import '../../../data/providers/transactions_provider.dart';
import '../../../data/repositories/budget_repository.dart';
import '../../../data/repositories/transactions_repository.dart';
import '../../budget/bindings/budget_binding.dart';
import '../../wallets/bindings/wallets_binding.dart';
import '../../wallets/controllers/wallets_controller.dart';
import '../../budget/controllers/budget_controller.dart';
import '../controllers/transactions_controller.dart';
import '../controllers/add_transaction_controller.dart';
import '../controllers/transaction_detail_controller.dart';

class TransactionsBinding extends Bindings {
  @override
  void dependencies() {
    BudgetBinding().dependencies();
    WalletsBinding().dependencies();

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

    if (!Get.isRegistered<TransactionsProvider>()) {
      Get.lazyPut<TransactionsProvider>(
        () => TransactionsProvider(Get.find<Dio>()),
        fenix: true,
      );
      Get.lazyPut<ExpenseApiService>(
        () => Get.find<TransactionsProvider>(),
        fenix: true,
      );
    }

    if (!Get.isRegistered<TransactionsRepository>()) {
      Get.lazyPut<TransactionsRepository>(
        () => TransactionsRepository(
          provider: Get.find<TransactionsProvider>(),
          connectivity: Get.find<ConnectivityService>(),
          syncService: Get.find<SyncService>(),
        ),
        fenix: true,
      );
    }

    if (!Get.isRegistered<TransactionsController>()) {
      Get.lazyPut<TransactionsController>(
        () => TransactionsController(
          repository: Get.find<TransactionsRepository>(),
          walletsController: Get.isRegistered<WalletsController>()
              ? Get.find<WalletsController>()
              : null,
        ),
        fenix: true,
      );
    }

    Get.lazyPut<AddTransactionController>(
      () => AddTransactionController(
        transactionsController: Get.find<TransactionsController>(),
        budgetController: Get.find<BudgetController>(),
      ),
    );

    Get.lazyPut<TransactionDetailController>(
      () => TransactionDetailController(
        expenseController: Get.find<TransactionsController>(),
        categoryController: Get.find<BudgetController>(),
      ),
    );
  }
}
