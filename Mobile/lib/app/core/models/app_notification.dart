import 'package:hive_ce/hive.dart';

part 'app_notification.g.dart';

@HiveType(typeId: 6)
enum NotificationType {
  @HiveField(0) transaction,
  @HiveField(1) sms,
  @HiveField(2) security,
  @HiveField(3) system,
}

@HiveType(typeId: 7)
class AppNotification extends HiveObject {
  @HiveField(0)
  final String id;

  @HiveField(1)
  final NotificationType type;

  @HiveField(2)
  final String title;

  @HiveField(3)
  final String body;

  @HiveField(4)
  final DateTime createdAt;

  @HiveField(5)
  bool isRead;

  @HiveField(6)
  final Map<String, dynamic>? payload;

  AppNotification({
    required this.id,
    required this.type,
    required this.title,
    required this.body,
    required this.createdAt,
    this.isRead = false,
    this.payload,
  });
}
