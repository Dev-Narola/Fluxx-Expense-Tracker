import 'dart:math';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart' as intl;
import 'package:fl_chart/fl_chart.dart';

import 'package:flux/app/routes/app_pages.dart';
import 'package:flux/app/core/constants/colors.dart';

import '../controllers/analytics_controller.dart';
import 'package:flux/app/core/services/settings_service.dart';

class AnalyticsScreen extends GetView<AnalyticsController> {
  const AnalyticsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return DefaultTabController(
      length: 4,
      child: Container(
        color: isDark ? const Color(0xFF0D0D0D) : AppColors.lightBackground,
        child: NestedScrollView(
          headerSliverBuilder: (context, innerBoxIsScrolled) {
            return [
              SliverToBoxAdapter(child: _buildHeader(isDark, controller)),
              SliverPersistentHeader(
                pinned: true,
                delegate: _SliverAppBarDelegate(
                  child: Container(
                    color: isDark
                        ? const Color(0xFF0D0D0D)
                        : AppColors.lightBackground,
                    child: _buildTabBar(isDark),
                  ),
                ),
              ),
            ];
          },
          body: RefreshIndicator(
            onRefresh: controller.fetchAll,
            color: AppColors.primary,
            // The lists sit one level down, inside the tab pages.
            notificationPredicate: (n) => n.metrics.axis == Axis.vertical,
            child: Obx(() {
              // A spinner only before the first load; after that the old numbers stay
              // on screen under a thin bar while new ones arrive.
              if (controller.isLoading.value && !controller.hasLoaded.value) {
                return const Center(
                  child: CircularProgressIndicator(color: AppColors.primary),
                );
              }
              return Column(
                children: [
                  SizedBox(
                    height: 2,
                    child: controller.isLoading.value
                        ? const LinearProgressIndicator(color: AppColors.primary, minHeight: 2)
                        : null,
                  ),
                  Expanded(
                    child: TabBarView(
                      children: [
                        _OverviewTab(controller: controller, isDark: isDark),
                        _CategoriesTab(controller: controller, isDark: isDark),
                        _TrendsTab(controller: controller, isDark: isDark),
                        _SubscriptionsTab(controller: controller, isDark: isDark),
                      ],
                    ),
                  ),
                ],
              );
            }),
          ),
        ),
      ),
    );
  }
}

class _SliverAppBarDelegate extends SliverPersistentHeaderDelegate {
  final Widget child;

  _SliverAppBarDelegate({required this.child});

  @override
  double get minExtent => 64.0;
  @override
  double get maxExtent => 64.0;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return child;
  }

  @override
  bool shouldRebuild(_SliverAppBarDelegate oldDelegate) {
    return false;
  }
}

