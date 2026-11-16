import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import 'package:flux/app/core/constants/colors.dart';

/// Reminder days to choose from (E2). The server accepts 1 to 60.
const reminderDayChoices = [14, 7, 3, 1];
const defaultReminderDays = [7, 3, 1];

/// Free trial (E1) and reminder days (E2), shared by the add and edit screens.
class SubscriptionOptions extends StatelessWidget {
  const SubscriptionOptions({
    super.key,
    required this.isTrial,
    required this.trialEndDate,
    required this.reminderDays,
    required this.isDark,
  });

  final RxBool isTrial;
  final Rx<DateTime> trialEndDate;
  final RxList<int> reminderDays;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final text = isDark ? AppColors.textDarkPrimary : AppColors.textLightPrimary;
    final muted = isDark ? AppColors.textDarkSecondary : AppColors.textLightSecondary;
    return Obx(() => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: isTrial.value,
              onChanged: (v) => isTrial.value = v,
              activeThumbColor: AppColors.primary,
              title: Text(
                'Free trial',
                style: GoogleFonts.plusJakartaSans(color: text, fontSize: 15, fontWeight: FontWeight.w600),
              ),
              subtitle: Text(
                'The first charge happens when the trial ends',
                style: GoogleFonts.plusJakartaSans(color: muted, fontSize: 12),
              ),
            ),
            if (isTrial.value)
              OutlinedButton.icon(
                onPressed: () async {
                  final now = DateTime.now();
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: trialEndDate.value.isBefore(now) ? now : trialEndDate.value,
                    firstDate: DateTime(now.year, now.month, now.day),
                    lastDate: DateTime(now.year + 2),
                  );
                  if (picked != null) trialEndDate.value = picked;
                },
                icon: const Icon(Icons.event_rounded, size: 18),
                label: Text('Trial ends ${DateFormat('dd MMM yyyy').format(trialEndDate.value)}'),
              ),
            const SizedBox(height: 20),
            Text(
              'REMIND ME',
              style: GoogleFonts.plusJakartaSans(
                color: muted,
                fontSize: 12,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.5,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: reminderDayChoices.map((day) {
                final selected = reminderDays.contains(day);
                return FilterChip(
                  label: Text(day == 1 ? '1 day before' : '$day days before'),
                  selected: selected,
                  onSelected: (on) {
                    if (on) {
                      reminderDays.add(day);
                    } else {
                      reminderDays.remove(day);
                    }
                    reminderDays.sort((a, b) => b.compareTo(a));
                  },
                  selectedColor: AppColors.primary.withValues(alpha: 0.25),
                  checkmarkColor: AppColors.primary,
                  labelStyle: TextStyle(color: selected ? AppColors.primary : muted, fontWeight: FontWeight.w600),
                );
              }).toList(),
            ),
            if (reminderDays.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text('No reminders for this one.', style: TextStyle(color: muted, fontSize: 12)),
              ),
          ],
        ));
  }
}

/// Reads the trial and reminder fields from a subscription for editing.
void readSubscriptionOptions(
  Map<String, dynamic>? sub, {
  required RxBool isTrial,
  required Rx<DateTime> trialEndDate,
  required RxList<int> reminderDays,
}) {
  isTrial.value = sub?['is_trial'] == true;
  final end = DateTime.tryParse(sub?['trial_end_date']?.toString() ?? '');
  if (end != null) trialEndDate.value = end.toLocal();
  final days = sub?['reminder_days'];
  if (days is List) {
    reminderDays.assignAll(days.map((d) => (d as num).toInt()).toList()..sort((a, b) => b.compareTo(a)));
  }
}

/// The trial and reminder fields for the API.
Map<String, dynamic> subscriptionOptionsPayload({
  required bool isTrial,
  required DateTime trialEndDate,
  required List<int> reminderDays,
}) =>
    {
      'reminder_days': reminderDays,
      'is_trial': isTrial,
      if (isTrial) 'trial_end_date': DateTime(trialEndDate.year, trialEndDate.month, trialEndDate.day).toIso8601String(),
    };
