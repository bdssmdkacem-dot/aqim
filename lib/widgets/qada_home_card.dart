import 'package:flutter/material.dart';

import '../screens/qada_prayer_screen.dart';
import '../theme/app_theme.dart';

/// A persistent home entry point for the user's lifetime outstanding qada
/// balance. The balance itself remains private and is stored locally.
class QadaHomeCard extends StatelessWidget {
  const QadaHomeCard({super.key});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surfaceDark,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const QadaPrayerScreen()),
        ),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.gold.withOpacity(.32)),
          ),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: AppColors.gold.withOpacity(.13),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.checklist_rounded,
                  color: AppColors.gold,
                  size: 23,
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'قضاء الصلوات مدى الحياة',
                      style: TextStyle(
                        color: AppColors.ivory,
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'سجّل المتبقي من كل فرض منذ وجوبه، وتابع ما تقضيه بخطة مرنة.',
                      style: TextStyle(
                        color: AppColors.inkSoft,
                        fontSize: 11,
                        height: 1.55,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              const Icon(
                Icons.arrow_forward_ios_rounded,
                color: AppColors.gold,
                size: 15,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
