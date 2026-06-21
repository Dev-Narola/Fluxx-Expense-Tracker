import 'package:dio/dio.dart';
import 'package:get/get.dart';

import 'package:flux/app/core/network/wallet_api_service.dart';
import 'package:flux/app/core/services/connectivity_service.dart';
import 'package:flux/app/core/services/sync_service.dart';
import 'package:flux/repository/wallets_repository.dart';
import '../controllers/add_income_controller.dart';
import '../controllers/add_wallet_controller.dart';
import '../controllers/wallet_adjust_controller.dart';
import '../controllers/wallets_controller.dart';

class WalletsBinding extends Bindings {
  @override
  void dependencies() {
    if (!Get.isRegistered<WalletApiService>()) {
      Get.lazyPut<WalletApiService>(
        () => WalletApiService(Get.find<Dio>()),
        fenix: true,
      );
    }

    if (!Get.isRegistered<WalletsRepository>()) {
      Get.lazyPut<WalletsRepository>(
        () => WalletsRepository(
          apiService: Get.find<WalletApiService>(),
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
