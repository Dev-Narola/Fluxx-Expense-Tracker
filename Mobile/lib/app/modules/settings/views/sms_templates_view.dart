import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:flux/app/core/constants/colors.dart';
import 'package:flux/app/core/utils/api_error.dart';
import 'package:flux/app/core/widgets/app_bars/full_screen_app_bar.dart';

/// The text of each borrow/lend SMS (F3). Empty text resets one to the default.
class SmsTemplatesScreen extends StatefulWidget {
  const SmsTemplatesScreen({super.key});

  @override
  State<SmsTemplatesScreen> createState() => _SmsTemplatesScreenState();
}

class _SmsTemplatesScreenState extends State<SmsTemplatesScreen> {
  final _dio = Get.find<Dio>();
  final Map<String, TextEditingController> _fields = {};
  Map<String, String> _saved = {};
  Map<String, String> _defaults = {};
  List<String> _placeholders = [];
  bool _loading = true;
  bool _saving = false;
  String? _error;

  static const _labels = {
    'lent': 'When you lend money',
    'borrowed': 'When you borrow money',
    'settlement': 'When a repayment is recorded',
    'reminder_lent': 'Reminder: they owe you',
    'reminder_borrowed': 'Reminder: you owe them',
  };

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final c in _fields.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final r = await _dio.get('/v1/ledger/sms-templates');
      final data = Map<String, dynamic>.from(r.data as Map);
      _saved = Map<String, String>.from(data['templates'] as Map);
      _defaults = Map<String, String>.from(data['defaults'] as Map);
      _placeholders = List<String>.from(data['placeholders'] as List);
      for (final kind in _labels.keys) {
        (_fields[kind] ??= TextEditingController()).text = _saved[kind] ?? _defaults[kind] ?? '';
      }
    } catch (e) {
      _error = apiErrorMessage(e, fallback: 'Could not load SMS templates.');
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _save() async {
    // Send only what changed; a text equal to the default is sent empty, which resets it.
    final changes = <String, String>{};
    for (final kind in _labels.keys) {
      final text = _fields[kind]!.text.trim();
      if (text == (_saved[kind] ?? '').trim()) continue;
      changes[kind] = text == _defaults[kind] ? '' : text;
    }
    if (changes.isEmpty) {
      Get.snackbar('SMS templates', 'Nothing to save.');
      return;
    }
    setState(() => _saving = true);
    try {
      final r = await _dio.put('/v1/ledger/sms-templates', data: {'templates': changes});
      _saved = Map<String, String>.from((r.data as Map)['templates'] as Map);
      Get.snackbar('Saved', 'New messages will use these texts.');
    } catch (e) {
      // 422: an unknown {placeholder} or over 300 characters.
      Get.snackbar('Not saved', apiErrorMessage(e, fallback: 'Could not save the templates.'));
    }
    if (mounted) setState(() => _saving = false);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final text = isDark ? AppColors.textDarkPrimary : AppColors.textLightPrimary;
    final muted = isDark ? AppColors.textDarkSecondary : AppColors.textLightSecondary;

    Widget body;
    if (_loading) {
      body = const Center(child: CircularProgressIndicator());
    } else if (_error != null) {
      body = Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(_error!, style: TextStyle(color: muted)),
          TextButton(onPressed: _load, child: const Text('Try again')),
        ]),
      );
    } else {
      body = ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          Text(
            'Indian carriers can block SMS that don\'t match a template registered under DLT. '
            'If messages stop arriving after you change these, reset them to the default.',
            style: GoogleFonts.plusJakartaSans(color: muted, fontSize: 13, height: 1.4),
          ),
          const SizedBox(height: 12),
          Text('You can use:', style: GoogleFonts.plusJakartaSans(color: muted, fontSize: 12)),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: _placeholders
                .map((p) => Chip(label: Text('{$p}'), visualDensity: VisualDensity.compact))
                .toList(),
          ),
          for (final entry in _labels.entries) ...[
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: Text(
                    entry.value,
                    style: GoogleFonts.plusJakartaSans(color: text, fontSize: 14, fontWeight: FontWeight.w600),
                  ),
                ),
                TextButton(
                  onPressed: () => setState(() => _fields[entry.key]!.text = _defaults[entry.key] ?? ''),
                  child: const Text('Default'),
                ),
              ],
            ),
            TextField(
              controller: _fields[entry.key],
              maxLines: null,
              maxLength: 300,
              style: TextStyle(color: text, fontSize: 14),
              decoration: InputDecoration(
                filled: true,
                fillColor: isDark ? AppColors.darkSurfaceContainer : AppColors.lightSurface,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
              ),
            ),
          ],
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: _saving
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Text('Save'),
          ),
        ],
      );
    }

    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBackground : AppColors.lightBackground,
      appBar: const FullScreenAppBar(title: 'SMS Templates'),
      body: body,
    );
  }
}
