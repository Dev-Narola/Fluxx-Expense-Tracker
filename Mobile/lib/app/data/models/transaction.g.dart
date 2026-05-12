// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'transaction.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class TransactionAdapter extends TypeAdapter<Transaction> {
  @override
  final typeId = 8;

  @override
  Transaction read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return Transaction(
      id: fields[0] as String,
      amount: (fields[1] as num).toDouble(),
      type: fields[2] as TransactionType,
      category: fields[3] as String,
      description: fields[4] as String,
      date: fields[5] as DateTime,
      isAutoRecorded: fields[6] == null ? false : fields[6] as bool,
      walletId: fields[7] as String,
      source: fields[8] == null
          ? TransactionSource.manual
          : fields[8] as TransactionSource,
      walletName: fields[9] as String?,
      synced: fields[10] == null ? true : fields[10] as bool,
    );
  }

  @override
  void write(BinaryWriter writer, Transaction obj) {
    writer
      ..writeByte(11)
      ..writeByte(0)
      ..write(obj.id)
      ..writeByte(1)
      ..write(obj.amount)
      ..writeByte(2)
      ..write(obj.type)
      ..writeByte(3)
      ..write(obj.category)
      ..writeByte(4)
      ..write(obj.description)
      ..writeByte(5)
      ..write(obj.date)
      ..writeByte(6)
      ..write(obj.isAutoRecorded)
      ..writeByte(7)
      ..write(obj.walletId)
      ..writeByte(8)
      ..write(obj.source)
      ..writeByte(9)
      ..write(obj.walletName)
      ..writeByte(10)
      ..write(obj.synced);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TransactionAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

Transaction _$TransactionFromJson(Map<String, dynamic> json) => Transaction(
  id: json['id'] as String,
  amount: (json['amount'] as num).toDouble(),
  type: $enumDecode(_$TransactionTypeEnumMap, json['type']),
  category: json['category'] as String,
  description: json['description'] as String,
  date: DateTime.parse(json['date'] as String),
  isAutoRecorded: json['isAutoRecorded'] as bool? ?? false,
  walletId: json['walletId'] as String,
  source:
      $enumDecodeNullable(_$TransactionSourceEnumMap, json['source']) ??
      TransactionSource.manual,
  walletName: json['walletName'] as String?,
  synced: json['synced'] as bool? ?? true,
);

Map<String, dynamic> _$TransactionToJson(Transaction instance) =>
    <String, dynamic>{
      'id': instance.id,
      'amount': instance.amount,
      'type': _$TransactionTypeEnumMap[instance.type]!,
      'category': instance.category,
      'description': instance.description,
      'date': instance.date.toIso8601String(),
      'isAutoRecorded': instance.isAutoRecorded,
      'walletId': instance.walletId,
      'source': _$TransactionSourceEnumMap[instance.source]!,
      'walletName': instance.walletName,
      'synced': instance.synced,
    };

const _$TransactionTypeEnumMap = {
  TransactionType.expense: 'expense',
  TransactionType.income: 'income',
};

const _$TransactionSourceEnumMap = {
  TransactionSource.manual: 'manual',
  TransactionSource.sms: 'sms',
  TransactionSource.bank: 'bank',
};
