import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import 'package:flux/app/core/constants/colors.dart';
import 'package:flux/app/core/services/settings_service.dart';
import 'package:flux/app/modules/dashboard/controllers/dashboard_controller.dart';
import 'package:flux/app/routes/app_pages.dart';

/// Budget bar, top-3 categories and the borrow/lend balance (G1), all from
/// GET /v1/analytics/home. Each part hides itself when there's nothing to show.
class HomeInsightsSection extends StatelessWidget {
  const HomeInsightsSection({super.key});

  static Color colorFromHex(String? hex, {Color fallback = AppColors.primary}) {
    final value = int.tryParse((hex ?? '').replaceFirst('#', ''), radix: 16);
    if (value == null) return fallback;
    return Color(hex!.length <= 7 ? 0xFF000000 | value : value);
  }

  String _money(num value) =>
      '${Get.find<SettingsService>().symbol}${NumberFormat('#,##,##0', 'en_IN').format(value)}';

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final controller = Get.find<DashboardController>();
    return Obx(() {
      final home = controller.homeSummary.value;
      if (home == null) return const SizedBox.shrink();
      final budget = (home['budget'] as Map?) ?? const {};
      final top = ((home['top_categories'] as List?) ?? const []).whereType<Map>().toList();
      final ledger = (home['ledger'] as Map?) ?? const {};
      final owed = (ledger['you_are_owed'] as num?) ?? 0;
      final owe = (ledger['you_owe'] as num?) ?? 0;

      return Padding(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
        child: Column(
          children: [
            if (budget['has_budgets'] == true) _budgetBar(budget, isDark),
            if (top.isNotEmpty) ...[
              if (budget['has_budgets'] == true) const SizedBox(height: 12),
              _topCategories(top, isDark),
            ],
            if (owed > 0 || owe > 0) ...[
              const SizedBox(height: 12),
              _ledgerCard(owed, owe, isDark),
            ],
          ],
        ),
      );
    });
  }

  Widget _card({required bool isDark, required Widget child, VoidCallback? onTap}) => Material(
        color: isDark ? AppColors.darkSurfaceContainer : AppColors.lightSurface,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Padding(padding: const EdgeInsets.all(16), child: child),
        ),
      );

  TextStyle _label(bool isDark) => GoogleFonts.plusJakartaSans(
        color: isDark ? AppColors.textDarkSecondary : AppColors.textLightSecondary,
        fontSize: 11,
        fontWeight: FontWeight.w700,
        letterSpacing: 1.2,
      );

  TextStyle _value(bool isDark) => GoogleFonts.dmMono(
        color: isDark ? AppColors.textDarkPrimary : AppColors.textLightPrimary,
        fontSize: 15,
        fontWeight: FontWeight.w600,
      );

  Widget _budgetBar(Map budget, bool isDark) {
    final spent = (budget['spent'] as num?) ?? 0;
    final total = (budget['total_budget'] as num?) ?? 0;
    final pct = ((budget['percentage'] as num?) ?? 0).toDouble();
    final color = pct >= 100
        ? (isDark ? AppColors.error : AppColors.errorLight)
        : (pct >= 80 ? Colors.orange : AppColors.primary);
    return _card(
      isDark: isDark,
      onTap: () => Get.toNamed(Routes.BUDGET),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text('BUDGET THIS MONTH', style: _label(isDark))),
              Text('${pct.toStringAsFixed(0)}%', style: _value(isDark).copyWith(color: color)),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: (pct / 100).clamp(0, 1),
              minHeight: 8,
              color: color,
              backgroundColor: color.withValues(alpha: 0.15),
            ),
          ),
          const SizedBox(height: 8),
          Text('${_money(spent)} of ${_money(total)}', style: _label(isDark).copyWith(letterSpacing: 0)),
        ],
      ),
    );
  }

  Widget _topCategories(List<Map> top, bool isDark) {
    return _card(
      isDark: isDark,
      onTap: () => Get.toNamed(Routes.ANALYTICS),
      child: Row(
        children: [
          SizedBox(
            width: 84,
            height: 84,
            child: PieChart(
              PieChartData(
                sectionsSpace: 2,
                centerSpaceRadius: 22,
                sections: [
                  for (final c in top)
                    PieChartSectionData(
                      value: ((c['total'] as num?) ?? 0).toDouble(),
                      color: colorFromHex(c['color']?.toString()),
                      radius: 18,
                      showTitle: false,
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('TOP CATEGORIES', style: _label(isDark)),
                const SizedBox(height: 8),
                for (final c in top)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Row(
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: colorFromHex(c['color']?.toString()),
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            c['name']?.toString() ?? '',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.plusJakartaSans(
                              color: isDark ? AppColors.textDarkPrimary : AppColors.textLightPrimary,
                              fontSize: 13,
                            ),
                          ),
                        ),
                        Text(_money((c['total'] as num?) ?? 0), style: _value(isDark).copyWith(fontSize: 13)),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _ledgerCard(num owed, num owe, bool isDark) {
    return _card(
      isDark: isDark,
      onTap: () => Get.toNamed(Routes.BORROW_LEND),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text("YOU'RE OWED", style: _label(isDark)),
                const SizedBox(height: 4),
                Text(_money(owed), style: _value(isDark).copyWith(color: AppColors.success)),
              ],
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('YOU OWE', style: _label(isDark)),
                const SizedBox(height: 4),
                Text(_money(owe), style: _value(isDark).copyWith(color: isDark ? AppColors.error : AppColors.errorLight)),
              ],
            ),
          ),
          Icon(
            Icons.chevron_right_rounded,
            color: isDark ? AppColors.textDarkSecondary : AppColors.textLightSecondary,
          ),
        ],
      ),
    );
  }
}
