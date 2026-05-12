import 'package:hive_ce/hive.dart';
import 'package:json_annotation/json_annotation.dart';
import 'transaction_type.dart';

part 'transaction.g.dart';

@HiveType(typeId: 8)
@JsonSerializable()
class Transaction extends HiveObject {
  @HiveField(0)
  final String id;

  @HiveField(1)
  final double amount;

  @HiveField(2)
  final TransactionType type;

  @HiveField(3)
  final String category;

  @HiveField(4)
  final String description;

  @HiveField(5)
  final DateTime date;

  @HiveField(6)
  final bool isAutoRecorded;

  @HiveField(7)
  final String walletId;

  @HiveField(8)
  final TransactionSource source;

  @HiveField(9)
  final String? walletName;

  @HiveField(10)
  final bool synced;

  Transaction({
    required this.id,
    required this.amount,
    required this.type,
    required this.category,
    required this.description,
    required this.date,
    this.isAutoRecorded = false,
    required this.walletId,
    this.source = TransactionSource.manual,
    this.walletName,
    this.synced = true,
  });

  factory Transaction.fromJson(Map<String, dynamic> json) => _$TransactionFromJson(json);
  Map<String, dynamic> toJson() => _$TransactionToJson(this);
}
