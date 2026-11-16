import 'package:flutter/material.dart';
import 'package:flux/app/core/widgets/app_bars/full_screen_app_bar.dart';
import 'package:flux/app/routes/app_pages.dart';
import 'package:flux/app/core/constants/colors.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart' as intl;
import 'dart:math';

import '../controllers/analytics_controller.dart';
import 'package:flux/app/core/services/settings_service.dart';

class CategoryDetailScreen extends GetView<AnalyticsController> {
  final String categoryId;
  final String categoryName;
  final Color categoryColor;

  const CategoryDetailScreen({
    super.key,
    required this.categoryId,
    required this.categoryName,
    required this.categoryColor,
  });

  String _fmt(double v) => intl.NumberFormat('#,##,###', 'en_IN').format(v);

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    // Fetch details on load
    WidgetsBinding.instance.addPostFrameCallback((_) {
      controller.fetchCategoryDetail(categoryId);
    });

    return Scaffold(
      backgroundColor: isDark
          ? AppColors.darkBackground
          : AppColors.lightBackground,
      appBar: FullScreenAppBar(title: categoryName),
      body: Obx(() {
        if (controller.isDetailLoading.value) {
          return const Center(
            child: CircularProgressIndicator(color: Color(0xFFC6F135)),
          );
        }

        final detail = controller.categoryDetail.value;
        if (detail == null) {
          return Center(
            child: Text(
              "No data found",
              style: GoogleFonts.plusJakartaSans(color: Colors.grey),
            ),
          );
        }

        return ListView(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          children: [
            const SizedBox(height: 24),
            _buildHeader(detail, isDark),
            const SizedBox(height: 32),
            _buildStatsGrid(detail, isDark),
            const SizedBox(height: 32),
            _buildMonthlyTrend(detail, isDark),
            const SizedBox(height: 32),
            _buildRecentTransactions(detail, isDark),
            const SizedBox(height: 40),
          ],
        );
      }),
    );
  }

  Widget _buildHeader(Map<String, dynamic> detail, bool isDark) {
    return Column(
      children: [
        Container(
          width: 80,
          height: 80,
          decoration: BoxDecoration(
            color: categoryColor.withValues(alpha: 0.1),
            shape: BoxShape.circle,
          ),
          child: Icon(
            _getCategoryIcon(categoryName),
            color: categoryColor,
            size: 40,
          ),
        ),
        const SizedBox(height: 16),
        Text(
          "Total Spent This Month",
          style: GoogleFonts.plusJakartaSans(
            color: isDark
                ? AppColors.textDarkSecondary
                : AppColors.textLightSecondary,
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          "${Get.find<SettingsService>().symbol}${_fmt(((detail['current_month_total'] ?? 0) as num).toDouble())}",
          style: GoogleFonts.dmMono(
            color: isDark
                ? AppColors.textDarkPrimary
                : AppColors.textLightPrimary,
            fontSize: 36,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  Widget _buildStatsGrid(Map<String, dynamic> detail, bool isDark) {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _statCard(
                "Daily Avg.",
                "${Get.find<SettingsService>().symbol}${_fmt(((detail['avg_daily_spend'] ?? 0) as num).toDouble())}",
                Icons.today_rounded,
                isDark,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: _statCard(
                "Peak Day",
                detail['highest_spending_day'] != null 
                    ? "${Get.find<SettingsService>().symbol}${_fmt(((detail['highest_spending_day'] ?? 0) as num).toDouble())}"
                    : "N/A",
                Icons.trending_up_rounded,
                isDark,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        _budgetCard(detail, isDark),
      ],
    );
  }

  Widget _statCard(String label, String value, IconData icon, bool isDark) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1C1B1B) : AppColors.lightSurface,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: categoryColor, size: 20),
          const SizedBox(height: 16),
          Text(
            label,
            style: GoogleFonts.plusJakartaSans(
              color: isDark
                  ? AppColors.textDarkSecondary
                  : AppColors.textLightSecondary,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: GoogleFonts.dmMono(
              color: isDark
                  ? AppColors.textDarkPrimary
                  : AppColors.textLightPrimary,
              fontSize: 18,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _noBudgetCard(double actual, bool isDark) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1C1B1B) : AppColors.lightSurface,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        children: [
          Icon(Icons.savings_outlined, color: categoryColor, size: 32),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "No budget yet",
                  style: GoogleFonts.manrope(
                    color: isDark ? AppColors.textDarkPrimary : AppColors.textLightPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  "${Get.find<SettingsService>().symbol}${_fmt(actual)} spent this month",
                  style: GoogleFonts.plusJakartaSans(
                    color: isDark ? AppColors.textDarkSecondary : AppColors.textLightSecondary,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: () => Get.toNamed(Routes.BUDGET),
            child: const Text('Set a budget'),
          ),
        ],
      ),
    );
  }

  Widget _budgetCard(Map<String, dynamic> detail, bool isDark) {
    final actual = ((detail['current_month_total'] ?? 0) as num).toDouble();
    // No budget is null now, not a made-up 5000 (G5).
    if (detail['monthly_budget'] == null) return _noBudgetCard(actual, isDark);
    final budget = ((detail['monthly_budget'] ?? 0) as num).toDouble();
    final pct = budget > 0 ? (actual / budget) : 0.0;
    final isOver = actual > budget && budget > 0;

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1C1B1B) : AppColors.lightSurface,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        children: [
          Stack(
            alignment: Alignment.center,
            children: [
              SizedBox(
                width: 60,
                height: 60,
                child: CircularProgressIndicator(
                  value: pct.clamp(0, 1),
                  strokeWidth: 8,
                  backgroundColor: isDark ? Colors.white10 : Colors.black12,
                  color: isOver ? const Color(0xFFFF5A5A) : categoryColor,
                ),
              ),
              Text(
                "${(pct * 100).toInt()}%",
                style: GoogleFonts.dmMono(
                  color: isDark ? Colors.white : Colors.black,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(width: 24),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "Monthly Budget",
                  style: GoogleFonts.plusJakartaSans(
                    color: isDark
                        ? AppColors.textDarkSecondary
                        : AppColors.textLightSecondary,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  "${Get.find<SettingsService>().symbol}${_fmt(actual)} / ${Get.find<SettingsService>().symbol}${_fmt(budget)}",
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
          ),
        ],
      ),
    );
  }

  Widget _buildMonthlyTrend(Map<String, dynamic> detail, bool isDark) {
    final trends = (detail['monthly_history'] as List? ?? [])
        .cast<Map<String, dynamic>>();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          "Spending Trend",
          style: GoogleFonts.manrope(
            color: isDark
                ? AppColors.textDarkPrimary
                : AppColors.textLightPrimary,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 24),
        SizedBox(
          height: 180,
          width: double.infinity,
          child: CustomPaint(
            painter: CategoryTrendPainter(
              trends: trends,
              color: categoryColor,
              isDark: isDark,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildRecentTransactions(Map<String, dynamic> detail, bool isDark) {
    final txs = (detail['recent_transactions'] as List? ?? []);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          "Recent Transactions",
          style: GoogleFonts.manrope(
            color: isDark
                ? AppColors.textDarkPrimary
                : AppColors.textLightPrimary,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 16),
        ...txs.map((tx) => _transactionItem(tx, isDark)),
      ],
    );
  }

  Widget _transactionItem(dynamic tx, bool isDark) {
    return InkWell(
                          onTap: () => Get.toNamed(
                            Routes.TRANSACTION_DETAIL,
                            arguments: (tx['_id'] ?? tx['id'])?.toString(),
                          ),
      borderRadius: BorderRadius.circular(16),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1C1B1B) : AppColors.lightSurface,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tx['title'] ?? "Expense",
                    style: GoogleFonts.manrope(
                      color: isDark ? Colors.white : Colors.black,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    tx['date'] ?? "",
                    style: GoogleFonts.plusJakartaSans(
                      color: Colors.grey,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            Text(
              "- ${Get.find<SettingsService>().symbol}${_fmt(double.tryParse(tx['amount'].toString()) ?? 0.0)}",
              style: GoogleFonts.dmMono(
                color: const Color(0xFFFF5A5A),
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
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

class CategoryTrendPainter extends CustomPainter {
  final List<Map<String, dynamic>> trends;
  final Color color;
  final bool isDark;

  CategoryTrendPainter({
    required this.trends,
    required this.color,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (trends.isEmpty) return;

    final double maxVal =
        trends.fold(
          1.0,
          (prev, element) => max(prev, ((element['total'] ?? 0) as num).toDouble()),
        ) *
        1.2;

    if (trends.length == 1) {
      final paintDot = Paint()..color = color..style = PaintingStyle.fill;
      final y = size.height - (((trends[0]['total'] ?? 0) as num).toDouble() / maxVal * size.height);
      canvas.drawCircle(Offset(size.width / 2, y), 4, paintDot);
      return;
    }

    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;

    final double xStep = size.width / (trends.length - 1);
    final Path path = Path();

    for (int i = 0; i < trends.length; i++) {
      final double x = i * xStep;
      final double y =
          size.height -
          (((trends[i]['total'] ?? 0) as num).toDouble() / maxVal * size.height);

      if (i == 0) {
        path.moveTo(x, y);
      } else {
        final double prevX = (i - 1) * xStep;
        final double prevY =
            size.height -
            (((trends[i - 1]['total'] ?? 0) as num).toDouble() / maxVal * size.height);
        path.quadraticBezierTo(prevX + xStep / 2, prevY, x, y);
      }
    }

    final Path fill = Path.from(path);
    fill.lineTo(size.width, size.height);
    fill.lineTo(0, size.height);
    fill.close();

    canvas.drawPath(
      fill,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [color.withValues(alpha: 0.2), Colors.transparent],
        ).createShader(Rect.fromLTWH(0, 0, size.width, size.height)),
    );

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}

