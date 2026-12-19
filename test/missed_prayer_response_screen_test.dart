import 'package:aqim/models/prayer.dart';
import 'package:aqim/screens/missed_prayer_response_screen.dart';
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

  testWidgets('offers on-time, qada-completed and not-yet-prayed outcomes',
      (tester) async {
    final state = AppState();
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: state,
        child: const MaterialApp(
          home: MissedPrayerResponseScreen(prayer: Prayer.fajr),
        ),
      ),
    );

    expect(find.text('أديتها في وقتها'), findsOneWidget);
    expect(find.text('قضيتها بعد وقتها'), findsOneWidget);
    expect(find.text('لم أصلِّ بعد'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
