import 'package:dio/dio.dart';
import 'package:get/get.dart';

import 'package:flux/app/core/network/expense_category_api_service.dart';
import 'package:flux/app/core/services/connectivity_service.dart';
import 'package:flux/app/core/services/sync_service.dart';
import 'package:flux/repository/transactions_repository.dart';
import 'package:flux/repository/wallets_repository.dart';
import '../../budget/bindings/budget_binding.dart';
import '../../budget/controllers/budget_controller.dart';
import '../../wallets/bindings/wallets_binding.dart';
import '../../wallets/controllers/wallets_controller.dart';
import '../controllers/transactions_controller.dart';
import '../controllers/add_transaction_controller.dart';
import '../controllers/transaction_detail_controller.dart';

class TransactionsBinding extends Bindings {
  @override
  void dependencies() {
    BudgetBinding().dependencies();
    WalletsBinding().dependencies();

    if (!Get.isRegistered<ExpenseApiService>()) {
      Get.lazyPut<ExpenseApiService>(
        () => ExpenseApiService(Get.find<Dio>()),
        fenix: true,
      );
    }

    if (!Get.isRegistered<TransactionsRepository>()) {
      Get.lazyPut<TransactionsRepository>(
        () => TransactionsRepository(
          apiService: Get.find<ExpenseApiService>(),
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
          walletsRepository: Get.find<WalletsRepository>(),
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
