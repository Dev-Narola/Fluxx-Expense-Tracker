import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import 'package:flux/app/routes/app_pages.dart';
import 'package:flux/app/core/constants/colors.dart';
import '../controllers/transactions_controller.dart';
import 'package:flux/app/core/services/settings_service.dart';

// ---------------------------------------------------------------------------
// Root screen widget — no Obx at this level
// ---------------------------------------------------------------------------
class ExpenseListScreen extends GetView<TransactionsController> {
  const ExpenseListScreen({super.key});

  @override
  Widget build(BuildContext context) {
    debugPrint('🏗️ ExpenseListScreen: build()');
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor:
          isDark ? AppColors.darkSurface : AppColors.lightBackground,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _TransactionHeader(isDark: isDark),
            const SizedBox(height: 12),
            _FilterPillsRow(isDark: isDark),
            const SizedBox(height: 12),
            _SearchBar(isDark: isDark),
            const SizedBox(height: 4),
            Expanded(
              child: _TransactionList(isDark: isDark),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Header — static, no reactive state
// ---------------------------------------------------------------------------
class _TransactionHeader extends StatelessWidget {
  const _TransactionHeader({required this.isDark});
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 12, 20, 0),
      child: Row(
        children: [
          IconButton(
            onPressed: Get.back,
            icon: Icon(
              Icons.arrow_back_rounded,
              color: isDark
                  ? AppColors.textDarkPrimary
                  : AppColors.textLightPrimary,
              size: 22,
            ),
          ),
          const SizedBox(width: 4),
          Text(
            'All Transactions',
            style: GoogleFonts.manrope(
              color: isDark
                  ? AppColors.textDarkPrimary
                  : AppColors.textLightPrimary,
              fontSize: 20,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Filter pills — isolated Obx for transactionFilter only
// ---------------------------------------------------------------------------
class _FilterPillsRow extends GetView<TransactionsController> {
  const _FilterPillsRow({required this.isDark});
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Obx(() {
        final filter = controller.transactionFilter.value;
        return Row(
          children: [
            _Pill(isDark: isDark, label: 'All', isSelected: filter == 'All'),
            const SizedBox(width: 12),
            _Pill(
                isDark: isDark,
                label: 'Income',
                isSelected: filter == 'Income'),
            const SizedBox(width: 12),
            _Pill(
                isDark: isDark,
                label: 'Expenses',
                isSelected: filter == 'Expenses'),
          ],
        );
      }),
    );
  }
}

class _Pill extends GetView<TransactionsController> {
  const _Pill({
    required this.isDark,
    required this.label,
    required this.isSelected,
  });
  final bool isDark;
  final String label;
  final bool isSelected;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => controller.setFilter(label),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected
              ? AppColors.primary
              : (isDark
                  ? AppColors.darkSurfaceContainerHigh.withValues(alpha: 0.5)
                  : AppColors.lightSurfaceContainer),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? AppColors.primary : Colors.transparent,
          ),
        ),
        child: Text(
          label,
          style: GoogleFonts.plusJakartaSans(
            color: isSelected
                ? AppColors.onPrimary
                : (isDark
                    ? AppColors.textDarkSecondary
                    : AppColors.textLightSecondary),
            fontSize: 12,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Search bar — plain StatelessWidget, updates controller directly
// ---------------------------------------------------------------------------
class _SearchBar extends GetView<TransactionsController> {
  const _SearchBar({required this.isDark});
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 4.0),
      child: TextField(
        style: GoogleFonts.inter(
            color: isDark ? Colors.white : Colors.black87),
        decoration: InputDecoration(
          prefixIcon: Icon(
            Icons.search,
            color: isDark ? const Color(0xFF64748B) : Colors.grey,
          ),
          hintText: 'Search transactions...',
          hintStyle: GoogleFonts.inter(
              color: isDark ? const Color(0xFF475569) : Colors.grey),
          filled: true,
          fillColor: isDark
              ? AppColors.darkSurfaceContainer
              : AppColors.lightSurface,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide.none,
          ),
          contentPadding: const EdgeInsets.symmetric(vertical: 12),
        ),
        onChanged: (value) => controller.searchQuery.value = value,
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Transaction list — isolated Obx for list data only
// ---------------------------------------------------------------------------
class _TransactionList extends GetView<TransactionsController> {
  const _TransactionList({required this.isDark});
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: () => controller.fetchExpenses(reset: true),
      backgroundColor:
          isDark ? AppColors.darkSurfaceContainer : AppColors.lightSurface,
      color: AppColors.primary,
      child: Obx(() {
        final isLoading = controller.isLoading.value;
        final items = controller.filteredExpenses.toList();

        // Loading state
        if (isLoading && items.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }

        // Empty state
        if (!isLoading && items.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Text(
                controller.searchQuery.value.isNotEmpty
                    ? 'No transactions match your search.'
                    : 'No transactions recorded yet.',
                style: GoogleFonts.inter(
                  color: isDark
                      ? AppColors.textDarkSecondary
                      : AppColors.textLightSecondary,
                  fontSize: 14,
                ),
                textAlign: TextAlign.center,
              ),
            ),
          );
        }

        // Group transactions safely outside reactive zone by passing snapshot
        final grouped = _groupByDate(items);
        final dateKeys = grouped.keys.toList();

        return ListView.builder(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          itemCount: dateKeys.length + 1,
          itemBuilder: (context, index) {
            // Load more footer
            if (index == dateKeys.length) {
              return _LoadMoreButton(isDark: isDark);
            }
            final key = dateKeys[index];
            final group = grouped[key] ?? [];
            return _DateGroup(isDark: isDark, label: key, items: group);
          },
        );
      }),
    );
  }

  // Pure function — no Rx access, safe to call inside itemBuilder
  Map<String, List<dynamic>> _groupByDate(List<dynamic> items) {
    final grouped = <String, List<dynamic>>{};
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));

    for (final txn in items) {
      if (txn == null) continue;
      final dateStr = _safeString(txn is Map ? txn['date'] : null);
      DateTime? parsed;
      try {
        if (dateStr.isNotEmpty) parsed = DateTime.parse(dateStr);
      } catch (_) {
        parsed = null;
      }

      String label;
      if (parsed == null) {
        label = 'Other';
      } else {
        final day = DateTime(parsed.year, parsed.month, parsed.day);
        if (day == today) {
          label = 'Today';
        } else if (day == yesterday) {
          label = 'Yesterday';
        } else {
          label = DateFormat('dd MMM yyyy').format(parsed);
        }
      }
      grouped.putIfAbsent(label, () => []);
      grouped[label]!.add(txn);
    }
    return grouped;
  }

