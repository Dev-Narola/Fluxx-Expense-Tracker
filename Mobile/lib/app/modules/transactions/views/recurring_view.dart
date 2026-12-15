import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import 'package:flux/app/core/constants/colors.dart';
import 'package:flux/app/core/network/expense_category_api_service.dart';
import 'package:flux/app/core/network/wallet_api_service.dart';
import 'package:flux/app/core/services/settings_service.dart';
import 'package:flux/app/core/utils/api_error.dart';
import 'package:flux/app/core/utils/id_utils.dart';
import 'package:flux/app/core/widgets/app_bars/full_screen_app_bar.dart';
import 'package:flux/app/core/utils/money_format.dart';

/// Everything that repeats: expenses (D4: pause, resume, cancel) and income such
/// as a salary (C3: stop).
class RecurringScreen extends StatefulWidget {
  const RecurringScreen({super.key});

  @override
  State<RecurringScreen> createState() => _RecurringScreenState();
}

class _RecurringScreenState extends State<RecurringScreen> {
  final _expenses = ExpenseApiService(Get.find<Dio>());
  final _wallet = WalletApiService(Get.find<Dio>());
  List<Map<String, dynamic>> _recurringExpenses = [];
  List<Map<String, dynamic>> _recurringIncome = [];
  bool _loading = true;
  String? _error;
  final Set<String> _busy = {};

