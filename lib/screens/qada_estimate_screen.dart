import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/qada_estimator.dart';
import '../services/qada_prayer_tracker.dart';
import '../theme/app_theme.dart';

/// Guided, review-before-apply estimate flow. No estimate is applied silently.
class QadaEstimateScreen extends StatefulWidget {
  const QadaEstimateScreen({super.key});

  @override
  State<QadaEstimateScreen> createState() => _QadaEstimateScreenState();
}

class _QadaEstimateScreenState extends State<QadaEstimateScreen> {
  SharedPreferences? _preferences;
  DateTime? _pubertyDate;
  DateTime? _obligationDate;
  bool _useObligationDate = false;
  final List<QadaEstimatePeriod> _periods = [];
  final Map<QadaPrayer, int> _previouslyCompleted = {
    for (final prayer in QadaPrayer.values) prayer: 0,
  };
  Map<QadaPrayer, int>? _preview;
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final preferences = await SharedPreferences.getInstance();
    final profile = QadaEstimateProfile.load(preferences);
    if (!mounted) return;
    setState(() {
      _preferences = preferences;
      _pubertyDate = profile?.pubertyDate;
      _obligationDate = profile?.obligationDate;
      _useObligationDate = profile?.obligationDate != null;
      _periods.addAll(profile?.periods ?? const []);
      for (final prayer in QadaPrayer.values) {
        _previouslyCompleted[prayer] = profile?.previouslyCompleted[prayer] ?? 0;
      }
      _loading = false;
    });
  }

  DateTime _day(DateTime value) => DateTime(value.year, value.month, value.day);

  Future<DateTime?> _pickDate(DateTime? initial, {DateTime? first}) async {
    final now = _day(DateTime.now());
    return showDatePicker(
      context: context,
      initialDate: initial ?? first ?? DateTime(now.year - 18, now.month, now.day),
      firstDate: DateTime(1900),
      lastDate: now,
      helpText: 'اختر التاريخ',
    );
  }

  String _dateLabel(DateTime? date) {
    if (date == null) return 'لم يحدد بعد';
    return '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/${date.year}';
  }

  Future<void> _addPeriod() async {
    final latestEnd = _periods.isEmpty
        ? null
        : _periods.map((period) => _day(period.end)).reduce(
            (a, b) => a.isAfter(b) ? a : b,
          );
    final start = latestEnd == null
        ? (_useObligationDate ? _obligationDate : _pubertyDate)
        : latestEnd.add(const Duration(days: 1));
    if (start == null) {
      _message('حدد تاريخ البلوغ أولاً.');
      return;
    }
    if (_day(start).isAfter(_day(DateTime.now()))) {
      _message('عدّل نهاية الفترة السابقة قبل إضافة فترة جديدة.');
      return;
    }
    final period = await showDialog<QadaEstimatePeriod>(
      context: context,
      builder: (_) => _QadaEstimatePeriodDialog(
        initialStart: start,
        initialEnd: DateTime.now(),
      ),
    );
    if (period == null || !mounted) return;
    setState(() {
      _periods.add(period);
      _preview = null;
    });
  }

  Future<void> _editPeriod(int index) async {
    final current = _periods[index];
    final period = await showDialog<QadaEstimatePeriod>(
      context: context,
      builder: (_) => _QadaEstimatePeriodDialog(
        initialStart: current.start,
        initialEnd: current.end,
        initialRates: current.missedPerWeek,
        initialExemptDays: current.exemptDays,
      ),
    );
    if (period == null || !mounted) return;
    setState(() {
      _periods[index] = period;
      _preview = null;
    });
  }

  void _message(String value) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(value)));
  }

  bool _validateCoverage(DateTime start, DateTime end) {
    if (_periods.isEmpty) return false;
    final sorted = [..._periods]..sort((a, b) => a.start.compareTo(b.start));
    if (_day(sorted.first.start) != start ||
        _day(sorted.last.end) != end) return false;
    for (var i = 1; i < sorted.length; i++) {
      if (_day(sorted[i].start) !=
          _day(sorted[i - 1].end.add(const Duration(days: 1)))) {
        return false;
      }
    }
    return true;
  }

  Future<void> _calculate() async {
    final puberty = _pubertyDate;
    if (puberty == null) {
      _message('أدخل تاريخ البلوغ للمتابعة.');
      return;
    }
    if (_useObligationDate && _obligationDate == null) {
      _message('حدد تاريخ بداية وجوب الصلاة البديل أو أوقف هذا الخيار.');
      return;
    }
    final start = _day(_useObligationDate ? _obligationDate! : puberty);
    final end = _day(DateTime.now());
    if (start.isAfter(end)) {
      _message('تاريخ بداية الوجوب لا يمكن أن يكون في المستقبل.');
      return;
    }
    if (!_validateCoverage(start, end)) {
      _message('أضف فترات متتابعة تغطي المدة كاملة من بداية الوجوب إلى اليوم. اجعل معدل الفوات صفراً في فترات الانتظام.');
      return;
    }
    try {
      final profile = QadaEstimateProfile(
        pubertyDate: puberty,
        obligationDate: _useObligationDate ? _obligationDate : null,
        periods: List.unmodifiable(_periods),
        previouslyCompleted: Map.unmodifiable(_previouslyCompleted),
      );
      final estimate = profile.calculate(through: end);
      await profile.save(_preferences!);
      if (!mounted) return;
      setState(() => _preview = estimate);
    } catch (_) {
      _message('تعذّر حساب التقدير. راجع تواريخ الفترات وتأكد من عدم تداخلها.');
    }
  }

  Future<void> _editEstimate(QadaPrayer prayer) async {
    final current = _preview?[prayer];
    if (current == null) return;
    final controller = TextEditingController(text: '$current');
    final value = await showDialog<int>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.surfaceDark,
        title: Text('مراجعة رصيد صلاة ${prayer.arabicName}'),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'عدد الصلوات الفائتة المقدّر',
            helperText: 'يمكنك تصحيح التقدير قبل اعتماده.',
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
          FilledButton(
            onPressed: () {
              final count = int.tryParse(controller.text.trim());
              if (count == null || count < (_previouslyCompleted[prayer] ?? 0) || count > 1000000) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('لا يمكن أن يكون التقدير أقل مما سبق قضاؤه.')),
                );
                return;
              }
              Navigator.pop(context, count);
            },
            child: const Text('حفظ التعديل'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (value != null && mounted) {
      setState(() => _preview = {...?_preview, prayer: value});
    }
  }

  Future<void> _editPreviouslyCompleted(QadaPrayer prayer) async {
    final estimated = _preview?[prayer];
    if (estimated == null) return;
    final controller = TextEditingController(
      text: '${_previouslyCompleted[prayer] ?? 0}',
    );
    final value = await showDialog<int>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.surfaceDark,
        title: Text('ما سبق قضاؤه من صلاة ${prayer.arabicName}'),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            labelText: 'عدد الصلوات التي قضيتها قبل استخدام أقم',
            helperText: 'من 0 إلى $estimated صلاة.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () {
              final count = int.tryParse(controller.text.trim());
              if (count == null || count < 0 || count > estimated) {
                ScaffoldMessenger.of(dialogContext).showSnackBar(
                  SnackBar(content: Text('أدخل عدداً من 0 إلى $estimated.')),
                );
                return;
              }
              Navigator.pop(dialogContext, count);
            },
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (value == null || !mounted) return;
    setState(() => _previouslyCompleted[prayer] = value);
    final puberty = _pubertyDate;
    if (puberty != null && _preferences != null) {
      await QadaEstimateProfile(
        pubertyDate: puberty,
        obligationDate: _useObligationDate ? _obligationDate : null,
        periods: List.unmodifiable(_periods),
        previouslyCompleted: Map.unmodifiable(_previouslyCompleted),
      ).save(_preferences!);
    }
  }

  Future<void> _applyEstimate() async {
    final estimate = _preview;
    if (estimate == null || _preferences == null || _saving) return;
    for (final prayer in QadaPrayer.values) {
      if (estimate[prayer]! < (_previouslyCompleted[prayer] ?? 0)) {
        _message('راجع تقدير صلاة ${prayer.arabicName}؛ لا يمكن أن يكون أقل مما سبق قضاؤه.');
        return;
      }
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.surfaceDark,
        title: const Text('اعتماد الرصيد التقديري؟'),
        content: const Text(
          'سيُضبط المتبقي لكل فرض على الأرقام التي راجعتها. لا تُحذف الصلوات التي سبق تسجيل قضائها، ويمكنك تعديل الرصيد لاحقاً.',
          style: TextStyle(height: 1.6),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('مراجعة لاحقاً')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('اعتماد الرصيد')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _saving = true);
    try {
      final tracker = QadaPrayerTracker(_preferences!);
      final outstanding = <QadaPrayer, int>{
        for (final prayer in QadaPrayer.values)
          prayer: (estimate[prayer]! - (_previouslyCompleted[prayer] ?? 0))
              .clamp(0, 1000000)
              .toInt(),
      };
      await tracker.setRemainingBalances(outstanding);
      if (!mounted) return;
      _message('تم اعتماد الأرصدة. يمكنك متابعة التقدم من صفحة قضاء الصلوات.');
      Navigator.of(context).pop(true);
    } catch (_) {
      if (mounted) _message('تعذّر اعتماد الرصيد كاملاً. لم نغيّر إعدادات أخرى؛ حاول مرة أخرى.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.ink,
      appBar: AppBar(title: const Text('تقدير رصيد القضاء')),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: AppColors.gold))
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _introCard(),
                const SizedBox(height: 14),
                _sectionTitle('1. تاريخ بداية وجوب الصلاة'),
                _dateTile(
                  'تاريخ البلوغ',
                  _dateLabel(_pubertyDate),
                  () async {
                    final value = await _pickDate(_pubertyDate);
                    if (value != null) setState(() {
                      _pubertyDate = value;
                      _preview = null;
                    });
                  },
                ),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  value: _useObligationDate,
                  activeColor: AppColors.gold,
                  title: const Text('أحدد تاريخاً أدق لبداية وجوب الصلاة'),
                  subtitle: const Text('هذا التاريخ يحل محل تاريخ البلوغ في الحساب، ولا يضاف إليه.'),
                  onChanged: (value) => setState(() {
                    _useObligationDate = value;
                    _preview = null;
                  }),
                ),
                if (_useObligationDate)
                  _dateTile(
                    'تاريخ بداية الوجوب المعتمد',
                    _dateLabel(_obligationDate),
                    () async {
                      final value = await _pickDate(_obligationDate ?? _pubertyDate);
                      if (value != null) setState(() {
                        _obligationDate = value;
                        _preview = null;
                      });
                    },
                  ),
                const SizedBox(height: 12),
                _sectionTitle('2. فترات الانتظام والانقطاع'),
                const Text(
                  'قسّم المدة إلى فترات متتابعة لا تتداخل. إذا أردت تقسيم فترة موجودة، عدّل تاريخ نهايتها أولاً ثم أضف الفترة التالية. في كل فترة حدّد متوسط عدد الصلوات التي فاتتك أسبوعياً لكل فرض. في فترات الانتظام اختر صفراً. لا تُحسب الأيام غير المدرجة؛ لذلك يجب تغطية المدة كاملة.',
                  style: TextStyle(color: AppColors.textMuted, height: 1.65, fontSize: 12),
                ),
                const SizedBox(height: 10),
                for (var i = 0; i < _periods.length; i++)
                  Card(
                    color: AppColors.surfaceDark,
                    child: ListTile(
                      title: Text('${_dateLabel(_periods[i].start)} — ${_dateLabel(_periods[i].end)}'),
                      subtitle: Text('أيام إعفاء مستثناة: ${_periods[i].exemptDays} • اضغط للمراجعة'),
                      trailing: IconButton(
                        icon: const Icon(Icons.delete_outline, color: AppColors.ember),
                        onPressed: () => setState(() {
                          _periods.removeAt(i);
                          _preview = null;
                        }),
                      ),
                      onTap: () => _editPeriod(i),
                    ),
                  ),
                OutlinedButton.icon(
                  onPressed: _addPeriod,
                  icon: const Icon(Icons.add),
                  label: const Text('إضافة فترة (عدّل نهاية السابقة أولاً عند تقسيم المدة)'),
                ),
                const SizedBox(height: 8),
                const Text(
                  'يمكن تسجيل أيام الإعفاء الشرعي اختيارياً كعدد أيام داخل كل فترة، دون إدخال سببها أو أي تفاصيل شخصية. راجع كيفية احتسابها وفق الحكم الشرعي الذي تعمل به.',
                  style: TextStyle(color: AppColors.textMuted, fontSize: 11, height: 1.6),
                ),
                const SizedBox(height: 14),
                FilledButton.icon(
                  onPressed: _calculate,
                  icon: const Icon(Icons.calculate_outlined),
                  label: const Text('حساب التقدير ومراجعته'),
                ),
                if (_preview != null) ...[
                  const SizedBox(height: 18),
                  _sectionTitle('3. راجع التقدير قبل اعتماده'),
                  const Text(
                    'راجع إجمالي الفوات لكل فرض، ثم اطرح ما سبق قضاؤه قبل استخدام أقم. سيُعتمد المتبقي فقط، مع الاحتفاظ بما تسجله لاحقاً داخل التطبيق.',
                    style: TextStyle(color: AppColors.textMuted, height: 1.6, fontSize: 12),
                  ),
                  const SizedBox(height: 8),
                  for (final prayer in QadaPrayer.values)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text('صلاة ${prayer.arabicName}'),
                      subtitle: Text(
                        'التقدير: ${_preview![prayer]} • سبق قضاؤها: ${_previouslyCompleted[prayer] ?? 0}',
                        style: const TextStyle(color: AppColors.textMuted, fontSize: 11),
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '${(_preview![prayer]! - (_previouslyCompleted[prayer] ?? 0)).clamp(0, 1000000)} متبقية',
                            style: const TextStyle(color: AppColors.gold, fontWeight: FontWeight.w800),
                          ),
                          IconButton(
                            tooltip: 'تعديل ما سبق قضاؤه',
                            onPressed: () => _editPreviouslyCompleted(prayer),
                            icon: const Icon(Icons.history_rounded, size: 18),
                          ),
                          IconButton(
                            tooltip: 'تعديل التقدير',
                            onPressed: () => _editEstimate(prayer),
                            icon: const Icon(Icons.edit_outlined, size: 18),
                          ),
                        ],
                      ),
                    ),
                  FilledButton(
                    onPressed: _saving ? null : _applyEstimate,
                    child: Text(_saving ? 'جارٍ الحفظ...' : 'اعتماد هذه الأرصدة'),
                  ),
                ],
                const SizedBox(height: 16),
                const Text(
                  'أداة تنظيمية وليست فتوى أو حكماً شرعياً. التقدير لا يُعتمد إلا بعد مراجعتك. بيانات التقدير تحفظ على هذا الجهاز فقط.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.textMuted, fontSize: 11, height: 1.6),
                ),
              ],
            ),
    );
  }

  Widget _introCard() => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.surfaceDark,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.gold.withOpacity(.3)),
        ),
        child: const Text(
          'سنساعدك على بناء تقدير قابل للمراجعة لرصيد الصلوات الفائتة منذ بداية الوجوب، ثم تحويله إلى خطة متابعة. لن يفترض أقم أنك تركت كل الصلوات؛ أنت من يحدد ما فاتك في كل فترة.',
          style: TextStyle(color: AppColors.ivory, height: 1.7),
        ),
      );

  Widget _sectionTitle(String value) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(value, style: const TextStyle(color: AppColors.goldSoft, fontWeight: FontWeight.w800, fontSize: 15)),
      );

  Widget _dateTile(String title, String value, VoidCallback onTap) => Card(
        color: AppColors.surfaceDark,
        child: ListTile(
          title: Text(title),
          subtitle: Text(value),
          trailing: const Icon(Icons.calendar_month_outlined, color: AppColors.gold),
          onTap: onTap,
        ),
      );
}

