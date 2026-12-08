import 'package:flutter/material.dart';

class AppColors {
  // Brand & Primary Colors (Matching Stitch AI Emerald Green)
  static const Color primary = Color(0xFF0F9D58);
  static const Color primaryDark = Color(0xFF065F46);
  static const Color primaryLight = Color(0xFFD1FAE5);
  static const Color primaryContainer = Color(0xFFE8F5E9);

  // Aliases for OCR screens & consistent naming
  static const Color brandPrimary = primary;
  static const Color brandPrimaryDark = primaryDark;
  static const Color brandPrimaryLight = primaryLight;
  static const Color brandPrimaryContainer = primaryContainer;

  // Accent & Secondary
  static const Color accentMint = Color(0xFF34D399);
  static const Color warningRed = Color(0xFFEF4444);
  static const Color successGreen = Color(0xFF10B981);
  static const Color infoBlue = Color(0xFF3B82F6);
  static const Color orangeTag = Color(0xFFF97316);

  // Status colors (semantic naming)
  static const Color statusSuccess = successGreen;
  static const Color statusError = warningRed;
  static const Color statusWarning = orangeTag;
  static const Color statusInfo = infoBlue;

  // Light Mode Colors
  static const Color scaffoldBackground = Color(0xFFF2F9F5);
  static const Color cardBackground = Color(0xFFFFFFFF);
  static const Color borderLight = Color(0xFFE5E7EB);
  static const Color inputBackground = Color(0xFFF3F4F6);

  // Neutral aliases
  static const Color neutralScaffold = scaffoldBackground;
  static const Color neutralCard = cardBackground;
  static const Color neutralBorder = borderLight;
  static const Color neutralInput = inputBackground;

  // Text Colors
  static const Color textPrimary = Color(0xFF1F2937);
  static const Color textSecondary = Color(0xFF6B7280);
  static const Color textMuted = Color(0xFF9CA3AF);

  // Dark Mode Colors
  static const Color darkScaffoldBackground = Color(0xFF121212);
  static const Color darkCardBackground = Color(0xFF1E1E1E);
  static const Color darkBorder = Color(0xFF374151);
  static const Color darkInputBackground = Color(0xFF2A2A2A);
  static const Color darkTextPrimary = Color(0xFFF3F4F6);
  static const Color darkTextSecondary = Color(0xFF9CA3AF);
}
