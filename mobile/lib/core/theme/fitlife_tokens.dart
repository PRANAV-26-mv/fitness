import 'package:flutter/material.dart';

/// 8-point spacing and visual design tokens for FitLife AI.
abstract final class FitTokens {
  // Spacing (8-point scale with 4pt micro-step)
  static const double s4 = 4;
  static const double s8 = 8;
  static const double s12 = 12;
  static const double s16 = 16;
  static const double s20 = 20;
  static const double s24 = 24;
  static const double s32 = 32;
  static const double s40 = 40;
  static const double s48 = 48;

  // Radii
  static const double r12 = 12;
  static const double r16 = 16;
  static const double r20 = 20;
  static const double r24 = 24;
  static const double rPill = 999;

  // Dark palette (Deep Charcoal + Dark Graphite + Electric Lime + Soft Violet)
  static const Color darkBg = Color(0xFF0D0F14);
  static const Color darkSurface = Color(0xFF171A21);
  static const Color darkSurfaceElevated = Color(0xFF1F232D);
  static const Color darkBorder = Color(0xFF2B313E);
  static const Color textPrimaryDark = Color(0xFFF6F7FB);
  static const Color textSecondaryDark = Color(0xFF9AA3B5);

  // Light palette
  static const Color lightBg = Color(0xFFF4F6FA);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightSurfaceElevated = Color(0xFFEDF0F7);
  static const Color lightBorder = Color(0xFFE0E5F0);
  static const Color textPrimaryLight = Color(0xFF10131A);
  static const Color textSecondaryLight = Color(0xFF5D6678);

  // Brand Accents
  static const Color electricLime = Color(0xFFC8FF2E);
  static const Color electricLimeAccessible = Color(0xFF7CB800);
  static const Color softViolet = Color(0xFF8B6DFF);
  static const Color softVioletLight = Color(0xFF6A48F5);

  // Semantic accents (used cleanly, never neon-saturated overload)
  static const Color hydrationCyan = Color(0xFF38BDF8);
  static const Color recoveryAmber = Color(0xFFFBBF24);
  static const Color coralAlert = Color(0xFFFB7185);
  static const Color emeraldSuccess = Color(0xFF34D399);
}
