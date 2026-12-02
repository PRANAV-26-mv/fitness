import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../features/ai_coach/ai_coach_screen.dart';
import '../features/auth/auth_provider.dart';
import '../features/auth/login_register_screen.dart';
import '../features/auth/service_stopped_screen.dart';
import '../features/auth/splash_screen.dart';
import '../features/auth/welcome_screen.dart';
import '../features/health/health_hub_screen.dart';
import '../features/home/home_dashboard_screen.dart';
import '../features/nutrition/nutrition_hub_screen.dart';
import '../features/onboarding/onboarding_wizard_screen.dart';
import '../features/profile/profile_screen.dart';
import '../features/super_admin/super_admin_dashboard_screen.dart';
import '../features/workout/workout_hub_screen.dart';
import 'main_shell.dart';

class _RouterRefreshNotifier extends ChangeNotifier {
  _RouterRefreshNotifier(Ref ref) {
    ref.listen<AuthState>(authProvider, (_, _) => notifyListeners());
    ref.listen<String?>(
        serviceBlockedMessageProvider, (_, _) => notifyListeners());
  }
}

final appRouterProvider = Provider<GoRouter>((ref) {
  final refreshNotifier = _RouterRefreshNotifier(ref);
  ref.onDispose(refreshNotifier.dispose);

  return GoRouter(
    initialLocation: '/splash',
    refreshListenable: refreshNotifier,
    redirect: (context, state) {
      final auth = ref.read(authProvider);
      final blockedMsg = ref.read(serviceBlockedMessageProvider);
      if (!auth.isInitialized) return null;
      final loc = state.matchedLocation;
      final isSuperAdmin = auth.isAuthenticated && auth.user!.isSuperAdmin;

      // Global APK kill-switch locks all non-super-admin users onto /service-stopped
      if (blockedMsg != null && !isSuperAdmin) {
        if (loc != '/service-stopped' && !loc.startsWith('/auth')) {
          return '/service-stopped';
        }
      }

      final isPublic = loc == '/splash' ||
          loc == '/welcome' ||
          loc == '/service-stopped' ||
          loc.startsWith('/auth');

      if (!auth.isAuthenticated && !isPublic) {
        return '/welcome';
      }
      if (auth.isAuthenticated &&
          !auth.user!.onboardingCompleted &&
          loc != '/onboarding' &&
          loc != '/service-stopped') {
        return '/onboarding';
      }
      if (loc == '/super-admin' && !isSuperAdmin) {
        return '/home';
      }
      return null;
    },
    routes: [
      GoRoute(path: '/splash', builder: (_, _) => const SplashScreen()),
      GoRoute(path: '/welcome', builder: (_, _) => const WelcomeScreen()),
      GoRoute(
        path: '/service-stopped',
        builder: (_, _) => const ServiceStoppedScreen(),
      ),
      GoRoute(
        path: '/auth',
        builder: (_, state) => LoginRegisterScreen(
          initialRegister: state.uri.queryParameters['mode'] == 'register',
        ),
      ),
      GoRoute(
        path: '/onboarding',
        builder: (_, _) => const OnboardingWizardScreen(),
      ),
      GoRoute(
        path: '/super-admin',
        builder: (_, _) => const SuperAdminDashboardScreen(),
      ),
      StatefulShellRoute.indexedStack(
        builder: (_, _, shell) => MainShell(navigationShell: shell),
        branches: [
          StatefulShellBranch(routes: [
            GoRoute(
                path: '/home', builder: (_, _) => const HomeDashboardScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
                path: '/workout', builder: (_, _) => const WorkoutHubScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
                path: '/nutrition',
                builder: (_, _) => const NutritionHubScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
                path: '/health', builder: (_, _) => const HealthHubScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: '/coach', builder: (_, _) => const AiCoachScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
                path: '/profile', builder: (_, _) => const ProfileScreen()),
          ]),
        ],
      ),
    ],
  );
});
