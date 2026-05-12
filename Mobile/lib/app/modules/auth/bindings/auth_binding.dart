import 'package:dio/dio.dart';
import 'package:get/get.dart';
import '../../../core/services/connectivity_service.dart';
import '../../../core/services/sync_service.dart';

import '../../../../data/services/wallet_api_service.dart';
import '../../../data/providers/wallets_provider.dart';
import '../../../data/repositories/wallets_repository.dart';
import '../controllers/auth_controller.dart';
import '../controllers/login_controller.dart';
import '../controllers/register_controller.dart';
import '../controllers/pin_verify_controller.dart';
import '../controllers/pin_setup_controller.dart';
import '../controllers/otp_verification_controller.dart';
import '../controllers/balance_setup_controller.dart';
import '../controllers/onboarding_controller.dart';
import 'package:flux/data/services/wallet_api_service.dart';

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

    Get.lazyPut<BalanceSetupController>(
      () => BalanceSetupController(walletApiService: Get.find<WalletApiService>()),
    );

    Get.lazyPut<OnboardingController>(() => OnboardingController());

    if (!Get.isRegistered<WalletsProvider>()) {
      Get.lazyPut<WalletsProvider>(
        () => WalletsProvider(Get.find<Dio>()),
        fenix: true,
      );
      Get.lazyPut<WalletApiService>(() => Get.find<WalletsProvider>(), fenix: true);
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
  }
}
