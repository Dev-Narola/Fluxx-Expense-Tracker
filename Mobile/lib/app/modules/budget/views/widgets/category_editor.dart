import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:flux/app/core/constants/colors.dart';
import 'package:flux/app/core/widgets/icons/category_icon.dart';

import '../../controllers/budget_controller.dart';

const _emoji = [
  '🍔', '🍕', '☕', '🍺', '🛒', '🍎', '🚗', '⛽', '🚕', '🚌', '✈️', '🏨',
  '🏠', '💡', '💧', '📱', '🌐', '🧾', '🛍️', '👕', '👟', '💄', '💊', '🏥',
  '🏋️', '⚽', '🎮', '🎬', '🎵', '📚', '🎓', '✏️', '🐶', '👶', '🎁', '💍',
  '💼', '💻', '🔧', '🧹', '🪴', '💰', '🏦', '📈', '🙏', '❤️', '🎉', '📦',
];

const _presetColors = [
  '#C6F135', '#EF4444', '#F97316', '#F59E0B', '#22C55E', '#14B8A6',
  '#3B82F6', '#6366F1', '#A855F7', '#EC4899', '#78716C', '#64748B',
];

Color parseHexColor(String? hex, {Color fallback = AppColors.primary}) {
  var value = (hex ?? '').replaceFirst('#', '');
  if (value.length == 3) value = value.split('').map((c) => '$c$c').join();
  if (value.length == 6) value = 'FF$value';
  final parsed = int.tryParse(value, radix: 16);
  return parsed == null || value.length != 8 ? fallback : Color(parsed);
}

String toHex(Color color) =>
    '#${(color.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

/// Add a category, or edit one when [category] is given. Built-in categories are
/// shared by everyone, so only their budget can change.
Future<void> showCategoryEditor({Map<String, dynamic>? category}) {
  return Get.bottomSheet(
    _CategoryEditor(category: category),
    isScrollControlled: true,
  );
}

class _CategoryEditor extends StatefulWidget {
  const _CategoryEditor({this.category});

  final Map<String, dynamic>? category;

  @override
  State<_CategoryEditor> createState() => _CategoryEditorState();
}

class _CategoryEditorState extends State<_CategoryEditor> {
  final _controller = Get.find<CategoryController>();
  late final _name = TextEditingController(text: widget.category?['name']?.toString() ?? '');
  late final _budget = TextEditingController(text: _budgetText(widget.category?['monthly_budget']));
  final _customEmoji = TextEditingController();
  late String _icon = widget.category?['icon']?.toString() ?? '🍔';
  late String _color = widget.category?['color']?.toString() ?? _presetColors.first;
  bool _saving = false;

  bool get _isEdit => widget.category != null;
  bool get _builtIn => widget.category?['is_default'] == true;

  static String _budgetText(dynamic value) {
    final n = (value as num?)?.toDouble() ?? 0;
    if (n <= 0) return '';
    return n == n.roundToDouble() ? n.toStringAsFixed(0) : n.toString();
  }

  @override
  void dispose() {
    _name.dispose();
    _budget.dispose();
    _customEmoji.dispose();
    super.dispose();
  }

  void _useTypedEmoji(String text) {
    final chars = text.trim().characters;
    if (chars.isEmpty) return;
    // The latest emoji typed; plain letters would be read as an icon name.
    final pick = chars.last;
    if (RegExp(r'^[A-Za-z0-9_\s]+$').hasMatch(pick)) return;
    setState(() => _icon = pick);
  }