  static String _safeString(dynamic value) =>
      value?.toString() ?? '';
}

// ---------------------------------------------------------------------------
// Load more button
// ---------------------------------------------------------------------------
class _LoadMoreButton extends GetView<TransactionsController> {
  const _LoadMoreButton({required this.isDark});
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 20),
      child: Center(
        child: OutlinedButton(
          onPressed: () => controller.fetchExpenses(reset: false),
          style: OutlinedButton.styleFrom(
            side: BorderSide(
                color: isDark ? AppColors.darkOutline : AppColors.lightOutline),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            padding:
                const EdgeInsets.symmetric(horizontal: 32, vertical: 12),
          ),
          child: Text(
            'Load More',
            style: GoogleFonts.plusJakartaSans(
              color: isDark
                  ? AppColors.textDarkSecondary
                  : AppColors.textLightSecondary,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Date group header + items
// ---------------------------------------------------------------------------
class _DateGroup extends StatelessWidget {
  const _DateGroup({
    required this.isDark,
    required this.label,
    required this.items,
  });
  final bool isDark;
  final String label;
  final List<dynamic> items;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 12, bottom: 12),
          child: Row(
            children: [
              Text(
                label.toUpperCase(),
                style: GoogleFonts.plusJakartaSans(
                  color: isDark
                      ? AppColors.textDarkSecondary
                      : AppColors.textLightSecondary,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.2,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Container(
                  height: 1,
                  color: isDark
                      ? AppColors.darkOutline.withValues(alpha: 0.2)
                      : AppColors.lightOutline.withValues(alpha: 0.2),
                ),
              ),
            ],
          ),
        ),
        ...items.map((txn) => _TransactionCard(isDark: isDark, txn: txn)),
        const SizedBox(height: 4),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Individual transaction card — fully static, no Obx needed
// ---------------------------------------------------------------------------
class _TransactionCard extends StatelessWidget {
  const _TransactionCard({required this.isDark, required this.txn});
  final bool isDark;
  final dynamic txn;

  @override
  Widget build(BuildContext context) {
    if (txn == null || txn is! Map) return const SizedBox.shrink();

    final isCredit = txn['type'] == 'credit';
    final description =
        _str(txn['description']) ?? _str(txn['title']) ?? 'Transaction';
    final source = _str(txn['source']) ?? _str(txn['payment_method']) ?? '';
    final amount = _toDouble(txn['amount']);
    final timeStr = _formatTime(_str(txn['date']) ?? '');
    final symbol = Get.find<SettingsService>().symbol;
    final amountText =
        '${isCredit ? '+' : '-'}$symbol${_formatAmount(amount)}';

    return GestureDetector(
      onTap: () {
        final refId = txn['reference_id'] ?? txn['_id'] ?? txn['id'];
        if (refId != null) {
          Get.toNamed(
            Routes.TRANSACTION_DETAIL,
            arguments: refId.toString(),
          );
        }
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isDark
              ? AppColors.darkSurfaceContainer
              : AppColors.lightSurface,
          borderRadius: BorderRadius.circular(16),
          border: isDark
              ? null
              : Border.all(
                  color: AppColors.lightOutline.withValues(alpha: 0.3)),
          boxShadow: isDark
              ? []
              : [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.03),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
        ),
        child: Row(
          children: [
            // Icon circle
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isCredit
                    ? AppColors.success.withValues(alpha: 0.12)
                    : AppColors.error.withValues(alpha: 0.12),
              ),
              child: Icon(
                isCredit
                    ? Icons.south_west_rounded
                    : Icons.north_east_rounded,
                color: isCredit ? AppColors.success : AppColors.error,
                size: 18,
              ),
            ),
            const SizedBox(width: 12),

            // Description + source
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    description,
                    style: GoogleFonts.plusJakartaSans(
                      color: isDark
                          ? AppColors.textDarkPrimary
                          : AppColors.textLightPrimary,
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 3),
                  Text(
                    [
                      if (timeStr.isNotEmpty) timeStr,
                      if (source.isNotEmpty) _capitalize(source),
                    ].join(' • '),
                    style: GoogleFonts.plusJakartaSans(
                      color: isDark
                          ? AppColors.textDarkSecondary
                          : AppColors.textLightSecondary,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),

            // Amount + badge
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  amountText,
                  style: GoogleFonts.dmMono(
                    color: isCredit
                        ? AppColors.success
                        : (isDark
                            ? AppColors.textDarkPrimary
                            : AppColors.textLightPrimary),
                    fontWeight: FontWeight.w600,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 4),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: isCredit
                        ? AppColors.success.withValues(alpha: 0.12)
                        : (isDark
                            ? AppColors.darkSurfaceContainerHigh
                            : AppColors.lightSurfaceContainer),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    isCredit ? 'Income' : 'Expense',
                    style: GoogleFonts.plusJakartaSans(
                      color: isCredit
                          ? AppColors.success
                          : (isDark
                              ? AppColors.textDarkSecondary
                              : AppColors.textLightSecondary),
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // --- Pure helpers ---

  static String? _str(dynamic v) {
    if (v == null) return null;
    final s = v.toString().trim();
    return s.isEmpty ? null : s;
  }

  static double _toDouble(dynamic v) {
    if (v == null) return 0.0;
    if (v is num) return v.toDouble();
    return double.tryParse(v.toString()) ?? 0.0;
  }

  static String _formatTime(String dateStr) {
    if (dateStr.isEmpty) return '';
    try {
      return DateFormat('HH:mm').format(DateTime.parse(dateStr));
    } catch (_) {
      return '';
    }
  }

  static String _formatAmount(double amount) {
    try {
      if (amount >= 1000) {
        return NumberFormat('#,##,###', 'en_IN').format(amount.round());
      }
      return NumberFormat('##0.00', 'en_IN').format(amount);
    } catch (_) {
      return amount.toStringAsFixed(2);
    }
  }

  static String _capitalize(String text) {
    if (text.isEmpty) return text;
    return text[0].toUpperCase() + text.substring(1);
  }
}
