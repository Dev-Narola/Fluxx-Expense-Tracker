import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:dio/dio.dart';

import 'app/bindings/app_binding.dart';
import 'app/core/services/security_service.dart';
import 'app/core/services/settings_service.dart';
import 'app/core/services/wallet_service.dart';
import 'app/core/services/notification_service.dart';
import 'app/core/services/sms_service.dart';
import 'app/core/services/connectivity_service.dart';
import 'app/core/services/sync_service.dart';
import 'app/core/services/ads_service.dart';

import 'package:flux/data/models/sync_operation.dart';
import 'package:flux/data/models/transaction.dart';
import 'package:flux/data/models/transaction_type.dart';

import 'package:flux/repository/auth_repository.dart';
import 'package:flux/app/core/network/auth_api_service.dart';
import 'package:flux/app/core/network/notification_api_service.dart';

class AppBootstrap {
  static Future<void> init() async {
    WidgetsFlutterBinding.ensureInitialized();
    await Firebase.initializeApp();
    await Hive.initFlutter();
    
    // Load environment variables
    await dotenv.load(fileName: ".env");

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

    await Get.putAsync<SecurityService>(
      () => SecurityService().init(),
      permanent: true,
    );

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

    await Get.putAsync<SmsService>(
      () => SmsService().init(),
      permanent: true,
    );

    await Get.putAsync<ConnectivityService>(
      () => ConnectivityService().init(),
      permanent: true,
    );

    await Get.putAsync<SyncService>(
      () => SyncService().init(),
      permanent: true,
    );

    await Get.putAsync<AdsService>(
      () => AdsService(dio: dio).init(),
      permanent: true,
    );
  }
}
