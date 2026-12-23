import 'package:aqim/screens/onboarding_screen.dart';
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

  Future<AppState> createState() async {
    final state = AppState();
    await state.init();
    return state;
  }

  testWidgets('onboarding advances from welcome to permissions to preferences',
      (tester) async {
    final state = await createState();
    try {
      await tester.pumpWidget(
      ChangeNotifierProvider<AppState>.value(
        value: state,
        child: const MaterialApp(home: OnboardingScreen()),
      ),
    );
    await tester.pump();

    expect(find.text('مرحبًا بك في أقم'), findsOneWidget);
    await tester.tap(find.text('ابدأ الإعداد'));
    await tester.pump();
    expect(find.text('فعّل أقم بالكامل'), findsOneWidget);

    await tester.tap(find.text('التالي: تخصيص التذكيرات'));
    await tester.pump();
    expect(find.text('تخصيص أقم'), findsOneWidget);
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      state.dispose();
    }
  });

  testWidgets('finishing onboarding publishes completion immediately',
      (tester) async {
    final state = await createState();
    try {
      await tester.pumpWidget(
      ChangeNotifierProvider<AppState>.value(
        value: state,
        child: const MaterialApp(home: OnboardingScreen()),
      ),
    );
    await tester.pump();

    await tester.tap(find.text('ابدأ الإعداد'));
    await tester.pump();
    await tester.tap(find.text('التالي: تخصيص التذكيرات'));
    await tester.pump();
    expect(find.text('تخصيص أقم'), findsOneWidget);

    await tester.tap(find.text('ابدأ مع أقم'));
    await tester.pump();

    expect(state.onboardingComplete, isTrue);
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      state.dispose();
    }
  });
}
