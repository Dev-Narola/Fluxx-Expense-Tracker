import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:flux/app/core/constants/colors.dart';
import 'package:flux/app/core/services/billing_service.dart';
import 'package:flux/app/core/widgets/app_bars/full_screen_app_bar.dart';

/// Free plan allowances, and Flux Pro to remove them. Every feature stays free.
class ProScreen extends StatefulWidget {
  const ProScreen({super.key});

  @override
  State<ProScreen> createState() => _ProScreenState();
}

class _ProScreenState extends State<ProScreen> {
  final _billing = Get.find<BillingService>();
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _billing.load().whenComplete(() {
      if (mounted) setState(() => _loading = false);
    });
  }

  /// "per month" / "per year" from the Play offer's billing period (P1M, P1Y).
  static String planLabel(ProductDetails p) {
    if (p is GooglePlayProductDetails && p.subscriptionIndex != null) {
      final offer = p.productDetails.subscriptionOfferDetails![p.subscriptionIndex!];
      final phases = offer.pricingPhases;
      final recurring = phases.last;
      final period = switch (recurring.billingPeriod) {
        'P1W' => 'week',
        'P1M' => 'month',
        'P3M' => '3 months',
        'P6M' => '6 months',
        'P1Y' => 'year',
        _ => recurring.billingPeriod,
      };
      final trial = phases.length > 1 && phases.first.priceAmountMicros == 0 ? ' after a free trial' : '';
      return '${recurring.formattedPrice} per $period$trial';
    }
    return p.price;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final text = isDark ? AppColors.textDarkPrimary : AppColors.textLightPrimary;
    final muted = isDark ? AppColors.textDarkSecondary : AppColors.textLightSecondary;
    final card = isDark ? AppColors.darkSurfaceContainer : AppColors.lightSurface;

    Widget line(IconData icon, String label) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(children: [
            Icon(icon, size: 20, color: AppColors.primary),
            const SizedBox(width: 12),
            Expanded(child: Text(label, style: GoogleFonts.plusJakartaSans(color: text, fontSize: 14))),
          ]),
        );

    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBackground : AppColors.lightBackground,
      appBar: const FullScreenAppBar(title: 'Flux Pro'),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Obx(() {
              final status = _billing.status.value;
              final pro = _billing.isPro;
              final until = DateTime.tryParse(status?['pro_until']?.toString() ?? '')?.toLocal();
              final allowances = (status?['allowances'] as Map?) ?? const {};

              String usage(String kind, String name) {
                final a = allowances[kind];
                if (a is! Map) return name;
                final limit = a['limit'];
                return limit == null ? '$name: unlimited' : '$name this month: ${a['used']} of $limit';
              }

              return ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(16)),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(
                        pro ? 'You have Flux Pro' : 'Free plan',
                        style: GoogleFonts.plusJakartaSans(color: text, fontSize: 18, fontWeight: FontWeight.w700),
                      ),
                      if (pro && until != null)
                        Text(
                          'Renews or ends on ${DateFormat.yMMMd().format(until)}',
                          style: GoogleFonts.plusJakartaSans(color: muted, fontSize: 13),
                        ),
                      const SizedBox(height: 8),
                      if (status == null)
                        Text('Could not load your plan. Check your connection.',
                            style: GoogleFonts.plusJakartaSans(color: muted, fontSize: 13))
                      else ...[
                        line(Icons.sms_outlined, usage('sms', 'SMS sent by Flux')),
                        line(Icons.document_scanner_outlined, usage('scan', 'Bill scans')),
                      ],
                    ]),
                  ),
                  const SizedBox(height: 24),
                  Text('Every feature is free. Pro removes the monthly limits:',
                      style: GoogleFonts.plusJakartaSans(color: muted, fontSize: 13)),
                  const SizedBox(height: 8),
                  line(Icons.all_inclusive, 'Unlimited SMS to the people you lend to and borrow from'),
                  line(Icons.receipt_long_outlined, 'Unlimited bill scans'),
                  line(Icons.favorite_outline, 'Supports an independent developer'),
                  const SizedBox(height: 24),
                  if (!pro) ...[
                    if (!_billing.storeAvailable.value || _billing.products.isEmpty)
                      Text(
                        'Flux Pro is bought through Google Play, which isn\'t available on this phone right now.',
                        style: GoogleFonts.plusJakartaSans(color: muted, fontSize: 13),
                      )
                    else
                      for (final p in _billing.products) ...[
                        FilledButton(
                          onPressed: _billing.busy.value ? null : () => _billing.buy(p),
                          child: Text(planLabel(p)),
                        ),
                        const SizedBox(height: 8),
                      ],
                    TextButton(
                      onPressed: _billing.busy.value ? null : _billing.restore,
                      child: const Text('Restore purchase'),
                    ),
                  ] else
                    OutlinedButton(
                      onPressed: () => launchUrl(
                        Uri.parse('https://play.google.com/store/account/subscriptions'
                            '?sku=flux_pro&package=com.flux.finance.flux'),
                        mode: LaunchMode.externalApplication,
                      ),
                      child: const Text('Manage or cancel in Google Play'),
                    ),
                  const SizedBox(height: 16),
                  Text(
                    'Paid through Google Play. The subscription renews automatically until you cancel it '
                    'in the Play Store; cancelling keeps Pro until the end of the period you paid for. '
                    'Free allowances reset on the 1st of each month.',
                    style: GoogleFonts.plusJakartaSans(color: muted, fontSize: 12, height: 1.4),
                  ),
                ],
              );
            }),
    );
  }
}
