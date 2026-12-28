import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/notification_service.dart';
import '../services/qada_daily_plan.dart';
import '../services/qada_lifetime_estimate.dart';
import '../services/qada_prayer_tracker.dart';
import '../theme/app_theme.dart';
import '../widgets/qada_lifetime_estimate_dialog.dart';

class QadaPrayerScreen extends StatefulWidget {
  const QadaPrayerScreen({super.key});
  @override
  State<QadaPrayerScreen> createState() => _QadaPrayerScreenState();
}

class _QadaPrayerScreenState extends State<QadaPrayerScreen> {
  QadaPrayerTracker? _tracker;
  SharedPreferences? _preferences;
  QadaDailyPlan _dailyPlan = const QadaDailyPlan();
  QadaSnapshot _snapshot = QadaSnapshot.empty();
  bool _loading = true;
  bool _loadError = false;
  bool _dailyPlanLoadError = false;
  bool _saving = false;
  bool _dailyReminderSyncFailed = false;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final tracker = QadaPrayerTracker(preferences);

      // A corrupt optional plan must not hide otherwise readable prayer balances.
      // Keep the original plan value untouched and disable plan edits until recovery.
      QadaDailyPlan dailyPlan = const QadaDailyPlan();
      var dailyPlanLoadError = false;
      try {
        dailyPlan = QadaDailyPlan.load(preferences);
      } catch (_) {
        dailyPlanLoadError = true;
      }

      // Read legacy or consolidated tracker values immediately. The first write
      // performs migration, so opening this screen never waits on storage rewrites.
      final snapshot = tracker.load();

