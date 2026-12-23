import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('first frame does not wait for Mobile Ads SDK initialization', () {
    final mainSource = File('lib/main.dart').readAsStringSync();
    final runApp = mainSource.indexOf('runApp(const AqimApp())');
    final initialize =
        mainSource.indexOf('AdSdkInitializer.ensureInitialized()');

    final consentRefresh =
        mainSource.indexOf('AdConsentManager.instance.initialize()');

    expect(runApp, greaterThanOrEqualTo(0));
    expect(initialize, greaterThan(runApp));
    expect(consentRefresh, greaterThan(runApp));
    expect(consentRefresh, lessThan(initialize));
    expect(mainSource, contains('unawaited('));
    expect(
      mainSource,
      isNot(contains('await MobileAds.instance.initialize()')),
    );
  });

  test('all ad formats await SDK readiness before requesting ads', () {
    final initializer =
        File('lib/ads/ad_sdk_initializer.dart').readAsStringSync();
    final banner = File('lib/ads/banner_ad_manager.dart').readAsStringSync();
    final interstitial =
        File('lib/ads/app_interstitial_ad.dart').readAsStringSync();

    final bannerStart = banner.indexOf('Future<BannerAd?> _loadInternal(');
    final bannerConsent = banner.indexOf(
      'AdConsentManager.instance.canRequestAdsNow()',
      bannerStart,
    );
    final bannerSdk = banner.indexOf(
      'AdSdkInitializer.ensureInitialized()',
      bannerStart,
    );

    final interstitialStart =
        interstitial.indexOf('static Future<void> _prepareAndLoad(');
    final interstitialSdk = interstitial.indexOf(
      'AdSdkInitializer.ensureInitialized()',
      interstitialStart,
    );
    final interstitialConsent = interstitial.indexOf(
      'AdConsentManager.instance.canRequestAdsNow()',
      interstitialStart,
    );

    expect(initializer, contains('MobileAds.instance.initialize()'));
    expect(initializer, contains('_initialization ??= _initialize()'));
    expect(bannerSdk, greaterThanOrEqualTo(0));
    expect(bannerConsent, greaterThan(bannerSdk));
    expect(interstitialSdk, greaterThanOrEqualTo(0));
    expect(interstitialConsent, greaterThan(interstitialSdk));
  });
}
