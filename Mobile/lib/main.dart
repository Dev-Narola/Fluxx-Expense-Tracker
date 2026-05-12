import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';

import 'package:firebase_core/firebase_core.dart';
import 'app/bindings/app_binding.dart';
import 'app/core/services/security_service.dart';
import 'app/core/theme/app_theme.dart';
import 'app/core/values/app_strings.dart';
import 'app/routes/app_pages.dart';

import 'app/core/services/settings_service.dart';
import 'app/core/services/wallet_service.dart';
import 'app/core/services/notification_service.dart';
import 'app/core/services/sms_service.dart';
import 'app/core/services/connectivity_service.dart';
import 'app/core/services/sync_service.dart';
import 'app/data/models/sync_operation.dart';
import 'app/data/models/transaction.dart';
import 'app/data/models/transaction_type.dart';
import 'package:dio/dio.dart';
import 'app/data/repositories/auth_repository.dart';
import 'app/data/providers/auth_provider.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  await Hive.initFlutter();

  // Register core network dependencies early as some services depend on them
  AppBinding.init();
  final dio = Get.find<Dio>();
  final authProvider = AuthProvider(dio);
  Get.put<AuthProvider>(authProvider, permanent: true);
  Get.put<AuthRepository>(
    AuthRepository(provider: authProvider, dio: dio),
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
    () => NotificationService().init(),
    permanent: true,
  );

  await Get.putAsync<SmsService>(() => SmsService().init(), permanent: true);

  await Get.putAsync<ConnectivityService>(
    () => ConnectivityService().init(),
    permanent: true,
  );

  await Get.putAsync<SyncService>(() => SyncService().init(), permanent: true);

  runApp(const App());
}

class App extends StatelessWidget {
  const App({super.key});

  @override
  Widget build(BuildContext context) {
    return GetMaterialApp(
      title: AppStrings.appName,
      debugShowCheckedModeBanner: false,
      initialBinding: AppBinding(),
      initialRoute: AppPages.INITIAL,
      getPages: AppPages.routes,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: ThemeMode.system,
      defaultTransition: Transition.fadeIn,
    );
  }
}