  static const _cycles = {'daily': 'Daily', 'weekly': 'Weekly', 'monthly': 'Monthly', 'yearly': 'Yearly'};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        _expenses.getRecurringExpenses(),
        _wallet.listIncome(recurring: true),
      ]);
      _recurringExpenses = results[0].map((e) => Map<String, dynamic>.from(e as Map)).toList();
      _recurringIncome = results[1].map((e) => Map<String, dynamic>.from(e as Map)).toList();
    } catch (e) {
      _error = apiErrorMessage(e, fallback: 'Could not load recurring items.');
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _run(String id, Future<void> Function() action, String done) async {
    setState(() => _busy.add(id));
    try {
      await action();
      Get.snackbar('Done', done);
      await _load();
    } catch (e) {
      Get.snackbar('Error', apiErrorMessage(e, fallback: 'That did not work. Try again.'));
    }
    if (mounted) setState(() => _busy.remove(id));
  }

  Future<bool> _confirm(String title, String body) async =>
      await Get.dialog<bool>(AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(onPressed: () => Get.back(result: false), child: const Text('Keep')),
          TextButton(
            onPressed: () => Get.back(result: true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Stop'),
          ),
        ],
      )) ==
      true;

  void _togglePause(Map<String, dynamic> item) {
    final id = IdUtils.safeId(item)!;
    final active = (item['recurrence'] as Map?)?['is_active'] != false;
    _run(
      id,
      () => _expenses.updateRecurrence(id, {'is_active': !active}),
      active ? 'Paused. It won\'t be added until you resume it.' : 'Resumed.',
    );
  }

  Future<void> _cancelExpense(Map<String, dynamic> item) async {
    if (!await _confirm('Stop repeating?', '"${item['title']}" stays in your history but won\'t be added again.')) {
      return;
    }
    final id = IdUtils.safeId(item)!;
    _run(id, () => _expenses.cancelRecurrence(id), 'It won\'t repeat any more.');
  }

  Future<void> _stopIncome(Map<String, dynamic> item) async {
    if (!await _confirm('Stop this income?', '"${item['title']}" stays in your history but won\'t be added again.')) {
      return;
    }
    final id = IdUtils.safeId(item)!;
    _run(id, () => _wallet.updateIncome(id, {'is_recurring': false}), 'It won\'t be added again.');
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = isDark ? AppColors.textDarkSecondary : AppColors.textLightSecondary;

    Widget body;
    if (_loading) {
      body = const Center(child: CircularProgressIndicator());
    } else if (_error != null) {
      body = ListView(padding: const EdgeInsets.all(32), children: [
        const SizedBox(height: 80),
        Text(_error!, textAlign: TextAlign.center, style: TextStyle(color: muted)),
        Center(child: TextButton(onPressed: _load, child: const Text('Try again'))),
      ]);
    } else {
      body = ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          _section('EXPENSES', muted),
          if (_recurringExpenses.isEmpty)
            _empty('Turn on "Recurring" when adding an expense to see it here.', muted),
          for (final item in _recurringExpenses) _expenseTile(item, isDark),
          const SizedBox(height: 20),
          _section('INCOME', muted),
          if (_recurringIncome.isEmpty)
            _empty('Turn on "Repeats monthly" when adding income, such as a salary.', muted),
          for (final item in _recurringIncome) _incomeTile(item, isDark),
        ],
      );
    }

    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBackground : AppColors.lightBackground,
      appBar: const FullScreenAppBar(title: 'Recurring'),
      body: RefreshIndicator(onRefresh: _load, child: body),
    );
  }

  Widget _section(String title, Color color) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Text(
          title,
          style: GoogleFonts.plusJakartaSans(color: color, fontSize: 12, fontWeight: FontWeight.w600, letterSpacing: 0.5),
        ),
      );

  Widget _empty(String text, Color color) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Text(text, style: GoogleFonts.plusJakartaSans(color: color, fontSize: 13)),
      );

  String _money(dynamic amount) =>
      '${Get.find<SettingsService>().symbol}${moneyFormat('#,##,##0.##').format((amount as num?) ?? 0)}';

  String _date(dynamic value) {
    final date = DateTime.tryParse(value?.toString() ?? '')?.toLocal();
    return date == null ? '' : DateFormat('dd MMM yyyy').format(date);
  }

  Widget _card({required bool isDark, required Widget child}) => Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkSurfaceContainer : AppColors.lightSurface,
          borderRadius: BorderRadius.circular(16),
        ),
        child: child,
      );

  Widget _expenseTile(Map<String, dynamic> item, bool isDark) {
    final id = IdUtils.safeId(item) ?? '';
    final recurrence = (item['recurrence'] as Map?) ?? const {};
    final active = recurrence['is_active'] != false;
    final cycle = _cycles[recurrence['cycle']] ?? 'Monthly';
    final subtitle = active ? '$cycle · next ${_date(recurrence['next_date'])}' : '$cycle · paused';
    return _card(
      isDark: isDark,
      child: Row(
        children: [
          Expanded(child: _titleBlock(item['title'], _money(item['amount']), subtitle, isDark, dimmed: !active)),
          if (_busy.contains(id))
            const Padding(
              padding: EdgeInsets.all(12),
              child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
            )
          else ...[
            IconButton(
              tooltip: active ? 'Pause' : 'Resume',
              onPressed: () => _togglePause(item),
              icon: Icon(active ? Icons.pause_circle_outline : Icons.play_circle_outline),
            ),
            IconButton(
              tooltip: 'Stop repeating',
              onPressed: () => _cancelExpense(item),
              icon: const Icon(Icons.cancel_outlined, color: AppColors.error),
            ),
          ],
        ],
      ),
    );
  }

  Widget _incomeTile(Map<String, dynamic> item, bool isDark) {
    final id = IdUtils.safeId(item) ?? '';
    final subtitle = 'Every month on day ${item['recurrence_day'] ?? '?'} · next ${_date(item['next_date'])}';
    return _card(
      isDark: isDark,
      child: Row(
        children: [
          Expanded(child: _titleBlock(item['title'], _money(item['amount']), subtitle, isDark)),
          if (_busy.contains(id))
            const Padding(
              padding: EdgeInsets.all(12),
              child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
            )
          else
            IconButton(
              tooltip: 'Stop',
              onPressed: () => _stopIncome(item),
              icon: const Icon(Icons.cancel_outlined, color: AppColors.error),
            ),
        ],
      ),
    );
  }

  Widget _titleBlock(dynamic title, String amount, String subtitle, bool isDark, {bool dimmed = false}) {
    final text = isDark ? AppColors.textDarkPrimary : AppColors.textLightPrimary;
    final muted = isDark ? AppColors.textDarkSecondary : AppColors.textLightSecondary;
    return Opacity(
      opacity: dimmed ? 0.55 : 1,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title?.toString() ?? '',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.plusJakartaSans(color: text, fontSize: 15, fontWeight: FontWeight.w600),
                ),
              ),
              Text(amount, style: GoogleFonts.dmMono(color: text, fontSize: 14, fontWeight: FontWeight.w600)),
            ],
          ),
          const SizedBox(height: 4),
          Text(subtitle, style: GoogleFonts.plusJakartaSans(color: muted, fontSize: 12)),
        ],
      ),
    );
  }
}
