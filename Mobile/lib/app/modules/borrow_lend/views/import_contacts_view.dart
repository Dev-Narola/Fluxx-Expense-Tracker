import 'package:flutter/material.dart';
import 'package:flutter_contacts/flutter_contacts.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:flux/app/core/constants/colors.dart';
import 'package:flux/app/core/widgets/app_bars/full_screen_app_bar.dart';

import '../controllers/borrow_lend_controller.dart';

/// Pick contacts from the phone to add to Borrow & Lend (F4). Only the ones the
/// user ticks are sent to the server.
class ImportContactsScreen extends StatefulWidget {
  const ImportContactsScreen({super.key});

  @override
  State<ImportContactsScreen> createState() => _ImportContactsScreenState();
}

class _PhoneContact {
  _PhoneContact(this.name, this.phone);
  final String name;
  final String phone;
}

class _ImportContactsScreenState extends State<ImportContactsScreen> {
  final _controller = Get.find<BorrowLendController>();
  List<_PhoneContact> _all = [];
  final Set<int> _picked = {};
  String _query = '';
  bool _loading = true;
  String? _problem;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _problem = null;
    });
    final status = await FlutterContacts.permissions.request(PermissionType.read);
    if (status != PermissionStatus.granted && status != PermissionStatus.limited) {
      setState(() {
        _loading = false;
        _problem = status == PermissionStatus.permanentlyDenied
            ? 'Contacts access is off. Turn it on for Flux in your phone\'s app settings.'
            : 'Flux needs access to your contacts to show them here.';
      });
      return;
    }
    final contacts = await FlutterContacts.getAll(properties: {ContactProperty.phone});
    final list = <_PhoneContact>[];
    for (final c in contacts) {
      final name = (c.displayName ?? '').trim();
      if (name.isEmpty) continue;
      // One row per number, so people with a work and a personal number can pick either.
      final seen = <String>{};
      for (final phone in c.phones) {
        final number = phone.number.trim();
        if (number.isNotEmpty && seen.add(number.replaceAll(RegExp(r'\D'), ''))) {
          list.add(_PhoneContact(name, number));
        }
      }
    }
    list.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    if (!mounted) return;
    setState(() {
      _all = list;
      _loading = false;
    });
  }

  List<int> get _visible {
    final q = _query.toLowerCase();
    return [
      for (var i = 0; i < _all.length; i++)
        if (q.isEmpty || _all[i].name.toLowerCase().contains(q) || _all[i].phone.contains(q)) i,
    ];
  }

  Future<void> _import() async {
    final picked = _picked.map((i) => {'name': _all[i].name, 'phone': _all[i].phone}).toList();
    final result = await _controller.importContacts(picked);
    if (result == null) return;
    Get.back();
    final parts = [
      '${result['created']} added',
      if ((result['skipped_duplicate'] as int) > 0) '${result['skipped_duplicate']} already saved',
      if ((result['skipped_invalid'] as int) > 0) '${result['skipped_invalid']} with an invalid number',
    ];
    Get.snackbar('Contacts imported', parts.join(', '));
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final text = isDark ? AppColors.textDarkPrimary : AppColors.textLightPrimary;
    final muted = isDark ? AppColors.textDarkSecondary : AppColors.textLightSecondary;

    Widget body;
    if (_loading) {
      body = const Center(child: CircularProgressIndicator());
    } else if (_problem != null) {
      body = Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(_problem!, textAlign: TextAlign.center, style: TextStyle(color: muted)),
            const SizedBox(height: 12),
            TextButton(onPressed: _load, child: const Text('Try again')),
          ]),
        ),
      );
    } else {
      final visible = _visible;
      body = Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
            child: TextField(
              onChanged: (v) => setState(() => _query = v.trim()),
              style: TextStyle(color: text),
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search),
                hintText: 'Search ${_all.length} contacts',
                filled: true,
                fillColor: isDark ? AppColors.darkSurfaceContainer : AppColors.lightSurface,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
              ),
            ),
          ),
          Expanded(
            child: visible.isEmpty
                ? Center(child: Text('No contacts found.', style: TextStyle(color: muted)))
                : ListView.builder(
                    itemCount: visible.length,
                    itemBuilder: (context, index) {
                      final i = visible[index];
                      final contact = _all[i];
                      return CheckboxListTile(
                        value: _picked.contains(i),
                        onChanged: (on) => setState(() => on == true ? _picked.add(i) : _picked.remove(i)),
                        activeColor: AppColors.primary,
                        checkColor: AppColors.onPrimary,
                        title: Text(contact.name, style: GoogleFonts.plusJakartaSans(color: text, fontWeight: FontWeight.w600)),
                        subtitle: Text(contact.phone, style: TextStyle(color: muted)),
                      );
                    },
                  ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
              child: Obx(() => SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: FilledButton(
                      onPressed: _picked.isEmpty || _controller.isSaving.value ? null : _import,
                      child: _controller.isSaving.value
                          ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                          : Text(_picked.isEmpty ? 'Pick contacts to import' : 'Import ${_picked.length}'),
                    ),
                  )),
            ),
          ),
        ],
      );
    }

    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBackground : AppColors.lightBackground,
      appBar: const FullScreenAppBar(title: 'Import Contacts'),
      body: body,
    );
  }
}
