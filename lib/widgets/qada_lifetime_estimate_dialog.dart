import 'package:flutter/material.dart';

import '../services/qada_lifetime_estimate.dart';
import '../theme/app_theme.dart';

Future<QadaLifetimeEstimate?> showQadaLifetimeEstimateDialog(
  BuildContext context, {
  DateTime? now,
  DateTime? initialStartDate,
  int initialExcludedDays = 0,
}) async {
  final today = now ?? DateTime.now();
  DateTime? startDate = initialStartDate;
  final excludedController = TextEditingController(text: initialExcludedDays.toString());
  final formKey = GlobalKey<FormState>();

  try {
    return await showDialog<QadaLifetimeEstimate>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: AppColors.surfaceDark,
          title: const Text('تقدير رصيد القضاء مدى الحياة'),
          content: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'اختر بنفسك التاريخ الذي تعتبره بداية وجوب الصلاة عليك. سيحسب أقم الحد الأعلى النظري: صلاة واحدة من كل فرض عن كل يوم محتسب، بعد طرح الأيام المستثناة. يفترض هذا الحد أنك لم تؤدِّ أي فرض في تلك الأيام؛ لذلك عدّل رصيد كل فرض لاحقاً بحسب ما تتذكره من صلوات أديتها. هذا تقدير تنظيمي وليس فتوى.',
                    style: TextStyle(color: AppColors.textMuted, height: 1.6, fontSize: 12),
                  ),
                  const SizedBox(height: 14),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final selected = await showDatePicker(
                        context: context,
                        initialDate: startDate ?? DateTime(today.year, today.month, today.day),
                        firstDate: DateTime(1900),
                        lastDate: DateTime(today.year, today.month, today.day),
                        helpText: 'اختر بداية وجوب الصلاة',
                      );
                      if (selected != null) {
                        setDialogState(() => startDate = selected);
                      }
                    },
                    icon: const Icon(Icons.calendar_month_rounded),
                    label: Text(startDate == null
                        ? 'اختيار تاريخ بداية وجوب الصلاة'
                        : '${startDate!.year}/${startDate!.month.toString().padLeft(2, '0')}/${startDate!.day.toString().padLeft(2, '0')}'),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: excludedController,
                    keyboardType: TextInputType.number,
                    textDirection: TextDirection.ltr,
                    decoration: const InputDecoration(
                      labelText: 'عدد الأيام التي لم تكن الصلاة واجبة فيها (اختياري)',
                      helperText: 'أدخل العدد الإجمالي للأيام فقط؛ اتركه 0 إن لم ينطبق.',
                    ),
                    validator: (value) {
                      final count = int.tryParse(value?.trim() ?? '');
                      if (count == null || count < 0) return 'أدخل عدداً صحيحاً غير سالب';
                      if (startDate != null) {
                        final days = DateTime.utc(today.year, today.month, today.day)
                            .difference(DateTime.utc(startDate!.year, startDate!.month, startDate!.day))
                            .inDays + 1;
                        if (count > days) return 'لا يمكن أن يتجاوز العدد $days يوماً';
                      }
                      return null;
                    },
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              onPressed: () {
                if (startDate == null) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('اختر تاريخ بداية وجوب الصلاة أولاً.')),
                  );
                  return;
                }
                if (!formKey.currentState!.validate()) return;
                final excluded = int.parse(excludedController.text.trim());
                Navigator.of(dialogContext).pop(QadaLifetimeEstimate(
                  startDate: startDate!,
                  endDate: today,
                  excludedDays: excluded,
                ));
              },
              child: const Text('حساب تقديري'),
            ),
          ],
        ),
      ),
    );
  } finally {
    excludedController.dispose();
  }
}
