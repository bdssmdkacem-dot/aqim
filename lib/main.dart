import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';
import 'ads/ad_consent_manager.dart';
import 'ads/ad_sdk_initializer.dart';
import 'ads/app_interstitial_ad.dart';
import 'navigation/bottom_nav_controller.dart';
import 'navigation/nav_key.dart';
import 'screens/main_shell.dart';
import 'screens/onboarding_screen.dart';
import 'services/notification_service.dart';
import 'state/app_state.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await SystemChrome.setPreferredOrientations(const [
    DeviceOrientation.portraitUp,
  ]);

  // Render Aqim before the Mobile Ads SDK finishes its asynchronous
  // initialization. Every ad loader awaits the shared initialization future.
  runApp(const AqimApp());

  // Start the required per-launch UMP consent refresh as soon as a Flutter
  // frame exists. Do this independently of Ads SDK initialization so a slow
  // SDK bootstrap cannot postpone a required privacy message.
  WidgetsBinding.instance.addPostFrameCallback((_) {
    unawaited(AdConsentManager.instance.initialize());
  });

  // Initialize the Mobile Ads SDK in parallel without blocking first frame.
  unawaited(AdSdkInitializer.ensureInitialized().then((initialized) {
    if (initialized) AppInterstitialAd.preload();
  }));

  WidgetsBinding.instance.addPostFrameCallback((_) {
    NotificationService.instance.init();
  });
}

class AqimApp extends StatelessWidget {
  const AqimApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<AppState>(
      create: (_) => AppState()..init(),
      child: const _AqimLifecycleRoot(),
    );
  }
}

class _AqimLifecycleRoot extends StatefulWidget {
  const _AqimLifecycleRoot();

  @override
  State<_AqimLifecycleRoot> createState() => _AqimLifecycleRootState();
}

class _AqimLifecycleRootState extends State<_AqimLifecycleRoot>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed || !mounted) return;

    final appState = context.read<AppState>();
    if (!appState.ready ||
        !appState.onboardingComplete ||
        appState.timesLoading) {
      return;
    }

    // Re-read the device location after returning to the foreground. The
    // existing loadPrayerTimes() logic keeps the saved coordinates only when
    // a fresh location cannot be obtained, so moving to another city no
    // longer leaves the app stuck on the previous location after resume.
    appState.loadPrayerTimes();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: rootNavigatorKey,
      title: 'أقم',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (context, child) {
        final state = context.watch<AppState>();
        final content = child ?? const SizedBox.shrink();
        return Directionality(
          textDirection: TextDirection.rtl,
          child: state.ready && state.onboardingComplete
              ? AqimGlobalBottomNav(child: content)
              : content,
        );
      },
      home: const _Gate(),
    );
  }
}

class _Gate extends StatelessWidget {
  const _Gate();

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    if (!state.ready && state.startupError != null) {
      return Scaffold(
        backgroundColor: AppColors.ink,
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.error_outline_rounded,
                      color: AppColors.gold, size: 42),
                  const SizedBox(height: 16),
                  Text(
                    state.startupError!,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                          color: AppColors.ivory,
                          height: 1.6,
                        ),
                  ),
                  const SizedBox(height: 20),
                  FilledButton.icon(
                    onPressed: () => state.init(),
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text('إعادة المحاولة'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }
    if (!state.ready) {
      return Scaffold(
        backgroundColor: AppColors.ink,
        body: SafeArea(
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 86,
                  height: 86,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppColors.surfaceDark,
                    border: Border.all(
                        color: AppColors.gold.withOpacity(.65), width: 1.5),
                    boxShadow: [
                      BoxShadow(
                          color: AppColors.gold.withOpacity(.12),
                          blurRadius: 28,
                          spreadRadius: 2),
                    ],
                  ),
                  alignment: Alignment.center,
                  child: const Icon(Icons.mosque_rounded,
                      color: AppColors.gold, size: 42),
                ),
                const SizedBox(height: 18),
                Text(
                  'أقم',
                  style: Theme.of(context).textTheme.headlineLarge?.copyWith(
                        color: AppColors.ivory,
                        fontWeight: FontWeight.w900,
                      ),
                ),
                const SizedBox(height: 4),
                Text(
                  'لأجل صلاة في وقتها',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: AppColors.goldSoft,
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const SizedBox(height: 22),
                const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppColors.gold,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return state.onboardingComplete
        ? const MainShell()
        : const OnboardingScreen();
  }
}