  Future<void> _pickCustomColor() async {
    final picked = await Get.dialog<Color>(_ColorWheelDialog(initial: parseHexColor(_color)));
    if (picked != null) setState(() => _color = toHex(picked));
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      Get.snackbar('Name needed', 'Give the category a name.');
      return;
    }
    final budget = double.tryParse(_budget.text.trim()) ?? 0;
    setState(() => _saving = true);
    final ok = await _controller.saveCategory(
      id: _isEdit ? (widget.category!['id'] ?? widget.category!['_id']).toString() : null,
      name: _builtIn ? null : name,
      icon: _builtIn ? null : _icon,
      color: _builtIn ? null : _color,
      budget: budget,
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (ok) Get.back();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final text = isDark ? AppColors.textDarkPrimary : AppColors.textLightPrimary;
    final muted = isDark ? AppColors.textDarkSecondary : AppColors.textLightSecondary;
    final field = isDark ? AppColors.darkSurface : AppColors.lightBackground;
    final selected = parseHexColor(_color);

    InputDecoration deco(String hint) => InputDecoration(
          hintText: hint,
          hintStyle: GoogleFonts.plusJakartaSans(color: muted),
          filled: true,
          fillColor: field,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
        );

    Widget label(String value) => Padding(
          padding: const EdgeInsets.only(top: 24, bottom: 12),
          child: Text(value, style: GoogleFonts.manrope(color: muted, fontSize: 14, fontWeight: FontWeight.w600)),
        );

    return Container(
      constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.92),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurfaceContainer : AppColors.lightSurface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(24, 24, 24, 24 + MediaQuery.of(context).viewInsets.bottom),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: selected.withValues(alpha: 0.18), shape: BoxShape.circle),
                  child: CategoryIcon(_icon, size: 24, color: selected),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    _isEdit ? 'Edit category' : 'New category',
                    style: GoogleFonts.manrope(color: text, fontSize: 22, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            if (_builtIn)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  'Built-in categories keep their name, icon and colour. You can set a monthly budget, '
                  'or make your own category to change the rest.',
                  style: GoogleFonts.plusJakartaSans(color: muted, fontSize: 13, height: 1.4),
                ),
              ),
            const SizedBox(height: 20),
            TextField(
              controller: _name,
              enabled: !_builtIn,
              maxLength: 50,
              textCapitalization: TextCapitalization.sentences,
              decoration: deco('Category name'),
              style: GoogleFonts.plusJakartaSans(color: text),
            ),
            const SizedBox(height: 4),
            TextField(
              controller: _budget,
              enableInteractiveSelection: false, // S2: no copy/paste of amounts
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: deco('Monthly budget (optional)'),
              style: GoogleFonts.plusJakartaSans(color: text),
            ),
            if (!_builtIn) ...[
              label('Icon'),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final e in _emoji)
                    _IconChoice(
                      emoji: e,
                      selected: _icon == e,
                      isDark: isDark,
                      onTap: () => setState(() => _icon = e),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _customEmoji,
                onChanged: _useTypedEmoji,
                decoration: deco('Or type any emoji from your keyboard').copyWith(
                  prefixIcon: const Icon(Icons.emoji_emotions_outlined),
                ),
                style: const TextStyle(fontSize: 20),
              ),
              label('Colour'),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final hex in _presetColors)
                    _Swatch(
                      color: parseHexColor(hex),
                      selected: _color.toUpperCase() == hex,
                      isDark: isDark,
                      onTap: () => setState(() => _color = hex),
                    ),
                  // Any colour: opens the wheel. Shows the custom pick when there is one.
                  GestureDetector(
                    onTap: _pickCustomColor,
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: _presetColors.contains(_color.toUpperCase())
                            ? const SweepGradient(colors: [
                                Colors.red, Colors.yellow, Colors.green, Colors.cyan,
                                Colors.blue, Colors.purple, Colors.red,
                              ])
                            : null,
                        color: _presetColors.contains(_color.toUpperCase()) ? null : selected,
                        border: Border.all(color: isDark ? Colors.white : Colors.black, width: 2),
                      ),
                      child: const Icon(Icons.colorize_rounded, size: 18, color: Colors.white),
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 28),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: FilledButton(
                onPressed: _saving ? null : _save,
                child: _saving
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                    : Text(_isEdit ? 'Save changes' : 'Create category'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _IconChoice extends StatelessWidget {
  const _IconChoice({required this.emoji, required this.selected, required this.isDark, required this.onTap});

  final String emoji;
  final bool selected;
  final bool isDark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 44,
        height: 44,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? AppColors.primary : (isDark ? AppColors.darkSurface : AppColors.lightBackground),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(emoji, style: const TextStyle(fontSize: 20)),
      ),
    );
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch({required this.color, required this.selected, required this.isDark, required this.onTap});

  final Color color;
  final bool selected;
  final bool isDark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: selected ? Border.all(color: isDark ? Colors.white : Colors.black, width: 2.5) : null,
        ),
      ),
    );
  }
}

