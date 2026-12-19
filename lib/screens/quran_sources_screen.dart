import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../theme/app_theme.dart';

class QuranSourcesScreen extends StatelessWidget {
  const QuranSourcesScreen({super.key});

  Future<void> _open(BuildContext context, String value) async {
    try {
      final uri = Uri.parse(value);
      final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!opened && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تعذر فتح رابط المصدر الآن.')),
        );
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تعذر فتح رابط المصدر الآن.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.ink,
      appBar: AppBar(title: const Text('مصادر القرآن والتوثيق')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
          children: [
            const Text(
              'نحرص في أقم على توضيح مصادر النصوص والمواد القرآنية، '
              'والحفاظ على النص القرآني دون إعادة صياغة أو تغيير.',
              textAlign: TextAlign.right,
              style: TextStyle(
                color: AppColors.ivory,
                height: 1.8,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 18),
            _SourceCard(
              title: 'Tanzil Project — نص حفص العثماني',
              detail: 'نص حفص العثماني، الإصدار 1.1. © 2007–2021 Tanzil Project، '
                  'برخصة CC BY 3.0. يُحفظ النص كما هو دون تغيير، '
                  'ويمكنك زيارة المصدر لمتابعة التحديثات.',
              url: 'https://tanzil.net',
              onOpen: () => _open(context, 'https://tanzil.net'),
            ),
            _SourceCard(
              title: 'Quranpedia — نص رواية ورش',
              detail: 'بيانات مصحف ورش، الإصدار المعتمد في هذا البناء '
                  '2026-12-19.',
              url: 'https://quranpedia.net/dumps',
              onOpen: () => _open(context, 'https://quranpedia.net/dumps'),
            ),
            _SourceCard(
              title: 'Quran.ws — صفحات المصحف ومواضع الآيات',
              detail: 'صفحات SVG وبيانات مواضع الآيات لروايتي حفص وورش. '
                  'العمل الفني الأصلي من مجمع الملك فهد لطباعة المصحف الشريف.',
              url: 'https://quran.ws/docs/reference/quran-svg/',
              onOpen: () => _open(
                context,
                'https://quran.ws/docs/reference/quran-svg/',
              ),
            ),
            _SourceCard(
              title: 'مجمع الملك فهد لطباعة المصحف الشريف',
              detail: 'الجهة الناشرة للأصل الرقمي لصفحات المصحف المستخدمة.',
              url: 'https://qurancomplex.gov.sa/',
              onOpen: () => _open(context, 'https://qurancomplex.gov.sa/'),
            ),
            const SizedBox(height: 12),
            const Text(
              'إذا لاحظت اختلافًا في نص أو موضع آية، يرجى إبلاغنا مع '
              'تحديد الرواية والصفحة والسورة والآية حتى نتمكن من التحقق.',
              textAlign: TextAlign.right,
              style: TextStyle(
                color: AppColors.textMuted,
                height: 1.8,
                fontSize: 11,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SourceCard extends StatelessWidget {
  const _SourceCard({
    required this.title,
    required this.detail,
    required this.url,
    required this.onOpen,
  });

  final String title;
  final String detail;
  final String url;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: AppColors.surfaceDark,
        border: Border.all(color: AppColors.paperLine),
        borderRadius: BorderRadius.circular(16),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
        title: Text(
          title,
          textAlign: TextAlign.right,
          style: const TextStyle(
            color: AppColors.ivory,
            fontWeight: FontWeight.w800,
            fontSize: 13,
          ),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 7),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                detail,
                textAlign: TextAlign.right,
                style: const TextStyle(
                  color: AppColors.textMuted,
                  height: 1.7,
                  fontSize: 11,
                ),
              ),
              const SizedBox(height: 7),
              Text(
                url,
                textAlign: TextAlign.right,
                style: const TextStyle(
                  color: AppColors.gold,
                  fontSize: 10,
                ),
              ),
            ],
          ),
        ),
        trailing: const Icon(
          Icons.open_in_new_rounded,
          color: AppColors.gold,
          size: 18,
        ),
        onTap: onOpen,
      ),
    );
  }
}
