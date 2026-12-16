import 'package:app_links/app_links.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/app_routes.dart';
import 'colors.dart';
import 'core/services/achievement_service.dart';
import 'core/services/audio_service.dart';
import 'core/services/cloud_init_service.dart';
import 'core/services/family_profile_service.dart';
import 'core/services/session_tracker.dart';
import 'core/services/hive_consent_repository.dart';
import 'features/auth/presentation/set_new_password_screen.dart';
import 'features/auth/services/password_recovery_link_handler.dart';
import 'features/dashboard/presentation/dashboard_screen.dart';
import 'l10n/app_localizations.dart';
import 'shared/utils/user_progress_storage.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await UserProgressStorage.initialize();
  await SessionTracker.init();
  await FamilyProfileService.init();
  await AchievementService.init();
  await AudioService.init();
  await HiveConsentRepository.init();
  _startPasswordRecoveryLinks();
  runApp(const ProviderScope(child: MathLingoApp()));
}

/// Navigator dhe ScaffoldMessenger global — për ekranet që hapen nga lidhjet.
final GlobalKey<NavigatorState> rootNavigatorKey = GlobalKey<NavigatorState>();
final GlobalKey<ScaffoldMessengerState> rootMessengerKey =
    GlobalKey<ScaffoldMessengerState>();

/// Dëgjon lidhjen `mathlingo://reset-password` nga email-i i rivendosjes.
///
/// Supabase inicializohet vetëm pas consent-it prindëror, prandaj kur lidhja
/// hap aplikacionin nga gjendja e mbyllur, handler-i e inicializon vetë —
/// por vetëm nëse consent-i është ende i vlefshëm.
void _startPasswordRecoveryLinks() {
  PasswordRecoveryLinkHandler(
    links: AppLinks().uriLinkStream,
    ensureCloudReady: () async {
      if (CloudInitService.isInitialized) return true;
      if (!await HiveConsentRepository.hasValidConsent()) return false;
      return CloudInitService.initialize();
    },
    authEvents: () => CloudInitService.client.auth.onAuthStateChange.map(
      (state) => state.event,
    ),
    exchangeLink: (uri) => CloudInitService.client.auth.getSessionFromUrl(uri),
    onRecovery: () => _whenNavigatorReady(
      (nav) => nav.push(
        MaterialPageRoute<void>(builder: (_) => const SetNewPasswordScreen()),
      ),
    ),
    onLinkFailed: () => _whenNavigatorReady((nav) {
      final l10n = AppLocalizations.of(nav.context);
      rootMessengerKey.currentState?.showSnackBar(
        SnackBar(
          content: Text(l10n.authResetLinkInvalid),
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 80),
          backgroundColor: CosmicColors.error,
        ),
      );
    }),
  ).start();
}

/// Në hapje të ftohtë lidhja mund të vijë para se MaterialApp të ndërtohet.
void _whenNavigatorReady(void Function(NavigatorState nav) action) {
  final nav = rootNavigatorKey.currentState;
  if (nav != null) {
    action(nav);
    return;
  }
  WidgetsBinding.instance.addPostFrameCallback(
    (_) => _whenNavigatorReady(action),
  );
}

class MathLingoApp extends StatelessWidget {
  const MathLingoApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: rootNavigatorKey,
      scaffoldMessengerKey: rootMessengerKey,
      debugShowCheckedModeBanner: false,
      initialRoute: AppRoutes.dashboard,
      onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
      locale: const Locale('sq'),
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: CosmicColors.background,
        colorScheme: const ColorScheme.dark(
          primary: CosmicColors.primary,
          onPrimary: CosmicColors.onPrimaryContainer,
          secondary: CosmicColors.secondary,
          surface: CosmicColors.surface,
          onSurface: CosmicColors.onSurface,
          error: CosmicColors.error,
        ),
        textTheme: const TextTheme(
          headlineLarge: TextStyle(
            color: CosmicColors.onSurface,
            fontSize: 32,
            fontWeight: FontWeight.w800,
            height: 1.2,
          ),
          headlineMedium: TextStyle(
            color: CosmicColors.onSurface,
            fontSize: 24,
            fontWeight: FontWeight.w700,
            height: 1.25,
          ),
          bodyMedium: TextStyle(
            color: CosmicColors.onSurfaceVariant,
            fontSize: 16,
            height: 1.5,
          ),
          labelLarge: TextStyle(
            color: CosmicColors.onSurface,
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      routes: {
        AppRoutes.dashboard: (_) => const DashboardScreen(),
      },
    );
  }
}
