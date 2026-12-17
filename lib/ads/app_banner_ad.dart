import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import 'banner_ad_manager.dart';
import 'ad_consent_manager.dart';

/// Banner widget backed by the centralized BannerAdManager.
///
/// If no placement is supplied, a stable instance-specific placement is
/// generated. This keeps the existing screen code compatible while ensuring
/// two simultaneously mounted screens never try to display the same AdWidget.
class AppBannerAd extends StatefulWidget {
  final String? placement;

  const AppBannerAd({super.key, this.placement});

  @override
  State<AppBannerAd> createState() => _AppBannerAdState();
}

class _AppBannerAdState extends State<AppBannerAd> {
  static int _nextId = 0;

  late final String _placement;
  BannerAd? _ad;
  bool _loaded = false;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _placement = widget.placement ?? 'banner_${_nextId++}';
    AdConsentManager.instance.canRequestAdsNotifier.addListener(_onConsentChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  void _onConsentChanged() {
    if (!mounted) return;
    if (AdConsentManager.instance.canRequestAdsNotifier.value) {
      _load();
      return;
    }
    BannerAdManager.instance.dispose(_placement);
    if (_loaded || _ad != null) {
      setState(() {
        _ad = null;
        _loaded = false;
      });
    }
  }

  Future<void> _load() async {
    if (!mounted || _loading || _loaded) return;
    _loading = true;
    try {
      final ad = await BannerAdManager.instance.load(
        context: context,
        placement: _placement,
      );
      if (!mounted || ad == null) return;
      if (!AdConsentManager.instance.canRequestAdsNotifier.value) {
        BannerAdManager.instance.dispose(_placement);
        return;
      }
      setState(() {
        _ad = ad;
        _loaded = true;
      });
    } finally {
      _loading = false;
    }
  }

  @override
  void dispose() {
    AdConsentManager.instance.canRequestAdsNotifier.removeListener(_onConsentChanged);
    BannerAdManager.instance.dispose(_placement);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ad = _ad;
    if (!_loaded || ad == null) return const SizedBox.shrink();

    return SafeArea(
      top: false,
      child: SizedBox(
        width: ad.size.width.toDouble(),
        height: ad.size.height.toDouble(),
        child: AdWidget(ad: ad),
      ),
    );
  }
}
