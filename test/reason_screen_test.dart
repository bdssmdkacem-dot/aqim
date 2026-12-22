import 'package:aqim/models/prayer.dart';
import 'package:aqim/screens/reason_screen.dart';
import 'package:aqim/services/qada_prayer_tracker.dart';
import 'package:aqim/state/app_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('reason is optional and qada balance requires explicit choice',
      (tester) async {
    final state = AppState();
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: state,
        child: const MaterialApp(
          home: ReasonScreen(prayer: Prayer.fajr),
        ),
      ),
    );

    expect(find.textContaining('اختيار السبب اختياري'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('أفضل عدم تحديد السبب'),
      180,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('أفضل عدم تحديد السبب'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('تسجيل الفوات فقط'),
      180,
      scrollable: find.byType(Scrollable).first,
    );

    expect(find.text('تسجيل الفوات فقط'), findsOneWidget);
    expect(find.text('إضافتها إلى رصيد القضاء'), findsOneWidget);

    final preferences = await SharedPreferences.getInstance();
    expect(QadaPrayerTracker(preferences).load().remaining, 0);
    expect(tester.takeException(), isNull);
  });
}
