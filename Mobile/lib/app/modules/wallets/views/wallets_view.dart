import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import 'package:flux/app/core/constants/colors.dart';
import 'package:flux/app/routes/app_pages.dart';

import '../controllers/wallets_controller.dart';
import 'package:flux/app/core/services/settings_service.dart';

class WalletDetailScreen extends GetView<WalletsController> {
  const WalletDetailScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor:
          isDark ? AppColors.darkSurface : AppColors.lightBackground,
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: controller.fetchWallets,
          color: AppColors.primary,
          backgroundColor:
              isDark ? AppColors.darkSurfaceContainer : AppColors.lightSurface,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverToBoxAdapter(child: _buildHeader(isDark)),
              SliverToBoxAdapter(
                child: _buildChartSection(isDark, controller),
              ),
              SliverToBoxAdapter(
                child: _buildIncomeSpentRow(isDark, controller),
              ),
              const SliverToBoxAdapter(child: SizedBox(height: 24)),
              SliverToBoxAdapter(child: _buildTransactionHeader(isDark)),
              _buildTransactionList(isDark, controller),
              const SliverToBoxAdapter(child: SizedBox(height: 100)),
            ],
          ),
        ),
      ),
    );
  }

  // ── Header ─────────────────────────────────────────────
  Widget _buildHeader(bool isDark) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 12, 20, 0),
      child: Row(
        children: [
          IconButton(
            onPressed: () => Get.back(),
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
            'Wallet',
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

  // ── Chart Section ──────────────────────────────────────
  Widget _buildChartSection(bool isDark, WalletsController controller) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
        decoration: BoxDecoration(
          color: isDark
              ? AppColors.darkSurfaceContainer
              : AppColors.lightSurface,
          borderRadius: BorderRadius.circular(20),
          border: isDark
              ? null
              : Border.all(
                  color: AppColors.lightOutline.withValues(alpha: 0.3),
                ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Balance label + amount
            Text(
              'Available Liquidity',
              style: GoogleFonts.plusJakartaSans(
                color: isDark
                    ? AppColors.textDarkSecondary
                    : AppColors.textLightSecondary,
                fontSize: 12,
                fontWeight: FontWeight.w500,
                letterSpacing: 0.3,
              ),
            ),
            const SizedBox(height: 6),
            Obx(() => Text(
                  '${Get.find<SettingsService>().symbol}${_formatAmount(controller.balance.value)}',
                  style: GoogleFonts.dmMono(
                    color: isDark
                        ? AppColors.textDarkPrimary
                        : AppColors.textLightPrimary,
                    fontSize: 32,
                    fontWeight: FontWeight.w500,
                  ),
                )),
            const SizedBox(height: 24),

            // Period selector tabs
            Row(
              children: [
                _buildPeriodTab('7D', 7, isDark),
                const SizedBox(width: 6),
                _buildPeriodTab('1M', 30, isDark),
                const SizedBox(width: 6),
                _buildPeriodTab('3M', 90, isDark),
                const Spacer(),
                Text(
                  'Balance Trend',
                  style: GoogleFonts.plusJakartaSans(
                    color: isDark
                        ? AppColors.textDarkSecondary
                        : AppColors.textLightSecondary,
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),

            // Line chart
            SizedBox(
              height: 160,
              child: Obx(() {
                final spots = _generateChartSpots(controller);
                return AnimatedSwitcher(
                  duration: const Duration(milliseconds: 300),
                  child: LineChart(
                    key: ValueKey(controller.selectedPeriodDays.value),
                    _buildChartData(isDark, spots),
                    duration: const Duration(milliseconds: 400),
                    curve: Curves.easeInOut,
                  ),
                );
              }),
            ),
          ],
        ),
      ),
    );
  }

  LineChartData _buildChartData(bool isDark, List<FlSpot> spots) {
    return LineChartData(
      gridData: FlGridData(
        show: true,
        drawVerticalLine: false,
        horizontalInterval: 1,
        getDrawingHorizontalLine: (value) => FlLine(
          color: isDark
              ? AppColors.darkOutline.withValues(alpha: 0.15)
              : AppColors.lightOutline.withValues(alpha: 0.2),
          strokeWidth: 0.5,
        ),
      ),
      titlesData: const FlTitlesData(show: false),
      borderData: FlBorderData(show: false),
      lineTouchData: LineTouchData(
        enabled: true,
        touchTooltipData: LineTouchTooltipData(
          getTooltipColor: (spot) => isDark
              ? AppColors.darkSurfaceContainerHigh
              : AppColors.lightSurfaceContainerHigh,
          tooltipRoundedRadius: 8,
          getTooltipItems: (touchedSpots) {
            return touchedSpots.map((spot) {
              return LineTooltipItem(
                '${Get.find<SettingsService>().symbol}${_formatAmount(spot.y)}',
                GoogleFonts.dmMono(
                  color: AppColors.primary,
                  fontWeight: FontWeight.w500,
                  fontSize: 12,
                ),
              );
            }).toList();
          },
        ),
        handleBuiltInTouches: true,
      ),
      minY: spots.isEmpty
          ? 0
          : spots.map((s) => s.y).reduce((a, b) => a < b ? a : b) * 0.9,
      maxY: spots.isEmpty
          ? 100
          : spots.map((s) => s.y).reduce((a, b) => a > b ? a : b) * 1.1,
      lineBarsData: [
        LineChartBarData(
          spots: spots,
          isCurved: true,
          curveSmoothness: 0.35,
          color: AppColors.primary,
          barWidth: 2.5,
          isStrokeCapRound: true,
          dotData: FlDotData(
            show: true,
            getDotPainter: (spot, percent, bar, index) {
              if (index == spots.length - 1) {
                return FlDotCirclePainter(
                  radius: 4,
                  color: AppColors.primary,
                  strokeWidth: 2,
                  strokeColor: isDark
                      ? AppColors.darkSurfaceContainer
                      : AppColors.lightSurface,
                );
              }
              return FlDotCirclePainter(
                radius: 0,
                color: Colors.transparent,
                strokeWidth: 0,
                strokeColor: Colors.transparent,
              );
            },
          ),
          belowBarData: BarAreaData(
            show: true,
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                AppColors.primary.withValues(alpha: 0.2),
                AppColors.primary.withValues(alpha: 0.02),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPeriodTab(String label, int days, bool isDark) {
    return Obx(() {
      final isActive = controller.selectedPeriodDays.value == days;
      return GestureDetector(
        onTap: () => controller.changePeriod(days),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: isActive
                ? AppColors.primary
                : (isDark
                    ? AppColors.darkSurfaceContainerHigh.withValues(alpha: 0.5)
                    : AppColors.lightSurfaceContainer),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            label,
            style: GoogleFonts.plusJakartaSans(
              color: isActive
                  ? AppColors.onPrimary
                  : (isDark
                      ? AppColors.textDarkSecondary
                      : AppColors.textLightSecondary),
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      );
    });
  }

  // ── Income / Spent Row ─────────────────────────────────
  Widget _buildIncomeSpentRow(bool isDark, WalletsController controller) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
      child: Obx(() => Row(
            children: [
              Expanded(
                child: _buildStatCard(
                  isDark,
                  label: 'Income',
                  value: controller.incomeThisMonth.value,
                  icon: Icons.south_west_rounded,
                  color: AppColors.success,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildStatCard(
                  isDark,
                  label: 'Spent',
                  value: controller.spentThisMonth.value,
                  icon: Icons.north_east_rounded,
                  color: AppColors.error,
                ),
              ),
            ],
          )),
    );
  }

  Widget _buildStatCard(
    bool isDark, {
    required String label,
    required double value,
    required IconData icon,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark
            ? AppColors.darkSurfaceContainer
            : AppColors.lightSurface,
        borderRadius: BorderRadius.circular(16),
        border: isDark
            ? null
            : Border.all(
                color: AppColors.lightOutline.withValues(alpha: 0.3),
              ),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: color.withValues(alpha: 0.12),
            ),
            child: Icon(icon, color: color, size: 16),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: GoogleFonts.plusJakartaSans(
                    color: isDark
                        ? AppColors.textDarkSecondary
                        : AppColors.textLightSecondary,
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${Get.find<SettingsService>().symbol}${_formatAmount(value)}',
                  style: GoogleFonts.dmMono(
                    color: isDark
                        ? AppColors.textDarkPrimary
                        : AppColors.textLightPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── Transaction Section Header ─────────────────────────
  Widget _buildTransactionHeader(bool isDark) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Text(
        'All Transactions',
        style: GoogleFonts.manrope(
          color: isDark
              ? AppColors.textDarkPrimary
              : AppColors.textLightPrimary,
          fontSize: 18,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  // ── Transaction List ───────────────────────────────────
  Widget _buildTransactionList(bool isDark, WalletsController controller) {
    return Obx(() {
      if (controller.isLoading.value) {
        return SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.all(40),
            child: Center(
              child: CircularProgressIndicator(
                color: AppColors.primary,
                strokeWidth: 2,
              ),
            ),
          ),
        );
      }

      if (controller.transactions.isEmpty) {
        return SliverToBoxAdapter(child: _buildEmptyState(isDark));
      }

      final grouped = _groupTransactionsByDate(controller.transactions);
      final dateKeys = grouped.keys.toList();

      return SliverList(
        delegate: SliverChildBuilderDelegate((context, index) {
          final dateKey = dateKeys[index];
          final transactions = grouped[dateKey] ?? [];
          return _buildDateGroup(isDark, dateKey, transactions);
        }, childCount: dateKeys.length),
      );
    });
  }

  // ── Date Group ─────────────────────────────────────────
  Widget _buildDateGroup(
    bool isDark,
    String dateLabel,
    List<dynamic> transactions,
  ) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            dateLabel,
            style: GoogleFonts.plusJakartaSans(
              color: isDark
                  ? AppColors.textDarkSecondary
                  : AppColors.textLightSecondary,
              fontSize: 12,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.3,
            ),
          ),
          const SizedBox(height: 12),
          ...transactions.map((txn) => _buildTransactionItem(isDark, txn)),
        ],
      ),
    );
  }

  // ── Transaction Item ───────────────────────────────────
  void _showIncomeActions(String incomeId, double amount) {
    Get.bottomSheet(
      SafeArea(
        child: Material(
          color: Theme.of(Get.context!).colorScheme.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.edit_outlined),
                title: const Text('Edit amount'),
                onTap: () {
                  Get.back();
                  _editIncomeAmount(incomeId, amount);
                },
              ),
              ListTile(
                leading: const Icon(Icons.delete_outline, color: AppColors.error),
                title: const Text('Delete income'),
                onTap: () async {
                  Get.back();
                  final ok = await Get.dialog<bool>(
                    AlertDialog(
                      title: const Text('Delete income?'),
                      content: const Text('The amount will be removed from your wallet balance.'),
                      actions: [
                        TextButton(onPressed: () => Get.back(result: false), child: const Text('Cancel')),
                        TextButton(onPressed: () => Get.back(result: true), child: const Text('Delete')),
                      ],
                    ),
                  );
                  if (ok == true) await controller.deleteIncome(incomeId);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _editIncomeAmount(String incomeId, double amount) async {
    final input = TextEditingController(text: amount.toStringAsFixed(2));
    final ok = await Get.dialog<bool>(
      AlertDialog(
        title: const Text('Edit income amount'),
        content: TextField(
          controller: input,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
        ),
        actions: [
          TextButton(onPressed: () => Get.back(result: false), child: const Text('Cancel')),
          TextButton(onPressed: () => Get.back(result: true), child: const Text('Save')),
        ],
      ),
    );
    final value = double.tryParse(input.text.trim());
    if (ok == true && value != null && value > 0) {
      await controller.updateIncomeAmount(incomeId, value);
    }
  }

  Widget _buildTransactionItem(bool isDark, dynamic txn) {
    final isCredit = txn['type'] == 'credit';
    final description = txn['description']?.toString() ?? 'Transaction';
    final source = txn['source']?.toString() ?? '';
    final amount = (txn['amount'] as num?)?.toDouble() ?? 0.0;
    final dateStr = txn['date']?.toString() ?? '';
    final timeStr = _formatTime(dateStr);

    return InkWell(
      onTap: () {
        final refId = txn['reference_id']?.toString();
        if (refId == null) return;
        if (txn['source'] == 'expense') {
          Get.toNamed(Routes.TRANSACTION_DETAIL, arguments: refId);
        } else if (txn['source'] == 'income') {
          _showIncomeActions(refId, amount);
        }
      },
      borderRadius: BorderRadius.circular(16),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isDark
              ? AppColors.darkSurfaceContainerHigh.withValues(alpha: 0.5)
              : AppColors.lightSurface,
          borderRadius: BorderRadius.circular(16),
          border: isDark
              ? null
              : Border.all(
                  color: AppColors.lightOutline.withValues(alpha: 0.3),
                ),
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isCredit
                    ? AppColors.success.withValues(alpha: 0.1)
                    : AppColors.error.withValues(alpha: 0.1),
              ),
              child: Icon(
                isCredit ? Icons.south_west_rounded : Icons.north_east_rounded,
                color: isCredit ? AppColors.success : AppColors.error,
                size: 18,
              ),
            ),
            const SizedBox(width: 14),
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
                  const SizedBox(height: 4),
                  Text(
                    '$timeStr • ${_capitalize(source)}',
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
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '${isCredit ? '+' : '-'}${Get.find<SettingsService>().symbol}${_formatAmount(amount)}',
                  style: GoogleFonts.dmMono(
                    color: isCredit
                        ? AppColors.success
                        : (isDark
                            ? AppColors.textDarkPrimary
                            : AppColors.textLightPrimary),
                    fontWeight: FontWeight.w500,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 4),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: isCredit
                        ? AppColors.success.withValues(alpha: 0.1)
                        : (isDark
                            ? AppColors.darkSurfaceContainer
                            : AppColors.lightSurfaceContainer),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    isCredit ? 'Received' : 'Settled',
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

  // ── Empty State ────────────────────────────────────────
  Widget _buildEmptyState(bool isDark) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 32, 20, 0),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 48),
        decoration: BoxDecoration(
          color: isDark
              ? AppColors.darkSurfaceContainer
              : AppColors.lightSurface,
          borderRadius: BorderRadius.circular(20),
          border: isDark
              ? null
              : Border.all(
                  color: AppColors.lightOutline.withValues(alpha: 0.3),
                ),
        ),
        child: Column(
          children: [
            Icon(
              Icons.receipt_long_outlined,
              color: isDark
                  ? AppColors.textDarkSecondary.withValues(alpha: 0.4)
                  : AppColors.textLightSecondary.withValues(alpha: 0.3),
              size: 48,
            ),
            const SizedBox(height: 12),
            Text(
              'No transactions yet',
              style: GoogleFonts.plusJakartaSans(
                color: isDark
                    ? AppColors.textDarkSecondary
                    : AppColors.textLightSecondary,
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Your wallet activity will appear here',
              style: GoogleFonts.plusJakartaSans(
                color: isDark
                    ? AppColors.textDarkSecondary.withValues(alpha: 0.6)
                    : AppColors.textLightSecondary.withValues(alpha: 0.5),
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Chart Data Builder ─────────────────────────────────
  List<FlSpot> _generateChartSpots(WalletsController controller) {
    final txns = controller.transactions;
    final balance = controller.balance.value;
    final days = controller.selectedPeriodDays.value;

    if (txns.isEmpty) {
      final pointCount = days <= 7 ? 7 : (days <= 30 ? 15 : 12);
      return List.generate(
        pointCount,
        (i) => FlSpot(i.toDouble(), balance),
      );
    }

    final now = DateTime.now();
    final dailyDeltas = <int, double>{};

    for (final txn in txns) {
      try {
        final dateStr = txn['date']?.toString() ?? '';
        if (dateStr.isEmpty) continue;
        
        final date = DateTime.parse(dateStr);
        final daysAgo = now.difference(date).inDays;
        if (daysAgo < 0 || daysAgo >= days) continue;

        final isCredit = txn['type'] == 'credit';
        final amount = (txn['amount'] as num?)?.toDouble() ?? 0.0;
        dailyDeltas[daysAgo] =
            (dailyDeltas[daysAgo] ?? 0) + (isCredit ? amount : -amount);
      } catch (_) {
        continue;
      }
    }

    final int groupSize;
    final int pointCount;
    if (days <= 7) {
      groupSize = 1;
      pointCount = days;
    } else if (days <= 30) {
      groupSize = 2;
      pointCount = (days / groupSize).ceil();
    } else {
      groupSize = 7;
      pointCount = (days / groupSize).ceil();
    }

    final dailyBalances = <double>[];
    double running = balance;

    for (int i = 0; i < days; i++) {
      dailyBalances.add(running);
      running -= (dailyDeltas[i] ?? 0);
    }

    final spots = <FlSpot>[];
    for (int p = 0; p < pointCount; p++) {
      final startIdx = p * groupSize;
      final endIdx = (startIdx + groupSize).clamp(0, dailyBalances.length);
      if (startIdx >= dailyBalances.length) break;

      double sum = 0;
      int count = 0;
      for (int i = startIdx; i < endIdx; i++) {
        sum += dailyBalances[i];
        count++;
      }

      final avg = count > 0 ? sum / count : balance;
      spots.add(FlSpot((pointCount - 1 - p).toDouble(), avg));
    }

    return spots.reversed.toList();
  }

  // ── Helpers ────────────────────────────────────────────
  Map<String, List<dynamic>> _groupTransactionsByDate(List<dynamic> txns) {
    final Map<String, List<dynamic>> grouped = {};
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));

    for (final txn in txns) {
      final dateStr = txn['date'] ?? '';
      DateTime? txnDate;

      try {
        txnDate = DateTime.parse(dateStr);
      } catch (_) {
        txnDate = null;
      }

      String label;
      if (txnDate == null) {
        label = 'Other';
      } else {
        final txnDay = DateTime(txnDate.year, txnDate.month, txnDate.day);
        if (txnDay == today) {
          label = 'Today';
        } else if (txnDay == yesterday) {
          label = 'Yesterday';
        } else {
          label = DateFormat('dd MMM yyyy').format(txnDate);
        }
      }

      grouped.putIfAbsent(label, () => []);
      grouped[label]?.add(txn);
    }

    return grouped;
  }

  String _formatTime(String dateStr) {
    try {
      final dt = DateTime.parse(dateStr);
      return DateFormat('HH:mm').format(dt);
    } catch (_) {
      return '';
    }
  }

  String _formatAmount(double amount) {
    if (amount >= 100000) {
      return NumberFormat('#,##,###', 'en_IN').format(amount.round());
    }
    if (amount == amount.roundToDouble() && amount >= 1000) {
      return NumberFormat('#,##,###', 'en_IN').format(amount.round());
    }
    return NumberFormat('#,##,###.00', 'en_IN').format(amount);
  }

  String _capitalize(String text) {
    if (text.isEmpty) return text;
    return text[0].toUpperCase() + text.substring(1);
  }
}
