import 'package:flutter/material.dart';
import 'package:flux/app/core/widgets/icons/category_icon.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import 'package:flux/app/core/widgets/app_bars/full_screen_app_bar.dart';
import 'package:flux/app/routes/app_pages.dart';
import 'package:flux/app/core/constants/colors.dart';

import '../controllers/transaction_detail_controller.dart';
import 'package:flux/app/core/services/settings_service.dart';
import 'package:flux/app/core/utils/money_format.dart';

class ExpenseDetailScreen extends GetView<TransactionDetailController> {
  const ExpenseDetailScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Obx(() {
      final expense = controller.expenseController.selectedExpense.value;
      final isLoading = controller.expenseController.isLoading.value;

      if (isLoading && expense == null) {
        return Scaffold(
          backgroundColor: isDark
              ? AppColors.darkBackground
              : AppColors.lightBackground,
          body: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const CircularProgressIndicator(),
                const SizedBox(height: 16),
                Text(
                  "Loading transaction detail...",
                  style: GoogleFonts.plusJakartaSans(color: Colors.grey),
                ),
              ],
            ),
          ),
        );
      }

      if (expense == null) {
        return Scaffold(
          backgroundColor: isDark
              ? AppColors.darkBackground
              : AppColors.lightBackground,
          appBar: const FullScreenAppBar(title: 'Transaction'),
          body: Center(
            child: Text(
              "Transaction not found",
              style: GoogleFonts.plusJakartaSans(color: Colors.grey),
            ),
          ),
        );
      }

      final DateTime date = expense['date'] != null
          ? DateTime.parse(expense['date'].toString()).toLocal()
          : DateTime.now();
      final String formattedDate = DateFormat(
        'EEEE, d MMM • hh:mm a',
      ).format(date);

      final categoryId = expense['category_id'] as String?;
      final category = controller.categoryController.categories.firstWhere(
        (c) => (c['_id'] ?? c['id']) == categoryId,
        orElse: () => null,
      );
      final String? categoryIcon = category?['icon']?.toString();

      final double amountValue = (expense['amount'] as num?)?.toDouble() ?? 0.0;

      return Scaffold(
        backgroundColor: isDark
            ? AppColors.darkBackground
            : AppColors.lightBackground,
        appBar: const FullScreenAppBar(title: 'Transaction'),
        body: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            children: [
              const SizedBox(height: 32),
              _buildCategoryBadge(
                category?['name'] ?? 'EXPENSE',
                categoryIcon,
                isDark,
              ),
              const SizedBox(height: 32),
              RichText(
                text: TextSpan(
                  children: [
                    TextSpan(
                      text: Get.find<SettingsService>().symbol,
                      style: GoogleFonts.manrope(
                        color: AppColors.primary,
                        fontSize: 48,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    TextSpan(
                      text: "${amountValue.toInt()}",
                      style: GoogleFonts.dmMono(
                        color: AppColors.primary,
                        fontSize: 64,
                        fontWeight: FontWeight.w600,
                        letterSpacing: -2,
                      ),
                    ),
                    TextSpan(
                      text:
                          ".${(amountValue % 1).toStringAsFixed(2).split('.')[1]}",
                      style: GoogleFonts.dmMono(
                        color: AppColors.primary.withValues(alpha: 0.5),
                        fontSize: 32,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Text(
                formattedDate,
                style: GoogleFonts.plusJakartaSans(
                  color: isDark
                      ? AppColors.textDarkSecondary
                      : AppColors.textLightSecondary,
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 48),
              _buildDetailsCard(expense, isDark),
              _buildHistory(expense, isDark),
              const SizedBox(height: 32),
              _buildAttachmentsSection(expense, isDark),
              const SizedBox(height: 48),
              _buildActionButtons(expense, context),
              const SizedBox(height: 40),
            ],
          ),
        ),
      );
    });
  }

  Widget _buildCategoryBadge(String category, String? icon, bool isDark) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF1E1E1E),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: Colors.white10, width: 0.5),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          CategoryIcon(icon, color: Colors.white),
          const SizedBox(width: 10),
          Text(
            category.toUpperCase(),
            style: GoogleFonts.plusJakartaSans(
              color: Colors.white,
              fontSize: 13,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.2,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailsCard(Map<String, dynamic> expense, bool isDark) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.darkSurfaceContainer,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "MERCHANT",
                      style: GoogleFonts.plusJakartaSans(
                        color: AppColors.textDarkSecondary,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.5,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      expense['title'] ?? "Domino's Pizza",
                      style: GoogleFonts.manrope(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.05),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.store_rounded,
                  color: AppColors.primary,
                  size: 24,
                ),
              ),
            ],
          ),
          const SizedBox(height: 32),
          Row(
            children: [
              Expanded(
                child: _buildInfoBox(
                  "PAYMENT METHOD",
                  expense['payment_method'] ?? "UPI",
                  Icons.account_balance_wallet_rounded,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: _buildInfoBox(
                  "STATUS",
                  "Cleared",
                  Icons.check_circle_rounded,
                  statusColor: AppColors.success,
                ),
              ),
            ],
          ),
          const SizedBox(height: 32),
          Text(
            "TRANSACTION NOTE",
            style: GoogleFonts.plusJakartaSans(
              color: AppColors.textDarkSecondary,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.5,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            expense['note'] != null && expense['note'].toString().isNotEmpty
                ? "\"${expense['note']}\""
                : "\"No note added for this transaction.\"",
            style: GoogleFonts.manrope(
              color: Colors.white.withValues(alpha: 0.8),
              fontSize: 15,
              fontWeight: FontWeight.w500,
              fontStyle: FontStyle.italic,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoBox(
    String label,
    String value,
    IconData icon, {
    Color? statusColor,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF0F0F0F),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: GoogleFonts.plusJakartaSans(
              color: AppColors.textDarkSecondary,
              fontSize: 9,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.2,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              if (statusColor != null)
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: statusColor,
                    shape: BoxShape.circle,
                  ),
                )
              else
                Icon(icon, color: Colors.white, size: 16),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  value,
                  style: GoogleFonts.manrope(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Full-screen bill with pinch-to-zoom (D6).
  void _openBill(String url) {
    Get.to<void>(
      () => Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
          backgroundColor: Colors.black,
          foregroundColor: Colors.white,
          elevation: 0,
        ),
        body: Center(
          child: InteractiveViewer(
            minScale: 1,
            maxScale: 5,
            child: Image.network(
              url,
              fit: BoxFit.contain,
              loadingBuilder: (context, child, progress) => progress == null
                  ? child
                  : const CircularProgressIndicator(color: Colors.white),
              errorBuilder: (context, error, stack) => const Text(
                'Could not load the bill.',
                style: TextStyle(color: Colors.white70),
              ),
            ),
          ),
        ),
      ),
      fullscreenDialog: true,
    );
  }

  /// What changed on this expense and when (D5).
  Widget _buildHistory(Map<String, dynamic> expense, bool isDark) {
    final history = (expense['history'] as List?) ?? const [];
    if (history.isEmpty) return const SizedBox.shrink();
    final muted = isDark ? AppColors.textDarkSecondary : AppColors.textLightSecondary;
    final text = isDark ? AppColors.textDarkPrimary : AppColors.textLightPrimary;
    final entries = history.whereType<Map>().toList().reversed; // newest first
    return Padding(
      padding: const EdgeInsets.only(top: 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            "HISTORY",
            style: GoogleFonts.plusJakartaSans(
              color: muted,
              fontSize: 12,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.5,
            ),
          ),
          const SizedBox(height: 12),
          for (final entry in entries)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.history_rounded, size: 16, color: muted),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _describeChange(Map<String, dynamic>.from(entry)),
                      style: GoogleFonts.plusJakartaSans(color: text, fontSize: 13, height: 1.4),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  String _describeChange(Map<String, dynamic> change) {
    final field = change['changed_field']?.toString() ?? '';
    final when = DateTime.tryParse(change['changed_at']?.toString() ?? '')?.toLocal();
    final on = when == null ? '' : ' on ${DateFormat('d MMM').format(when)}';
    final symbol = Get.find<SettingsService>().symbol;

    String show(dynamic value) {
      if (value == null || value.toString().isEmpty) return 'empty';
      switch (field) {
        case 'amount':
          final n = num.tryParse(value.toString());
          return n == null ? value.toString() : '$symbol${moneyFormat('#,##,##0.##').format(n)}';
        case 'date':
          final d = DateTime.tryParse(value.toString())?.toLocal();
          return d == null ? value.toString() : DateFormat('d MMM yyyy').format(d);
        case 'category_id':
          final match = controller.categoryController.categories.firstWhere(
            (c) => (c['_id'] ?? c['id']).toString() == value.toString(),
            orElse: () => null,
          );
          return match?['name']?.toString() ?? 'another category';
        default:
          return '"$value"';
      }
    }

    const labels = {
      'amount': 'Amount',
      'title': 'Title',
      'category_id': 'Category',
      'date': 'Date',
      'payment_method': 'Payment method',
      'note': 'Note',
    };
    final label = labels[field] ?? field.replaceAll('_', ' ');
    return '$label changed from ${show(change['old_value'])} to ${show(change['new_value'])}$on';
  }

  Widget _buildAttachmentsSection(Map<String, dynamic> expense, bool isDark) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          "ATTACHMENTS",
          style: GoogleFonts.plusJakartaSans(
            color: isDark
                ? AppColors.textDarkSecondary
                : AppColors.textLightSecondary,
            fontSize: 12,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.5,
          ),
        ),
        const SizedBox(height: 16),
        if (expense['bill_url'] != null)
          GestureDetector(
            onTap: () => _openBill(expense['bill_url'].toString()),
            child: Container(
            height: 240,
            width: double.infinity,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(28),
              image: DecorationImage(
                image: NetworkImage(expense['bill_url']),
                fit: BoxFit.cover,
                colorFilter: ColorFilter.mode(
                  Colors.black.withValues(alpha: 0.3),
                  BlendMode.darken,
                ),
              ),
            ),
            child: Stack(
              children: [
                Positioned(
                  bottom: 20,
                  left: 20,
                  right: 20,
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.6),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: Colors.white10),
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: AppColors.primary.withValues(alpha: 0.2),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.receipt_long_rounded,
                            color: AppColors.primary,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                (expense['bill_url'] as String).split('/').last,
                                style: GoogleFonts.plusJakartaSans(
                                  color: Colors.white,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                "Tap to view full screen",
                                style: GoogleFonts.plusJakartaSans(
                                  color: Colors.white54,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ))
        else
          Container(
            height: 100,
            width: double.infinity,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.02),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.05),
                width: 1,
                style: BorderStyle.none,
              ),
            ),
            child: Center(
              child: Text(
                "No attachments found",
                style: GoogleFonts.plusJakartaSans(
                  color: Colors.grey,
                  fontSize: 14,
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildActionButtons(
    Map<String, dynamic> expense,
    BuildContext context,
  ) {
    return Column(
      children: [
        SizedBox(
          width: double.infinity,
          height: 64,
          child: ElevatedButton.icon(
            onPressed: () {
              final expenseId = (expense['_id'] ?? expense['id'])?.toString();
              if (expenseId != null) {
                Get.toNamed(Routes.EDIT_TRANSACTION, arguments: expenseId);
              }
            },
            icon: const Icon(Icons.edit_rounded, size: 20),
            label: Text(
              "Edit Transaction",
              style: GoogleFonts.manrope(
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF2A2A2A),
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(32),
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          height: 64,
          child: OutlinedButton.icon(
            onPressed: () => controller.confirmDelete(context),
            icon: const Icon(Icons.delete_outline_rounded, size: 20),
            label: Text(
              "Delete Permanently",
              style: GoogleFonts.manrope(
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
            style: OutlinedButton.styleFrom(
              foregroundColor: const Color(0xFFFFB4AB),
              side: const BorderSide(color: Color(0x33FFB4AB)),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(32),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
