import 'package:flutter/material.dart';
import 'app_colors.dart';

/// Professional, high-density desktop typography system
class AppTextStyles {
  static const TextStyle pageTitle = TextStyle(
    fontSize: 18,
    fontWeight: FontWeight.w700,
    color: AppColors.textPrimary,
    letterSpacing: -0.2,
  );

  static const TextStyle sectionHeader = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w700,
    letterSpacing: 0.8,
    color: AppColors.textSecondary,
  );

  static const TextStyle tableHeader = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w700,
    letterSpacing: 0.5,
    color: AppColors.textSecondary,
  );

  static const TextStyle body = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w400,
    color: AppColors.textPrimary,
  );

  static const TextStyle bodyMedium = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w500,
    color: AppColors.textPrimary,
  );

  static const TextStyle caption = TextStyle(
    fontSize: 11,
    color: AppColors.textMuted,
  );

  static const TextStyle kpiValue = TextStyle(
    fontSize: 18,
    fontWeight: FontWeight.w700,
    color: AppColors.textPrimary,
    letterSpacing: -0.3,
  );

  static const TextStyle currencyDebit = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w600,
    color: AppColors.debit,
  );

  static const TextStyle currencyCredit = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w600,
    color: AppColors.credit,
  );

  static const TextStyle shortcutHint = TextStyle(
    fontSize: 10,
    fontWeight: FontWeight.w700,
    color: AppColors.accent,
  );
}