class _QadaEstimatePeriodDialog extends StatefulWidget {
  const _QadaEstimatePeriodDialog({
    required this.initialStart,
    required this.initialEnd,
    this.initialRates,
    this.initialExemptDays = 0,
  });

  final DateTime initialStart;
  final DateTime initialEnd;
  final Map<QadaPrayer, int>? initialRates;
  final int initialExemptDays;

  @override
  State<_QadaEstimatePeriodDialog> createState() => _QadaEstimatePeriodDialogState();
}

class _QadaEstimatePeriodDialogState extends State<_QadaEstimatePeriodDialog> {
  late DateTime _start;
  late DateTime _end;
  late final Map<QadaPrayer, int> _rates;
  final _exemptController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _start = widget.initialStart;
    _end = widget.initialEnd;
    _exemptController.text = '${widget.initialExemptDays}';
    _rates = {
      for (final p in QadaPrayer.values) p: widget.initialRates?[p] ?? 0,
    };
  }

  @override
  void dispose() {
    _exemptController.dispose();
    super.dispose();
  }

  Future<void> _pick(bool isStart) async {
    final now = DateTime.now();
    final value = await showDatePicker(
      context: context,
      initialDate: isStart ? _start : _end,
      firstDate: DateTime(1900),
      lastDate: DateTime(now.year, now.month, now.day),
    );
    if (value != null) setState(() {
      if (isStart) {
        _start = value;
      } else {
        _end = value;
      }
    });
  }

  void _save() {
    final exempt = int.tryParse(_exemptController.text.trim());
    final days = DateTime(_end.year, _end.month, _end.day)
        .difference(DateTime(_start.year, _start.month, _start.day)).inDays + 1;
    if (_end.isBefore(_start) || exempt == null || exempt < 0 || exempt > days) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('راجع تاريخي البداية والنهاية وعدد أيام الإعفاء.')),
      );
      return;
    }
    Navigator.of(context).pop(QadaEstimatePeriod(
      start: _start,
      end: _end,
      missedPerWeek: Map.unmodifiable(_rates),
      exemptDays: exempt,
    ));
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        backgroundColor: AppColors.surfaceDark,
        title: const Text('تفاصيل الفترة'),
        content: SizedBox(
          width: 420,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('من'),
                  subtitle: Text('${_start.day}/${_start.month}/${_start.year}'),
                  trailing: const Icon(Icons.calendar_today),
                  onTap: () => _pick(true),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('إلى'),
                  subtitle: Text('${_end.day}/${_end.month}/${_end.year}'),
                  trailing: const Icon(Icons.calendar_today),
                  onTap: () => _pick(false),
                ),
                const Divider(),
                const Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Text('كم صلاة فاتتك في الأسبوع تقريباً من كل فرض؟'),
                ),
                for (final prayer in QadaPrayer.values)
                  Row(
                    children: [
                      Expanded(child: Text(prayer.arabicName)),
                      DropdownButton<int>(
                        value: _rates[prayer],
                        items: [
                          for (var i = 0; i <= 7; i++)
                            DropdownMenuItem(value: i, child: Text('$i / 7')),
                        ],
                        onChanged: (value) {
                          if (value != null) setState(() => _rates[prayer] = value);
                        },
                      ),
                    ],
                  ),
                TextField(
                  controller: _exemptController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'أيام إعفاء شرعي داخل هذه الفترة',
                    helperText: 'عدد الأيام فقط، دون ذكر السبب. اتركه صفراً إن لم ينطبق.',
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
          FilledButton(onPressed: _save, child: const Text('حفظ الفترة')),
        ],
      );
}
