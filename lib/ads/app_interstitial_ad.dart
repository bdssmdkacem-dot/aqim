import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import 'ad_consent_manager.dart';
import 'ad_sdk_initializer.dart';
import 'ad_ids.dart';

/// Interstitial manager used only for explicit non-worship actions.
///
/// Ads are requested only after UMP confirms that requests are permitted.
/// Existing placements and navigation behavior remain unchanged.
class AppInterstitialAd {
  static InterstitialAd? _ad;
  static bool _loading = false;
  static Timer? _retryTimer;
  static bool _consentListenerAttached = false;
  static int _loadGeneration = 0;

  static void _attachConsentListener() {
    if (_consentListenerAttached) return;
    _consentListenerAttached = true;
    AdConsentManager.instance.canRequestAdsNotifier.addListener(() {
      if (AdConsentManager.instance.canRequestAdsNotifier.value) {
        preload();
      } else {
        dispose();
      }
    });
  }

  static void preload() {
    _attachConsentListener();
    if (_ad != null || _loading) return;
    _retryTimer?.cancel();
    _retryTimer = null;
    _loading = true;
    final generation = ++_loadGeneration;
    _prepareAndLoad(generation);
  }

  static Future<void> _prepareAndLoad(int generation) async {
    try {
      final sdkReady = await AdSdkInitializer.ensureInitialized();
      if (generation != _loadGeneration) return;
      if (!sdkReady) {
        _loading = false;
        _scheduleRetry();
        return;
      }

      final allowed = await AdConsentManager.instance.canRequestAdsNow();
      if (generation != _loadGeneration) return;
      if (!allowed ||
          !AdConsentManager.instance.canRequestAdsNotifier.value) {
        _loading = false;
        return;
      }
      _load(generation);
    } catch (error, stackTrace) {
      if (generation != _loadGeneration) return;
      _loading = false;
      debugPrint('AQIM_AD_PRELOAD_FAILED error=$error');
      debugPrintStack(stackTrace: stackTrace);
      _scheduleRetry();
    }
  }

  static void _load(int generation) {
    InterstitialAd.load(
      adUnitId: AdIds.interstitialAdUnitId,
      request: const AdRequest(),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) {
          if (generation != _loadGeneration ||
              !AdConsentManager.instance.canRequestAdsNotifier.value) {
            ad.dispose();
            return;
          }
          _loading = false;
          _ad = ad;
          debugPrint('AQIM_AD_INTERSTITIAL_LOADED');
          ad.fullScreenContentCallback = FullScreenContentCallback(
            onAdDismissedFullScreenContent: (shownAd) {
              shownAd.dispose();
              _ad = null;
              preload();
            },
            onAdFailedToShowFullScreenContent: (shownAd, error) {
              debugPrint('AQIM_AD_INTERSTITIAL_FAILED error=$error');
              shownAd.dispose();
              _ad = null;
              _scheduleRetry();
            },
            onAdShowedFullScreenContent: (_) {
              debugPrint('AQIM_AD_INTERSTITIAL_SHOWN');
            },
          );
        },
        onAdFailedToLoad: (error) {
          if (generation != _loadGeneration) return;
          _loading = false;
          _ad = null;
          debugPrint('AQIM_AD_INTERSTITIAL_FAILED error=$error');
          _scheduleRetry();
        },
      ),
    );
  }

  static void _scheduleRetry() {
    if (_ad != null || _loading || _retryTimer != null) return;
    _retryTimer = Timer(const Duration(seconds: 8), () {
      _retryTimer = null;
      preload();
    });
  }

  /// Attempts to show the preloaded interstitial and then runs the action.
  /// If no ad is ready, the action still runs immediately.
  static void showThen(VoidCallback action) {
    final ad = _ad;
    if (ad == null) {
      preload();
      action();
      return;
    }

    _ad = null;
    preload();
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (shownAd) {
        shownAd.dispose();
        preload();
        action();
      },
      onAdFailedToShowFullScreenContent: (shownAd, error) {
        debugPrint('AQIM_AD_INTERSTITIAL_FAILED error=$error');
        shownAd.dispose();
        _scheduleRetry();
        action();
      },
    );
    ad.show();
  }

  /// Shows the preloaded interstitial when available.
  static bool showIfReady() {
    final ad = _ad;
    if (ad == null) {
      preload();
      return false;
    }
    _ad = null;
    ad.show();
    preload();
    return true;
  }

  static void dispose() {
    _loadGeneration++;
    _retryTimer?.cancel();
    _retryTimer = null;
    _ad?.dispose();
    _ad = null;
    _loading = false;
  }
}
