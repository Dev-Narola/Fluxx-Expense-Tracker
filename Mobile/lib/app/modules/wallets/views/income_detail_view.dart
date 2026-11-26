import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import 'package:flux/app/core/constants/colors.dart';
import 'package:flux/app/core/services/settings_service.dart';
import 'package:flux/app/core/utils/api_error.dart';
import 'package:flux/app/core/widgets/app_bars/full_screen_app_bar.dart';
import 'package:flux/app/routes/app_pages.dart';

import '../controllers/wallets_controller.dart';

/// One income entry, laid out like the expense detail screen, with Edit and Delete.
/// Opened with the income id as the route argument.
class IncomeDetailScreen extends StatefulWidget {
  const IncomeDetailScreen({super.key});

  @override
  State<IncomeDetailScreen> createState() => _IncomeDetailScreenState();
}

class _IncomeDetailScreenState extends State<IncomeDetailScreen> {
  final _wallets = Get.find<WalletsController>();
  late final String _id = Get.arguments.toString();
  Map<String, dynamic>? _income;
  String? _error;
  bool _deleting = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final income = await _wallets.repository.getIncome(_id);
      if (mounted) setState(() => _income = income);
    } catch (e) {
      if (mounted) setState(() => _error = apiErrorMessage(e, fallback: 'This income could not be loaded.'));
    }
  }

  Future<void> _edit() async {
    await Get.toNamed(Routes.ADD_INCOME, arguments: {'income_id': _id});
    _load(); // show what was saved
  }

  Future<void> _delete() async {
    final ok = await Get.dialog<bool>(AlertDialog(
      title: const Text('Delete income?'),
      content: const Text('The amount will be removed from your wallet balance.'),
      actions: [
        TextButton(onPressed: () => Get.back(result: false), child: const Text('Keep it')),
        TextButton(
          onPressed: () => Get.back(result: true),
          child: const Text('Delete', style: TextStyle(color: AppColors.error)),
        ),
      ],
    ));
    if (ok != true) return;
    setState(() => _deleting = true);
    final deleted = await _wallets.deleteIncome(_id);
    if (!mounted) return;
    setState(() => _deleting = false);
    if (deleted) Get.back();
  }

  String _walletName(String? id) {
    final match = _wallets.wallets.firstWhereOrNull((w) => w['id']?.toString() == id);
    return match?['name']?.toString() ?? 'Main wallet';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final background = isDark ? AppColors.darkBackground : AppColors.lightBackground;
    final income = _income;

    if (income == null) {
      return Scaffold(
        backgroundColor: background,
        appBar: const FullScreenAppBar(title: 'Income'),
        body: Center(
          child: _error == null
              ? const CircularProgressIndicator()
              : Text(_error!, style: GoogleFonts.plusJakartaSans(color: Colors.grey)),
        ),
      );
    }

    final amount = (income['amount'] as num?)?.toDouble() ?? 0;
    final date = DateTime.tryParse(income['date']?.toString() ?? '')?.toLocal() ?? DateTime.now();
    final source = (income['source']?.toString() ?? 'other').replaceAll('_', ' ');
    final note = income['note']?.toString() ?? '';
    final recurring = income['is_recurring'] == true;
    final primary = isDark ? AppColors.textDarkPrimary : AppColors.textLightPrimary;
    final secondary = isDark ? AppColors.textDarkSecondary : AppColors.textLightSecondary;
    final card = isDark ? AppColors.darkSurfaceContainer : AppColors.lightSurface;

    return Scaffold(
      backgroundColor: background,
      appBar: const FullScreenAppBar(title: 'Income'),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          children: [
            const SizedBox(height: 32),
            Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                decoration: BoxDecoration(
                  color: AppColors.success.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(30),
                ),
                child: Text(
                  source.toUpperCase(),
                  style: GoogleFonts.plusJakartaSans(
                    color: AppColors.success,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.2,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 28),
            Center(
              child: Text(
                '+${Get.find<SettingsService>().symbol}${NumberFormat('#,##,##0.00').format(amount)}',
                style: GoogleFonts.dmMono(color: AppColors.success, fontSize: 44, fontWeight: FontWeight.w600),
              ),
            ),
            const SizedBox(height: 8),
            Center(
              child: Text(
                DateFormat('EEEE, d MMM yyyy • hh:mm a').format(date),
                style: GoogleFonts.plusJakartaSans(color: secondary, fontSize: 14),
              ),
            ),
            const SizedBox(height: 40),
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(28)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _label('TITLE', secondary),
                  const SizedBox(height: 8),
                  Text(
                    income['title']?.toString() ?? 'Income',
                    style: GoogleFonts.manrope(color: primary, fontSize: 22, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 24),
                  _row(Icons.account_balance_wallet_rounded, 'Received in',
                      _walletName(income['wallet_id']?.toString()), primary, secondary),
                  _row(Icons.payments_rounded, 'Type',
                      (income['transaction_type']?.toString() ?? 'bank transfer').replaceAll('_', ' '),
                      primary, secondary),
                  if (recurring)
                    _row(Icons.event_repeat_rounded, 'Repeats',
                        'Every month on day ${income['recurrence_day'] ?? date.day}', primary, secondary),
                  const SizedBox(height: 16),
                  _label('NOTE', secondary),
                  const SizedBox(height: 8),
                  Text(
                    note.isEmpty ? 'No note added.' : note,
                    style: GoogleFonts.manrope(color: primary.withValues(alpha: 0.8), fontSize: 15, height: 1.5),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 40),
            SizedBox(
              height: 56,
              child: ElevatedButton.icon(
                onPressed: _edit,
                icon: const Icon(Icons.edit_rounded, size: 20),
                label: Text('Edit income', style: GoogleFonts.manrope(fontSize: 16, fontWeight: FontWeight.w700)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: isDark ? const Color(0xFF2A2A2A) : AppColors.lightSurfaceContainer,
                  foregroundColor: primary,
                  elevation: 0,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(32)),
                ),
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 56,
              child: OutlinedButton.icon(
                onPressed: _deleting ? null : _delete,
                icon: _deleting
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.delete_outline_rounded, size: 20),
                label: Text('Delete income', style: GoogleFonts.manrope(fontSize: 16, fontWeight: FontWeight.w700)),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.error,
                  side: BorderSide(color: AppColors.error.withValues(alpha: 0.3)),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(32)),
                ),
              ),
            ),
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }

  Widget _label(String text, Color color) => Text(
        text,
        style: GoogleFonts.plusJakartaSans(color: color, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1.5),
      );

  Widget _row(IconData icon, String label, String value, Color primary, Color secondary) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Row(
          children: [
            Icon(icon, size: 18, color: AppColors.primary),
            const SizedBox(width: 10),
            Text('$label  ', style: GoogleFonts.plusJakartaSans(color: secondary, fontSize: 13)),
            Expanded(
              child: Text(
                value,
                textAlign: TextAlign.end,
                style: GoogleFonts.manrope(color: primary, fontSize: 14, fontWeight: FontWeight.w700),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      );
}