      if (!mounted) return;
      setState(() {
        _preferences = preferences;
        _tracker = tracker;
        _dailyPlan = dailyPlan;
        _dailyPlanLoadError = dailyPlanLoadError;
        _snapshot = snapshot;
        _loading = false;
        _loadError = false;
      });
      if (!dailyPlanLoadError) {
        await _syncDailyReminder(plan: dailyPlan, snapshot: snapshot);
      }
    } catch (_) {
      // Never replace unreadable user data with an empty balance.
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError = true;
      });
    }
  }

  Future<void> _run(Future<QadaSnapshot> Function() action) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final snapshot = await action();
      if (mounted) setState(() => _snapshot = snapshot);
      await _syncDailyReminder(snapshot: snapshot);
    } catch (error) {
      if (!mounted) return;
      final message = error is StateError ? 'لا توجد صلاة متبقية من هذا الفرض.' : 'تعذّر حفظ التغيير. حاول مرة أخرى.';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _configureDailyPlan() async {
    final target = await showDialog<int>(
      context: context,
      builder: (_) => _QadaDailyPlanDialog(currentTarget: _dailyPlan.targetPerDay),
    );
    if (!mounted || target == null || _preferences == null) return;
    final updated = _dailyPlan.copyWith(targetPerDay: target, enabled: true, paused: false);
    await _persistDailyPlan(updated);
  }

  Future<void> _toggleDailyPlanPause() async {
    if (_preferences == null) return;
    final updated = _dailyPlan.copyWith(paused: !_dailyPlan.paused);
    await _persistDailyPlan(updated);
  }

  Future<void> _persistDailyPlan(QadaDailyPlan updated) async {
    final disableExistingReminder =
        _dailyPlan.reminderEnabled && !updated.reminderEnabled;
    try {
      await updated.save(_preferences!);
      if (mounted) setState(() => _dailyPlan = updated);
      await _syncDailyReminder(
        plan: updated,
        forceCancel: disableExistingReminder,
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تعذّر حفظ الخطة. حاول مرة أخرى.')),
      );
    }
  }

  Future<void> _configureDailyReminder() async {
    final selectedTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: _dailyPlan.reminderHour,
        minute: _dailyPlan.reminderMinute,
      ),
      helpText: 'اختر وقت التذكير اليومي',
    );
    if (!mounted || selectedTime == null || _preferences == null) return;

    final notifications = NotificationService.instance;
    try {
      final enabled = await notifications.areNotificationsEnabled();
      if (!enabled) {
        final granted = await notifications.requestNotificationsPermission();
        if (!granted) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('فعّل إشعارات أقم من إعدادات الهاتف لتلقي تذكير القضاء.'),
              ),
            );
          }
          return;
        }
      }

      final updated = _dailyPlan.copyWith(
        reminderEnabled: true,
        reminderHour: selectedTime.hour,
        reminderMinute: selectedTime.minute,
      );
      await _persistDailyPlan(updated);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تعذّر إعداد التذكير الآن. حاول مرة أخرى.')),
      );
    }
  }

  Future<void> _disableDailyReminder() async {
    if (_preferences == null) return;
    final updated = _dailyPlan.copyWith(reminderEnabled: false);
    await _persistDailyPlan(updated);
  }

  Future<void> _syncDailyReminder({
    QadaDailyPlan? plan,
    QadaSnapshot? snapshot,
    bool forceCancel = false,
  }) async {
    final currentPlan = plan ?? _dailyPlan;
    final currentSnapshot = snapshot ?? _snapshot;
    final notifications = NotificationService.instance;
    try {
      if (currentPlan.enabled &&
          !currentPlan.paused &&
          currentPlan.reminderEnabled &&
          currentSnapshot.remaining > 0) {
        await notifications.scheduleQadaDailyReminder(
          hour: currentPlan.reminderHour,
          minute: currentPlan.reminderMinute,
          skipToday: currentPlan.remainingToday(currentSnapshot) == 0,
        );
      } else if (currentPlan.reminderEnabled || forceCancel) {
        await notifications.cancelQadaDailyReminder();
      }
      if (mounted && _dailyReminderSyncFailed) {
        setState(() => _dailyReminderSyncFailed = false);
      }
    } catch (_) {
      // A reminder is optional and must never block balance edits or qada logging.
      // But never silently claim it is scheduled when Android rejected the request.
      if (mounted && !_dailyReminderSyncFailed) {
        setState(() => _dailyReminderSyncFailed = true);
      }
    }
  }

  Future<void> _estimateLifetimeBalance() async {
    QadaLifetimeEstimate? savedEstimate;
    try {
      savedEstimate = QadaLifetimeEstimate.load(
        _preferences!,
        endDate: DateTime.now(),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('تعذّرت قراءة إعدادات التقدير المحفوظة؛ لم يتم تغيير رصيد القضاء.'),
          ),
        );
      }
      return;
    }
    final estimate = await showQadaLifetimeEstimateDialog(
      context,
      initialStartDate: savedEstimate?.startDate,
      initialExcludedDays: savedEstimate?.excludedDays ?? 0,
    );
    if (!mounted || estimate == null || _tracker == null || _preferences == null) {
      return;
    }

    final balances = estimate.balances;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.surfaceDark,
        title: const Text('تأكيد تحديث أرصدة القضاء'),
        content: Text(
          'الفترة المختارة: ${estimate.elapsedDays} يوماً. '
          'الأيام المستثناة: ${estimate.excludedDays}. '
          'سيصبح الرصيد المبدئي لكل فرض ${estimate.estimatedPerPrayer} صلاة (حد أعلى يفترض عدم أداء أي فرض خلال الأيام المحتسبة). '
          'سيُستبدل الرصيد المتبقي الحالي لكل الفروض الخمسة بهذا التقدير، '
          'مع الاحتفاظ بعدد الصلوات التي سجلت قضاءها وسجل الإنجاز. '
          'يجب مراجعة وتعديل رصيد كل فرض بحسب ما أديته فعلياً خلال تلك الفترة.',
          style: const TextStyle(height: 1.6),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('مراجعة لاحقاً'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('اعتماد التقدير'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;

    setState(() => _saving = true);
    try {
      // Save the user's inputs first. If the balance write fails, no qada
      // balance has been changed and the chosen inputs remain available to retry.
      await estimate.save(_preferences!);
      final snapshot = await _tracker!.setRemainingForAll(balances);
      if (mounted) setState(() => _snapshot = snapshot);
      await _syncDailyReminder(snapshot: snapshot);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('تعذّر تحديث أرصدة القضاء. بقيت إعدادات التقدير محفوظة ويمكن إعادة المحاولة.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _editRemaining(QadaPrayer prayer) async {
    final current = _snapshot.prayers[prayer]!;
    final value = await showDialog<int>(
      context: context,
      builder: (_) => _QadaRemainingDialog(
        prayer: prayer,
        currentRemaining: current.remaining,
        completed: current.completed,
      ),
    );
    if (!mounted || value == null || _tracker == null) return;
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
        : _loadError
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.warning_amber_rounded, color: AppColors.ember, size: 36),
                      const SizedBox(height: 12),
                      const Text(
                        'تعذّرت قراءة بيانات القضاء أو خطته. لم يستبدل أقم رصيدك ببيانات فارغة؛ بيانات التخزين الأصلية ما زالت محفوظة.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppColors.ivory, height: 1.6),
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed: () {
                          setState(() {
                            _loading = true;
                            _loadError = false;
                          });
                          _load();
                        },
                        icon: const Icon(Icons.refresh),
                        label: const Text('إعادة المحاولة'),
                      ),
                    ],
                  ),
                ),
              )
            : ListView(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
            children: [
              _summaryCard(percent),
              const SizedBox(height: 12),
              _dailyPlanCard(),
              const SizedBox(height: 18),
              OutlinedButton.icon(
                onPressed: _saving ? null : _estimateLifetimeBalance,
                icon: const Icon(Icons.calculate_outlined),
                label: const Text('حساب الرصيد من تاريخ بداية وجوب الصلاة'),
              ),
              const SizedBox(height: 8),
              Text('رصيد القضاء المتبقي منذ بدء وجوب الصلاة', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 6),
              const Text('أدخل الرصيد المتراكم قبل بدء استخدام أقم لكل فرض، بعد طرح ما سبق أن قضيته. عند تسجيل صلاة فائتة، يمكنك اختيار إضافتها إلى رصيد القضاء أو تسجيل الفوات فقط. ويخصم أقم ما أضفته عند تسجيل قضائه. يمكنك تعديل الأعداد والتراجع عن التسجيلات.', style: TextStyle(color: AppColors.textMuted, fontSize: 12, height: 1.6)),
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
                'تُخزّن بيانات القضاء محلياً في التطبيق، ولا يرسل سجل القضاء بياناته إلى خوادم أقم أو خدمات الإعلانات. هذه الأداة للتنظيم وليست فتوى.',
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
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: _metric('سجّلت قضاءها داخل أقم', _snapshot.completed)),
              const SizedBox(width: 8),
              Expanded(child: _metric('متبقية', _snapshot.remaining)),
              const SizedBox(width: 8),
              Expanded(child: _metric('الإجمالي', _snapshot.total)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _metric(String label, int value) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text('$value', style: const TextStyle(color: AppColors.ivory, fontSize: 19, fontWeight: FontWeight.w800)),
      Text(label, softWrap: true, maxLines: 2, style: const TextStyle(color: AppColors.textMuted, fontSize: 10.5)),
    ],
  );

  String _estimatedDuration(int days) {
    if (days == 1) return 'يوم واحد';
    if (days == 2) return 'يومان';
    if (days <= 10) return '$days أيام';
    return '$days يوماً';
  }

  Widget _dailyPlanCard() {
    if (_dailyPlanLoadError) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.surfaceDark,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.ember.withOpacity(.5)),
        ),
        child: const Text(
          'تعذّرت قراءة إعدادات خطة القضاء المحفوظة. بقي رصيد الصلوات وسجل الإنجاز متاحين، ولم تُستبدل إعدادات الخطة التالفة. أعد المحاولة بعد تحديث التطبيق أو استعادة بياناته.',
          style: TextStyle(color: AppColors.ember, fontSize: 12, height: 1.6),
        ),
      );
    }
    final completedToday = _dailyPlan.completedToday(_snapshot);
    final remainingToday = _dailyPlan.remainingToday(_snapshot);
    final estimatedDays = _dailyPlan.estimatedDays(_snapshot);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surfaceDark,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.gold.withOpacity(.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.event_available_rounded, color: AppColors.gold),
              const SizedBox(width: 8),
              const Expanded(child: Text('خطة القضاء اليومية', style: TextStyle(color: AppColors.ivory, fontWeight: FontWeight.w800))),
              if (_dailyPlan.enabled)
                Text(_dailyPlan.paused ? 'متوقفة مؤقتاً' : 'نشطة', style: const TextStyle(color: AppColors.goldSoft, fontSize: 11)),
            ],
          ),
          const SizedBox(height: 8),
          if (!_dailyPlan.enabled) ...[
            const Text(
              'اختر وتيرة تناسب يومك. يمكنك تعديلها أو إيقافها متى شئت، ولن يؤثر ذلك في رصيدك أو تقدمك.',
              style: TextStyle(color: AppColors.textMuted, fontSize: 12, height: 1.6),
            ),
            const SizedBox(height: 10),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: OutlinedButton.icon(
                onPressed: _configureDailyPlan,
                icon: const Icon(Icons.tune_rounded),
                label: const Text('إعداد خطة مرنة'),
              ),
            ),
          ] else ...[
            Text('هدفك: ${_dailyPlan.targetPerDay} صلوات قضاء يومياً', style: const TextStyle(color: AppColors.ivory, fontSize: 13, fontWeight: FontWeight.w700)),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(child: _metric('أنجزت اليوم', completedToday)),
                const SizedBox(width: 8),
                Expanded(child: _metric('المتبقي اليوم', remainingToday)),
                const SizedBox(width: 8),
                Expanded(child: _metric('المتبقي من الرصيد', _snapshot.remaining)),
              ],
            ),
            const SizedBox(height: 8),
            if (_snapshot.remaining == 0)
              const Text('أتممت الرصيد المسجل. بارك الله فيك.', style: TextStyle(color: AppColors.success, fontSize: 12))
            else if (_dailyPlan.paused)
              const Text('الخطة متوقفة مؤقتاً. تقدمك محفوظ ويمكنك استئنافها متى أردت.', style: TextStyle(color: AppColors.textMuted, fontSize: 12))
            else ...[
              Text(
                estimatedDays == null
                    ? 'ستظهر المدة التقديرية عند تفعيل الخطة.'
                    : 'المدة التقديرية: ${_estimatedDuration(estimatedDays)} وفق هدفك الحالي.',
                style: const TextStyle(color: AppColors.textMuted, fontSize: 12),
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: LinearProgressIndicator(
                  value: (completedToday / _dailyPlan.targetPerDay).clamp(0, 1).toDouble(),
                  minHeight: 5,
                  backgroundColor: Colors.white10,
                  color: AppColors.gold,
                ),
              ),
            ],
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                TextButton.icon(
                  onPressed: _configureDailyPlan,
                  icon: const Icon(Icons.edit_outlined, size: 17),
                  label: const Text('تعديل الهدف'),
                ),
                TextButton.icon(
                  onPressed: _toggleDailyPlanPause,
                  icon: Icon(_dailyPlan.paused ? Icons.play_arrow_rounded : Icons.pause_rounded, size: 17),
                  label: Text(_dailyPlan.paused ? 'استئناف الخطة' : 'إيقاف مؤقت'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (_snapshot.remaining == 0)
              const Align(
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  'اكتمل رصيد القضاء؛ لا حاجة إلى تذكير يومي.',
                  style: TextStyle(color: AppColors.success, fontSize: 11),
                ),
              )
            else if (!_dailyPlan.reminderEnabled)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: OutlinedButton.icon(
                  onPressed: _configureDailyReminder,
                  icon: const Icon(Icons.notifications_active_outlined),
                  label: const Text('إضافة تذكير يومي اختياري'),
                ),
              )
            else
              Wrap(
                spacing: 6,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    _snapshot.remaining == 0
                        ? 'اكتمل رصيد القضاء؛ التذكير متوقف'
                        : _dailyPlan.paused
                            ? 'التذكير متوقف مع إيقاف الخطة'
                            : _dailyPlan.remainingToday(_snapshot) == 0
                                ? 'أتممت هدف اليوم؛ التذكير التالي غداً'
                                : 'تذكير يومي تقريباً عند ${_dailyPlan.reminderTimeLabel}',
                    style: const TextStyle(
                      color: AppColors.goldSoft,
                      fontSize: 11,
                    ),
                  ),
                  TextButton.icon(
                    onPressed: _configureDailyReminder,
                    icon: const Icon(Icons.edit_outlined, size: 16),
                    label: const Text('تعديل الوقت'),
                  ),
                  TextButton(
                    onPressed: _disableDailyReminder,
                    child: const Text('إيقاف التذكير'),
                  ),
                ],
              ),
            if (_dailyReminderSyncFailed) ...[
              const SizedBox(height: 6),
              const Text(
                'تعذّر تحديث تذكير القضاء على الهاتف. قد لا يعمل التذكير كما هو مضبوط؛ تحقق من أذونات الإشعارات ثم أعد المحاولة.',
                style: TextStyle(
                  color: AppColors.ember,
                  fontSize: 11,
                  height: 1.5,
                ),
              ),
            ],
            const Text(
              'تذكير هادئ مرة يومياً قرب الوقت الذي تختاره؛ قد يتأخر قليلاً حسب وضع توفير الطاقة. دون صوت أو اهتزاز، ويتوقف عند إتمام الرصيد أو إيقاف الخطة.',
              style: TextStyle(color: AppColors.textMuted, fontSize: 10, height: 1.5),
            ),
          ],
        ],
      ),
    );
  }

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
                onPressed: !_saving ? () => _editRemaining(prayer) : null,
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
class _QadaRemainingDialog extends StatefulWidget {
  const _QadaRemainingDialog({
    required this.prayer,
    required this.currentRemaining,
    required this.completed,
  });

