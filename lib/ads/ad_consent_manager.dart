import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

/// Coordinates Google UMP consent before any AdMob ad request is made.
class AdConsentManager {
  AdConsentManager._();

  static final AdConsentManager instance = AdConsentManager._();

  final ValueNotifier<bool> canRequestAdsNotifier = ValueNotifier(false);
  final ValueNotifier<bool> privacyOptionsRequiredNotifier =
      ValueNotifier(false);

  Future<bool>? _initialization;

  Future<bool> initialize() => _initialization ??= _requestConsent();

  Future<bool> canRequestAdsNow() async {
    await initialize();
    return canRequestAdsNotifier.value;
  }

  Future<bool> _requestConsent() async {
    final completed = Completer<void>();
    try {
      ConsentInformation.instance.requestConsentInfoUpdate(
        ConsentRequestParameters(),
        () {
          unawaited(
            ConsentForm.loadAndShowConsentFormIfRequired((error) {
              if (error != null) {
                debugPrint(
                  'AQIM_UMP_FORM_ERROR code=${error.errorCode} message=${error.message}',
                );
              }
              _refreshAndComplete(completed);
            }).catchError((Object error) {
              debugPrint('AQIM_UMP_FORM_LOAD_FAILED error=$error');
              _refreshAndComplete(completed);
            }),
          );
        },
        (error) {
          debugPrint(
            'AQIM_UMP_UPDATE_ERROR code=${error.errorCode} message=${error.message}',
          );
          // UMP may still have a valid consent choice from an earlier session.
          _refreshAndComplete(completed);
        },
      );
      await completed.future;
    } catch (error) {
      debugPrint('AQIM_UMP_INITIALIZATION_ERROR error=$error');
      await _refreshStatus();
    }
    return canRequestAdsNotifier.value;
  }

  void _refreshAndComplete(Completer<void> completed) {
    _refreshStatus().whenComplete(() {
      if (!completed.isCompleted) completed.complete();
    });
  }

  Future<void> _refreshStatus() async {
    try {
      canRequestAdsNotifier.value =
          await ConsentInformation.instance.canRequestAds();
    } catch (error) {
      debugPrint('AQIM_UMP_AD_STATUS_ERROR error=$error');
      canRequestAdsNotifier.value = false;
    }

    try {
      final status = await ConsentInformation.instance
          .getPrivacyOptionsRequirementStatus();
      privacyOptionsRequiredNotifier.value =
          status == PrivacyOptionsRequirementStatus.required;
    } catch (error) {
      debugPrint('AQIM_UMP_PRIVACY_STATUS_ERROR error=$error');
      privacyOptionsRequiredNotifier.value = false;
    }
  }

  Future<void> showPrivacyOptions() async {
    if (!privacyOptionsRequiredNotifier.value) return;
    try {
      await ConsentForm.showPrivacyOptionsForm((error) {
        if (error != null) {
          debugPrint(
            'AQIM_UMP_PRIVACY_FORM_ERROR code=${error.errorCode} message=${error.message}',
          );
        }
      });
    } catch (error) {
      debugPrint('AQIM_UMP_PRIVACY_FORM_FAILED error=$error');
    } finally {
      await _refreshStatus();
    }
  }
}
