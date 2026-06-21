import 'package:hive_ce/hive.dart';

part 'sync_operation.g.dart';

@HiveType(typeId: 11)
class SyncOperation extends HiveObject {
  @HiveField(0)
  final String id;

  @HiveField(1)
  final String path; // e.g., '/expenses'

  @HiveField(2)
  final String method; // POST, PUT, DELETE

  @HiveField(3)
  final Map<String, dynamic> body;

  @HiveField(4)
  final DateTime createdAt;

  @HiveField(5)
  int retryCount;

  @HiveField(6)
  final String? targetBox;

  @HiveField(7)
  final String? targetId;

  SyncOperation({
    required this.id,
    required this.path,
    required this.method,
    required this.body,
    required this.createdAt,
    this.retryCount = 0,
    this.targetBox,
    this.targetId,
  });
}
