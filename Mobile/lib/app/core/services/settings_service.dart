import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:hive_ce/hive.dart';
import 'package:flux/app/core/services/hive_crypto.dart';
import 'package:flux/app/core/utils/locale_info.dart';

class SettingsService extends GetxService {
  final pushNotificationsEnabled = true.obs;
  late Box _box;

  final currencySymbol = '₹'.obs;
  final currencyCode = 'INR'.obs;

  /// Privacy choices (Settings → Privacy). Both can be withdrawn at any time.
  final crashReports = true.obs;
  final usageAnalytics = true.obs;

  /// The phone's time zone and country, read once at start.
  String? timeZone;
  String country = 'IN';

  /// True once the user has picked a currency on this phone (not just the first-start guess).
  bool get currencyChosen => _box.containsKey('selected_currency_code');

  String get symbol => currencySymbol.value;
  String get code => currencyCode.value;

  Future<SettingsService> init() async {
    _box = await Hive.openBox('settings', encryptionCipher: hiveCipher);
    timeZone = await deviceTimeZone();
    country = deviceCountry(timeZone);

    pushNotificationsEnabled.value = _box.get('push_notifications', defaultValue: true);
    // First start: the currency of the phone's country, so people outside India don't see ₹.
    final guess = currencyFor(country) ?? (code: 'INR', symbol: '₹');
    currencySymbol.value = _box.get('selected_currency_symbol', defaultValue: guess.symbol);
    currencyCode.value = _box.get('selected_currency_code', defaultValue: guess.code);

    crashReports.value = _box.get('crash_reports', defaultValue: true);
    usageAnalytics.value = _box.get(
      'usage_analytics',
      defaultValue: !optInAnalyticsCountries.contains(country),
    );
    await _applyPrivacy();
    return this;
  }

  Future<void> setPushNotifications(bool value) async {
    pushNotificationsEnabled.value = value;
    await _box.put('push_notifications', value);
    // FCM token deregistration is handled by NotificationService.deregisterToken() on logout.
  }

  Future<void> setCurrency(String newSymbol, String newCode) async {
    currencySymbol.value = newSymbol;
    currencyCode.value = newCode;
    await _box.put('selected_currency_symbol', newSymbol);
    await _box.put('selected_currency_code', newCode);
  }

  Future<void> setCrashReports(bool value) async {
    crashReports.value = value;
    await _box.put('crash_reports', value);
    await _applyPrivacy();
  }

  Future<void> setUsageAnalytics(bool value) async {
    usageAnalytics.value = value;
    await _box.put('usage_analytics', value);
    await _applyPrivacy();
  }

  Future<void> _applyPrivacy() async {
    try {
      await FirebaseCrashlytics.instance.setCrashlyticsCollectionEnabled(crashReports.value && !kDebugMode);
      await FirebaseAnalytics.instance.setAnalyticsCollectionEnabled(usageAnalytics.value && !kDebugMode);
    } catch (_) {
      // Firebase isn't set up in tests.
    }
  }
}
