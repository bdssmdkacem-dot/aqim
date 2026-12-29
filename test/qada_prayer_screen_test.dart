import 'package:aqim/screens/qada_prayer_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('renders all five prayers and keeps the screen usable on a narrow phone',
      (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const MaterialApp(home: QadaPrayerScreen()),
    );
    await tester.pumpAndSettle();

    expect(find.text('قضاء الصلوات'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('صلاة الفجر'),
      260,
      scrollable: find.byType(Scrollable).first,
    );
    for (final prayerName in [
      'صلاة الفجر',
      'صلاة الظهر',
      'صلاة العصر',
      'صلاة المغرب',
      'صلاة العشاء',
    ]) {
      await tester.scrollUntilVisible(
        find.text(prayerName),
        260,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text(prayerName), findsOneWidget);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('exposes the lifetime qada estimator and opens its guided dialog',
      (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MaterialApp(home: QadaPrayerScreen()));
    await tester.pumpAndSettle();

    final estimatorEntry = find.text('حساب الرصيد من تاريخ بداية وجوب الصلاة');
    await tester.scrollUntilVisible(
      estimatorEntry,
      260,
      scrollable: find.byType(Scrollable).first,
    );
    expect(estimatorEntry, findsOneWidget);
    await tester.tap(estimatorEntry);
    await tester.pumpAndSettle();

    expect(find.text('تقدير رصيد القضاء مدى الحياة'), findsOneWidget);
    expect(find.textContaining('اختر بنفسك التاريخ الذي تعتبره بداية وجوب الصلاة'), findsOneWidget);
    expect(find.text('حساب تقديري'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('records a lifetime outstanding balance and reduces it after qada',
      (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const MaterialApp(home: QadaPrayerScreen()),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('أدخل الرصيد المتراكم قبل بدء استخدام أقم'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('صلاة الفجر'),
      260,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.text('تعديل العدد').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('تعديل العدد').first);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), '2');
    await tester.tap(find.widgetWithText(FilledButton, 'حفظ'));
    await tester.pumpAndSettle();
    // Allow the dialog route to finish its exit transition and the async
    // SharedPreferences write to complete before scrolling the parent list.
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    expect(find.byType(ListView), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('2 متبقية'),
      260,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('2 متبقية'), findsOneWidget);
    await tester.tap(find.text('قضيت صلاة').first);
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('1 متبقية'),
      260,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('1 متبقية'), findsOneWidget);
    expect(find.text('1 / 2'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('آخر ما سجلته'),
      260,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('آخر ما سجلته'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('configures a gentle daily plan and shows an estimated finish time',
      (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MaterialApp(home: QadaPrayerScreen()));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('صلاة الفجر'),
      260,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.text('تعديل العدد').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('تعديل العدد').first);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), '6');
    await tester.tap(find.widgetWithText(FilledButton, 'حفظ'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    expect(find.text('6 متبقية'), findsOneWidget);
    await tester.drag(find.byType(Scrollable).first, const Offset(0, 1000));
    await tester.pumpAndSettle();

    await tester.tap(find.text('إعداد خطة مرنة'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), '2');
    await tester.tap(find.widgetWithText(FilledButton, 'حفظ الخطة'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();

    expect(find.text('هدفك: 2 صلوات قضاء يومياً'), findsOneWidget);
    expect(find.text('المدة التقديرية: 3 أيام وفق هدفك الحالي.'), findsOneWidget);
    expect(find.text('إضافة تذكير يومي اختياري'), findsOneWidget);
    expect(find.textContaining('تذكير هادئ مرة يومياً قرب الوقت الذي تختاره'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('allows pausing and resuming the daily plan without losing it',
      (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MaterialApp(home: QadaPrayerScreen()));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('صلاة الفجر'),
      260,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.text('تعديل العدد').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('تعديل العدد').first);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), '3');
    await tester.tap(find.widgetWithText(FilledButton, 'حفظ'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(Scrollable).first, const Offset(0, 1000));
    await tester.pumpAndSettle();

    await tester.tap(find.text('إعداد خطة مرنة'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), '3');
    await tester.tap(find.widgetWithText(FilledButton, 'حفظ الخطة'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('إيقاف مؤقت'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    expect(find.text('متوقفة مؤقتاً'), findsOneWidget);
    expect(find.text('الخطة متوقفة مؤقتاً. تقدمك محفوظ ويمكنك استئنافها متى أردت.'), findsOneWidget);

    await tester.tap(find.text('استئناف الخطة'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    expect(find.text('نشطة'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('keeps qada balances accessible when only the daily plan is corrupt',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'aqim_qada_daily_plan_v2':
          '{"version":2,"targetPerDay":"invalid","enabled":false,'
          '"paused":false,"reminderEnabled":false,"reminderHour":20,'
          '"reminderMinute":30}',
    });
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MaterialApp(home: QadaPrayerScreen()));
    await tester.pumpAndSettle();

    expect(find.textContaining('تعذّرت قراءة إعدادات خطة القضاء المحفوظة'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('صلاة الفجر'),
      260,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('صلاة الفجر'), findsOneWidget);
    expect(find.text('إعداد خطة مرنة'), findsNothing);
    expect(
      (await SharedPreferences.getInstance())
          .getString('aqim_qada_daily_plan_v2'),
      contains('"targetPerDay":"invalid"'),
    );
    expect(tester.takeException(), isNull);
  });

}
