import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('privacy policy names all location-dependent service providers', () {
    final policy = File('privacy.html').readAsStringSync();

    expect(policy, contains('AlAdhan API'));
    expect(policy, contains('OpenStreetMap Nominatim'));
    expect(policy, contains('Overpass API'));
    expect(policy, contains('واجهة AlAdhan API'));
    expect(policy, contains('واجهة Overpass'));
    expect(policy, contains('l’API AlAdhan'));
    expect(policy, contains('l’API Overpass'));
  });

  test('privacy policy explains retained coordinates after permission revoke',
      () {
    final policy = File('privacy.html').readAsStringSync();

    expect(policy, contains('آخر إحداثيات معروفة محليًا'));
    expect(policy, contains('حتى تمسح بيانات التطبيق أو تزيله'));
    expect(policy, contains('last known coordinates are stored locally'));
    expect(
      policy,
      contains('until you clear Aqim’s app data or uninstall the app'),
    );
    expect(policy, contains('dernières coordonnées connues sont enregistrées'));
    expect(
      policy,
      contains('jusqu’à l’effacement des données de l’application ou sa désinstallation'),
    );
  });

  test('privacy policy discloses the external Quran recitation provider', () {
    final policy = File('privacy.html').readAsStringSync();
    final audioService =
        File('lib/services/quran_audio_service.dart').readAsStringSync();

    expect(audioService, contains('https://mp3quran.net/api/v3/'));
    expect(audioService, contains('https://server'));
    expect(audioService, contains('.mp3quran.net/'));

    expect(policy, contains('MP3Quran.net'));
    expect(policy, contains('عنوان IP'));
    expect(policy, contains("device's IP address"));
    expect(policy, contains('adresse IP de l’appareil'));
  });
}
