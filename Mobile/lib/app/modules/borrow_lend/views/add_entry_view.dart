import 'package:flutter/material.dart';
import 'package:flux/app/modules/wallets/views/widgets/wallet_widgets.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import 'package:flux/app/core/constants/colors.dart';
import 'package:flux/app/core/utils/id_utils.dart';
import 'package:flux/app/core/utils/nav.dart';

import '../controllers/add_entry_controller.dart';
import 'widgets/borrow_lend_widgets.dart';
import 'package:flux/app/core/services/settings_service.dart';

class AddEntryScreen extends GetView<AddEntryController> {
  const AddEntryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBackground : AppColors.lightBackground,
      body: SafeArea(
        child: Obx(() {
          final selectedContact = controller.selectedContact;

          return Column(
            children: [
              _buildHeader(isDark),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
                  children: [
                    _buildDirectionPicker(isDark),
                    const SizedBox(height: 16),
                    _buildContactCard(context, selectedContact, isDark),
                    const SizedBox(height: 24),
                    _buildAmountSection(isDark),
                    const SizedBox(height: 20),
                    _buildInfoCard(
                      icon: Icons.calendar_today_outlined,
                      label: 'Transaction Date',
                      value: DateFormat('dd MMM, yyyy').format(controller.transactionDate.value),
                      isDark: isDark,
                      onTap: () => controller.pickTransactionDate(context),
                    ),
                    const SizedBox(height: 10),
                    _buildInfoCard(
                      icon: Icons.event_repeat_outlined,
                      label: 'Due Date',
                      value: controller.dueDate.value != null
                          ? DateFormat('dd MMM, yyyy').format(controller.dueDate.value!)
                          : 'Optional',
                      isDark: isDark,
                      onTap: () => controller.pickDueDate(context),
                      trailing: controller.dueDate.value != null
                          ? GestureDetector(
                              onTap: controller.clearDueDate,
                              child: Icon(
                                Icons.close_rounded,
                                color: isDark
                                    ? AppColors.textDarkSecondary
                                    : AppColors.textLightSecondary,
                                size: 18,
                              ),
                            )
                          : null,
                    ),
                    const SizedBox(height: 10),
                    _buildReasonCard(isDark),
                    if (!controller.isEditMode && controller.direction.value == 'borrowed') ...[
                      const SizedBox(height: 16),
                      _buildAddToWalletCard(isDark),
                    ],
                    if (!controller.isEditMode && controller.movesMoney) ...[
                      const SizedBox(height: 16),
                      WalletPicker(
                        selected: controller.walletId,
                        label: controller.direction.value == 'lent' ? 'Paid from' : 'Received in',
                      ),
                    ],
                    if (!controller.isEditMode) ...[
                      const SizedBox(height: 16),
                      _buildSmsCard(selectedContact, isDark),
                    ],
                    const SizedBox(height: 28),
                    _buildSaveButton(),
                  ],
                ),
              ),
            ],
          );
        }),
      ),
    );
  }

  Widget _buildHeader(bool isDark) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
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
                Icons.close_rounded,
                color: isDark
                    ? AppColors.textDarkPrimary
                    : AppColors.textLightPrimary,
                size: 20,
              ),
            ),
          ),
          const Expanded(child: SizedBox()),
          Text(
            controller.isEditMode ? 'EDIT ENTRY' : 'NEW ENTRY',
            style: GoogleFonts.plusJakartaSans(
              color: isDark
                  ? AppColors.textDarkPrimary
                  : AppColors.textLightPrimary,
              fontSize: 13,
              fontWeight: FontWeight.w700,
              letterSpacing: 2,
            ),
          ),
          const Expanded(child: SizedBox()),
        ],
      ),
    );
  }

  Widget _buildDirectionPicker(bool isDark) {
    return Obx(() => Row(
      children: [
        Expanded(
          child: _DirectionOption(
            title: 'I Lent Money',
            icon: Icons.north_rounded,
            isSelected: controller.direction.value == 'lent',
            isDark: isDark,
            onTap: () => controller.setDirection('lent'),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _DirectionOption(
            title: 'I Borrowed',
            icon: Icons.south_rounded,
            isSelected: controller.direction.value == 'borrowed',
            isDark: isDark,
            onTap: () => controller.setDirection('borrowed'),
          ),
        ),
      ],
    ));
  }

  Widget _buildContactCard(BuildContext context, Map<String, dynamic>? contact, bool isDark) {
    return GestureDetector(
      onTap: controller.isEditMode ? null : () => _chooseContact(context),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isDark
              ? AppColors.darkSurfaceContainer
              : AppColors.lightSurface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isDark
                ? AppColors.darkOutline.withValues(alpha: 0.2)
                : AppColors.lightOutline,
          ),
        ),
        child: Row(
          children: [
            if (contact != null)
              BorrowLendAvatar(
                name: contact['name']?.toString() ?? '',
                photoUrl: contact['photo_url']?.toString(),
                size: 42,
              )
            else
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.primary.withValues(alpha: 0.12),
                ),
                child: const Icon(
                  Icons.person_search_rounded,
                  color: AppColors.primary,
                  size: 20,
                ),
              ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    contact != null
                        ? contact['name']?.toString() ?? 'Contact'
                        : 'Choose contact',
                    style: GoogleFonts.manrope(
                      color: isDark
                          ? AppColors.textDarkPrimary
                          : AppColors.textLightPrimary,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    contact != null
                        ? contact['phone']?.toString() ?? ''
                        : 'Pick someone from your list',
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
              contact != null ? 'Change' : 'Select',
              style: GoogleFonts.plusJakartaSans(
                color: AppColors.primary,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(width: 4),
            const Icon(
              Icons.chevron_right_rounded,
              color: AppColors.primary,
              size: 18,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAmountSection(bool isDark) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'AMOUNT TO RECORD',
          style: GoogleFonts.plusJakartaSans(
            color: isDark
                ? AppColors.textDarkSecondary
                : AppColors.textLightSecondary,
            fontSize: 11,
            fontWeight: FontWeight.w600,
            letterSpacing: 1.5,
          ),
        ),
        const SizedBox(height: 16),
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(
              Get.find<SettingsService>().symbol,
              style: GoogleFonts.dmMono(
                color: AppColors.primary,
                fontSize: 44,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: controller.amountController,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                style: GoogleFonts.dmMono(
                  color: isDark
                      ? AppColors.textDarkPrimary
                      : AppColors.textLightPrimary,
                  fontSize: 44,
                  fontWeight: FontWeight.w500,
                ),
                decoration: InputDecoration(
                  border: InputBorder.none,
                  hintText: '0.00',
                  contentPadding: EdgeInsets.zero,
                  isDense: true,
                  hintStyle: GoogleFonts.dmMono(
                    color: isDark
                        ? AppColors.textDarkSecondary.withValues(alpha: 0.4)
                        : AppColors.textLightSecondary.withValues(alpha: 0.4),
                    fontSize: 44,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Container(
          height: 3,
          decoration: BoxDecoration(
            color: AppColors.primary,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
      ],
    );
  }

  Widget _buildInfoCard({
    required IconData icon,
    required String label,
    required String value,
    required bool isDark,
    required VoidCallback onTap,
    Widget? trailing,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: isDark
              ? AppColors.darkSurfaceContainer
              : AppColors.lightSurface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isDark
                ? AppColors.darkOutline.withValues(alpha: 0.2)
                : AppColors.lightOutline,
          ),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              color: isDark
                  ? AppColors.textDarkSecondary
                  : AppColors.textLightSecondary,
              size: 20,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: GoogleFonts.plusJakartaSans(
                      color: isDark
                          ? AppColors.textDarkSecondary
                          : AppColors.textLightSecondary,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    value,
                    style: GoogleFonts.plusJakartaSans(
                      color: isDark
                          ? AppColors.textDarkPrimary
                          : AppColors.textLightPrimary,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            trailing ??
                Icon(
                  Icons.chevron_right_rounded,
                  color: isDark
                      ? AppColors.textDarkSecondary
                      : AppColors.textLightSecondary,
                  size: 20,
                ),
          ],
        ),
      ),
    );
  }

  Widget _buildReasonCard(bool isDark) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark
            ? AppColors.darkSurfaceContainer
            : AppColors.lightSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark
              ? AppColors.darkOutline.withValues(alpha: 0.2)
              : AppColors.lightOutline,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Reason / Note',
            style: GoogleFonts.plusJakartaSans(
              color: isDark
                  ? AppColors.textDarkSecondary
                  : AppColors.textLightSecondary,
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: controller.reasonController,
            maxLines: 3,
            style: GoogleFonts.plusJakartaSans(
              color: isDark
                  ? AppColors.textDarkPrimary
                  : AppColors.textLightPrimary,
              fontSize: 15,
            ),
            decoration: InputDecoration(
              border: InputBorder.none,
              hintText: 'e.g. Lunch at The Bistro',
              isDense: true,
              contentPadding: EdgeInsets.zero,
              hintStyle: GoogleFonts.plusJakartaSans(
                color: isDark
                    ? AppColors.textDarkSecondary.withValues(alpha: 0.55)
                    : AppColors.textLightSecondary.withValues(alpha: 0.55),
                fontSize: 15,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAddToWalletCard(bool isDark) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? AppColors.darkOutline.withValues(alpha: 0.2) : AppColors.lightOutline,
        ),
      ),
      child: SwitchListTile(
        contentPadding: EdgeInsets.zero,
        value: controller.addToWallet.value,
        onChanged: controller.toggleAddToWallet,
        activeThumbColor: AppColors.primary,
        title: Text(
          'Add to wallet',
          style: GoogleFonts.manrope(
            color: isDark ? AppColors.textDarkPrimary : AppColors.textLightPrimary,
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
        subtitle: Text(
          'Raise your balance by this amount. Repaying it takes it out again.',
          style: GoogleFonts.plusJakartaSans(
            color: isDark ? AppColors.textDarkSecondary : AppColors.textLightSecondary,
            fontSize: 12,
          ),
        ),
      ),
    );
  }

  Widget _buildSmsCard(Map<String, dynamic>? contact, bool isDark) {
    final linked = contact?['linked_user'];
    if (linked is Map) {
      // A linked friend sees the entry in their own app and gets a notification.
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.primary.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            const Icon(Icons.sync_alt_rounded, color: AppColors.primary),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                '${linked['name']} uses Flux: this entry appears in their app and they get a notification. No SMS needed.',
                style: GoogleFonts.plusJakartaSans(
                  color: isDark ? AppColors.textDarkPrimary : AppColors.textLightPrimary,
                  fontSize: 13,
                  height: 1.4,
                ),
              ),
            ),
          ],
        ),
      );
    }
    return Obx(() {
      final contactName = contact?['name']?.toString() ?? 'this contact';
      final amountText = controller.amountController.text.isEmpty
          ? '${Get.find<SettingsService>().symbol}0'
          : '${Get.find<SettingsService>().symbol}${controller.amountController.text.trim()}';

      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isDark
                ? AppColors.darkOutline.withValues(alpha: 0.2)
                : AppColors.lightOutline,
          ),
        ),
        child: Column(
          children: [
            Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.chat_bubble_outline_rounded,
                    color: AppColors.primary,
                    size: 18,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Send an SMS',
                        style: GoogleFonts.manrope(
                          color: isDark
                              ? AppColors.textDarkPrimary
                              : AppColors.textLightPrimary,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        'Let the contact know about this entry',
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
                Switch(
                  value: controller.sendSms.value,
                  activeThumbColor: AppColors.primary,
                  activeTrackColor: AppColors.primary.withValues(alpha: 0.3),
                  onChanged: controller.toggleSendSms,
                ),
              ],
            ),
            if (controller.sendSms.value) ...[
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: isDark
                      ? AppColors.darkSurfaceContainer
                      : AppColors.lightSurfaceContainer,
                  borderRadius: BorderRadius.circular(12),
                  border: Border(
                    left: BorderSide(
                      color: AppColors.primary.withValues(alpha: 0.5),
                      width: 3,
                    ),
                  ),
                ),
                child: Text(
                  '$contactName gets an SMS about this ${controller.direction.value == 'lent' ? 'loan' : 'borrowing'} of $amountText on ${DateFormat('dd MMM').format(controller.transactionDate.value)}, using your text from Settings → SMS Templates.',
                  style: GoogleFonts.plusJakartaSans(
                    color: isDark
                        ? AppColors.textDarkPrimary
                        : AppColors.textLightPrimary,
                    fontSize: 13,
                    height: 1.5,
                  ),
                ),
              ),
            ],
          ],
        ),
      );
    });
  }

  Widget _buildSaveButton() {
    return Obx(() => SizedBox(
      height: 52,
      child: FilledButton(
        onPressed: controller.borrowLendController.isSaving.value ? null : controller.save,
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: AppColors.onPrimary,
          disabledBackgroundColor:
              AppColors.primary.withValues(alpha: 0.4),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(999),
          ),
        ),
        child: controller.borrowLendController.isSaving.value
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  color: AppColors.onPrimary,
                  strokeWidth: 2,
                ),
              )
            : Text(
                controller.isEditMode
                    ? 'Save Changes'
                    : (controller.sendSms.value && controller.selectedContact?['linked_user'] == null
                        ? 'Record & Send SMS'
                        : 'Record Entry'),
                style: GoogleFonts.manrope(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
      ),
    ));
  }

  Future<void> _chooseContact(BuildContext context) async {
    final borrowLendController = controller.borrowLendController;
    if (borrowLendController.contacts.isEmpty) {
      Get.snackbar(
        'Add contact first',
        'Create a contact before adding an entry.',
      );
      return;
    }

    final selected = await Get.bottomSheet<Map<String, dynamic>>(
      Container(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
        decoration: const BoxDecoration(
          color: AppColors.darkSurface,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SafeArea(
          top: false,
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
                  'Select Contact',
                  style: GoogleFonts.manrope(
                    color: AppColors.textDarkPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              ...borrowLendController.contacts.map(
                (contact) => ListTile(
                  onTap: () => Nav.back(result: contact),
                  contentPadding: EdgeInsets.zero,
                  leading: BorrowLendAvatar(
                    name: contact['name']?.toString() ?? '',
                    photoUrl: contact['photo_url']?.toString(),
                    size: 42,
                  ),
                  title: Text(
                    contact['name']?.toString() ?? '',
                    style: GoogleFonts.manrope(
                      color: AppColors.textDarkPrimary,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  subtitle: Text(
                    contact['phone']?.toString() ?? '',
                    style: GoogleFonts.plusJakartaSans(
                      color: AppColors.textDarkSecondary,
                      fontSize: 12,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      isScrollControlled: true,
    );

    if (selected != null) {
      controller.selectedContactId.value = IdUtils.safeId(selected);
    }
  }
}

class _DirectionOption extends StatelessWidget {
  final String title;
  final IconData icon;
  final bool isSelected;
  final bool isDark;
  final VoidCallback onTap;

  const _DirectionOption({
    required this.title,
    required this.icon,
    required this.isSelected,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 16),
        decoration: BoxDecoration(
          color: isSelected
              ? AppColors.primary.withValues(alpha: 0.08)
              : (isDark
                  ? AppColors.darkSurfaceContainer
                  : AppColors.lightSurface),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected
                ? AppColors.primary.withValues(alpha: 0.4)
                : (isDark
                    ? AppColors.darkOutline.withValues(alpha: 0.2)
                    : AppColors.lightOutline),
          ),
        ),
        child: Column(
          children: [
            Icon(
              icon,
              color: isSelected ? AppColors.primary : (isDark ? Colors.white54 : Colors.black45),
              size: 24,
            ),
            const SizedBox(height: 10),
            Text(
              title,
              style: GoogleFonts.manrope(
                color: isSelected
                    ? AppColors.primary
                    : (isDark
                        ? AppColors.textDarkPrimary
                        : AppColors.textLightPrimary),
                fontSize: 13,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
