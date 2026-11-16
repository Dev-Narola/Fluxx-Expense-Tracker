import 'dart:async';
import 'package:flux/app/modules/wallets/views/widgets/wallet_widgets.dart';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:get/get.dart';
import 'package:hive_ce/hive.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:telephony/telephony.dart';

import 'package:flux/app/core/services/connectivity_service.dart';
import 'package:flux/app/core/services/hive_crypto.dart';

/// Messages that arrive while the app is closed stay in the phone's inbox, and
/// [SmsService.scanInbox] picks them up on the next start. Opening Hive from this
/// background isolate would race the app's own copy of the box, so it does nothing.
@pragma('vm:entry-point')
void smsBackgroundMessageHandler(SmsMessage message) {}

/// Personal numbers and one-time codes never leave the phone (K2 step 2).
bool shouldSendSmsToServer(String sender, String body) {
  final s = sender.trim();
  if (s.isEmpty || s.startsWith('+') || RegExp(r'^\d+$').hasMatch(s)) return false;
  if (RegExp(r'\botp\b|one[\s-]?time\s+pass', caseSensitive: false).hasMatch(body)) {
    return false;
  }
  return true;
}

/// Bank SMS detection. The server reads each message; the app only filters,
/// remembers what it has already checked, and keeps the detected ones for review.
class SmsService extends GetxService {
  static const boxName = 'pending_sms';
  // Bookkeeping keys share the box with the pending items, which are keyed by external_id.
  static const _watermarkKey = '_last_sms_ms';
  static const _askedKey = '_asked_permission';
  static const _firstScanWindow = Duration(days: 1);
  static const _maxPerScan = 50;

  late Box<String> _box;
  final pendingTransactions = <Map<String, dynamic>>[].obs;
  final hasPermission = false.obs;

  /// Remote Config can switch detection off (S3).
  bool enabled = true;

  bool _scanning = false;
  bool _rescan = false;

  Future<SmsService> init() async {
    _box = await Hive.openBox<String>(boxName, encryptionCipher: hiveCipher);
    // The old on-phone parser stored Transaction objects here. They can't be saved
    // without the server's external_id, so they're dropped.
    if (await Hive.boxExists('pending_transactions')) {
      await Hive.deleteBoxFromDisk('pending_transactions');
    }
    _loadPending();

    // Requesting permission here would deadlock: the Activity isn't ready yet.
    hasPermission.value = await Permission.sms.isGranted;
    if (hasPermission.value) _start();

    final connectivity = Get.find<ConnectivityService>();
    ever<bool>(connectivity.isConnected, (online) {
      if (online && hasPermission.value) unawaited(scanInbox());
    });
    return this;
  }

  bool get askedForPermission => _box.get(_askedKey) == '1';

  Future<void> markAskedForPermission() => _box.put(_askedKey, '1');

  Future<bool> requestPermissionAndStart() async {
    await markAskedForPermission();
    final status = await Permission.sms.request();
    hasPermission.value = status.isGranted;
    if (status.isGranted) _start();
    return status.isGranted;
  }

  void _start() {
    if (!enabled) return;
    Telephony.instance.listenIncomingSms(
      onNewMessage: (_) => unawaited(scanInbox()),
      onBackgroundMessage: smsBackgroundMessageHandler,
      listenInBackground: true,
    );
    unawaited(scanInbox());
  }

  /// Sends every inbox message newer than the last one checked to the server.
  Future<void> scanInbox() async {
    if (!enabled || !hasPermission.value) return;
    if (_scanning) {
      _rescan = true;
      return;
    }
    _scanning = true;
    try {
      do {
        _rescan = false;
        await _scanOnce();
      } while (_rescan);
    } finally {
      _scanning = false;
    }
  }

  Future<void> _scanOnce() async {
    if (!Get.find<ConnectivityService>().isConnected.value) return;

    final since = int.tryParse(_box.get(_watermarkKey) ?? '') ??
        DateTime.now().subtract(_firstScanWindow).millisecondsSinceEpoch;
    final messages = await Telephony.instance.getInboxSms(
      columns: [SmsColumn.ADDRESS, SmsColumn.BODY, SmsColumn.DATE],
      filter: SmsFilter.where(SmsColumn.DATE).greaterThan(since.toString()),
      sortOrder: [OrderBy(SmsColumn.DATE, sort: Sort.ASC)],
    );

    final dio = Get.find<Dio>();
    for (final message in messages.take(_maxPerScan)) {
      final date = message.date ?? since;
      final sender = message.address ?? '';
      final body = message.body ?? '';
      if (shouldSendSmsToServer(sender, body)) {
        try {
          final r = await dio.post('/v1/imports/sms/parse', data: {
            'sender': sender.length > 30 ? sender.substring(0, 30) : sender,
            'body': body.length > 1000 ? body.substring(0, 1000) : body,
            'received_at': DateTime.fromMillisecondsSinceEpoch(date).toIso8601String(),
          });
          final data = Map<String, dynamic>.from(r.data as Map);
          if (data['is_transaction'] == true && data['already_imported'] != true) {
            final id = data['external_id'].toString();
            await _box.put(id, jsonEncode(data));
          }
        } on DioException catch (e) {
          // Offline or server asleep: stop here and retry from this message later.
          if (e.response == null) break;
          // Any other refusal (e.g. 422) won't change on retry, so move past it.
        }
      }
      await _box.put(_watermarkKey, date.toString());
    }
    _loadPending();
    if (messages.length > _maxPerScan) _rescan = true;
  }

  void _loadPending() {
    final items = <Map<String, dynamic>>[];
    for (final key in _box.keys) {
      if (key.toString().startsWith('_')) continue;
      final raw = _box.get(key);
      if (raw == null) continue;
      items.add(Map<String, dynamic>.from(jsonDecode(raw) as Map));
    }
    items.sort((a, b) => (b['date'] ?? '').toString().compareTo((a['date'] ?? '').toString()));
    pendingTransactions.assignAll(items);
  }

  Future<void> dismissPending(String externalId) async {
    await _box.delete(externalId);
    pendingTransactions.removeWhere((t) => t['external_id'] == externalId);
  }

  /// Arguments for the expense form (A6): the form saves with this external_id.
  Map<String, dynamic> expensePrefill(Map<String, dynamic> item) => {
        'prefill': true,
        'amount': item['amount'],
        'title': item['title'],
        'category_id': item['suggested_category_id'],
        'payment_method': item['payment_method'],
        'date': item['date'],
        'external_id': item['external_id'],
      };

  /// Income has no form field for the external_id, so it's saved straight away.
  Future<Map<String, dynamic>> commitIncome(Map<String, dynamic> item) async {
    final r = await Get.find<Dio>().post('/v1/imports/commit', data: {
      'source': 'sms',
      'wallet_id': ?WalletPicker.initialWalletId, // the wallet the app is showing
      'items': [
        {
          'type': 'income',
          'title': item['title'],
          'amount': item['amount'],
          'date': item['date'],
          'payment_method': item['payment_method'],
          'external_id': item['external_id'],
        },
      ],
    });
    await dismissPending(item['external_id'].toString());
    return Map<String, dynamic>.from(r.data as Map);
  }
}
