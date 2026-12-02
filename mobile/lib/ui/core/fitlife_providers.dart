import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/repositories/fitlife_repository.dart';
import '../features/auth/auth_provider.dart';

final fitLifeRepositoryProvider = Provider<FitLifeRepository>((ref) {
  return FitLifeRepository(
    apiClient: ref.watch(apiClientProvider),
    localCache: ref.watch(localCacheProvider),
  );
});

final dashboardProvider = FutureProvider<Map<String, dynamic>>((ref) async {
  return ref.watch(fitLifeRepositoryProvider).getDashboard();
});

final dailyPlanProvider = FutureProvider<Map<String, dynamic>>((ref) async {
  return ref.watch(fitLifeRepositoryProvider).getDailyPlan();
});

final todayWorkoutProvider = FutureProvider<Map<String, dynamic>>((ref) async {
  return ref.watch(fitLifeRepositoryProvider).getTodayWorkout();
});

final nutritionSummaryProvider =
    FutureProvider<Map<String, dynamic>>((ref) async {
  return ref.watch(fitLifeRepositoryProvider).getNutritionSummary();
});

final gamificationProvider = FutureProvider<Map<String, dynamic>>((ref) async {
  return ref.watch(fitLifeRepositoryProvider).getGamification();
});
