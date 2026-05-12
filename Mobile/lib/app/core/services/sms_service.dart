import 'package:get/get.dart';
import 'package:telephony/telephony.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../data/models/transaction.dart';
import '../../data/models/transaction_type.dart';
import 'notification_service.dart';
import '../models/app_notification.dart';
import 'package:uuid/uuid.dart';

class SmsService extends GetxService {
  static const _knownSenders = [
    'HDFCBK', 'ICICIB', 'SBINB', 'AXISBK', 'KOTAKB',
    'PAYTMB', 'GPAY', 'PHONEPE', 'AMAZONPAY', 'MOBIKWK',
    'VM-HDFCBK', 'BP-ICICIB',
  ];

  static final _amountRegex = RegExp(
    r'(?:INR|Rs\.?|₹)\s*([\d,]+(?:\.\d{1,2})?)',
    caseSensitive: false,
  );

  static const _debitKeywords = [
    'debited', 'deducted', 'paid', 'sent', 'withdrawn',
    'payment of', 'spent', 'purchase',
  ];

  static const _creditKeywords = [
    'credited', 'received', 'deposited', 'added', 'refund',
    'cashback', 'transferred to your',
  ];

  Future<SmsService> init() async {
    final status = await Permission.sms.request();
    if (status.isGranted) {
      await _readExistingSms();
      _listenForNewSms();
    }
    return this;
  }

  void _listenForNewSms() {
    Telephony.instance.listenIncomingSms(
      onNewMessage: (message) => _processSms(message),
      listenInBackground: false,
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

    for (var message in messages) {
      _processSms(message);
    }
  }

  Transaction? _processSms(SmsMessage message) {
    if (!_isFinancialSms(message.address ?? '')) return null;

    final body = message.body ?? '';
    final amount = _extractAmount(body);
    if (amount == null) return null;

    final type = _extractType(body);
    final description = _extractDescription(body);
    final date = DateTime.fromMillisecondsSinceEpoch(message.date ?? 0);

    final tx = Transaction(
      id: const Uuid().v4(),
      amount: amount,
      type: type,
      category: type == TransactionType.expense ? 'Other Expense' : 'Other Income',
      description: description,
      date: date,
      isAutoRecorded: true,
      // Default to empty wallet ID, backend will use default wallet if available or user will adjust
      walletId: '', 
    );

    // Save transaction and check duplicates etc. (TODO: integrate TransactionRepository later)
    
    try {
        Get.find<NotificationService>().push(AppNotification(
          id: const Uuid().v4(),
          type: NotificationType.sms,
          title: 'New Transaction Detected',
          body: 'Found ${type == TransactionType.expense ? 'expense' : 'income'} of ₹$amount from SMS.',
          createdAt: DateTime.now(),
        ));
    } catch (_) {
        // NotificationService might not be ready in tests
    }

    return tx;
  }

  bool _isFinancialSms(String sender) =>
      _knownSenders.any((s) => sender.toUpperCase().contains(s));

  double? _extractAmount(String body) {
    final match = _amountRegex.firstMatch(body);
    if (match == null) return null;
    return double.tryParse(match.group(1)!.replaceAll(',', ''));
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
