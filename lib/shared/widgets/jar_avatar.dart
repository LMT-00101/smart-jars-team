// material.dart is deprecated in Flutter 3.50 (material_ui); kept by project decision.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import '../../core/jar_style.dart';

/// Material icon for a jar icon key (see `jarIconKeys`).
IconData jarIconData(String key) => switch (key) {
  'essentials' => Icons.shopping_basket_outlined,
  'emergency' => Icons.health_and_safety_outlined,
  'travel' => Icons.flight_takeoff,
  'shopping' => Icons.shopping_bag_outlined,
  'education' => Icons.school_outlined,
  'invest' => Icons.trending_up,
  'home' => Icons.home_outlined,
  'health' => Icons.favorite_outline,
  'gift' => Icons.card_giftcard,
  'car' => Icons.directions_car_outlined,
  'pet' => Icons.pets,
  _ => Icons.savings_outlined,
};

/// The jar color is user data (`#RRGGBB` stored on the jar), not a theme color.
Color jarColor(String hex) => Color(colorFromHex(hex));

/// Round icon of a jar, tinted with the jar's own color.
class JarAvatar extends StatelessWidget {
  const JarAvatar({super.key, required this.icon, required this.color});

  final String icon;
  final String color;

  @override
  Widget build(BuildContext context) {
    final c = jarColor(color);
    return CircleAvatar(
      backgroundColor: c.withValues(alpha: 0.15),
      foregroundColor: c,
      child: Icon(jarIconData(icon)),
    );
  }
}
