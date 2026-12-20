import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import 'premium.dart';

/// AdMob: one banner at the bottom of the home screen, nowhere else, and only for free users.
/// Never on the black cover, and no full-screen ads.
///
/// The App ID lives in android/app/build.gradle.kts (manifestPlaceholders).
class Ads {
  /// Google's sample banner unit: safe to tap, always fills.
  static const _testBanner = 'ca-app-pub-3940256099942544/9214589741';

  /// Phones that always get test ads, even from the real ad unit, so the developer can't
  /// tap a real ad by accident. The ID is printed in logcat ("Use RequestConfiguration…").
  static const _testDevices = [
    '89A17D0BFB98BE979BCF443AAC6D0462', // developer's Galaxy A50
  ];

  /// The real banner unit: Apps → Black Lock → Ad units → Home banner.
  static const _realBanner = 'ca-app-pub-5015322877513236/2730410890';

  /// Debug and profile builds always show test ads, so you never tap your own real ads.
  static String get bannerUnit =>
      kReleaseMode && _realBanner.isNotEmpty ? _realBanner : _testBanner;

  /// True once the consent step is done and ads may load.
  /// Stays false in widget tests, where [init] isn't called.
  static final ready = ValueNotifier<bool>(false);

  /// True for users (EU, UK, …) who must be able to change their consent: the home screen
  /// then shows a "Privacy settings" link.
  static final privacyOptions = ValueNotifier<bool>(false);

  static bool _started = false;

  /// Asks for consent where the law requires it (Google's form, set up in AdMob under
  /// Privacy & messaging), then starts the ads SDK. Safe to call more than once.
  static void init() {
    if (_started) return;
    _started = true;
    ConsentInformation.instance.requestConsentInfoUpdate(
      ConsentRequestParameters(),
      () =>
          ConsentForm.loadAndShowConsentFormIfRequired((_) => _afterConsent()),
      // Offline or misconfigured: use the consent from last time, if any.
      (_) => _afterConsent(),
    );
  }

  static Future<void> _afterConsent() async {
    final info = ConsentInformation.instance;
    privacyOptions.value =
        await info.getPrivacyOptionsRequirementStatus() ==
        PrivacyOptionsRequirementStatus.required;
    if (!ready.value && await info.canRequestAds()) {
      await MobileAds.instance.updateRequestConfiguration(
        RequestConfiguration(testDeviceIds: _testDevices),
      );
      await MobileAds.instance.initialize();
      ready.value = true;
    }
  }

  /// Opens Google's form to change the ad consent choice.
  static Future<void> showPrivacyOptions() =>
      ConsentForm.showPrivacyOptionsForm((_) => _afterConsent());
}

/// A screen-wide banner. Takes no space until an ad has loaded, or at all if ads are off.
class HomeBanner extends StatefulWidget {
  const HomeBanner({super.key});

  @override
  State<HomeBanner> createState() => _HomeBannerState();
}

class _HomeBannerState extends State<HomeBanner> {
  BannerAd? _ad;
  bool _loaded = false;
  int? _width;

  @override
  void initState() {
    super.initState();
    Ads.ready.addListener(_load);
    Premium.active.addListener(_onPremium);
  }

  /// Bought Premium: the banner goes away at once.
  void _onPremium() {
    if (!Premium.active.value) {
      _load();
      return;
    }
    _ad?.dispose();
    _width = null;
    setState(() {
      _ad = null;
      _loaded = false;
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _load();
  }

  @override
  void dispose() {
    Ads.ready.removeListener(_load);
    Premium.active.removeListener(_onPremium);
    _ad?.dispose();
    super.dispose();
  }

  /// (Re)loads when ads become allowed, or when the width changes (rotation).
  Future<void> _load() async {
    if (!Ads.ready.value || Premium.active.value || !mounted) return;
    final width = MediaQuery.sizeOf(context).width.truncate();
    if (width == _width) return;
    _width = width;

    final size = await AdSize.getLargeAnchoredAdaptiveBannerAdSize(width);
    if (size == null || !mounted || width != _width) return;
    await _ad?.dispose();
    setState(() {
      _loaded = false;
      _ad = BannerAd(
        adUnitId: Ads.bannerUnit,
        size: size,
        request: const AdRequest(),
        listener: BannerAdListener(
          onAdLoaded: (_) {
            if (mounted) setState(() => _loaded = true);
          },
          onAdFailedToLoad: (ad, _) {
            ad.dispose();
            if (mounted) setState(() => _ad = null);
          },
        ),
      )..load();
    });
  }

  @override
  Widget build(BuildContext context) {
    final ad = _ad;
    if (ad == null || !_loaded) return const SizedBox.shrink();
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
