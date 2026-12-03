import 'package:flutter/material.dart';

/// Refined architectural color palette for DocNet.
/// Emphasizes calm, high-contrast neutral surfaces, hairline separation,
/// and disciplined Obsidian + Cobalt accents instead of noisy gradients.
class AppColors {
  AppColors._();

  // --- Light Theme Colors ---
  static const Color lightPrimary = Color(0xFF0F172A); // Deep Obsidian Ink
  static const Color lightPrimaryContainer = Color(0xFFEFF6FF); // Soft Cobalt Tint
  static const Color lightSecondary = Color(0xFF2563EB); // Interactive Cobalt Accent
  static const Color lightAccent = Color(0xFF2563EB);
  static const Color lightBackground = Color(0xFFF6F7F9); // Warm Alabaster Canvas
  static const Color lightSurface = Color(0xFFFFFFFF); // Pure White Card Surface
  static const Color lightSurfaceVariant = Color(0xFFF1F3F6); // Subtle Recessed Surface
  static const Color lightTextPrimary = Color(0xFF0F172A); // Crisp Slate 900
  static const Color lightTextSecondary = Color(0xFF64748B); // Slate 500
  static const Color lightSuccess = Color(0xFF15803D); // Emerald 700
  static const Color lightWarning = Color(0xFFB45309); // Amber 700
  static const Color lightError = Color(0xFFDC2626); // Red 600
  static const Color lightOutline = Color(0xFFE4E7EC); // Crisp 1px Hairline

  // --- Dark Theme Colors ---
  static const Color darkPrimary = Color(0xFFF8FAFC); // Crisp Light Ink CTA
  static const Color darkPrimaryContainer = Color(0xFF1E293B);
  static const Color darkSecondary = Color(0xFF60A5FA); // Clean Sky-Cobalt Accent
  static const Color darkAccent = Color(0xFF60A5FA);
  static const Color darkBackground = Color(0xFF0B0D11); // Neutral Obsidian Canvas
  static const Color darkSurface = Color(0xFF14171F); // Elevated Slate Surface
  static const Color darkSurfaceVariant = Color(0xFF1C202B); // Recessed Input Surface
  static const Color darkTextPrimary = Color(0xFFF8FAFC); // Slate 50
  static const Color darkTextSecondary = Color(0xFF94A3B8); // Slate 400
  static const Color darkSuccess = Color(0xFF4ADE80);
  static const Color darkWarning = Color(0xFFFBBF24);
  static const Color darkError = Color(0xFFF87171);
  static const Color darkOutline = Color(0xFF262B36); // Crisp Dark Hairline

  // --- Restrained Solid/Subtle Tokens (kept for compatibility without loud gradients) ---
  static const LinearGradient heroGradientLight = LinearGradient(
    colors: [Color(0xFF0F172A), Color(0xFF1E293B)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient heroGradientDark = LinearGradient(
    colors: [Color(0xFF181C26), Color(0xFF14171F)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient buttonGradient = LinearGradient(
    colors: [Color(0xFF0F172A), Color(0xFF0F172A)],
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
  );

  static const LinearGradient darkButtonGradient = LinearGradient(
    colors: [Color(0xFFF8FAFC), Color(0xFFF8FAFC)],
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
  );

  static const Gradient authBackgroundGradientDark = LinearGradient(
    colors: [darkBackground, darkBackground],
  );

  static const Gradient authBackgroundGradientLight = LinearGradient(
    colors: [lightBackground, lightBackground],
  );
}

/// Restrained category iconography and muted accent mapping.
class AppCategoryTheme {
  AppCategoryTheme._();

  static IconData getIcon(String category) {
    switch (category.toLowerCase()) {
      case 'identity':
        return Icons.badge_outlined;
      case 'education':
        return Icons.school_outlined;
      case 'driving':
        return Icons.directions_car_outlined;
      case 'financial':
      case 'finance':
        return Icons.account_balance_wallet_outlined;
      case 'medical':
        return Icons.health_and_safety_outlined;
      case 'property':
        return Icons.home_work_outlined;
      case 'work':
      case 'employment':
        return Icons.work_outline;
      case 'certificates':
        return Icons.workspace_premium_outlined;
      case 'insurance':
        return Icons.verified_user_outlined;
      case 'shared':
      case 'family':
        return Icons.workspaces_outline;
      default:
        return Icons.folder_open_outlined;
    }
  }

  static Color getColor(String category) {
    switch (category.toLowerCase()) {
      case 'identity':
        return const Color(0xFF2563EB);
      case 'education':
        return const Color(0xFF4F46E5);
      case 'driving':
        return const Color(0xFF0284C7);
      case 'financial':
      case 'finance':
        return const Color(0xFF15803D);
      case 'medical':
        return const Color(0xFFDC2626);
      case 'property':
        return const Color(0xFFB45309);
      case 'work':
      case 'employment':
        return const Color(0xFF334155);
      case 'certificates':
        return const Color(0xFF7C3AED);
      case 'insurance':
        return const Color(0xFF0F766E);
      case 'shared':
      case 'family':
        return const Color(0xFF2563EB);
      default:
        return const Color(0xFF475569);
    }
  }

  static Color getBackgroundColor(String category, bool isDark) {
    final baseColor = getColor(category);
    return baseColor.withAlpha(isDark ? 32 : 18);
  }
}

/// Minimal elevation helpers — cards rely on hairline borders rather than drop shadows.
class AppShadows {
  AppShadows._();

  static List<BoxShadow> softCard(bool isDark) => const [];

  static List<BoxShadow> floating(bool isDark) {
    if (isDark) {
      return [
        BoxShadow(
          color: Colors.black.withAlpha(90),
          blurRadius: 20,
          offset: const Offset(0, 8),
        ),
      ];
    }
    return [
      BoxShadow(
        color: const Color(0xFF0F172A).withAlpha(18),
        blurRadius: 20,
        offset: const Offset(0, 6),
      ),
    ];
  }

  static List<BoxShadow> glow(Color color) => const [];
}
