import 'package:aqim/widgets/qada_home_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('home card clearly exposes lifetime qada tracking',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: QadaHomeCard(),
        ),
      ),
    );

    expect(find.text('قضاء الصلوات مدى الحياة'), findsOneWidget);
    expect(
      find.textContaining('منذ وجوبه'),
      findsOneWidget,
    );

    await tester.tap(find.byType(QadaHomeCard));
    await tester.pumpAndSettle();

    expect(find.text('قضاء الصلوات'), findsOneWidget);
    expect(
      find.textContaining('أدخل الرصيد المتراكم قبل بدء استخدام أقم'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
}
