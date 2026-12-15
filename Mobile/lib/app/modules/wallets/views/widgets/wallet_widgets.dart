import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:flux/app/core/constants/colors.dart';
import 'package:flux/app/core/services/settings_service.dart';

import '../../controllers/wallets_controller.dart';
import 'package:flux/app/core/utils/money_format.dart';

const walletTypes = {'bank': 'Bank', 'cash': 'Cash', 'digital': 'UPI / Digital', 'card': 'Card'};

IconData walletIcon(String? type) => switch (type?.toLowerCase()) {
      'cash' => Icons.payments_rounded,
      'digital' => Icons.account_balance_wallet_rounded,
      'card' => Icons.credit_card_rounded,
      _ => Icons.account_balance_rounded,
    };

String _money(dynamic amount) =>
    '${Get.find<SettingsService>().symbol}${moneyFormat('#,##,##0.##').format((amount as num?) ?? 0)}';

/// Pick the wallet the app looks at (from Home's balance card).
Future<void> showWalletSwitcher() async {
  final controller = Get.find<WalletsController>();
  final picked = await Get.bottomSheet<String>(
    SafeArea(
      child: Material(
        color: Theme.of(Get.context!).colorScheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        child: ListView(
          shrinkWrap: true,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 20, 20, 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text('Switch wallet', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
              ),
            ),
            for (final w in controller.wallets)
              ListTile(
                leading: Icon(walletIcon(w['type']?.toString())),
                title: Text(w['name']?.toString() ?? 'Wallet'),
                subtitle: Text(_money(w['balance'])),
                trailing: w['id']?.toString() == controller.activeWalletId
                    ? const Icon(Icons.check_circle_rounded, color: AppColors.primary)
                    : null,
                onTap: () => Get.back(result: w['id']?.toString()),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    ),
    isScrollControlled: true,
  );
  if (picked != null && picked != controller.activeWalletId) {
    await controller.switchWallet(picked);
  }
}

/// Rename a wallet, change its type, or take it in or out of net worth.
Future<void> showEditWalletSheet(Map<String, dynamic> wallet) async {
  await Get.bottomSheet<void>(
    _EditWalletSheet(wallet: wallet),
    isScrollControlled: true,
    backgroundColor: Theme.of(Get.context!).colorScheme.surface,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
  );
}

class _EditWalletSheet extends StatefulWidget {
  const _EditWalletSheet({required this.wallet});
  final Map<String, dynamic> wallet;

  @override
  State<_EditWalletSheet> createState() => _EditWalletSheetState();
}

class _EditWalletSheetState extends State<_EditWalletSheet> {
  late final _name = TextEditingController(text: widget.wallet['name']?.toString() ?? '');
  late String _type =
      walletTypes.containsKey(widget.wallet['type']) ? widget.wallet['type'].toString() : 'bank';
  late bool _inNetWorth = widget.wallet['include_in_net_worth'] != false;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty) {
      Get.snackbar('Wallet', 'Give the wallet a name.');
      return;
    }
    setState(() => _saving = true);
    final ok = await Get.find<WalletsController>().updateWallet(
      widget.wallet['id'].toString(),
      name: _name.text,
      type: _type,
      includeInNetWorth: _inNetWorth,
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (ok) {
      Get.back();
      Get.snackbar('Saved', 'Wallet updated.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Edit wallet', style: GoogleFonts.manrope(fontSize: 18, fontWeight: FontWeight.w700)),
            const SizedBox(height: 16),
            TextField(
              controller: _name,
              maxLength: 50,
              decoration: const InputDecoration(labelText: 'Name'),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: walletTypes.entries
                  .map((e) => ChoiceChip(
                        avatar: Icon(walletIcon(e.key), size: 16),
                        label: Text(e.value),
                        selected: _type == e.key,
                        onSelected: (_) => setState(() => _type = e.key),
                      ))
                  .toList(),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _inNetWorth,
              onChanged: (v) => setState(() => _inNetWorth = v),
              title: const Text('Include in net worth'),
              subtitle: const Text('Counted in the total on Manage Wallets'),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _saving ? null : _save,
                child: _saving
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Text('Save'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "Paid from" / "Received in": which wallet an entry uses. Starts on the active
/// wallet; hidden when there's only one wallet, since there's nothing to choose.
class WalletPicker extends StatelessWidget {
  const WalletPicker({super.key, required this.selected, this.label = 'Paid from'});

  /// The chosen wallet's id. Null means the active wallet.
  final RxnString selected;
  final String label;

  /// The wallet a new entry should start on.
  static String? get initialWalletId =>
      Get.isRegistered<WalletsController>() ? Get.find<WalletsController>().activeWalletId : null;

  /// What to save: the user's pick, or the active wallet now (wallets may still
  /// have been loading when the form opened).
  static String? chosen(RxnString selected) => selected.value ?? initialWalletId;

  @override
  Widget build(BuildContext context) {
    if (!Get.isRegistered<WalletsController>()) return const SizedBox.shrink();
    final controller = Get.find<WalletsController>();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Obx(() {
      final wallets = controller.wallets;
      if (wallets.length < 2) return const SizedBox.shrink();
      final current = selected.value ?? controller.activeWalletId;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label.toUpperCase(),
            style: GoogleFonts.plusJakartaSans(
              color: isDark ? AppColors.textDarkSecondary : AppColors.textLightSecondary,
              fontSize: 12,
              fontWeight: FontWeight.w600,
              letterSpacing: 1,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final w in wallets)
                ChoiceChip(
                  avatar: Icon(
                    walletIcon(w['type']?.toString()),
                    size: 16,
                    color: w['id']?.toString() == current ? AppColors.onPrimary : null,
                  ),
                  label: Text('${w['name']} · ${_money(w['balance'])}'),
                  selected: w['id']?.toString() == current,
                  selectedColor: AppColors.primary,
                  labelStyle: TextStyle(
                    color: w['id']?.toString() == current
                        ? AppColors.onPrimary
                        : (isDark ? AppColors.textDarkPrimary : AppColors.textLightPrimary),
                    fontWeight: FontWeight.w600,
                  ),
                  showCheckmark: false,
                  onSelected: (_) => selected.value = w['id']?.toString(),
                ),
            ],
          ),
          const SizedBox(height: 24),
        ],
      );
    });
  }
}
