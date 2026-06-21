import 'package:dio/dio.dart';
import 'package:get/get.dart';

import 'package:flux/app/core/network/wallet_api_service.dart';
import 'package:flux/app/core/services/connectivity_service.dart';
import 'package:flux/app/core/services/sync_service.dart';
import 'package:flux/repository/wallets_repository.dart';
import '../controllers/auth_controller.dart';
import '../controllers/login_controller.dart';
import '../controllers/register_controller.dart';
import '../controllers/pin_verify_controller.dart';
import '../controllers/pin_setup_controller.dart';
import '../controllers/otp_verification_controller.dart';
import '../controllers/balance_setup_controller.dart';
import '../controllers/onboarding_controller.dart';

class AuthBinding extends Bindings {
  @override
  void dependencies() {
    assert(Get.isRegistered<AuthController>());

    Get.lazyPut<LoginController>(
      () => LoginController(authController: Get.find<AuthController>()),
    );

    Get.lazyPut<RegisterController>(
      () => RegisterController(authController: Get.find<AuthController>()),
    );

    Get.lazyPut<PinVerifyController>(
      () => PinVerifyController(authController: Get.find<AuthController>()),
    );

    Get.lazyPut<PinSetupController>(
      () => PinSetupController(authController: Get.find<AuthController>()),
    );

    Get.lazyPut<OtpVerificationController>(
      () => OtpVerificationController(authController: Get.find<AuthController>()),
    );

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

    Get.lazyPut<BalanceSetupController>(
      () => BalanceSetupController(walletApiService: Get.find<WalletApiService>()),
    );

    Get.lazyPut<OnboardingController>(() => OnboardingController());
  }
}
