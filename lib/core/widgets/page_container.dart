import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';

/// Standard page container for all module screens
class PageContainer extends StatelessWidget {
  final String title;
  final String? subtitle;
  final List<String>? breadcrumbs;
  final List<Widget>? actions;
  final Widget child;
  final bool isScrollable;

  const PageContainer({
    super.key,
    required this.title,
    this.subtitle,
    this.breadcrumbs,
    this.actions,
    required this.child,
    this.isScrollable = true,
  });

  @override
  Widget build(BuildContext context) {
    final content = Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Breadcrumbs
          if (breadcrumbs != null && breadcrumbs!.isNotEmpty) ...[
            Row(
              children: [
                for (int i = 0; i < breadcrumbs!.length; i++) ...[
                  if (i > 0)
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 6),
                      child: Icon(Icons.chevron_right, size: 14, color: AppColors.textMuted),
                    ),
                  Text(
                    breadcrumbs![i],
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: i == breadcrumbs!.length - 1 ? FontWeight.w600 : FontWeight.w400,
                      color: i == breadcrumbs!.length - 1 ? AppColors.textPrimary : AppColors.textMuted,
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 8),
          ],

          // Title & Action bar
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: AppTextStyles.pageTitle),
                    if (subtitle != null) ...[
                      const SizedBox(height: 2),
                      Text(subtitle!, style: AppTextStyles.caption),
                    ],
                  ],
                ),
              ),
              if (actions != null && actions!.isNotEmpty) ...[
                const SizedBox(width: 16),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: actions!,
                ),
              ],
            ],
          ),
          const SizedBox(height: 16),

          // Main View Content
          if (isScrollable)
            child
          else
            Expanded(child: child),
        ],
      ),
    );

    return isScrollable ? SingleChildScrollView(child: content) : content;
  }
}
