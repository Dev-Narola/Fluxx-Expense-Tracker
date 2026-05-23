import 'package:dio/dio.dart';
import 'package:get/get.dart';

import '../../../core/services/connectivity_service.dart';
import '../../../core/services/sync_service.dart';
import '../../../data/providers/wallets_provider.dart';
import '../../../data/repositories/wallets_repository.dart';
import '../controllers/add_income_controller.dart';
import '../controllers/add_wallet_controller.dart';
import '../controllers/wallet_adjust_controller.dart';
import '../controllers/wallets_controller.dart';

class WalletsBinding extends Bindings {
  @override
  void dependencies() {
    if (!Get.isRegistered<WalletsProvider>()) {
      Get.lazyPut<WalletsProvider>(
        () => WalletsProvider(Get.find<Dio>()),
        fenix: true,
      );
    }

    if (!Get.isRegistered<WalletsRepository>()) {
      Get.lazyPut<WalletsRepository>(
        () => WalletsRepository(
          provider: Get.find<WalletsProvider>(),
          connectivity: Get.find<ConnectivityService>(),
          syncService: Get.find<SyncService>(),
        ),
        fenix: true,
      );
    }

    if (!Get.isRegistered<WalletsController>()) {
      Get.lazyPut<WalletsController>(
        () => WalletsController(repository: Get.find<WalletsRepository>()),
        fenix: true,
      );
    }

    print('WalletsBinding: dependencies() called');
    if (!Get.isRegistered<AddWalletController>()) {
      Get.lazyPut<AddWalletController>(
        () => AddWalletController(),
        fenix: true,
      );
    }
    if (!Get.isRegistered<AddIncomeController>()) {
      Get.lazyPut<AddIncomeController>(
        () => AddIncomeController(walletController: Get.find<WalletsController>()),
        fenix: true,
      );
    }

    Get.lazyPut<WalletAdjustController>(
      () => WalletAdjustController(walletController: Get.find<WalletsController>()),
      fenix: true,
    );
  }
}
