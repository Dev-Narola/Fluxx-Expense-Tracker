import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'app/bindings/app_binding.dart';
import 'app/core/services/app_lock_guard.dart';
import 'app/core/theme/app_theme.dart';
import 'app/core/values/app_strings.dart';
import 'app/routes/app_pages.dart';

import 'bootstrap.dart';

Future<void> main() async {
  await AppBootstrap.init();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]); // S4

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
      // Every tap resets the auto-lock timer (B4).
      builder: (context, child) => Listener(
        onPointerDown: (_) => AppLockGuard.to.touch(),
        child: child,
      ),
      navigatorObservers: [
        FirebaseAnalyticsObserver(analytics: FirebaseAnalytics.instance),
      ],
    );
  }
}
