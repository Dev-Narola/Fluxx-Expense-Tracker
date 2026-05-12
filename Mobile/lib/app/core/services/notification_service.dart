import 'package:get/get.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:hive_ce/hive.dart';
import '../models/app_notification.dart';
import 'settings_service.dart';

class NotificationService extends GetxService {
  final notifications = <AppNotification>[].obs;
  final unreadCount = 0.obs;

  final _localNotif = FlutterLocalNotificationsPlugin();
  late Box<AppNotification> _box;

  Future<NotificationService> init() async {
    _box = await Hive.openBox<AppNotification>('notifications');
    await _initLocalNotifications();
    await _initFirebaseMessaging();
    await _loadPersistedNotifications();
    return this;
  }

  Future<void> _initLocalNotifications() async {
    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const darwinInit = DarwinInitializationSettings();
    const initSettings = InitializationSettings(android: androidInit, iOS: darwinInit);
    await _localNotif.initialize(initSettings);
  }

  Future<void> _initFirebaseMessaging() async {
    FirebaseMessaging messaging = FirebaseMessaging.instance;
    await messaging.requestPermission();
    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      // Handle foreground messages
    });
  }

  Future<void> _loadPersistedNotifications() async {
    notifications.assignAll(_box.values.toList()..sort((a, b) => b.createdAt.compareTo(a.createdAt)));
    unreadCount.value = notifications.where((n) => !n.isRead).length;
  }

  Future<void> push(AppNotification notification) async {
    notifications.insert(0, notification);
    unreadCount.value++;
    await _persist(notification);

    final settings = Get.find<SettingsService>();
    if (settings.pushNotificationsEnabled.value) {
      await _showLocalNotif(notification);
    }
  }

  void markAllRead() {
    for (final n in notifications) {
      n.isRead = true;
      n.save();
    }
    unreadCount.value = 0;
    notifications.refresh();
  }

  Future<void> _persist(AppNotification notification) async {
    await _box.put(notification.id, notification);
  }

  Future<void> _showLocalNotif(AppNotification notification) async {
    const androidDetails = AndroidNotificationDetails(
      'flux_channel_id',
      'Flux Notifications',
      importance: Importance.max,
      priority: Priority.high,
    );
    const details = NotificationDetails(android: androidDetails);
    
    await _localNotif.show(
      notification.id.hashCode,
      notification.title,
      notification.body,
      details,
    );
  }
}
