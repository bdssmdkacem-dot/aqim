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

  Future<void> _editTotal(QadaPrayer prayer) async {
    final current = _snapshot.prayers[prayer]!;
    final value = await showDialog<int>(
      context: context,
      builder: (_) => _QadaTotalDialog(
        prayer: prayer,
        currentTotal: current.total,
        completed: current.completed,
      ),
    );
    if (!mounted || value == null || _tracker == null) return;
    await _run(() => _tracker!.setTotal(prayer, value));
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
              Text('رصيد القضاء حسب الفرض', style: Theme.of(context).textTheme.titleLarge),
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
              Expanded(
                child: Text(
                  _snapshot.total == 0 ? 'ابدأ بتسجيل العدد' : '${_snapshot.completed}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.ivory,
                    fontSize: 30,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '$percent%',
                style: const TextStyle(
                  color: AppColors.gold,
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: LinearProgressIndicator(value: _snapshot.fraction, minHeight: 9, backgroundColor: Colors.white12, color: AppColors.gold),
          ),
          const SizedBox(height: 12),
          Row(children: [
            _metric('تم قضاؤها', _snapshot.completed),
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
        Row(
          children: [
            Expanded(
              child: Text(
                '${progress.completed} / ${progress.total}',
                style: const TextStyle(
                  color: AppColors.textMuted,
                  fontSize: 12,
                ),
              ),
            ),
            IconButton(
              tooltip: 'تراجع عن آخر تسجيل',
              visualDensity: VisualDensity.compact,
              onPressed: !_saving && canUndo
                  ? () => _run(() => _tracker!.undoLast(prayer))
                  : null,
              icon: const Icon(Icons.undo_rounded, color: AppColors.goldSoft),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: !_saving ? () => _editTotal(prayer) : null,
                child: const Text('تعديل العدد'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: FilledButton.tonal(
                onPressed: !_saving && progress.remaining > 0
                    ? () => _run(() => _tracker!.markCompleted(prayer))
                    : null,
                child: const Text('قضيت صلاة'),
              ),
            ),
          ],
        ),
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
class _QadaTotalDialog extends StatefulWidget {
  const _QadaTotalDialog({
    required this.prayer,
    required this.currentTotal,
    required this.completed,
  });

  final QadaPrayer prayer;
  final int currentTotal;
  final int completed;

  @override
  State<_QadaTotalDialog> createState() => _QadaTotalDialogState();
}

class _QadaTotalDialogState extends State<_QadaTotalDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(
      text: widget.currentTotal.toString(),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    final total = int.parse(_controller.text.trim());
    Navigator.of(context).pop(total);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.surfaceDark,
      title: Text('عدد صلوات ${widget.prayer.arabicName} الفائتة'),
      content: Form(
        key: _formKey,
        child: TextFormField(
          controller: _controller,
          autofocus: true,
          keyboardType: TextInputType.number,
          textDirection: TextDirection.ltr,
          decoration: const InputDecoration(
            labelText: 'إجمالي الصلوات الفائتة',
            helperText: 'أدخل العدد الإجمالي، بما فيه ما قضيته سابقاً.',
          ),
          validator: (text) {
            final count = int.tryParse(text?.trim() ?? '');
            if (count == null ||
                count < widget.completed ||
                count > 1000000) {
              return 'أدخل عدداً من ${widget.completed} إلى 1000000';
            }
            return null;
          },
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('إلغاء'),
        ),
        FilledButton(
          onPressed: _save,
          child: const Text('حفظ'),
        ),
      ],
    );
  }
}

