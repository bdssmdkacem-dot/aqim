import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/prayer.dart';
import '../state/app_state.dart';
import '../state/app_state_actions.dart';
import '../theme/app_theme.dart';
import 'main_shell.dart';

class ReasonScreen extends StatefulWidget {
  final Prayer prayer;
  const ReasonScreen({super.key, required this.prayer});

  @override
  State<ReasonScreen> createState() => _ReasonScreenState();
}

class _ReasonScreenState extends State<ReasonScreen> {
  String? picked;
  bool _saving = false;

  Future<void> _saveMissed({required bool addToQada}) async {
    final reason = picked;
    if (reason == null || _saving) return;
    setState(() => _saving = true);
    try {
      await context.read<AppState>().markMissed(
        widget.prayer,
        reason,
        addToQada: addToQada,
      );
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const MainShell()),
        (route) => false,
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تعذّر حفظ الصلاة. حاول مرة أخرى.')),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('صلاة ${widget.prayer.arabicName}')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 6, 20, 24),
          children: [
            Text('هل ترغب في تحديد سبب التأخير؟',
                style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 6),
            const Text(
              'اختيار السبب اختياري. يمكنك المتابعة دون مشاركة أي تفاصيل.',
              style: TextStyle(color: AppColors.textMuted, fontSize: 12, height: 1.6),
            ),
            const SizedBox(height: 14),
            ...missedReasons.map((r) {
              final isPicked = picked == r;
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    alignment: Alignment.centerRight,
                    foregroundColor: isPicked ? AppColors.ember : AppColors.ink,
                    side: BorderSide(
                        color:
                            isPicked ? AppColors.ember : AppColors.paperLine),
                    backgroundColor: isPicked
                        ? AppColors.ember.withOpacity(0.06)
                        : Colors.white,
                  ),
                  onPressed: _saving
                      ? null
                      : () => setState(() => picked = r),
                  child:
                      Align(alignment: Alignment.centerRight, child: Text(r)),
                ),
              );
            }),
            if (picked != null) ...[
              const SizedBox(height: 8),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('اقتراح',
                          style: Theme.of(context).textTheme.labelSmall),
                      const SizedBox(height: 8),
                      Text(suggestionForReason(picked!),
                          style: Theme.of(context).textTheme.bodyMedium),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'يمكنك تسجيل الفوات فقط، أو إضافتها إلى رصيد القضاء إذا كانت داخلة في رصيدك. أقم أداة متابعة ولا يصدر حكماً شرعياً.',
                style: TextStyle(
                  color: AppColors.textMuted,
                  fontSize: 11,
                  height: 1.6,
                ),
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: _saving ? null : () => _saveMissed(addToQada: false),
                child: const Text('تسجيل الفوات فقط'),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: _saving ? null : () => _saveMissed(addToQada: true),
                icon: const Icon(Icons.playlist_add_check_rounded),
                label: const Text('إضافتها إلى رصيد القضاء'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
