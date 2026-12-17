import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/qada_prayer_tracker.dart';
import '../theme/app_theme.dart';

class QadaPrayerScreen extends StatefulWidget {
  const QadaPrayerScreen({super.key});
  @override
  State<QadaPrayerScreen> createState() => _QadaPrayerScreenState();
}

class _QadaPrayerScreenState extends State<QadaPrayerScreen> {
  QadaPrayerTracker? _tracker;
  QadaSnapshot _snapshot = QadaSnapshot.empty();
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    final preferences = await SharedPreferences.getInstance();
    final tracker = QadaPrayerTracker(preferences);
    if (!mounted) return;
    setState(() { _tracker = tracker; _snapshot = tracker.load(); _loading = false; });
  }

  Future<void> _run(Future<QadaSnapshot> Function() action) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final snapshot = await action();
      if (mounted) setState(() => _snapshot = snapshot);
    } catch (error) {
      if (!mounted) return;
      final message = error is StateError ? 'لا توجد صلاة متبقية من هذا الفرض.' : 'تعذّر حفظ التغيير. حاول مرة أخرى.';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _editRemaining(QadaPrayer prayer) async {
    final current = _snapshot.prayers[prayer]!;
    final controller = TextEditingController(text: current.remaining.toString());
    final formKey = GlobalKey<FormState>();
    final value = await showDialog<int>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.surfaceDark,
        title: Text('رصيد صلاة ${prayer.arabicName} المتبقي'),
        content: Form(
          key: formKey,
          child: TextFormField(
            controller: controller,
            autofocus: true,
            keyboardType: TextInputType.number,
            textDirection: TextDirection.ltr,
            decoration: const InputDecoration(
              labelText: 'عدد الصلوات التي لم تقضها بعد',
              helperText: 'أدخل كل ما فاتك منذ بدء وجوب الصلاة ولم تقضه بعد، وليس ما فاتك اليوم فقط.',
            ),
            validator: (text) {
              final count = int.tryParse(text?.trim() ?? '');
              if (count == null || count < 0 || count > 1000000 - current.completed) {
                return 'أدخل عدداً من 0 إلى ${1000000 - current.completed}';
              }
              return null;
            },
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('إلغاء')),
          FilledButton(
            onPressed: () {
              if (formKey.currentState!.validate()) {
                Navigator.pop(dialogContext, int.parse(controller.text.trim()));
              }
            },
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (value == null || _tracker == null) return;
    await _run(() => _tracker!.setRemaining(prayer, value));
  }

  @override
  Widget build(BuildContext context) {
    final percent = (_snapshot.fraction * 100).round();
    return Scaffold(
      backgroundColor: AppColors.ink,
      appBar: AppBar(title: const Text('قضاء الصلوات')),
      body: _loading
        ? const Center(child: CircularProgressIndicator(color: AppColors.gold))
        : ListView(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
            children: [
              _summaryCard(percent),
              const SizedBox(height: 18),
              Text('رصيد القضاء المتبقي منذ بدء وجوب الصلاة', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 6),
              const Text('سجّل هنا جميع الصلوات التي فاتتك عبر السنوات ولم تقضها بعد، لا صلوات اليوم وحده. أدخل الرصيد المتبقي لكل فرض بعد طرح ما سبق أن قضيته قبل استخدام أقم. ويحسب التطبيق ما تسجله من قضاء بعد ذلك.', style: TextStyle(color: AppColors.textMuted, fontSize: 12, height: 1.6)),
              const SizedBox(height: 10),
              for (final prayer in QadaPrayer.values) ...[
                _prayerCard(prayer),
                const SizedBox(height: 10),
              ],
              if (_snapshot.events.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text('آخر ما سجلته', style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 8),
                ..._snapshot.events.take(8).map(_eventTile),
              ],
              const SizedBox(height: 12),
              const Text(
                'تُحفظ بيانات المتابعة على هذا الجهاز فقط. هذه الأداة لتنظيم السجل الشخصي، وليست فتوى في أحكام القضاء.',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.textMuted, fontSize: 11, height: 1.7),
              ),
            ],
          ),
    );
  }

  Widget _summaryCard(int percent) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.surfaceElevated, AppColors.surfaceDark],
          begin: Alignment.topRight, end: Alignment.bottomLeft,
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.gold.withOpacity(.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('رحلتك في إتمام القضاء', style: TextStyle(color: AppColors.goldSoft, fontWeight: FontWeight.w700)),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(_snapshot.total == 0 ? 'ابدأ بتسجيل العدد' : '${_snapshot.completed}',
                style: const TextStyle(color: AppColors.ivory, fontSize: 30, fontWeight: FontWeight.w900)),
              const Spacer(),
              Text('$percent%', style: const TextStyle(color: AppColors.gold, fontSize: 24, fontWeight: FontWeight.w800)),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: LinearProgressIndicator(value: _snapshot.fraction, minHeight: 9, backgroundColor: Colors.white12, color: AppColors.gold),
          ),
          const SizedBox(height: 12),
          Row(children: [
            _metric('سجّلت قضاءها داخل أقم', _snapshot.completed),
            const Spacer(),
            _metric('متبقية', _snapshot.remaining),
            const Spacer(),
            _metric('الإجمالي', _snapshot.total),
          ]),
        ],
      ),
    );
  }

  Widget _metric(String label, int value) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text('$value', style: const TextStyle(color: AppColors.ivory, fontSize: 19, fontWeight: FontWeight.w800)),
      Text(label, style: const TextStyle(color: AppColors.textMuted, fontSize: 10.5)),
    ],
  );

  Widget _prayerCard(QadaPrayer prayer) {
    final progress = _snapshot.prayers[prayer]!;
    final canUndo = _snapshot.events.any((event) => event.prayer == prayer);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surfaceDark,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.paperLine),
      ),
      child: Column(children: [
        Row(children: [
          Expanded(child: Text('صلاة ${prayer.arabicName}', style: const TextStyle(color: AppColors.ivory, fontWeight: FontWeight.w800, fontSize: 15))),
          Text('${progress.remaining} متبقية', style: const TextStyle(color: AppColors.gold, fontWeight: FontWeight.w700)),
        ]),
        const SizedBox(height: 8),
        LinearProgressIndicator(value: progress.fraction, minHeight: 5, backgroundColor: Colors.white10, color: AppColors.success),
        const SizedBox(height: 10),
        Row(children: [
          Text('${progress.completed} / ${progress.total}', style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
          const Spacer(),
          IconButton(
            tooltip: 'تراجع عن آخر تسجيل',
            visualDensity: VisualDensity.compact,
            onPressed: !_saving && canUndo ? () => _run(() => _tracker!.undoLast(prayer)) : null,
            icon: const Icon(Icons.undo_rounded, color: AppColors.goldSoft),
          ),
          OutlinedButton(onPressed: !_saving ? () => _editRemaining(prayer) : null, child: const Text('تعديل العدد')),
          const SizedBox(width: 6),
          FilledButton.tonal(
            onPressed: !_saving && progress.remaining > 0 ? () => _run(() => _tracker!.markCompleted(prayer)) : null,
            child: const Text('قضيت صلاة'),
          ),
        ]),
      ]),
    );
  }

  Widget _eventTile(QadaEvent event) {
    final local = event.completedAt.toLocal();
    final date = '${local.year}/${local.month.toString().padLeft(2, '0')}/${local.day.toString().padLeft(2, '0')}';
    final time = '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
    return ListTile(
      dense: true,
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.check_circle_outline, color: AppColors.success),
      title: Text('قضاء صلاة ${event.prayer.arabicName}', style: const TextStyle(color: AppColors.ivory, fontSize: 13)),
      subtitle: Text('$date • $time', style: const TextStyle(color: AppColors.textMuted, fontSize: 11)),
    );
  }
}
