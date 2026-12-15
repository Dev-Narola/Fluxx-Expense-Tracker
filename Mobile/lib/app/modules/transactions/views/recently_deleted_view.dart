import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import 'package:flux/app/core/constants/colors.dart';
import 'package:flux/app/core/network/expense_category_api_service.dart';
import 'package:flux/app/core/services/settings_service.dart';
import 'package:flux/app/core/utils/api_error.dart';
import 'package:flux/app/core/utils/id_utils.dart';
import 'package:flux/app/core/widgets/app_bars/full_screen_app_bar.dart';
import 'package:flux/app/modules/wallets/controllers/wallets_controller.dart';
import 'package:flux/app/core/utils/money_format.dart';

/// Deleted expenses that can still be restored (D1). The server removes them
/// for good after 30 days.
class RecentlyDeletedScreen extends StatefulWidget {
  const RecentlyDeletedScreen({super.key});

  @override
  State<RecentlyDeletedScreen> createState() => _RecentlyDeletedScreenState();
}

class _RecentlyDeletedScreenState extends State<RecentlyDeletedScreen> {
  final _api = ExpenseApiService(Get.find<Dio>());
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;
  String? _error;
  final Set<String> _restoring = {};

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
      final data = await _api.getDeletedExpenses();
      _items = data.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    } catch (e) {
      _error = apiErrorMessage(e, fallback: 'Could not load deleted expenses.');
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _restore(Map<String, dynamic> item) async {
    final id = IdUtils.safeId(item);
    if (id == null) return;
    setState(() => _restoring.add(id));
    try {
      await _api.restoreExpense(id);
      _items.removeWhere((e) => IdUtils.safeId(e) == id);
      if (Get.isRegistered<WalletsController>()) {
        await Get.find<WalletsController>().fetchWallets();
      }
      Get.snackbar('Restored', '"${item['title']}" is back, and your balance is updated.');
    } catch (e) {
      Get.snackbar('Error', apiErrorMessage(e, fallback: 'Could not restore this expense.'));
    }
    if (mounted) setState(() => _restoring.remove(id));
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = isDark ? AppColors.textDarkSecondary : AppColors.textLightSecondary;
    final text = isDark ? AppColors.textDarkPrimary : AppColors.textLightPrimary;
    final symbol = Get.find<SettingsService>().symbol;

    Widget body;
    if (_loading) {
      body = const Center(child: CircularProgressIndicator());
    } else if (_error != null) {
      body = _Message(text: _error!, color: muted, onRetry: _load);
    } else if (_items.isEmpty) {
      body = _Message(text: 'Nothing here. Deleted expenses stay for 30 days.', color: muted);
    } else {
      body = ListView.separated(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        itemCount: _items.length + 1,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (context, index) {
          if (index == 0) {
            return Text(
              'Deleted expenses are removed permanently after 30 days. Restoring one takes '
              'the amount out of your balance again.',
              style: GoogleFonts.plusJakartaSans(color: muted, fontSize: 13, height: 1.4),
            );
          }
          final item = _items[index - 1];
          final id = IdUtils.safeId(item) ?? '';
          final amount = (item['amount'] as num?)?.toDouble() ?? 0;
          final deletedAt = DateTime.tryParse(item['deleted_at']?.toString() ?? '')?.toLocal();
          final daysLeft = deletedAt == null
              ? null
              : 30 - DateTime.now().difference(deletedAt).inDays;
          return Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkSurfaceContainer : AppColors.lightSurface,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item['title']?.toString() ?? 'Expense',
                        style: GoogleFonts.plusJakartaSans(color: text, fontSize: 15, fontWeight: FontWeight.w600),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        [
                          '$symbol${moneyFormat('#,##,##0.##').format(amount)}',
                          if (deletedAt != null) 'deleted ${DateFormat('dd MMM').format(deletedAt)}',
                          if (daysLeft != null) '${daysLeft.clamp(0, 30)} days left',
                        ].join(' · '),
                        style: GoogleFonts.plusJakartaSans(color: muted, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                _restoring.contains(id)
                    ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2))
                    : FilledButton.tonal(onPressed: () => _restore(item), child: const Text('Restore')),
              ],
            ),
          );
        },
      );
    }

    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBackground : AppColors.lightBackground,
      appBar: const FullScreenAppBar(title: 'Recently Deleted'),
      body: RefreshIndicator(onRefresh: _load, child: body),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.text, required this.color, this.onRetry});

  final String text;
  final Color color;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(32),
      children: [
        const SizedBox(height: 80),
        Text(text, textAlign: TextAlign.center, style: GoogleFonts.plusJakartaSans(color: color, fontSize: 14)),
        if (onRetry != null) ...[
          const SizedBox(height: 12),
          Center(child: TextButton(onPressed: onRetry, child: const Text('Try again'))),
        ],
      ],
    );
  }
}
