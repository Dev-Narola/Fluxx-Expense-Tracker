import 'package:get/get.dart';
import 'package:hive_ce/hive.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

class SettingsService extends GetxService {
  final pushNotificationsEnabled = true.obs;
  late Box _box;

  Future<SettingsService> init() async {
    _box = await Hive.openBox('settings');
    pushNotificationsEnabled.value = _box.get('push_notifications', defaultValue: true);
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
}
