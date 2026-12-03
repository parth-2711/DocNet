import 'package:flutter/material.dart';

/// Deterministic, WhatsApp-style group avatar generated from a space name.
class SpaceAvatar extends StatelessWidget {
  final String name;
  final double size;

  const SpaceAvatar({
    super.key,
    required this.name,
    this.size = 46,
  });

  static const List<Color> _palette = [
    Color(0xFF2563EB), // Blue
    Color(0xFF059669), // Emerald
    Color(0xFF7C3AED), // Violet
    Color(0xFFD97706), // Amber
    Color(0xFFDB2777), // Pink
    Color(0xFF0891B2), // Cyan
    Color(0xFF4F46E5), // Indigo
    Color(0xFFDC2626), // Red
    Color(0xFF0D9488), // Teal
    Color(0xFFEA580C), // Orange
    Color(0xFF65A30D), // Lime
    Color(0xFF9333EA), // Purple
  ];

  static Color colorForName(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return _palette.first;
    var hash = 0;
    for (var i = 0; i < trimmed.length; i++) {
      hash = (hash * 31 + trimmed.codeUnitAt(i)) & 0x7FFFFFFF;
    }
    return _palette[hash % _palette.length];
  }

  static String initialsForName(String name) {
    final words = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .toList();
    if (words.isEmpty) return 'SP';
    if (words.length == 1) {
      final word = words.first;
      return word.length >= 2
          ? word.substring(0, 2).toUpperCase()
          : word.substring(0, 1).toUpperCase();
    }
    return (words[0][0] + words[1][0]).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final color = colorForName(name);
    final initials = initialsForName(name);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color.withAlpha(isDark ? 48 : 30),
        shape: BoxShape.circle,
        border: Border.all(
          color: color.withAlpha(isDark ? 110 : 75),
          width: 1.2,
        ),
      ),
      alignment: Alignment.center,
      child: Text(
        initials,
        style: TextStyle(
          color: isDark ? color.withAlpha(240) : color,
          fontWeight: FontWeight.w700,
          fontSize: size * 0.36,
          letterSpacing: 0.4,
        ),
      ),
    );
  }
}
