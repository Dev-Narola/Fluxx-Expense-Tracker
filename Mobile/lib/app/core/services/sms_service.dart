import 'package:hive_ce/hive.dart';
import 'package:get/get.dart';
import 'package:telephony/telephony.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../data/models/transaction.dart';
import '../../data/models/transaction_type.dart';
import 'notification_service.dart';
import '../models/app_notification.dart';
import 'package:uuid/uuid.dart';
import 'package:flux/app/core/services/settings_service.dart';

@pragma('vm:entry-point')
void smsBackgroundMessageHandler(SmsMessage message) async {
  // In background, we might not have full GetX initialized.
  // The simplest is to just let the OS wake up the app if we need to,
  // but for now, we rely on the foreground/app-start historical fetch.
}

class SmsService extends GetxService {
  static const _knownSenders = [
    'HDFCBK', 'ICICIB', 'SBINB', 'AXISBK', 'KOTAKB',
    'PAYTMB', 'GPAY', 'PHONEPE', 'AMAZONPAY', 'MOBIKWK',
    'VM-HDFCBK', 'BP-ICICIB',
  ];

  static const _debitKeywords = [
    'debited', 'deducted', 'paid', 'sent', 'withdrawn',
    'payment of', 'spent', 'purchase',
  ];

  static const _creditKeywords = [
    'credited', 'received', 'deposited', 'added', 'refund',
    'cashback', 'transferred to your',
  ];

  late Box<Transaction> _pendingBox;
  final pendingTransactions = <Transaction>[].obs;
  String _lastProcessedDate = '';

  Future<SmsService> init() async {
    _pendingBox = await Hive.openBox<Transaction>('pending_transactions');
    pendingTransactions.assignAll(_pendingBox.values.toList());

    // Do not request permission here, as this is called in main() before runApp().
    // Requesting here will cause a deadlock because the Activity isn't ready.
    final isGranted = await Permission.sms.isGranted;
    if (isGranted) {
      await _readExistingSms();
      _listenForNewSms();
    }
    return this;
  }
  
  Future<void> requestPermissionAndStart() async {
    final status = await Permission.sms.request();
    if (status.isGranted) {
      await _readExistingSms();
      _listenForNewSms();
    }
  }

  void _listenForNewSms() {
    Telephony.instance.listenIncomingSms(
      onNewMessage: (message) => _processSms(message),
      onBackgroundMessage: smsBackgroundMessageHandler,
      listenInBackground: true,
    );
  }

  Future<void> _readExistingSms() async {
    // Read last 7 days of SMS from inbox
    final now = DateTime.now().millisecondsSinceEpoch;
    final sevenDaysAgo = now - (7 * 24 * 60 * 60 * 1000);
    
    final messages = await Telephony.instance.getInboxSms(
      columns: [SmsColumn.ADDRESS, SmsColumn.BODY, SmsColumn.DATE],
      filter: SmsFilter.where(SmsColumn.DATE).greaterThan(sevenDaysAgo.toString()),
      sortOrder: [OrderBy(SmsColumn.DATE, sort: Sort.DESC)],
    );

    Future.microtask(() {
      for (var message in messages) {
        _processSms(message);
      }
    });
  }

  Transaction? _processSms(SmsMessage message) {
    if (!_isFinancialSms(message.address ?? '')) return null;

    final body = message.body ?? '';
    final amount = _extractAmount(body);
    if (amount == null) return null;

    final type = _extractType(body);
    final description = _extractDescription(body);
    final date = DateTime.fromMillisecondsSinceEpoch(message.date ?? 0);

    // Prevent duplicates based on amount, type and close date
    final isDuplicate = pendingTransactions.any((t) =>
        t.amount == amount &&
        t.type == type &&
        t.date.difference(date).inMinutes.abs() < 5);

    if (isDuplicate) return null;

    final tx = Transaction(
      id: const Uuid().v4(),
      amount: amount,
      type: type,
      category: type == TransactionType.expense ? 'Other Expense' : 'Other Income',
      description: description,
      date: date,
      isAutoRecorded: true,
      walletId: '', 
    );
    
    _pendingBox.put(tx.id, tx);
    pendingTransactions.add(tx);
    
    try {
        Get.find<NotificationService>().push(AppNotification(
          id: const Uuid().v4(),
          type: NotificationType.sms,
          title: 'New Transaction Detected',
          body: 'Found ${type == TransactionType.expense ? 'expense' : 'income'} of ${Get.find<SettingsService>().symbol}$amount from SMS.',
          createdAt: DateTime.now(),
        ));
    } catch (_) {
        // NotificationService might not be ready in tests
    }

    return tx;
  }

  Future<void> dismissPending(String id) async {
    await _pendingBox.delete(id);
    pendingTransactions.removeWhere((t) => t.id == id);
  }

  bool _isFinancialSms(String sender) =>
      _knownSenders.any((s) => sender.toUpperCase().contains(s));

  double? _extractAmount(String body) {
    // FIX: Safely retrieve the current currency symbol at runtime execution
    final symbol = Get.find<SettingsService>().symbol;
    
    // FIX: Escape special regex characters (like '$') so the engine treats it as clean text
    final escapedSymbol = RegExp.escape(symbol);

    // FIX: Dynamic non-raw string regex object implementation
    final amountRegex = RegExp(
      '(?:INR|Rs\\.?|$escapedSymbol)\\s*([\\d,]+(?:\\.\\d{1,2})?)',
      caseSensitive: false,
    );

    final match = amountRegex.firstMatch(body);
    if (match == null) return null;

    // FIX: Protects app against null check crash if capture group matches incorrectly
    final capturedGroup = match.group(1);
    if (capturedGroup == null) return null;

    return double.tryParse(capturedGroup.replaceAll(',', ''));
  }

  TransactionType _extractType(String body) {
    final lower = body.toLowerCase();
    if (_debitKeywords.any((k) => lower.contains(k))) return TransactionType.expense;
    if (_creditKeywords.any((k) => lower.contains(k))) return TransactionType.income;
    return TransactionType.expense;
  }
  
  String _extractDescription(String body) {
      return body.length > 50 ? '${body.substring(0, 47)}...' : body;
  }
}
