import 'package:flutter/material.dart';

/// Palette matched to the Figma "eCommerce App UI Kit" reference screens:
/// red primary accent, white surfaces, soft grey backgrounds.
class AppColors {
  AppColors._();

  static const primary = Color(0xFFE63950);
  static const primaryDark = Color(0xFFC72840);
  static const secondary = Color(0xFF1A1A2E);

  static const background = Color(0xFFF5F5F5);
  static const surface = Color(0xFFFFFFFF);

  static const textPrimary = Color(0xFF1A1A1A);
  static const textSecondary = Color(0xFF8A8A8E);
  static const border = Color(0xFFE7E7EA);

  static const success = Color(0xFF2ECC71);
  static const warning = Color(0xFFF5A623);
  static const error = Color(0xFFE63950);

  static const rating = Color(0xFFFFB800);

  /// Light tint of the primary colour for selected chips and soft badges.
  static const primaryLight = Color(0xFFFFEDEF);

  /// Deal/discount green: "% off", "You save", in-stock and rating pills.
  static const offer = Color(0xFF038D63);
  static const offerLight = Color(0xFFE6F6EF);

  /// Header gradient used behind the home search bar.
  static const headerGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFE63950), Color(0xFFB8233A)],
  );
}
