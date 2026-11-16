import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:flux/app/core/constants/colors.dart';
import 'package:flux/app/core/services/settings_service.dart';
import 'package:flux/app/modules/dashboard/views/widgets/total_liquidity_section.dart';

Widget _wrap(Widget child) => MaterialApp(home: Scaffold(body: SingleChildScrollView(child: child)));

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  setUp(() {
    Get.testMode = true;
    Get.put(SettingsService());
  });
  tearDown(Get.reset);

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
