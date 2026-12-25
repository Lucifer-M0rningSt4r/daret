import 'package:flutter/material.dart';

/// Official Daret (دارت) brand and semantic color palette.
abstract final class AppColors {
  // Brand Identity
  static const Color primary = Color(0xFF176B4D);
  static const Color primaryLight = Color(0xFF238A65);
  static const Color primaryDark = Color(0xFF0F4D37);
  static const Color accent = Color(0xFFD4A843);
  static const Color accentSoft = Color(0xFFF6EBD1);

  // Light Surfaces & Text
  static const Color backgroundLight = Color(0xFFF5F5EB);
  static const Color surfaceLight = Color(0xFFFFFFFF);
  static const Color surfaceVariantLight = Color(0xFFEBECE0);
  static const Color textPrimaryLight = Color(0xFF172B24);
  static const Color textSecondaryLight = Color(0xFF4F635B);
  static const Color borderLight = Color(0xFFD8DDD5);

  // Dark Surfaces & Text
  static const Color backgroundDark = Color(0xFF0E1B16);
  static const Color surfaceDark = Color(0xFF152620);
  static const Color surfaceVariantDark = Color(0xFF1E352D);
  static const Color primaryDarkMode = Color(0xFF2CA579);
  static const Color accentDarkMode = Color(0xFFE4BC5E);
  static const Color textPrimaryDark = Color(0xFFF2F5F0);
  static const Color textSecondaryDark = Color(0xFFA4B8AF);
  static const Color borderDark = Color(0xFF274238);

  // Semantic Status Colors
  static const Color success = Color(0xFF1D8348);
  static const Color warning = Color(0xFFD68910);
  static const Color error = Color(0xFFC0392B);
  static const Color info = Color(0xFF2471A3);

  // Group Color Swatches
  static const List<Color> groupSwatches = [
    Color(0xFF176B4D),
    Color(0xFFD4A843),
    Color(0xFF1F618D),
    Color(0xFF7D3C98),
    Color(0xFFB03A2E),
    Color(0xFF117864),
    Color(0xFFBA4A00),
    Color(0xFF2E4053),
  ];
}
