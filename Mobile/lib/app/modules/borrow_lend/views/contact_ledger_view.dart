import 'package:flutter/material.dart';
import 'package:flux/app/modules/wallets/views/widgets/wallet_widgets.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import 'package:flux/app/routes/app_pages.dart';
import 'package:flux/app/core/constants/colors.dart';
import 'package:flux/app/core/utils/id_utils.dart';
import 'package:flux/app/core/utils/nav.dart';

import '../controllers/borrow_lend_controller.dart';
import 'widgets/borrow_lend_widgets.dart';
import 'package:flux/app/core/services/settings_service.dart';

class ContactLedgerScreen extends GetView<BorrowLendController> {
  const ContactLedgerScreen({super.key});

  String get contactId => _resolveContactId(Get.arguments);

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    // Trigger fetch if needed and not already loading or showing stale data
    final currentLedger = controller.selectedLedger.value;
    final isStale = _ledgerForActiveContact(currentLedger) == null;
    final isLoading = controller.isLedgerLoading.value;

    if (contactId.isNotEmpty && isStale && !isLoading) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        controller.fetchContactLedger(contactId);
      });
    }

    return Scaffold(
      backgroundColor: isDark
          ? AppColors.darkBackground
          : AppColors.lightBackground,
      body: SafeArea(
        child: Obx(() {
          final ledger = _ledgerForActiveContact(
            controller.selectedLedger.value,
          );
          final isLoading = controller.isLedgerLoading.value;

          if (isLoading && ledger == null) {
            return const Center(
              child: CircularProgressIndicator(color: AppColors.primary),
            );
          }

          if (ledger == null) {
            return Center(
              child: Text(
                'Contact ledger not found.',
                style: GoogleFonts.plusJakartaSans(
                  color: AppColors.textDarkSecondary,
                ),
              ),
            );
          }

          final contact = Map<String, dynamic>.from(
            ledger['contact'] as Map? ?? {},
          );
          final summary = Map<String, dynamic>.from(
            ledger['summary'] as Map? ?? {},
          );
          final entriesList = ledger['entries'] as List? ?? [];
          final entries = entriesList
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList();

          final netBalance = (summary['net_balance'] as num?) ?? 0;

          Map<String, dynamic>? pendingEntry;
          for (final entry in entries) {
            final remaining = (entry['remaining_amount'] as num?) ?? 0;
            if (entry['status'] != 'settled' && remaining > 0) {
              pendingEntry = entry;
              break;
            }
          }

          return RefreshIndicator(
            color: AppColors.primary,
            onRefresh: () => controller.fetchContactLedger(contactId),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
              children: [
                _buildHeader(contact, isDark, contactId),
                const SizedBox(height: 20),
                _buildBalanceHero(contact, netBalance, isDark),
                const SizedBox(height: 16),
                _SharedLedgerCard(contact: contact, contactId: contactId, isDark: isDark),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: _ActionButton(
                        label: 'Add Entry',
                        backgroundColor: AppColors.primary,
                        foregroundColor: AppColors.onPrimary,
                        onTap: () {
                          Nav.toNamed(
                            '/borrow-lend/entry/add',
                            arguments: {'contactId': contactId},
                          )?.then(
                            (_) => controller.fetchContactLedger(contactId),
                          );
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _ActionButton(
                        label: 'Send Reminder',
                        backgroundColor: isDark
                            ? AppColors.darkSurfaceContainerHigh
                            : AppColors.lightSurfaceContainer,
                        foregroundColor: isDark
                            ? AppColors.textDarkPrimary
                            : AppColors.textLightPrimary,
                        onTap:
                            pendingEntry == null ||
                                controller.isSendingSms.value
                            ? null
                            : () => controller.sendReminder(
                                IdUtils.safeId(pendingEntry) ?? '',
                                contactId: contactId,
                              ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: _MiniStat(
                        title: 'Total Lent',
                        value: formatInr((summary['total_lent'] as num?) ?? 0),
                        color: AppColors.primary,
                        isDark: isDark,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _MiniStat(
                        title: 'Total Borrowed',
                        value: formatInr(
                          (summary['total_borrowed'] as num?) ?? 0,
                        ),
                        color: AppColors.error,
                        isDark: isDark,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 28),
                Text(
                  'LEDGER TIMELINE',
                  style: GoogleFonts.plusJakartaSans(
                    color: isDark
                        ? AppColors.textDarkSecondary
                        : AppColors.textLightSecondary,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 1.5,
                  ),
                ),
                const SizedBox(height: 14),
                if (entries.isEmpty)
                  _EmptyLedgerCard(isDark: isDark)
                else
                  ...entries.map(
                    (entry) => Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: GestureDetector(
                        onTap: () => _showEntryActions(entry, contactId, isDark),
                        onLongPress: () => _showEntryActions(entry, contactId, isDark),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _LedgerEntryCard(
                              entry: entry,
                              isDark: isDark,
                              onSettle: ((entry['remaining_amount'] as num?) ?? 0) > 0
                                  ? () => _showSettlementSheet(entry, contactId)
                                  : null,
                            ),
                            _LastSmsStatus(entry: entry, isDark: isDark),
                          ],
                        ),
                      ),
                    ),
                  ),
                const SizedBox(height: 4),
                Text(
                  'Tap an entry to edit it, see its SMS, or delete it.',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.plusJakartaSans(
                    color: isDark ? AppColors.textDarkSecondary : AppColors.textLightSecondary,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          );
        }),
      ),
    );
  }

  /// Edit (F6), the entry's SMS (F5), or delete.
  void _showEntryActions(Map<String, dynamic> entry, String contactId, bool isDark) {
    final smsCount = ((entry['sms_log'] as List?) ?? const []).length;
    Get.bottomSheet(
      SafeArea(
        child: Material(
          color: isDark ? AppColors.darkSurfaceContainer : AppColors.lightSurface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.edit_outlined),
                title: const Text('Edit'),
                onTap: () {
                  Get.back();
                  Nav.toNamed(Routes.ADD_ENTRY, arguments: {'contactId': contactId, 'entry': entry});
                },
              ),
              ListTile(
                leading: const Icon(Icons.sms_outlined),
                title: Text(smsCount == 0 ? 'Messages (none yet)' : 'Messages ($smsCount)'),
                onTap: () {
                  Get.back();
                  _showSmsLog(entry, contactId, isDark);
                },
              ),
              ListTile(
                leading: const Icon(Icons.phone_android_outlined),
                title: const Text('Send SMS from my phone'),
                subtitle: const Text('Opens your SMS app with the message ready'),
                onTap: () {
                  Get.back();
                  final id = IdUtils.safeId(entry);
                  if (id != null) controller.sendFromPhone(id);
                },
              ),
              ListTile(
                leading: const Icon(Icons.delete_outline, color: AppColors.error),
                title: const Text('Delete'),
                onTap: () {
                  Get.back();
                  _confirmDeleteEntry(entry);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Every SMS for one entry, newest first, with Retry on a failed one (F5).
  void _showSmsLog(Map<String, dynamic> entry, String contactId, bool isDark) {
    final log = ((entry['sms_log'] as List?) ?? const [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList()
        .reversed
        .toList();
    final canSend = entry['status'] != 'settled';
    final muted = isDark ? AppColors.textDarkSecondary : AppColors.textLightSecondary;
    final text = isDark ? AppColors.textDarkPrimary : AppColors.textLightPrimary;

    Get.bottomSheet(
      SafeArea(
        child: Material(
          color: isDark ? AppColors.darkSurfaceContainer : AppColors.lightSurface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: MediaQuery.of(Get.context!).size.height * 0.7),
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
              children: [
                Text('Messages', style: GoogleFonts.manrope(color: text, fontSize: 18, fontWeight: FontWeight.w700)),
                const SizedBox(height: 12),
                if (log.isEmpty)
                  Text('No SMS has been sent for this entry.', style: TextStyle(color: muted)),
                for (final sms in log) ...[
                  Row(
                    children: [
                      Icon(
                        sms['status'] == 'failed' ? Icons.error_outline : Icons.check_circle_outline,
                        size: 18,
                        color: sms['status'] == 'failed' ? AppColors.error : AppColors.success,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '${_smsStatus(sms['status'])} · ${_smsKind(sms['type'])}'
                          '${_smsTime(sms['sent_at'])}',
                          style: TextStyle(
                            color: sms['status'] == 'failed' ? AppColors.error : text,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if ((sms['message_preview']?.toString() ?? '').isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(left: 26, top: 4),
                      child: Text(sms['message_preview'].toString(), style: TextStyle(color: muted, fontSize: 13)),
                    ),
                  const SizedBox(height: 14),
                ],
                if (canSend)
                  Obx(() => FilledButton.icon(
                        onPressed: controller.isSendingSms.value
                            ? null
                            : () async {
                                final ok = await controller.sendReminder(
                                  IdUtils.safeId(entry) ?? '',
                                  contactId: contactId,
                                );
                                if (ok) Get.back();
                              },
                        icon: const Icon(Icons.send_rounded, size: 18),
                        label: Text(
                          log.isNotEmpty && log.first['status'] == 'failed' ? 'Retry' : 'Send a reminder now',
                        ),
                      )),
                if (log.isNotEmpty && log.first['status'] == 'failed')
                  TextButton.icon(
                    onPressed: () {
                      Get.back();
                      final id = IdUtils.safeId(entry);
                      if (id != null) controller.sendFromPhone(id);
                    },
                    icon: const Icon(Icons.phone_android_outlined, size: 18),
                    label: const Text('Send it from my phone instead'),
                  ),
              ],
            ),
          ),
        ),
      ),
      isScrollControlled: true,
    );
  }

  String _smsStatus(dynamic status) => switch (status?.toString()) {
        'delivered' => 'Delivered',
        'failed' => 'Not delivered',
        _ => 'Sent',
      };

  String _smsKind(dynamic type) => switch (type?.toString()) {
        'lent' => 'loan recorded',
        'borrowed' => 'borrowing recorded',
        'settlement' => 'repayment',
        'manual' => 'reminder',
        final other => other?.replaceAll('_', ' ') ?? 'SMS',
      };

  String _smsTime(dynamic sentAt) {
    final when = DateTime.tryParse(sentAt?.toString() ?? '')?.toLocal();
    return when == null ? '' : ' · ${DateFormat('dd MMM, hh:mm a').format(when)}';
  }

  Future<void> _confirmDeleteEntry(Map<String, dynamic> entry) async {
    final confirmed = await Get.dialog<bool>(
      AlertDialog(
        title: const Text('Delete entry?'),
        content: const Text(
          'This removes the entry and undoes its effect on the balance and wallet.',
        ),
        actions: [
          TextButton(onPressed: () => Get.back(result: false), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Get.back(result: true),
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    final id = IdUtils.safeId(entry);
    if (confirmed == true && id != null) {
      await controller.deleteEntry(id, contactId: contactId);
    }
  }

  String _resolveContactId(dynamic args) {
    if (args is Map) {
      return IdUtils.safeId(args['contactId']) ??
          args['contactId']?.toString() ??
          '';
    }
    return args?.toString() ?? '';
  }

  Map<String, dynamic>? _ledgerForActiveContact(Map<String, dynamic>? ledger) {
    if (ledger == null || contactId.isEmpty) return null;

    final contactData = ledger['contact'];
    if (contactData is Map) {
      final ledgerContactId = IdUtils.safeId(contactData);
      if (ledgerContactId != null && ledgerContactId != contactId) {
        return null;
      }
    }

    return ledger;
  }

  Widget _buildHeader(
    Map<String, dynamic> contact,
    bool isDark,
    String contactId,
  ) {
    final name = contact['name']?.toString() ?? 'Contact';

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => Nav.back(),
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isDark
                    ? AppColors.darkSurfaceContainer
                    : AppColors.lightSurfaceContainer,
              ),
              child: Icon(
                Icons.arrow_back_rounded,
                color: isDark
                    ? AppColors.textDarkPrimary
                    : AppColors.textLightPrimary,
                size: 20,
              ),
            ),
          ),
          const SizedBox(width: 12),
          GestureDetector(
            onTap: () =>
                Nav.toNamed(Routes.CONTACT_PROFILE, arguments: contactId),
            child: BorrowLendAvatar(
              name: name,
              photoUrl: contact['photo_url']?.toString(),
              size: 38,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              name,
              style: GoogleFonts.manrope(
                color: isDark
                    ? AppColors.textDarkPrimary
                    : AppColors.textLightPrimary,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Icon(
            Icons.more_vert_rounded,
            color: isDark
                ? AppColors.textDarkSecondary
                : AppColors.textLightSecondary,
            size: 20,
          ),
        ],
      ),
    );
  }

  Widget _buildBalanceHero(
    Map<String, dynamic> contact,
    num netBalance,
    bool isDark,
  ) {
    final isPositive = netBalance >= 0;
    final name = contact['name']?.toString() ?? 'Contact';
    final subtitle = isPositive
        ? '$name owes you ${formatInr(netBalance.abs())}'
        : 'You owe $name ${formatInr(netBalance.abs())}';

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurfaceContainer : AppColors.lightSurface,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        children: [
          Text(
            'NET BALANCE',
            style: GoogleFonts.plusJakartaSans(
              color: isDark
                  ? AppColors.textDarkSecondary
                  : AppColors.textLightSecondary,
              fontSize: 11,
              fontWeight: FontWeight.w600,
              letterSpacing: 1.5,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            '${isPositive ? '+' : '-'}${formatInr(netBalance.abs())}',
            style: GoogleFonts.dmMono(
              color: isPositive ? AppColors.primary : AppColors.error,
              fontSize: 40,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: GoogleFonts.plusJakartaSans(
              color: isDark
                  ? AppColors.textDarkSecondary
                  : AppColors.textLightSecondary,
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showSettlementSheet(
    Map<String, dynamic> entry,
    String contactId,
  ) async {
    final amountController = TextEditingController();
    final noteController = TextEditingController();
    DateTime settlementDate = DateTime.now();
    // Money moves only for loans given or borrowings added to a wallet.
    final movesMoney = entry['direction'] == 'lent' || entry['added_to_wallet'] == true;
    final settleWallet = RxnString(entry['wallet_id']?.toString() ?? WalletPicker.initialWalletId);

    await Get.bottomSheet(
      StatefulBuilder(
        builder: (context, setSheetState) {
          return Container(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
            decoration: const BoxDecoration(
              color: AppColors.darkSurface,
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: SafeArea(
              top: false,
              child: SingleChildScrollView(
                padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
                child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.white24,
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Record Payment',
                      style: GoogleFonts.manrope(
                        color: AppColors.textDarkPrimary,
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  TextField(
                    controller: amountController,
                    enableInteractiveSelection: false, // S2: no copy/paste of amounts
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    style: GoogleFonts.dmMono(
                      color: AppColors.textDarkPrimary,
                      fontSize: 28,
                    ),
                    decoration: InputDecoration(
                      prefixText: '${Get.find<SettingsService>().symbol} ',
                      prefixStyle: const TextStyle(color: AppColors.primary),
                      hintText: '0',
                    ),
                  ),
                  const SizedBox(height: 12),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      'Settlement date',
                      style: GoogleFonts.plusJakartaSans(
                        color: AppColors.textDarkSecondary,
                        fontSize: 12,
                      ),
                    ),
                    subtitle: Text(
                      DateFormat('dd MMM, yyyy').format(settlementDate),
                      style: GoogleFonts.manrope(
                        color: AppColors.textDarkPrimary,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    trailing: const Icon(
                      Icons.calendar_today_outlined,
                      color: AppColors.primary,
                      size: 20,
                    ),
                    onTap: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: settlementDate,
                        firstDate: DateTime(2020),
                        lastDate: DateTime(2100),
                      );
                      if (picked != null) {
                        setSheetState(() => settlementDate = picked);
                      }
                    },
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: noteController,
                    maxLines: 2,
                    style: GoogleFonts.plusJakartaSans(
                      color: AppColors.textDarkPrimary,
                      fontSize: 14,
                    ),
                    decoration: const InputDecoration(
                      hintText: 'Optional note',
                    ),
                  ),
                  if (movesMoney) ...[
                    const SizedBox(height: 16),
                    WalletPicker(
                      selected: settleWallet,
                      label: entry['direction'] == 'lent' ? 'Received in' : 'Paid from',
                    ),
                  ],
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: FilledButton(
                      onPressed: () async {
                        final amount = double.tryParse(
                          amountController.text.trim(),
                        );
                        if (amount == null || amount <= 0) {
                          Get.snackbar(
                            'Invalid amount',
                            'Enter a valid payment amount.',
                          );
                          return;
                        }

                        final settled = await controller
                            .settleEntry(IdUtils.safeId(entry) ?? '', {
                              'amount': amount,
                              'date': settlementDate.toUtc().toIso8601String(),
                              'note': noteController.text.trim().isEmpty
                                  ? null
                                  : noteController.text.trim(),
                              if (movesMoney) 'wallet_id': ?WalletPicker.chosen(settleWallet),
                            }, contactId: contactId);

                        if (settled != null) Nav.back();
                      },
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: AppColors.onPrimary,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                      child: Text(
                        'Save Payment',
                        style: GoogleFonts.manrope(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              ),
            ),
          );
        },
      ),
      isScrollControlled: true,
    );
  }
}

class _ActionButton extends StatelessWidget {
  final String label;
  final Color backgroundColor;
  final Color foregroundColor;
  final VoidCallback? onTap;

  const _ActionButton({
    required this.label,
    required this.backgroundColor,
    required this.foregroundColor,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 48,
      child: FilledButton(
        onPressed: onTap,
        style: FilledButton.styleFrom(
          backgroundColor: backgroundColor,
          foregroundColor: foregroundColor,
          disabledBackgroundColor: backgroundColor.withValues(alpha: 0.35),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(999),
          ),
        ),
        child: Text(
          label,
          style: GoogleFonts.manrope(fontSize: 14, fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  final String title;
  final String value;
  final Color color;
  final bool isDark;

  const _MiniStat({
    required this.title,
    required this.value,
    required this.color,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurfaceContainer : AppColors.lightSurface,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title.toUpperCase(),
            style: GoogleFonts.plusJakartaSans(
              color: isDark
                  ? AppColors.textDarkSecondary
                  : AppColors.textLightSecondary,
              fontSize: 11,
              fontWeight: FontWeight.w600,
              letterSpacing: 1.2,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: GoogleFonts.dmMono(
              color: color,
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _LedgerEntryCard extends StatelessWidget {
  final Map<String, dynamic> entry;
  final VoidCallback? onSettle;
  final bool isDark;

  const _LedgerEntryCard({
    required this.entry,
    required this.isDark,
    this.onSettle,
  });

  @override
  Widget build(BuildContext context) {
    final direction = entry['direction']?.toString() ?? 'lent';
    final amount = (entry['amount'] as num?) ?? 0;
    final remaining = (entry['remaining_amount'] as num?) ?? 0;
    final settledAmount = amount - remaining;
    final isLent = direction == 'lent';
    final status = entry['status']?.toString() ?? 'pending';
    final reason = entry['reason']?.toString();
    final date = DateTime.tryParse(entry['date']?.toString() ?? '');

    // Modern chat bubble colors
    final bubbleColor = isLent
        ? (isDark
              ? const Color(0xFF1B3D2F)
              : const Color(0xFFE6F4EA)) // Greenish
        : (isDark
              ? const Color(0xFF3D1B1B)
              : const Color(0xFFFCE8E6)); // Reddish

    final textColor = isLent
        ? (isDark ? const Color(0xFFA8D5BA) : const Color(0xFF0F5132))
        : (isDark ? const Color(0xFFD5A8A8) : const Color(0xFF842029));

    return Align(
      alignment: isLent ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: EdgeInsets.only(
          left: isLent ? 40.0 : 0.0,
          right: isLent ? 0.0 : 40.0,
        ),
        decoration: BoxDecoration(
          color: bubbleColor,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(20),
            topRight: const Radius.circular(20),
            bottomLeft: Radius.circular(isLent ? 20 : 4),
            bottomRight: Radius.circular(isLent ? 4 : 20),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    date != null
                        ? DateFormat('MMM dd, yyyy').format(date).toUpperCase()
                        : 'UNKNOWN DATE',
                    style: GoogleFonts.plusJakartaSans(
                      color: textColor.withValues(alpha: 0.7),
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.2,
                    ),
                  ),
                  const SizedBox(width: 12),
                  BalanceBadge(
                    label: status,
                    color: status == 'settled'
                        ? AppColors.success
                        : status == 'partially_settled'
                        ? AppColors.primary
                        : AppColors.error,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                isLent
                    ? 'You lent ${formatInr(amount)}'
                    : 'You borrowed ${formatInr(amount)}',
                style: GoogleFonts.manrope(
                  color: textColor,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              if (reason != null && reason.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  '"$reason"',
                  style: GoogleFonts.plusJakartaSans(
                    color: textColor.withValues(alpha: 0.8),
                    fontSize: 14,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ],
              if (remaining > 0 || settledAmount > 0) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: isDark ? 0.05 : 0.4),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Remaining',
                            style: GoogleFonts.plusJakartaSans(
                              color: textColor.withValues(alpha: 0.7),
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            formatInr(remaining),
                            style: GoogleFonts.dmMono(
                              color: textColor,
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                      if (settledAmount > 0) ...[
                        const SizedBox(width: 16),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Settled',
                              style: GoogleFonts.plusJakartaSans(
                                color: textColor.withValues(alpha: 0.7),
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              formatInr(settledAmount),
                              style: GoogleFonts.dmMono(
                                color: textColor,
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ],
              if (onSettle != null) ...[
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: onSettle,
                    style: FilledButton.styleFrom(
                      backgroundColor: isLent
                          ? const Color(0xFF0F5132)
                          : const Color(0xFF842029),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: Text(
                      'Record Payment',
                      style: GoogleFonts.manrope(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// The latest SMS for an entry, so a failed one stands out (F5).
/// Linking with the friend's Flux account (shared ledger), or the link when it exists.
class _SharedLedgerCard extends GetView<BorrowLendController> {
  const _SharedLedgerCard({required this.contact, required this.contactId, required this.isDark});

  final Map<String, dynamic> contact;
  final String contactId;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final linked = contact['linked_user'];
    final match = contact['flux_match'];
    if (linked is! Map && match is! Map) return const SizedBox.shrink();
    final muted = isDark ? AppColors.textDarkSecondary : AppColors.textLightSecondary;
    final text = isDark ? AppColors.textDarkPrimary : AppColors.textLightPrimary;

    if (linked is Map) {
      return Container(
        padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
        decoration: BoxDecoration(
          color: AppColors.primary.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            const Icon(Icons.sync_alt_rounded, color: AppColors.primary, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Shared with ${linked['name']} on Flux. You both see and edit these entries.',
                style: GoogleFonts.plusJakartaSans(color: text, fontSize: 13),
              ),
            ),
            TextButton(
              onPressed: () => _confirmUnlink(linked['name'].toString()),
              child: const Text('Unlink'),
            ),
          ],
        ),
      );
    }

    final m = match as Map;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurfaceContainer : AppColors.lightSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${m['name']} uses Flux',
            style: GoogleFonts.manrope(color: text, fontSize: 15, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            'Link to share this ledger: entries either of you add, edit or settle show up for both, '
            'and they get a notification instead of an SMS.',
            style: GoogleFonts.plusJakartaSans(color: muted, fontSize: 13, height: 1.4),
          ),
          const SizedBox(height: 10),
          Obx(() => FilledButton.icon(
                onPressed: controller.isSaving.value ? null : () => _confirmLink(m),
                icon: const Icon(Icons.link_rounded, size: 18),
                label: const Text('Link'),
              )),
        ],
      ),
    );
  }

  Future<void> _confirmLink(Map match) async {
    // Phone numbers aren't verified, so the user checks it's the right person first.
    final ok = await Get.dialog<bool>(AlertDialog(
      title: const Text('Link this ledger?'),
      content: Text(
        'Flux account: ${match['name']} (${match['email']}).\n\n'
        'Only link if this is the person you know. They will see every entry between you, '
        'including ones already recorded, and can change them.',
      ),
      actions: [
        TextButton(onPressed: () => Get.back(result: false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Get.back(result: true), child: const Text('Link')),
      ],
    ));
    if (ok == true) await controller.linkContact(contactId);
  }

  Future<void> _confirmUnlink(String name) async {
    final ok = await Get.dialog<bool>(AlertDialog(
      title: const Text('Unlink?'),
      content: Text('You and $name each keep your own copy of the entries, but changes stop being shared.'),
      actions: [
        TextButton(onPressed: () => Get.back(result: false), child: const Text('Cancel')),
        TextButton(onPressed: () => Get.back(result: true), child: const Text('Unlink')),
      ],
    ));
    if (ok == true) await controller.unlinkContact(contactId);
  }
}

class _LastSmsStatus extends StatelessWidget {
  const _LastSmsStatus({required this.entry, required this.isDark});

  final Map<String, dynamic> entry;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final log = (entry['sms_log'] as List?) ?? const [];
    if (log.isEmpty || log.last is! Map) return const SizedBox.shrink();
    final status = (log.last as Map)['status'];
    final failed = status == 'failed';
    return Padding(
      padding: const EdgeInsets.only(top: 6, right: 8),
      child: Text(
        failed
            ? 'SMS not delivered · tap to send from your phone'
            : (status == 'delivered' ? 'SMS delivered' : 'SMS sent'),
        textAlign: TextAlign.end,
        style: GoogleFonts.plusJakartaSans(
          color: failed
              ? AppColors.error
              : (isDark ? AppColors.textDarkSecondary : AppColors.textLightSecondary),
          fontSize: 11,
          fontWeight: failed ? FontWeight.w700 : FontWeight.w500,
        ),
      ),
    );
  }
}

class _EmptyLedgerCard extends StatelessWidget {
  final bool isDark;

  const _EmptyLedgerCard({required this.isDark});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurfaceContainer : AppColors.lightSurface,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        children: [
          Icon(Icons.receipt_long_outlined, color: AppColors.primary, size: 28),
          const SizedBox(height: 10),
          Text(
            'No entries yet',
            style: GoogleFonts.manrope(
              color: isDark
                  ? AppColors.textDarkPrimary
                  : AppColors.textLightPrimary,
              fontSize: 17,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Start this ledger by recording the first borrow or lend entry.',
            textAlign: TextAlign.center,
            style: GoogleFonts.plusJakartaSans(
              color: isDark
                  ? AppColors.textDarkSecondary
                  : AppColors.textLightSecondary,
              fontSize: 13,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}
