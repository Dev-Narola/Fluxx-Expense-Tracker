import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:flux/app/modules/wallets/views/widgets/wallet_widgets.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  tearDown(Get.reset);

  testWidgets('edit-wallet sheet fits a small phone with the keyboard open', (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(GetMaterialApp(
      // A keyboard taking a third of the screen.
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          viewInsets: const EdgeInsets.only(bottom: 280),
          textScaler: const TextScaler.linear(1.3),
        ),
        child: child!,
      ),
      home: const Scaffold(body: SizedBox()),
    ));

    showEditWalletSheet({
      'id': 'w1',
      'name': 'Salary account',
      'type': 'bank',
      'include_in_net_worth': true,
    });
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull); // no "BOTTOM OVERFLOWED BY … PIXELS"
    expect(find.text('Edit wallet'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Save'), 100, scrollable: find.byType(Scrollable).last);
    expect(find.text('Save').hitTestable(), findsOneWidget);
  });
}
