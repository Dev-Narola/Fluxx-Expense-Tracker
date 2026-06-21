import 'package:dio/dio.dart';
import 'package:get/get.dart';

import 'package:flux/app/core/network/expense_category_api_service.dart';
import 'package:flux/app/core/services/connectivity_service.dart';
import 'package:flux/app/core/services/sync_service.dart';
import 'package:flux/repository/transactions_repository.dart';
import '../controllers/export_controller.dart';

class ExportBinding extends Bindings {
  @override
  void dependencies() {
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

    Get.lazyPut<ExportController>(
      () => ExportController(repository: Get.find<TransactionsRepository>()),
    );
  }
}