Widget _buildHeader(bool isDark, AnalyticsController controller) {
  final monthName = intl.DateFormat(
    'MMMM',
  ).format(DateTime(2024, controller.selectedMonth.value));
  return Padding(
    padding: const EdgeInsets.fromLTRB(20, 55, 20, 8),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          "Analytics",
          style: GoogleFonts.manrope(
            color: isDark
                ? AppColors.textDarkPrimary
                : AppColors.textLightPrimary,
            fontSize: 28,
            fontWeight: FontWeight.w800,
          ),
        ),
        const Spacer(),
        Obx(
          () => IconButton(
            tooltip: 'Refresh',
            onPressed: controller.isLoading.value ? null : controller.fetchAll,
            icon: controller.isLoading.value
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary),
                  )
                : Icon(
                    Icons.refresh_rounded,
                    color: isDark ? AppColors.textDarkSecondary : AppColors.textLightSecondary,
                  ),
          ),
        ),
        GestureDetector(
          onTap: () => _showMonthPicker(Get.context!, controller, isDark),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: isDark
                  ? AppColors.darkSurfaceContainer
                  : AppColors.lightSurfaceContainer,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Text(
                  "$monthName ${controller.selectedYear.value}",
                  style: GoogleFonts.plusJakartaSans(
                    color: isDark
                        ? AppColors.textDarkPrimary
                        : AppColors.textLightPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(width: 4),
                Icon(
                  Icons.keyboard_arrow_down_rounded,
                  color: isDark
                      ? AppColors.textDarkSecondary
                      : AppColors.textLightSecondary,
                  size: 18,
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}

void _showMonthPicker(
  BuildContext context,
  AnalyticsController controller,
  bool isDark,
) {
  showModalBottomSheet(
    context: context,
    backgroundColor: isDark ? AppColors.darkSurface : AppColors.lightSurface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (context) {
      return Container(
        padding: const EdgeInsets.all(24),
        height: 400,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              "Select Period",
              style: GoogleFonts.manrope(
                color: isDark
                    ? AppColors.textDarkPrimary
                    : AppColors.textLightPrimary,
                fontSize: 20,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 20),
            Expanded(
              child: GridView.builder(
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  childAspectRatio: 2,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                ),
                itemCount: 12,
                itemBuilder: (context, index) {
                  final month = index + 1;
                  final isSelected = controller.selectedMonth.value == month;
                  return GestureDetector(
                    onTap: () {
                      controller.changeMonth(
                        month,
                        controller.selectedYear.value,
                      );
                      Get.back();
                    },
                    child: Container(
                      decoration: BoxDecoration(
                        color: isSelected
                            ? AppColors.primary
                            : (isDark
                                  ? AppColors.darkSurfaceContainer
                                  : AppColors.lightSurfaceContainer),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        intl.DateFormat('MMM').format(DateTime(2024, month)),
                        style: GoogleFonts.plusJakartaSans(
                          color: isSelected
                              ? AppColors.onPrimary
                              : (isDark
                                    ? AppColors.textDarkPrimary
                                    : AppColors.textLightPrimary),
                          fontWeight: isSelected
                              ? FontWeight.w700
                              : FontWeight.w500,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      );
    },
  );
}

Widget _buildTabBar(bool isDark) {
  return Padding(
    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
    child: Container(
      height: 48,
      decoration: BoxDecoration(
        color: isDark
            ? AppColors.darkSurfaceContainer
            : AppColors.lightSurfaceContainer,
        borderRadius: BorderRadius.circular(16),
      ),
      child: TabBar(
        indicator: BoxDecoration(
          color: isDark ? AppColors.primary : const Color(0xFF1A1A1A),
          borderRadius: BorderRadius.circular(14),
        ),
        indicatorSize: TabBarIndicatorSize.tab,
        dividerColor: Colors.transparent,
        labelColor: isDark ? const Color(0xFF293500) : Colors.white,
        unselectedLabelColor: isDark
            ? AppColors.textDarkSecondary
            : AppColors.textLightSecondary,
        labelStyle: GoogleFonts.plusJakartaSans(
          fontSize: 13,
          fontWeight: FontWeight.w700,
        ),
        unselectedLabelStyle: GoogleFonts.plusJakartaSans(
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
        tabs: const [
          Tab(text: "Overview"),
          Tab(text: "Categories"),
          Tab(text: "Trends"),
          Tab(text: "Subs"),
        ],
      ),
    ),
  );
}

// ── Overview Tab ────────────────────────────────────────
class _OverviewTab extends StatelessWidget {
  final AnalyticsController controller;
  final bool isDark;
  const _OverviewTab({required this.controller, required this.isDark});

  String _fmt(double v) => intl.NumberFormat('#,##,###', 'en_IN').format(v);

  @override
  Widget build(BuildContext context) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 20),
      children: [
        const SizedBox(height: 16),
        // _buildFilterBar(),
        // const SizedBox(height: 24),
        _buildBentoSummary(),
        const SizedBox(height: 24),
        _buildDailySpendingChart(),
        const SizedBox(height: 32),
        Text(
          "Top spending categories",
          style: GoogleFonts.manrope(
            color: isDark
                ? AppColors.textDarkPrimary
                : AppColors.textLightPrimary,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 18),
        _buildTopCategories(),
        if (controller.paymentMethods.isNotEmpty) ...[
          const SizedBox(height: 32),
          Text(
            "By payment method",
            style: GoogleFonts.manrope(
              color: isDark ? AppColors.textDarkPrimary : AppColors.textLightPrimary,
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 18),
          _buildPaymentMethods(),
        ],
        const SizedBox(height: 120),
      ],
    );
  }

  static const _methodNames = {
    'upi': 'UPI',
    'card': 'Card',
    'cash': 'Cash',
    'netbanking': 'Net banking',
    'other': 'Other',
  };

  /// One bar per payment method for the selected month (G3).
  Widget _buildPaymentMethods() {
    final text = isDark ? AppColors.textDarkPrimary : AppColors.textLightPrimary;
    final muted = isDark ? AppColors.textDarkSecondary : AppColors.textLightSecondary;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1C1B1B) : AppColors.lightSurface,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        children: [
          for (final m in controller.paymentMethods)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          _methodNames[m['method']] ?? (m['method']?.toString() ?? 'Other'),
                          style: GoogleFonts.plusJakartaSans(color: text, fontSize: 14, fontWeight: FontWeight.w600),
                        ),
                      ),
                      Text(
                        "${Get.find<SettingsService>().symbol}${_fmt(((m['total'] as num?) ?? 0).toDouble())}",
                        style: GoogleFonts.dmMono(color: text, fontSize: 14, fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 44,
                        child: Text(
                          "${((m['percentage'] as num?) ?? 0).toStringAsFixed(0)}%",
                          textAlign: TextAlign.end,
                          style: GoogleFonts.dmMono(color: muted, fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: (((m['percentage'] as num?) ?? 0) / 100).clamp(0, 1).toDouble(),
                      minHeight: 8,
                      color: AppColors.primary,
                      backgroundColor: AppColors.primary.withValues(alpha: 0.12),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildBentoSummary() {
    return Column(
      children: [
        _summaryCard(
          label: "NET BALANCE",
          value:
              "+${Get.find<SettingsService>().symbol}${_fmt(controller.netBalance.value)}",
          valueColor: AppColors.primary,
          child: _changeBadge(),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _summaryCard(
                label: "SPENT",
                value:
                    "${Get.find<SettingsService>().symbol}${_fmt(controller.totalSpent.value)}",
                valueColor: AppColors.error,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _summaryCard(
                label: "INCOME",
                value:
                    "${Get.find<SettingsService>().symbol}${_fmt(controller.totalIncome.value)}",
                valueColor: AppColors.success,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _summaryCard({
    required String label,
    required String value,
    required Color valueColor,
    Widget? child,
  }) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1C1B1B) : AppColors.lightSurface,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: GoogleFonts.plusJakartaSans(
              color: isDark
                  ? AppColors.textDarkSecondary
                  : AppColors.textLightSecondary,
              fontSize: 10,
              fontWeight: FontWeight.w600,
              letterSpacing: 1.2,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                value,
                style: GoogleFonts.dmMono(
                  color: valueColor,
                  fontSize: value.length > 10 ? 22 : 28,
                  fontWeight: FontWeight.w500,
                ),
              ),
              ?child,
            ],
          ),
        ],
      ),
    );
  }

  Widget _changeBadge() {
    final pct = controller.changePct.value;
    final isUp = pct >= 0;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: (isUp ? AppColors.success : AppColors.error).withAlpha(10),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isUp ? Icons.trending_up_rounded : Icons.trending_down_rounded,
            color: isUp ? AppColors.success : AppColors.error,
            size: 14,
          ),
          const SizedBox(width: 4),
          Text(
            "${pct.abs()}%",
            style: GoogleFonts.dmMono(
              color: isUp ? AppColors.success : AppColors.error,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDailySpendingChart() {
    final monthName = intl.DateFormat(
      'MMMM',
    ).format(DateTime(2024, controller.selectedMonth.value));

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1C1B1B) : AppColors.lightSurface,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                "Daily Spending",
                style: GoogleFonts.manrope(
                  color: isDark
                      ? AppColors.textDarkPrimary
                      : AppColors.textLightPrimary,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                "$monthName ${controller.selectedYear.value}",
                style: GoogleFonts.plusJakartaSans(
                  color: isDark
                      ? AppColors.textDarkSecondary
                      : AppColors.textLightSecondary,
                  fontSize: 12,
                ),
              ),
            ],
          ),
          const SizedBox(height: 32),
          SizedBox(
            height: 180,
            child: BarChart(
              BarChartData(
                alignment: BarChartAlignment.spaceAround,
                maxY: _getMaxY(),
                barTouchData: BarTouchData(
                  touchTooltipData: BarTouchTooltipData(
                    getTooltipColor: (_) => AppColors.primary,
                    tooltipRoundedRadius: 8,
                    getTooltipItem: (group, groupIndex, rod, rodIndex) {
                      return BarTooltipItem(
                        "${Get.find<SettingsService>().symbol}${_fmt(rod.toY)}",
                        GoogleFonts.dmMono(
                          color: const Color(0xFF293500),
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                        ),
                      );
                    },
                  ),
                ),
                titlesData: FlTitlesData(
                  show: true,
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      getTitlesWidget: (value, meta) {
                        final day = value.toInt();
                        if (day == 1 || day == 15 || day == 31) {
                          return Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(
                              day.toString().padLeft(2, '0'),
                              style: GoogleFonts.dmMono(
                                color: isDark
                                    ? AppColors.textDarkSecondary
                                    : AppColors.textLightSecondary,
                                fontSize: 9,
                              ),
                            ),
                          );
                        }
                        return const SizedBox.shrink();
                      },
                      reservedSize: 24,
                    ),
                  ),
                  leftTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  topTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  rightTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                ),
                gridData: const FlGridData(show: false),
                borderData: FlBorderData(show: false),
                barGroups: List.generate(31, (index) {
                  final day = index + 1;
                  final dataPoint = controller.dailySpending.firstWhere(
                    (d) => d['day'] == day,
                    orElse: () => {'total': 0.0},
                  );
                  final val = (dataPoint['total'] as num).toDouble();

                  return BarChartGroupData(
                    x: day,
                    barRods: [
                      BarChartRodData(
                        toY: val,
                        color: day == DateTime.now().day
                            ? AppColors.primary
                            : AppColors.primary.withAlpha(30),
                        width: 4,
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(4),
                        ),
                        backDrawRodData: BackgroundBarChartRodData(
                          show: true,
                          toY: _getMaxY(),
                          color: isDark
                              ? const Color(0xFF2A2A2A)
                              : const Color(0xFFF0F0F0),
                        ),
                      ),
                    ],
                  );
                }),
              ),
            ),
          ),
        ],
      ),
    );
  }

  double _getMaxY() {
    if (controller.dailySpending.isEmpty) return 1000;
    final maxVal = controller.dailySpending
        .map((d) => (d['total'] as num).toDouble())
        .reduce((a, b) => a > b ? a : b);
    return maxVal > 0 ? maxVal * 1.2 : 1000;
  }

  Widget _buildTopCategories() {
    final cats = controller.categories.toList();
    if (cats.isEmpty) {
      return Text(
        "No expenses this month",
        style: GoogleFonts.plusJakartaSans(
          color: isDark
              ? AppColors.textDarkSecondary
              : AppColors.textLightSecondary,
          fontSize: 14,
        ),
      );
    }
    return Column(children: cats.map((c) => _categoryRow(c)).toList());
  }

  Widget _categoryRow(Map<String, dynamic> cat) {
    final percentage = (cat['percentage'] as num).toDouble();
    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: isDark
                  ? const Color(0xFF2A2A2A)
                  : AppColors.lightSurfaceContainer,
              shape: BoxShape.circle,
            ),
            child: Icon(
              _getCategoryIcon(cat['name']),
              color: AppColors.primary,
              size: 22,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      cat['name'] ?? 'Unknown',
                      style: GoogleFonts.manrope(
                        color: isDark
                            ? AppColors.textDarkPrimary
                            : AppColors.textLightPrimary,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      "${Get.find<SettingsService>().symbol}${_fmt((cat['total'] as num).toDouble())}",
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
                const SizedBox(height: 8),
                Stack(
                  children: [
                    Container(
                      height: 6,
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: isDark
                            ? const Color(0xFF353534)
                            : AppColors.lightOutline.withAlpha(20),
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                    FractionallySizedBox(
                      widthFactor: (percentage / 100).clamp(0, 1),
                      child: Container(
                        height: 6,
                        decoration: BoxDecoration(
                          color: AppColors.primary,
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  IconData _getCategoryIcon(String? name) {
    final n = name?.toLowerCase() ?? '';
    if (n.contains('food') || n.contains('dining')) {
      return Icons.restaurant_rounded;
    }
    if (n.contains('shop') || n.contains('grocery')) {
      return Icons.shopping_bag_rounded;
    }
    if (n.contains('transport') || n.contains('car')) {
      return Icons.directions_car_rounded;
    }
    if (n.contains('entertainment') || n.contains('movie')) {
      return Icons.movie_rounded;
    }
    if (n.contains('bill') || n.contains('utility')) {
      return Icons.receipt_long_rounded;
    }
    return Icons.category_rounded;
  }
}

// ignore: unused_element
class _TrianglePainter extends CustomPainter {
  final Color color;
  _TrianglePainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width / 2, size.height)
      ..close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// ── Categories Tab ─────────────────────────────────────
class _CategoriesTab extends StatelessWidget {
  final AnalyticsController controller;
  final bool isDark;

  const _CategoriesTab({required this.controller, required this.isDark});

  String _fmt(double v) => intl.NumberFormat('#,##,###', 'en_IN').format(v);

  @override
  Widget build(BuildContext context) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 24),
      children: [
        const SizedBox(height: 32),
        _buildDonutSection(),
        const SizedBox(height: 48),
        _buildCategoryList(),
        const SizedBox(height: 120),
      ],
    );
  }

  Widget _buildDonutSection() {
    return Column(
      children: [
        SizedBox(
          height: 240,
          width: 240,
          child: Stack(
            alignment: Alignment.center,
            children: [
              PieChart(
                PieChartData(
                  sectionsSpace: 4,
                  centerSpaceRadius: 75,
                  startDegreeOffset: -90,
                  sections: controller.categories.map((cat) {
                    final index = controller.categories.indexOf(cat);
                    final percentage = (cat['percentage'] as num).toDouble();
                    return PieChartSectionData(
                      color: _getCategoryColor(index),
                      value: percentage,
                      title: '${percentage.toInt()}%',
                      radius: 25,
                      titleStyle: GoogleFonts.plusJakartaSans(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    );
                  }).toList(),
                ),
              ),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    "TOTAL SPENT",
                    style: GoogleFonts.plusJakartaSans(
                      color: isDark
                          ? AppColors.textDarkSecondary
                          : AppColors.textLightSecondary,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.5,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    "${Get.find<SettingsService>().symbol}${_fmt(controller.totalSpent.value)}",
                    style: GoogleFonts.dmMono(
                      color: isDark
                          ? AppColors.textDarkPrimary
                          : AppColors.textLightPrimary,
                      fontSize: 24,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 40),
        _buildLegendGrid(),
      ],
    );
  }

  Color _getCategoryColor(int index) {
    final colors = [
      AppColors.primary,
      const Color(0xFF6366F1),
      const Color(0xFFF59E0B),
      const Color(0xFF10B981),
      const Color(0xFFEC4899),
      const Color(0xFF8B5CF6),
    ];
    return colors[index % colors.length];
  }

  Widget _buildLegendGrid() {
    final data = controller.categories;
    return Wrap(
      spacing: 24,
      runSpacing: 16,
      alignment: WrapAlignment.center,
      children: data.map((cat) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                color: _getCatColor(cat['name']),
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              cat['name'] ?? 'Other',
              style: GoogleFonts.plusJakartaSans(
                color: isDark
                    ? AppColors.textDarkSecondary
                    : AppColors.textLightSecondary,
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        );
      }).toList(),
    );
  }

  Widget _buildCategoryList() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          "TOP CATEGORIES",
          style: GoogleFonts.plusJakartaSans(
            color: isDark
                ? AppColors.textDarkSecondary
                : AppColors.textLightSecondary,
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.5,
          ),
        ),
        const SizedBox(height: 24),
        ...controller.categories.map((cat) => _categoryCard(cat)),
      ],
    );
  }

  Widget _categoryCard(Map<String, dynamic> cat) {
    final color = _getCatColor(cat['name']);
    final pct = ((cat['percentage'] ?? 0) as num).toDouble();

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: InkWell(
        onTap: () => Get.toNamed(
          Routes.ANALYTICS_CATEGORY_DETAIL,
          arguments: {
            'categoryId': cat['category_id'] ?? '',
            'categoryName': cat['name'] ?? 'Category',
            'categoryColor': color,
          },
        ),
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1C1B1B) : AppColors.lightSurface,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            children: [
              Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: color.withAlpha(10),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      _getCategoryIcon(cat['name']),
                      color: color,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          cat['name'] ?? 'Other',
                          style: GoogleFonts.manrope(
                            color: isDark
                                ? AppColors.textDarkPrimary
                                : AppColors.textLightPrimary,
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          "$pct% of total",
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
                  Text(
                    "${Get.find<SettingsService>().symbol}${_fmt(((cat['total'] ?? 0) as num).toDouble())}",
                    style: GoogleFonts.dmMono(
                      color: isDark
                          ? AppColors.textDarkPrimary
                          : AppColors.textLightPrimary,
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Stack(
                children: [
                  Container(
                    height: 4,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: isDark
                          ? const Color(0xFF2A2A2A)
                          : AppColors.lightOutline.withAlpha(20),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  FractionallySizedBox(
                    widthFactor: (pct / 100).clamp(0, 1),
                    child: Container(
                      height: 4,
                      decoration: BoxDecoration(
                        color: color,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Color _getCatColor(String? name) {
    final n = name?.toLowerCase() ?? '';
    if (n.contains('food')) return AppColors.primary;
    if (n.contains('shop')) return const Color(0xFF5A9DFF);
    if (n.contains('transport')) return const Color(0xFFF0A500);
    if (n.contains('entertainment')) return const Color(0xFFFF5A5A);
    return const Color(0xFFACD60E);
  }

  IconData _getCategoryIcon(String? name) {
    final n = name?.toLowerCase() ?? '';
    if (n.contains('food')) return Icons.restaurant_rounded;
    if (n.contains('shop')) return Icons.shopping_bag_rounded;
    if (n.contains('transport')) return Icons.directions_car_rounded;
    if (n.contains('entertainment')) return Icons.movie_rounded;
    return Icons.category_rounded;
  }
}

// ── Trends Tab ─────────────────────────────────────────
class _TrendsTab extends StatelessWidget {
  final AnalyticsController controller;
  final bool isDark;

  const _TrendsTab({required this.controller, required this.isDark});

  String _fmt(double v) => intl.NumberFormat('#,##,###', 'en_IN').format(v);

  @override
  Widget build(BuildContext context) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 24),
      children: [
        const SizedBox(height: 24),
        _buildDailySpendSummary(),
        const SizedBox(height: 32),
        _buildTrendsChart(),
        const SizedBox(height: 32),
        // _buildInsightsCard(),
        // const SizedBox(height: 24),
        _buildCategoryTrends(),
        const SizedBox(height: 120),
      ],
    );
  }

  Widget _buildDailySpendSummary() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          "Average Daily Spend",
          style: GoogleFonts.plusJakartaSans(
            color: isDark
                ? AppColors.textDarkSecondary
                : AppColors.textLightSecondary,
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              "${Get.find<SettingsService>().symbol}${_fmt(controller.avgDailySpend.value)}",
              style: GoogleFonts.dmMono(
                color: isDark
                    ? AppColors.textDarkPrimary
                    : AppColors.textLightPrimary,
                fontSize: 32,
                fontWeight: FontWeight.w500,
              ),
            ),
            _changeBadge(controller.overallChangePct.value),
          ],
        ),
      ],
    );
  }

  Widget _changeBadge(double pct) {
    final isUp = pct >= 0;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: (isUp ? const Color(0xFFFF5A5A) : const Color(0xFFC6F135))
            .withAlpha(10),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isUp ? Icons.trending_up_rounded : Icons.trending_down_rounded,
            color: isUp ? const Color(0xFFFF5A5A) : const Color(0xFFC6F135),
            size: 14,
          ),
          const SizedBox(width: 4),
          Text(
            "${pct.abs()}%",
            style: GoogleFonts.dmMono(
              color: isUp ? const Color(0xFFFF5A5A) : const Color(0xFFC6F135),
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTrendsChart() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1C1B1B) : AppColors.lightSurface,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        children: [
          SizedBox(
            height: 200,
            width: double.infinity,
            child: CustomPaint(
              painter: TrendChartPainter(
                trends: controller.trends
                    .map((e) => Map<String, dynamic>.from(e))
                    .toList(),
                isDark: isDark,
              ),
            ),
          ),
          const SizedBox(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _legendItem("INCOME", const Color(0xFFC6F135)),
              const SizedBox(width: 24),
              _legendItem("EXPENSES", const Color(0xFFFF9494)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _legendItem(String label, Color color) {
    return Row(
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 8),
        Text(
          label,
          style: GoogleFonts.plusJakartaSans(
            color: isDark
                ? AppColors.textDarkSecondary
                : AppColors.textLightSecondary,
            fontSize: 10,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.2,
          ),
        ),
      ],
    );
  }

  /// Busiest weekday, then every category's change against last month (G4).
  Widget _buildCategoryTrends() {
    final text = isDark ? AppColors.textDarkPrimary : AppColors.textLightPrimary;
    final muted = isDark ? AppColors.textDarkSecondary : AppColors.textLightSecondary;
    final weekday = controller.highestSpendWeekday.value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (weekday != null) ...[
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1C1B1B) : AppColors.lightSurface,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              children: [
                const Icon(Icons.calendar_view_week_rounded, color: Color(0xFFC6F135)),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    "You spend most on ${weekday['day']}s",
                    style: GoogleFonts.plusJakartaSans(color: text, fontSize: 15, fontWeight: FontWeight.w600),
                  ),
                ),
                Text(
                  "${Get.find<SettingsService>().symbol}${_fmt(((weekday['total'] as num?) ?? 0).toDouble())}",
                  style: GoogleFonts.dmMono(color: text, fontSize: 14, fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
        ],
        if (controller.categoryTrends.isNotEmpty) ...[
          Text(
            "Compared with last month",
            style: GoogleFonts.manrope(color: text, fontSize: 18, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 12),
        ],
        for (final ct in controller.categoryTrends)
          InkWell(
            onTap: () => Get.toNamed(
              Routes.ANALYTICS_CATEGORY_DETAIL,
              arguments: {
                'categoryId': ct['category_id'] ?? '',
                'categoryName': ct['name'] ?? 'Category',
                'categoryColor': const Color(0xFFC6F135),
              },
            ),
            borderRadius: BorderRadius.circular(16),
            child: Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1C1B1B) : AppColors.lightSurface,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  Icon(_getCategoryIcon(ct['name']), color: const Color(0xFFC6F135), size: 20),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          ct['name']?.toString() ?? '',
                          style: GoogleFonts.plusJakartaSans(color: text, fontSize: 14, fontWeight: FontWeight.w600),
                        ),
                        Text(
                          "Last month ${Get.find<SettingsService>().symbol}${_fmt(((ct['previous_amount'] as num?) ?? 0).toDouble())}",
                          style: GoogleFonts.plusJakartaSans(color: muted, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        "${Get.find<SettingsService>().symbol}${_fmt(((ct['amount'] as num?) ?? 0).toDouble())}",
                        style: GoogleFonts.dmMono(color: text, fontSize: 15, fontWeight: FontWeight.w600),
                      ),
                      _trendBadge(ct),
                    ],
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _trendBadge(Map<String, dynamic> ct) {
    final pct = ct['change_pct'] as num?;
    final up = ct['is_up'] == true;
    final color = up ? const Color(0xFFFF9494) : const Color(0xFFC6F135);
    if (pct == null || ((ct['previous_amount'] as num?) ?? 0) == 0) {
      return Text('new', style: GoogleFonts.dmMono(color: color, fontSize: 11, fontWeight: FontWeight.w600));
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(up ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded, color: color, size: 11),
        const SizedBox(width: 2),
        Text(
          "${pct.abs().toStringAsFixed(pct.abs() < 10 ? 1 : 0)}%",
          style: GoogleFonts.dmMono(color: color, fontSize: 11, fontWeight: FontWeight.w600),
        ),
      ],
    );
  }

  IconData _getCategoryIcon(String? name) {
    final n = name?.toLowerCase() ?? '';
    if (n.contains('food')) return Icons.restaurant_rounded;
    if (n.contains('shop')) return Icons.shopping_bag_rounded;
    if (n.contains('transport')) return Icons.directions_car_rounded;
    return Icons.category_rounded;
  }
}

class TrendChartPainter extends CustomPainter {
  final List<Map<String, dynamic>> trends;
  final bool isDark;

  TrendChartPainter({required this.trends, required this.isDark});

  @override
  void paint(Canvas canvas, Size size) {
    if (trends.length < 2) return;

    final incomePaint = Paint()
      ..color = const Color(0xFFC6F135)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;

    final expensePaint = Paint()
      ..color = const Color(0xFFFF9494)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;

    final double maxVal =
        trends.fold(1.0, (prev, element) {
          double curMax = max(
            (element['income'] as num).toDouble(),
            (element['expenses'] as num).toDouble(),
          );
          return max(prev, curMax);
        }) *
        1.2;

    final double xStep = size.width / (trends.length - 1);

    final Path incomePath = Path();
    final Path expensePath = Path();

    for (int i = 0; i < trends.length; i++) {
      final double x = i * xStep;
      final double incomeY =
          size.height -
          ((trends[i]['income'] as num).toDouble() / maxVal * size.height);
      final double expenseY =
          size.height -
          ((trends[i]['expenses'] as num).toDouble() / maxVal * size.height);

      if (i == 0) {
        incomePath.moveTo(x, incomeY);
        expensePath.moveTo(x, expenseY);
      } else {
        final double prevX = (i - 1) * xStep;
        final double prevIncomeY =
            size.height -
            ((trends[i - 1]['income'] as num).toDouble() /
                maxVal *
                size.height);
        final double prevExpenseY =
            size.height -
            ((trends[i - 1]['expenses'] as num).toDouble() /
                maxVal *
                size.height);

        incomePath.quadraticBezierTo(
          prevX + xStep / 2,
          prevIncomeY,
          x,
          incomeY,
        );
        expensePath.quadraticBezierTo(
          prevX + xStep / 2,
          prevExpenseY,
          x,
          expenseY,
        );
      }
    }

    final Path incomeFill = Path.from(incomePath);
    incomeFill.lineTo(size.width, size.height);
    incomeFill.lineTo(0, size.height);
    incomeFill.close();

    canvas.drawPath(
      incomeFill,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [const Color(0xFFC6F135).withAlpha(20), Colors.transparent],
        ).createShader(Rect.fromLTWH(0, 0, size.width, size.height)),
    );

    canvas.drawPath(incomePath, incomePaint);
    canvas.drawPath(expensePath, expensePaint);

    for (int i = 0; i < trends.length; i++) {
      final double x = i * xStep;
      final String month = trends[i]['month_name']?.toString() ?? "";
      final bool isLast = i == trends.length - 1;

      final textPainter = TextPainter(
        text: TextSpan(
          text: month,
          style: GoogleFonts.dmMono(
            color: isLast
                ? (isDark ? Colors.white : Colors.black)
                : (isDark ? Colors.white54 : Colors.black54),
            fontSize: 9,
            fontWeight: isLast ? FontWeight.w800 : FontWeight.w500,
          ),
        ),
        textDirection: TextDirection.ltr,
      );
      textPainter.layout();
      textPainter.paint(
        canvas,
        Offset(x - textPainter.width / 2, size.height + 8),
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}


// ── Subscriptions Tab (G2) ──────────────────────────────
class _SubscriptionsTab extends StatelessWidget {
  final AnalyticsController controller;
  final bool isDark;

  const _SubscriptionsTab({required this.controller, required this.isDark});

  String _money(num v) =>
      "${Get.find<SettingsService>().symbol}${intl.NumberFormat('#,##,##0', 'en_IN').format(v)}";

  @override
  Widget build(BuildContext context) {
    final text = isDark ? AppColors.textDarkPrimary : AppColors.textLightPrimary;
    final muted = isDark ? AppColors.textDarkSecondary : AppColors.textLightSecondary;
    final card = isDark ? const Color(0xFF1C1B1B) : AppColors.lightSurface;
    final data = controller.subscriptionAnalytics.value;
    if (data == null) {
      return ListView(physics: const AlwaysScrollableScrollPhysics(), children: [
        const SizedBox(height: 80),
        Center(child: Text('No subscription data yet.', style: TextStyle(color: muted))),
      ]);
    }
    final timeline = ((data['timeline'] as List?) ?? const []).whereType<Map>().toList();
    final byCost = ((data['by_cost'] as List?) ?? const []).whereType<Map>().toList();
    final renewals = ((data['renewals'] as List?) ?? const []).whereType<Map>().toList();
    final maxTotal = timeline.fold<double>(0, (m, t) => ((t['total'] as num?) ?? 0) > m ? ((t['total'] as num?) ?? 0).toDouble() : m);

    // Renewal calendar: grouped by date.
    final byDate = <String, List<Map>>{};
    for (final r in renewals) {
      byDate.putIfAbsent(r['date'].toString(), () => []).add(r);
    }

    Widget heading(String title) => Padding(
          padding: const EdgeInsets.only(top: 28, bottom: 12),
          child: Text(title, style: GoogleFonts.manrope(color: text, fontSize: 18, fontWeight: FontWeight.w700)),
        );

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 20),
      children: [
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(20)),
          child: Row(
            children: [
              Expanded(
                child: Text('Active subscriptions cost', style: GoogleFonts.plusJakartaSans(color: muted, fontSize: 14)),
              ),
              Text(
                "${_money((data['monthly_total'] as num?) ?? 0)}/mo",
                style: GoogleFonts.dmMono(color: text, fontSize: 18, fontWeight: FontWeight.w700),
              ),
            ],
          ),
        ),
        heading('Last 6 months'),
        Container(
          height: 180,
          padding: const EdgeInsets.fromLTRB(12, 20, 12, 8),
          decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(20)),
          child: BarChart(
            BarChartData(
              maxY: maxTotal <= 0 ? 1 : maxTotal * 1.2,
              gridData: const FlGridData(show: false),
              borderData: FlBorderData(show: false),
              barTouchData: BarTouchData(
                touchTooltipData: BarTouchTooltipData(
                  getTooltipItem: (group, groupIndex, rod, rodIndex) =>
                      BarTooltipItem(_money(rod.toY), GoogleFonts.dmMono(color: Colors.white, fontSize: 12)),
                ),
              ),
              titlesData: FlTitlesData(
                leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    getTitlesWidget: (value, meta) {
                      final i = value.toInt();
                      if (i < 0 || i >= timeline.length) return const SizedBox.shrink();
                      return Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          timeline[i]['month_name'].toString(),
                          style: GoogleFonts.plusJakartaSans(color: muted, fontSize: 10),
                        ),
                      );
                    },
                  ),
                ),
              ),
              barGroups: [
                for (var i = 0; i < timeline.length; i++)
                  BarChartGroupData(x: i, barRods: [
                    BarChartRodData(
                      toY: ((timeline[i]['total'] as num?) ?? 0).toDouble(),
                      color: AppColors.primary,
                      width: 18,
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ]),
              ],
            ),
          ),
        ),
        heading('Most expensive first'),
        if (byCost.isEmpty) Text('No active subscriptions.', style: TextStyle(color: muted)),
        for (final sub in byCost)
          ListTile(
            contentPadding: EdgeInsets.zero,
            onTap: () => Get.toNamed(Routes.SUBSCRIPTION_DETAIL, arguments: sub['subscription_id']),
            title: Text(sub['name']?.toString() ?? '', style: GoogleFonts.plusJakartaSans(color: text, fontWeight: FontWeight.w600)),
            subtitle: Text(
              sub['status'] == 'trial' ? 'Free trial' : (sub['cycle']?.toString().capitalizeFirst ?? ''),
              style: TextStyle(color: muted),
            ),
            trailing: Text(
              "${_money((sub['monthly_cost'] as num?) ?? 0)}/mo",
              style: GoogleFonts.dmMono(color: text, fontWeight: FontWeight.w600),
            ),
          ),
        heading('Renewals in the next 60 days'),
        if (byDate.isEmpty) Text('Nothing renews in the next 60 days.', style: TextStyle(color: muted)),
        for (final entry in byDate.entries) ...[
          Padding(
            padding: const EdgeInsets.only(top: 8, bottom: 4),
            child: Text(
              intl.DateFormat('EEE, d MMM').format(DateTime.parse(entry.key)),
              style: GoogleFonts.plusJakartaSans(color: muted, fontSize: 12, fontWeight: FontWeight.w700),
            ),
          ),
          for (final r in entry.value)
            InkWell(
              onTap: () => Get.toNamed(Routes.SUBSCRIPTION_DETAIL, arguments: r['subscription_id']),
              borderRadius: BorderRadius.circular(12),
              child: Container(
                margin: const EdgeInsets.only(bottom: 6),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(12)),
                child: Row(
                  children: [
                    Expanded(child: Text(r['name']?.toString() ?? '', style: TextStyle(color: text))),
                    Text(_money((r['amount'] as num?) ?? 0), style: GoogleFonts.dmMono(color: text)),
                  ],
                ),
              ),
            ),
        ],
        const SizedBox(height: 120),
      ],
    );
  }
}
