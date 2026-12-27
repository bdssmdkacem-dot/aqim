import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

/// Owns a single-flight Mobile Ads SDK initialization.
///
/// The app can render its first frame immediately, while every ad loader awaits
/// this future before making SDK requests.
class AdSdkInitializer {
  AdSdkInitializer._();

  static Future<bool>? _initialization;

  static Future<bool> ensureInitialized() =>
      _initialization ??= _initialize();

  static Future<bool> _initialize() async {
    try {
      await MobileAds.instance.initialize();
      return true;
    } catch (error, stackTrace) {
      debugPrint('AQIM_AD_SDK_INITIALIZATION_FAILED error=$error');
      debugPrintStack(stackTrace: stackTrace);
      // Permit a later, user-triggered ad load to retry initialization.
      _initialization = null;
      return false;
    }
  }
}
