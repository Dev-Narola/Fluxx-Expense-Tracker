import 'package:dio/dio.dart';
import 'package:get/get.dart';
import '../../../core/services/connectivity_service.dart';
import '../../../core/services/sync_service.dart';

import '../../../data/providers/transactions_provider.dart';
import '../../../data/repositories/transactions_repository.dart';
import '../controllers/export_controller.dart';

class ExportBinding extends Bindings {
  @override
  void dependencies() {
    if (!Get.isRegistered<TransactionsProvider>()) {
      Get.lazyPut<TransactionsProvider>(
        () => TransactionsProvider(Get.find<Dio>()),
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

    Get.lazyPut<ExportController>(() => ExportController(
      repository: Get.find<TransactionsRepository>(),
    ));
  }
}
