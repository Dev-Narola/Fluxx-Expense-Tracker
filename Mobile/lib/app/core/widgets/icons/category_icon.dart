import 'package:flutter/material.dart';

/// A category's icon. Default categories store a Material icon name from the
/// server ("restaurant"); ones made in the app store an emoji ("🍔").
class CategoryIcon extends StatelessWidget {
  const CategoryIcon(this.icon, {super.key, this.size = 18, this.color});

  final String? icon;
  final double size;
  final Color? color;

  static const _material = <String, IconData>{
    'restaurant': Icons.restaurant_rounded,
    'directions_car': Icons.directions_car_rounded,
    'shopping_cart': Icons.shopping_cart_rounded,
    'medical_services': Icons.medical_services_rounded,
    'movie': Icons.movie_rounded,
    'receipt': Icons.receipt_long_rounded,
    'school': Icons.school_rounded,
    'category': Icons.category_rounded,
    'fitness_center': Icons.fitness_center_rounded,
    'laptop_mac': Icons.laptop_mac_rounded,
  };

  @override
  Widget build(BuildContext context) {
    final value = icon?.trim() ?? '';
    final material = _material[value];
    if (material != null) return Icon(material, size: size, color: color);
    // Anything that isn't a plain icon name is the emoji picked in the app.
    if (value.isNotEmpty && !RegExp(r'^[a-z0-9_]+$').hasMatch(value)) {
      return Text(value, style: TextStyle(fontSize: size, height: 1));
    }
    return Icon(Icons.category_rounded, size: size, color: color);
  }
}