/// A colour wheel: angle picks the hue, distance from the centre the strength,
/// and the slider the brightness.
class _ColorWheelDialog extends StatefulWidget {
  const _ColorWheelDialog({required this.initial});

  final Color initial;

  @override
  State<_ColorWheelDialog> createState() => _ColorWheelDialogState();
}

class _ColorWheelDialogState extends State<_ColorWheelDialog> {
  late HSVColor _hsv = HSVColor.fromColor(widget.initial);

  void _pick(Offset position, double size) {
    final radius = size / 2;
    final d = position - Offset(radius, radius);
    final hue = (math.atan2(d.dy, d.dx) * 180 / math.pi + 360) % 360;
    final saturation = (d.distance / radius).clamp(0.0, 1.0);
    setState(() => _hsv = _hsv.withHue(hue).withSaturation(saturation));
  }

  @override
  Widget build(BuildContext context) {
    const size = 240.0;
    final color = _hsv.toColor();
    final angle = _hsv.hue * math.pi / 180;
    final thumb = Offset(size / 2, size / 2) +
        Offset(math.cos(angle), math.sin(angle)) * (_hsv.saturation * size / 2);

    return AlertDialog(
      title: const Text('Pick a colour'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          GestureDetector(
            onPanDown: (d) => _pick(d.localPosition, size),
            onPanUpdate: (d) => _pick(d.localPosition, size),
            child: SizedBox(
              width: size,
              height: size,
              child: Stack(
                children: [
                  CustomPaint(size: const Size(size, size), painter: _WheelPainter(_hsv.value)),
                  Positioned(
                    left: thumb.dx - 12,
                    top: thumb.dy - 12,
                    child: Container(
                      width: 24,
                      height: 24,
                      decoration: BoxDecoration(
                        color: color,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 3),
                        boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 4)],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              const Icon(Icons.brightness_6_rounded, size: 20),
              Expanded(
                child: Slider(
                  value: _hsv.value,
                  min: 0.15, // darker than this reads as black
                  onChanged: (v) => setState(() => _hsv = _hsv.withValue(v)),
                ),
              ),
            ],
          ),
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(8)),
              ),
              const SizedBox(width: 12),
              Text(toHex(color), style: GoogleFonts.dmMono(fontSize: 16)),
            ],
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Get.back(), child: const Text('Cancel')),
        FilledButton(onPressed: () => Get.back(result: color), child: const Text('Use colour')),
      ],
    );
  }
}

class _WheelPainter extends CustomPainter {
  _WheelPainter(this.brightness);

  final double brightness;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final center = rect.center;
    final radius = size.width / 2;
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = SweepGradient(colors: [
          for (var h = 0; h <= 360; h += 60) HSVColor.fromAHSV(1, h % 360, 1, 1).toColor(),
        ]).createShader(rect),
    );
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = const RadialGradient(colors: [Colors.white, Color(0x00FFFFFF)]).createShader(rect),
    );
    canvas.drawCircle(center, radius, Paint()..color = Colors.black.withValues(alpha: 1 - brightness));
  }

  @override
  bool shouldRepaint(_WheelPainter old) => old.brightness != brightness;
}
