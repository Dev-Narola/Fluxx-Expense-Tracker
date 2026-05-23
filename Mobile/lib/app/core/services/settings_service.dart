import 'package:get/get.dart';
import 'package:hive_ce/hive.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

class SettingsService extends GetxService {
  final pushNotificationsEnabled = true.obs;
  late Box _box;

  final currencySymbol = '₹'.obs;
  final currencyCode = 'INR'.obs;

  String get symbol => currencySymbol.value;
  String get code => currencyCode.value;

  Future<SettingsService> init() async {
    _box = await Hive.openBox('settings');
    pushNotificationsEnabled.value = _box.get('push_notifications', defaultValue: true);
    currencySymbol.value = _box.get('selected_currency_symbol', defaultValue: '₹');
    currencyCode.value = _box.get('selected_currency_code', defaultValue: 'INR');
    return this;
  }

  Future<void> setPushNotifications(bool value) async {
    pushNotificationsEnabled.value = value;
    await _box.put('push_notifications', value);
    if (!value) {
      final localNotif = FlutterLocalNotificationsPlugin();
      await localNotif.cancelAll();
    }
  }

  Future<void> setCurrency(String newSymbol, String newCode) async {
    currencySymbol.value = newSymbol;
    currencyCode.value = newCode;
    await _box.put('selected_currency_symbol', newSymbol);
    await _box.put('selected_currency_code', newCode);
  }
}
