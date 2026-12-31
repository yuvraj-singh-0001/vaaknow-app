import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_provider.dart';
import 'core/widgets/screen_time_guard.dart';
import 'features/auth/auth_provider.dart';
import 'features/auth/auth_success_overlay.dart';
import 'features/auth/login_screen.dart';
import 'features/auth/suspended_screen.dart';
import 'features/home/main_shell.dart';
import 'features/onboarding/onboarding_screen.dart';
import 'features/splash/video_splash_gate.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: Color(0xFF020812),
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  runApp(const ProviderScope(child: VaaknowApp()));
}

class VaaknowApp extends ConsumerStatefulWidget {
  const VaaknowApp({super.key});

  @override
  ConsumerState<VaaknowApp> createState() => _VaaknowAppState();
}

class _VaaknowAppState extends ConsumerState<VaaknowApp> {
  bool _splashDone = false;
  bool _onboardingDone = false;

  @override
  Widget build(BuildContext context) {
    final themeMode = ref.watch(themeModeProvider);
    final auth = ref.watch(authProvider);
    final isAuthResolved = auth.status != AuthStatus.initializing;

    Widget destination;
    switch (auth.status) {
      case AuthStatus.initializing:
        destination = const ColoredBox(color: Color(0xFF020812));
        break;
      case AuthStatus.suspended:
        destination = SuspendedScreen(until: auth.suspendedUntil);
        break;
      case AuthStatus.authenticated:
        destination = const MainShell();
        break;
      case AuthStatus.unauthenticated:
        destination = const LoginScreen();
        break;
    }

    // Flow: Video Splash -> corner circular reveal -> Onboarding Screen -> Destination
    final afterSplashChild = AnimatedSwitcher(
      duration: const Duration(milliseconds: 380),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      transitionBuilder: (child, animation) {
        return FadeTransition(
          opacity: animation,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.985, end: 1.0).animate(animation),
            child: child,
          ),
        );
      },
      child: !_onboardingDone
          ? OnboardingScreen(
              key: const ValueKey('onboarding'),
              onGetStarted: () {
                if (mounted) setState(() => _onboardingDone = true);
              },
            )
          : KeyedSubtree(
              key: const ValueKey('destination'),
              child: ScreenTimeGuard(
                active: _splashDone &&
                    _onboardingDone &&
                    auth.status == AuthStatus.authenticated,
                child: destination,
              ),
            ),
    );

    final successEvent = auth.successEvent;

    return MaterialApp(
      title: 'Vaaknow',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: themeMode,
      home: Stack(
        fit: StackFit.expand,
        children: [
          VideoSplashGate(
            isAppReady: isAuthResolved,
            onCompleted: () {
              if (mounted) setState(() => _splashDone = true);
            },
            child: afterSplashChild,
          ),
          if (successEvent != null && _onboardingDone)
            AuthSuccessOverlay(
              key: ValueKey('auth_success_${successEvent.id}'),
              event: successEvent,
              onFinished: () {
                ref.read(authProvider.notifier).clearSuccessEvent();
              },
            ),
        ],
      ),
    );
  }
}
