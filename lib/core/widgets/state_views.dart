import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';

/// حالة عامة تُستخدم لعرض رسالة مع أيقونة وزر اختياري.
class StateView extends StatelessWidget {
  const StateView({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String? message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 64, color: AppColors.grey),
            const SizedBox(height: 16),
            Text(
              title,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
              textAlign: TextAlign.center,
            ),
            if (message != null) ...[
              const SizedBox(height: 8),
              Text(
                message!,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: AppColors.grey,
                ),
                textAlign: TextAlign.center,
              ),
            ],
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 24),
              FilledButton(onPressed: onAction, child: Text(actionLabel!)),
            ],
          ],
        ),
      ),
    );
  }
}

/// حالة التحميل.
class LoadingView extends StatelessWidget {
  const LoadingView({super.key});

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: CircularProgressIndicator(color: AppColors.black),
    );
  }
}

/// حالة عدم الاتصال.
class OfflineView extends StatelessWidget {
  const OfflineView({super.key, this.onRetry});

  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return StateView(
      icon: Icons.wifi_off_rounded,
      title: 'لا يوجد اتصال بالإنترنت',
      message: 'تحقق من الشبكة ثم أعد المحاولة.',
      actionLabel: 'إعادة المحاولة',
      onAction: onRetry,
    );
  }
}

/// حالة فشل التحميل.
class LoadFailedView extends StatelessWidget {
  const LoadFailedView({super.key, this.onRetry});

  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return StateView(
      icon: Icons.error_outline_rounded,
      title: 'تعذر تحميل البيانات',
      message: 'حدث خطأ أثناء التحميل.',
      actionLabel: 'إعادة المحاولة',
      onAction: onRetry,
    );
  }
}

/// حالة عدم وجود بيانات بعد.
class EmptyStateView extends StatelessWidget {
  const EmptyStateView({super.key, this.title = 'لا توجد بيانات بعد', this.message});

  final String title;
  final String? message;

  @override
  Widget build(BuildContext context) {
    return StateView(
      icon: Icons.inbox_outlined,
      title: title,
      message: message,
    );
  }
}
