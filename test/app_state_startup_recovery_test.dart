import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:aqim/state/app_state.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('AppState startup recovery', () {
    test('a failed local initialization exposes retry and preserves data',
        () async {
      SharedPreferences.setMockInitialValues({'ob_complete': true});
      var attempts = 0;
      final state = AppState(
        preferencesLoader: () async {
          attempts++;
          if (attempts == 1) {
            throw StateError('temporary local storage failure');
          }
          return SharedPreferences.getInstance();
        },
      );

      await state.init(loadPrayerTimesOnStartup: false);

      expect(state.ready, isFalse);
      expect(state.startupError, isNotNull);
      expect(state.onboardingComplete, isFalse);

      await state.init(loadPrayerTimesOnStartup: false);

      expect(attempts, 2);
      expect(state.ready, isTrue);
      expect(state.startupError, isNull);
      expect(state.onboardingComplete, isTrue);
    });
  });
}
