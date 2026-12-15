import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flux/app/core/services/notification_service.dart';
import 'package:flux/app/core/services/settings_service.dart';
import 'package:flux/app/core/utils/api_error.dart';
import 'package:flux/app/modules/dashboard/controllers/dashboard_controller.dart';
import 'package:flux/app/modules/wallets/controllers/wallets_controller.dart';
import 'package:flux/app/modules/wallets/views/widgets/wallet_widgets.dart';
import 'package:flux/app/routes/app_pages.dart';

import 'package:dio/dio.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:get/get.dart';
import 'package:hive_ce/hive.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:telephony/telephony.dart';

import 'package:flux/app/core/services/connectivity_service.dart';
import 'package:flux/app/core/services/hive_crypto.dart';

/// Notification id of the "open Flux to add it" notice; the inbox scan replaces it.
const smsReviewNotificationId = 4242;

/// Messages that arrive while the app is closed stay in the phone's inbox, and
/// [SmsService.scanInbox] picks them up on the next start. Opening Hive from this
/// background isolate would race the app's own copy of the box, so it only posts a
/// notice for what looks like a bank payment; opening Flux reads it properly.
@pragma('vm:entry-point')
Future<void> smsBackgroundMessageHandler(SmsMessage message) async {
  final body = message.body ?? '';
  if (!shouldSendSmsToServer(message.address ?? '', body)) return;
  if (await _readingTurnedOff()) return;
  if (!RegExp(r'debited|credited|spent|paid|received|withdrawn|sent|charged|made a', caseSensitive: false).hasMatch(body) ||
      !RegExp(r'(rs\.?|inr|₹|[a-z]{3}|[$€£¥₱₦৳]|[a-z]\$)\s?\d', caseSensitive: false).hasMatch(body)) {
    return;
  }
  try {
    final plugin = FlutterLocalNotificationsPlugin();
    await plugin.initialize(
      const InitializationSettings(android: AndroidInitializationSettings('@mipmap/ic_launcher')),
    );
    await plugin.show(
      smsReviewNotificationId,
      'New bank payment',
      'Open Flux to add it.',
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'flux_sms',
          'Payments from bank SMS',
          channelDescription: 'Asks before adding a payment read from a bank SMS',
          importance: Importance.high,
          priority: Priority.high,
        ),
      ),
      payload: jsonEncode({'type': 'sms_review'}),
    );
  } catch (_) {}
}

/// A file, not Hive: the background isolate can't open the app's Hive boxes safely.
Future<File> _offFlag() async => File('${(await getApplicationSupportDirectory()).path}/sms_reading_off');

Future<bool> _readingTurnedOff() async {
  try {
    return await (await _offFlag()).exists();
  } catch (_) {
    return false;
  }
}

/// Where a notification's Cancel button (run in a background isolate) reaches the app.
const smsDismissPortName = 'flux_sms_dismiss';

/// Personal numbers and one-time codes never leave the phone (K2 step 2).
bool shouldSendSmsToServer(String sender, String body) {
  final s = sender.trim();
  // A bank's short code (72166) is fine; a person's number (7+ digits) never is.
  if (s.isEmpty || s.startsWith('+') || RegExp(r'^\d{7,}$').hasMatch(s)) return false;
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

  /// The user's own switch (Settings → Privacy → Read bank SMS): withdrawing consent.
  final userEnabled = true.obs;

  bool get active => enabled && userEnabled.value;

  bool _scanning = false;
  bool _rescan = false;

  Future<SmsService> init() async {
    _box = await Hive.openBox<String>(boxName, encryptionCipher: hiveCipher);
    // Cancel on a notification arrives from another isolate while the app is running.
    final port = ReceivePort();
    ui.IsolateNameServer.removePortNameMapping(smsDismissPortName);
    ui.IsolateNameServer.registerPortWithName(port.sendPort, smsDismissPortName);
    port.listen((id) => dismissPending(id.toString()));
    // The old on-phone parser stored Transaction objects here. They can't be saved
    // without the server's external_id, so they're dropped.
    if (await Hive.boxExists('pending_transactions')) {
      await Hive.deleteBoxFromDisk('pending_transactions');
    }
    _loadPending();
    userEnabled.value = !await _readingTurnedOff();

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

  /// Turning it off stops reading at once, in the app and in the background.
  Future<void> setUserEnabled(bool on) async {
    final flag = await _offFlag();
    if (on) {
      if (await flag.exists()) await flag.delete();
      userEnabled.value = true;
      if (hasPermission.value) {
        _start();
      } else {
        await requestPermissionAndStart();
      }
    } else {
      await flag.create(recursive: true);
      userEnabled.value = false;
    }
  }

  void _start() {
    if (!active) return;
    Telephony.instance.listenIncomingSms(
      onNewMessage: (_) => unawaited(scanInbox()),
      onBackgroundMessage: smsBackgroundMessageHandler,
      listenInBackground: true,
    );
    unawaited(scanInbox());
  }

  /// Sends every inbox message newer than the last one checked to the server.
  Future<void> scanInbox() async {
    if (!active || !hasPermission.value) return;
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
    if (Get.isRegistered<NotificationService>()) {
      unawaited(Get.find<NotificationService>().cancelNotification(smsReviewNotificationId));
    }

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
            final isNew = !_box.containsKey(id);
            await _box.put(id, jsonEncode(data));
            // Ask about fresh payments only, not the backlog read on first start.
            final fresh = DateTime.now().millisecondsSinceEpoch - date < const Duration(hours: 1).inMilliseconds;
            if (isNew && fresh && Get.isRegistered<NotificationService>()) {
              unawaited(Get.find<NotificationService>().showDetectedTransaction(data));
            }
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
    if (Get.isRegistered<NotificationService>()) {
      unawaited(Get.find<NotificationService>().cancelDetectedTransaction(externalId));
    }
  }

  /// Add from the Home card or the notification: expenses open the filled-in form,
  /// income is confirmed and saved.
  Future<void> addDetected(Map<String, dynamic> tx) async {
    if (tx['type'] == 'expense') {
      Get.toNamed(Routes.ADD_TRANSACTION, arguments: expensePrefill(tx));
      return;
    }
    final symbol = Get.find<SettingsService>().symbol;
    final ok = await Get.dialog<bool>(AlertDialog(
      title: const Text('Add this income?'),
      content: Text('${tx['title']}: $symbol${tx['amount']}'),
      actions: [
        TextButton(onPressed: () => Get.back(result: false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Get.back(result: true), child: const Text('Add')),
      ],
    ));
    if (ok != true) return;
    try {
      await commitIncome(tx);
      if (Get.isRegistered<WalletsController>()) {
        await Get.find<WalletsController>().fetchWallets();
      }
      Get.snackbar('Added', 'Income added to your wallet.');
    } catch (e) {
      Get.snackbar('Error', apiErrorMessage(e, fallback: 'Could not add this income.'));
    }
  }

  /// Add on the notification: Home goes underneath first, so Save or Back lands there.
  Future<void> openDetected(String externalId) async {
    Get.until((route) => route.isFirst || route.settings.name == Routes.DASHBOARD);
    if (Get.isRegistered<DashboardController>()) Get.find<DashboardController>().changeTab(0);
    final tx = pendingTransactions.firstWhereOrNull((t) => t['external_id'] == externalId);
    if (tx == null) {
      Get.snackbar('Already handled', 'That payment was already added or dismissed.');
      return;
    }
    await addDetected(tx);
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
