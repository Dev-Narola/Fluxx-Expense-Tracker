import 'package:hive_ce/hive.dart';
import 'package:json_annotation/json_annotation.dart';

part 'transaction_type.g.dart';

@HiveType(typeId: 9)
@JsonEnum()
enum TransactionType {
  @HiveField(0)
  expense,
  @HiveField(1)
  income,
}

@HiveType(typeId: 10)
@JsonEnum()
enum TransactionSource {
  @HiveField(0)
  manual,
  @HiveField(1)
  sms,
  @HiveField(2)
  bank,
}
