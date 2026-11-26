import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:dio/dio.dart';
import 'package:flutter/services.dart';

import 'app/bindings/app_binding.dart';
import 'app/core/services/app_lock_guard.dart';
import 'app/core/services/security_service.dart';
import 'app/core/services/settings_service.dart';
import 'app/core/services/wallet_service.dart';
import 'app/core/services/notification_service.dart';
import 'app/core/services/sms_service.dart';
import 'app/core/services/connectivity_service.dart';
import 'app/core/services/remote_config_service.dart';
import 'app/core/network/pinned_dio.dart';
import 'app/core/services/sync_service.dart';

import 'package:flux/data/models/sync_operation.dart';
import 'package:flux/data/models/transaction.dart';
import 'package:flux/data/models/transaction_type.dart';

import 'package:flux/repository/auth_repository.dart';
import 'package:flux/app/core/network/auth_api_service.dart';
import 'package:flux/app/core/network/notification_api_service.dart';
import 'package:flux/app/core/services/hive_crypto.dart';

class AppBootstrap {
  /// Rooted or jailbroken phone (S1). Splash shows a warning instead of the app.
  static bool isRooted = false;

  static Future<void> init() async {
    WidgetsFlutterBinding.ensureInitialized();
    await Firebase.initializeApp();
    await FirebaseCrashlytics.instance.setCrashlyticsCollectionEnabled(!kDebugMode);
    FlutterError.onError = FirebaseCrashlytics.instance.recordFlutterFatalError;
    PlatformDispatcher.instance.onError = (error, stack) {
      FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
      return true;
    };
    await Hive.initFlutter();
    
    // Load environment variables
    await dotenv.load(fileName: ".env");

    // Switches first (S3): the pin switch must be known before any Dio exists (S5).
    await RemoteConfigService.init();
    await loadCertificatePins(enabled: RemoteConfigService.sslPinningEnabled);
    try {
      // Checked natively in MainActivity.kt; other platforms have no handler.
      isRooted = await const MethodChannel('flux/security').invokeMethod<bool>('isRooted') ?? false;
    } catch (_) {
      isRooted = false;
    }

    // Register core network dependencies early as some services depend on them
    AppBinding.init();
    final dio = Get.find<Dio>();
    final authApiService = AuthApiService(dio);
    Get.put<AuthApiService>(authApiService, permanent: true);
    Get.put<NotificationApiService>(NotificationApiService(dio), permanent: true);
    Get.put<AuthRepository>(
      AuthRepository(apiService: authApiService, dio: dio),
      permanent: true,
    );

    // Register Hive Adapters
    Hive.registerAdapter(TransactionAdapter());
    Hive.registerAdapter(TransactionTypeAdapter());
    Hive.registerAdapter(TransactionSourceAdapter());
    Hive.registerAdapter(SyncOperationAdapter());
    await initHiveEncryption();

    await Get.putAsync<SecurityService>(
      () => SecurityService().init(),
      permanent: true,
    );
    Get.put<AppLockGuard>(AppLockGuard(), permanent: true);

    await Get.putAsync<SettingsService>(
      () => SettingsService().init(),
      permanent: true,
    );

    await Get.putAsync<WalletService>(
      () => WalletService().init(),
      permanent: true,
    );

    await Get.putAsync<NotificationService>(
      () => NotificationService(
        apiService: Get.find<NotificationApiService>(),
      ).init(),
      permanent: true,
    );

    await Get.putAsync<ConnectivityService>(
      () => ConnectivityService().init(),
      permanent: true,
    );

    await Get.putAsync<SmsService>(
      // The shared APK can't read SMS (android/app/src/share), so detection stays off there.
      () => (SmsService()
            ..enabled = RemoteConfigService.smsDetectionEnabled && appFlavor != 'share')
          .init(),
      permanent: true,
    );

    await Get.putAsync<SyncService>(
      () => SyncService().init(),
      permanent: true,
    );
  }
}