  final QadaPrayer prayer;
  final int currentRemaining;
  final int completed;

  @override
  State<_QadaRemainingDialog> createState() => _QadaRemainingDialogState();
}

class _QadaRemainingDialogState extends State<_QadaRemainingDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(
      text: widget.currentRemaining.toString(),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    final remaining = int.parse(_controller.text.trim());
    Navigator.of(context).pop(remaining);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.surfaceDark,
      title: Text('رصيد صلاة ${widget.prayer.arabicName} المتبقي'),
      content: Form(
        key: _formKey,
        child: TextFormField(
          controller: _controller,
          autofocus: true,
          keyboardType: TextInputType.number,
          textDirection: TextDirection.ltr,
          decoration: const InputDecoration(
            labelText: 'عدد الصلوات التي لم تقضها بعد',
            helperText: 'كل ما فاتك منذ بدء وجوب الصلاة ولم تقضه بعد، بعد طرح ما سبق قضاؤه قبل بدء استخدام أقم.',
          ),
          validator: (text) {
            final count = int.tryParse(text?.trim() ?? '');
            if (count == null ||
                count < 0 ||
                count > 1000000 - widget.completed) {
              return 'أدخل عدداً من 0 إلى ${1000000 - widget.completed}';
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

class _QadaDailyPlanDialog extends StatefulWidget {
  const _QadaDailyPlanDialog({required this.currentTarget});
  final int currentTarget;

  @override
  State<_QadaDailyPlanDialog> createState() => _QadaDailyPlanDialogState();
}

class _QadaDailyPlanDialogState extends State<_QadaDailyPlanDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.currentTarget.toString());
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.of(context).pop(int.parse(_controller.text.trim()));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.surfaceDark,
      title: const Text('وتيرتك اليومية'),
      content: Form(
        key: _formKey,
        child: TextFormField(
          controller: _controller,
          autofocus: true,
          keyboardType: TextInputType.number,
          textDirection: TextDirection.ltr,
          decoration: const InputDecoration(
            labelText: 'عدد صلوات القضاء يومياً',
            helperText: 'يمكنك تغيير الهدف أو إيقاف الخطة في أي وقت.',
          ),
          validator: (value) {
            final count = int.tryParse(value?.trim() ?? '');
            if (count == null || count < QadaDailyPlan.minimumTarget || count > QadaDailyPlan.maximumTarget) {
              return 'اختر عدداً من 1 إلى 100';
            }
            return null;
          },
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('إلغاء')),
        FilledButton(onPressed: _save, child: const Text('حفظ الخطة')),
      ],
    );
  }
}
