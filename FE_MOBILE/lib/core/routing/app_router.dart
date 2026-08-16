import 'package:go_router/go_router.dart';

import '../constants/storage_keys.dart';
import '../services/storage_service.dart';
import 'route_names.dart';
import '../../features/auth/screens/login_screen.dart';
import '../../features/auth/screens/onboarding_screen.dart';
import '../../features/auth/screens/register_screen.dart';
import '../../features/auth/screens/splash_screen.dart';
import '../../features/emergency/screens/emergency_contacts_screen.dart';
import '../../features/emergency/screens/sos_screen.dart';
import '../../features/group_hiking/screens/group_alert_screen.dart';
import '../../features/group_hiking/screens/group_dashboard_screen.dart';
import '../../features/group_hiking/screens/group_mode_screen.dart';
import '../../features/group_hiking/screens/member_detail_screen.dart';
import '../../features/history/screens/hiking_history_screen.dart';
import '../../features/home/screens/home_dashboard_screen.dart';
import '../../features/home/screens/mode_selection_screen.dart';
import '../../features/profile/screens/ble_diagnostic_screen.dart';
import '../../features/profile/screens/settings_screen.dart';
import '../../features/map/screens/offline_map_screen.dart';
import '../../features/solo_hiking/screens/safety_check_screen.dart';
import '../../features/solo_hiking/screens/solo_dashboard_screen.dart';
import '../../features/solo_hiking/screens/solo_setup_screen.dart';

GoRouter createAppRouter(StorageService storage) {
  return GoRouter(
    initialLocation: RouteNames.splash,
    redirect: (context, state) {
      // Token is in secure storage; cached profile is the synchronous routing hint.
      final isLoggedIn = storage.getJson(StorageKeys.userProfile) != null;
      final isOfflineMode = storage.getBool(StorageKeys.offlineMode) ?? false;
      final onboardingDone =
          storage.getBool(StorageKeys.onboardingCompleted) ?? false;
      final location = state.matchedLocation;

      if (location == RouteNames.splash) return null;

      if (!onboardingDone &&
          location != RouteNames.onboarding &&
          location != RouteNames.splash) {
        return RouteNames.onboarding;
      }

      final publicRoutes = {
        RouteNames.splash,
        RouteNames.onboarding,
        RouteNames.login,
        RouteNames.register,
      };

      if (!isLoggedIn && !isOfflineMode && !publicRoutes.contains(location)) {
        return RouteNames.login;
      }

      return null;
    },
    routes: [
      GoRoute(path: RouteNames.splash, builder: (_, _) => const SplashScreen()),
      GoRoute(
        path: RouteNames.onboarding,
        builder: (_, _) => const OnboardingScreen(),
      ),
      GoRoute(path: RouteNames.login, builder: (_, _) => const LoginScreen()),
      GoRoute(
        path: RouteNames.register,
        builder: (_, _) => const RegisterScreen(),
      ),
      GoRoute(
        path: RouteNames.home,
        builder: (_, _) => const HomeDashboardScreen(),
      ),
      GoRoute(
        path: RouteNames.modeSelection,
        builder: (_, _) => const ModeSelectionScreen(),
      ),
      GoRoute(
        path: RouteNames.soloSetup,
        builder: (_, _) => const SoloSetupScreen(),
      ),
      GoRoute(
        path: RouteNames.soloDashboard,
        builder: (_, _) => const SoloDashboardScreen(),
      ),
      GoRoute(
        path: RouteNames.safetyCheck,
        builder: (_, _) => const SafetyCheckScreen(),
      ),
      GoRoute(
        path: RouteNames.groupMode,
        builder: (_, _) => const GroupModeScreen(),
      ),
      GoRoute(
        path: RouteNames.groupDashboard,
        builder: (_, _) => const GroupDashboardScreen(),
      ),
      GoRoute(
        path: '${RouteNames.memberDetail}/:id',
        builder: (context, state) =>
            MemberDetailScreen(memberId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: RouteNames.groupAlert,
        builder: (_, _) => const GroupAlertScreen(),
      ),
      GoRoute(path: RouteNames.sos, builder: (_, _) => const SosScreen()),
      GoRoute(
        path: RouteNames.history,
        builder: (_, _) => const HikingHistoryScreen(),
      ),
      GoRoute(
        path: RouteNames.settings,
        builder: (_, _) => const SettingsScreen(),
      ),
      GoRoute(
        path: RouteNames.emergencyContacts,
        builder: (_, _) => const EmergencyContactsScreen(),
      ),
      GoRoute(
        path: RouteNames.offlineMap,
        builder: (_, _) => const OfflineMapScreen(),
      ),
      GoRoute(
        path: RouteNames.bleDiagnostic,
        builder: (_, _) => const BleDiagnosticScreen(),
      ),
    ],
  );
}
