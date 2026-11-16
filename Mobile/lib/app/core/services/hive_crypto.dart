import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:hive_ce/hive.dart';

/// AES-256 cipher used for every Hive box. The key lives in flutter_secure_storage
/// (Android Keystore), so the box files are unreadable off-device.
late final HiveAesCipher hiveCipher;

/// Every box the app opens. Keep in sync when adding a box.
const hiveBoxes = [
  'security_box',
  'settings',
  'wallet_prefs',
  'pending_sync',
  'pending_sms',
  'cached_categories',
  'cached_transactions',
  'cached_wallets',
  'http_cache',
];

const _storage = FlutterSecureStorage();

/// Call after Hive adapters are registered and before any box is opened.
Future<void> initHiveEncryption() async {
  var key = await _storage.read(key: 'hive_key');
  if (key == null) {
    key = base64Url.encode(Hive.generateSecureKey());
    await _storage.write(key: 'hive_key', value: key);
  }
  hiveCipher = HiveAesCipher(base64Url.decode(key));

  for (final name in hiveBoxes) {
    await _encryptLegacyBox(name);
  }
}

/// Builds before encryption wrote plain boxes. Opening one of those with a cipher
/// makes Hive's crash recovery truncate it, so copy each across exactly once.
Future<void> _encryptLegacyBox(String name) async {
  final flag = 'hive_encrypted_$name';
  if (await _storage.read(key: flag) != null) return;
  if (await Hive.boxExists(name)) {
    final plain = await Hive.openBox(name);
    final data = Map<dynamic, dynamic>.from(plain.toMap());
    await plain.deleteFromDisk();
    final box = await Hive.openBox(name, encryptionCipher: hiveCipher);
    await box.putAll(data);
    await box.close();
  }
  await _storage.write(key: flag, value: '1');
}
