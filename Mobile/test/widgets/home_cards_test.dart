import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:flux/app/core/constants/colors.dart';
import 'package:flux/app/core/services/settings_service.dart';
import 'package:flux/app/modules/dashboard/controllers/dashboard_controller.dart';
import 'package:flux/app/modules/dashboard/views/widgets/home_insights_section.dart';
import 'package:flux/app/modules/dashboard/views/widgets/total_liquidity_section.dart';

/// No network in tests: skip the Home summary request and the SMS prompt.
class _QuietDashboard extends DashboardController {
  @override
  void onReady() {}
}

Map<String, dynamic> _home({required bool hasBudgets}) => {
      'budget': {'total_budget': 1000.0, 'spent': 850.0, 'percentage': 85.0, 'has_budgets': hasBudgets},
      'top_categories': [
        {'name': 'Food', 'color': '#EF4444', 'total': 500.0, 'percentage': 60.0},
      ],
      'ledger': {'you_are_owed': 700.0, 'you_owe': 0.0},
    };

Widget _wrap(Widget child) => MaterialApp(home: Scaffold(body: SingleChildScrollView(child: child)));

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  setUp(() {
    Get.testMode = true;
    Get.put(SettingsService());
  });
  tearDown(Get.reset);

  testWidgets('budget bar shows with budgets', (tester) async {
    Get.put<DashboardController>(_QuietDashboard()).homeSummary.value = _home(hasBudgets: true);
    await tester.pumpWidget(_wrap(const HomeInsightsSection()));
    expect(find.text('BUDGET THIS MONTH'), findsOneWidget);
    expect(find.text('85%'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    expect(find.text('TOP CATEGORIES'), findsOneWidget);
    expect(find.text("YOU'RE OWED"), findsOneWidget);
  });

  testWidgets('budget bar hides without budgets, and a new account shows nothing', (tester) async {
    final dashboard = Get.put<DashboardController>(_QuietDashboard());
    dashboard.homeSummary.value = _home(hasBudgets: false);
    await tester.pumpWidget(_wrap(const HomeInsightsSection()));
    expect(find.text('BUDGET THIS MONTH'), findsNothing);
    expect(find.text('TOP CATEGORIES'), findsOneWidget);

    dashboard.homeSummary.value = {
      'budget': {'has_budgets': false},
      'top_categories': [],
      'ledger': {'you_are_owed': 0, 'you_owe': 0},
    };
    await tester.pump();
    expect(find.text('TOP CATEGORIES'), findsNothing);
    expect(find.text("YOU'RE OWED"), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('balance turns red below the low-balance limit', (tester) async {
    Future<Color?> amountColor({required bool isLow}) async {
      await tester.pumpWidget(_wrap(SizedBox(
        height: 220,
        child: TotalLiquiditySection(
          balance: 400,
          monthlyInflow: 0,
          efficiency: 0,
          onAnalyzeTap: () {},
          isLow: isLow,
        ),
      )));
      await tester.pumpAndSettle(); // let the count-up finish
      return tester.widget<Text>(find.text('₹400')).style?.color;
    }

    // Light theme: the card is dark, so the light red is used.
    expect(await amountColor(isLow: true), AppColors.error);
    expect(find.text('Below your low-balance limit'), findsOneWidget);
    expect(await amountColor(isLow: false), AppColors.primary);
    expect(find.text('Below your low-balance limit'), findsNothing);
  });
}
