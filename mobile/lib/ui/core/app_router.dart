import 'package:flutter/material.dart';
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
import '../features/workout/equipment_scanner_screen.dart';
import '../features/workout/personal_trainer_screen.dart';
import '../features/workout/workout_hub_screen.dart';
import 'main_shell.dart';

class _RouterRefreshNotifier extends ChangeNotifier {
  _RouterRefreshNotifier(Ref ref) {
    ref.listen<AuthState>(authProvider, (_, _) => notifyListeners());
    ref.listen<String?>(
        serviceBlockedMessageProvider, (_, _) => notifyListeners());
  }
}

Page<void> _smoothPage(GoRouterState state, Widget child) {
  return CustomTransitionPage<void>(
    key: state.pageKey,
    transitionDuration: const Duration(milliseconds: 260),
    reverseTransitionDuration: const Duration(milliseconds: 220),
    child: child,
    transitionsBuilder: (_, animation, _, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, 0.03),
            end: Offset.zero,
          ).animate(curved),
          child: child,
        ),
      );
    },
  );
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
      GoRoute(
        path: '/splash',
        pageBuilder: (_, s) => _smoothPage(s, const SplashScreen()),
      ),
      GoRoute(
        path: '/welcome',
        pageBuilder: (_, s) => _smoothPage(s, const WelcomeScreen()),
      ),
      GoRoute(
        path: '/service-stopped',
        pageBuilder: (_, s) => _smoothPage(s, const ServiceStoppedScreen()),
      ),
      GoRoute(
        path: '/auth',
        pageBuilder: (_, s) => _smoothPage(
          s,
          LoginRegisterScreen(
            initialRegister: s.uri.queryParameters['mode'] == 'register',
          ),
        ),
      ),
      GoRoute(
        path: '/onboarding',
        pageBuilder: (_, s) => _smoothPage(s, const OnboardingWizardScreen()),
      ),
      GoRoute(
        path: '/super-admin',
        pageBuilder: (_, s) => _smoothPage(s, const SuperAdminDashboardScreen()),
      ),
      GoRoute(
        path: '/equipment-scan',
        pageBuilder: (_, s) => _smoothPage(s, const EquipmentScannerScreen()),
      ),
      GoRoute(
        path: '/trainer',
        pageBuilder: (_, s) => _smoothPage(s, const PersonalTrainerScreen()),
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
