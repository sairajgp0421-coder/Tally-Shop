import 'package:flutter/material.dart';

/// Professional, high-contrast accounting color system
/// Designed for high readability, minimal eye fatigue, and clear ledger distinction.
class AppColors {
  // Brand & Shell Colors
  static const Color primaryDark = Color(0xFF0F172A); // Slate 900
  static const Color primaryHeader = Color(0xFF1E293B); // Slate 800
  static const Color sidebarBg = Color(0xFF1E293B);
  static const Color sidebarSelected = Color(0xFF334155);
  static const Color primary = Color(0xFF0284C7); // Primary Business Brand Blue
  static const Color accent = Color(0xFF0284C7); // Clean Business Sky Blue
  static const Color accentHover = Color(0xFF0369A1);

  // Surface & Card Colors
  static const Color backgroundLight = Color(0xFFF8FAFC);
  static const Color surfaceLight = Color(0xFFFFFFFF);
  static const Color borderLight = Color(0xFFE2E8F0);

  // Dark Mode Surface
  static const Color backgroundDark = Color(0xFF0B0F19);
  static const Color surfaceDark = Color(0xFF131C2E);
  static const Color borderDark = Color(0xFF233044);

  // Accounting Financial Semantic Colors
  // Standard Double-Entry representation:
  // Credit: Income / Cash In -> Emerald Green
  // Debit: Expense / Outflow / Receivable -> Crimson Red
  static const Color debit = Color(0xFFDC2626); // Crimson Red
  static const Color debitLight = Color(0xFFFEF2F2);
  static const Color credit = Color(0xFF16A34A); // Emerald Green
  static const Color creditLight = Color(0xFFF0FDF4);
  static const Color balanceNeutral = Color(0xFF475569);

  // Status & Warning Colors
  static const Color error = Color(0xFFDC2626);
  static const Color success = Color(0xFF16A34A);
  static const Color warning = Color(0xFFD97706);
  static const Color warningLight = Color(0xFFFFFBEB);
  static const Color info = Color(0xFF2563EB);
  static const Color infoLight = Color(0xFFEFF6FF);

  // Text Colors
  static const Color textPrimary = Color(0xFF0F172A);
  static const Color textSecondary = Color(0xFF64748B);
  static const Color textMuted = Color(0xFF94A3B8);
  static const Color textOnDark = Color(0xFFF8FAFC);
  static const Color textMutedDark = Color(0xFF94A3B8);
}
