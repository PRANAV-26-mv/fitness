import 'package:dio/dio.dart';
import '../../core/network/api_client.dart';
import '../../core/storage/local_cache_service.dart';

class FitLifeRepository {
  FitLifeRepository({
    required ApiClient apiClient,
    required LocalCacheService localCache,
  })  : _api = apiClient,
        _cache = localCache;

  final ApiClient _api;
  final LocalCacheService _cache;

  // --- Dashboard & Intelligence ---
  Future<Map<String, dynamic>> getDashboard() async {
    try {
      final res = await _api.raw.get('/api/health/dashboard');
      final map = Map<String, dynamic>.from(res.data as Map);
      await _cache.putJson('dashboard', map);
      return map;
    } catch (e) {
      final cached = await _cache.getJson('dashboard');
      if (cached is Map) return Map<String, dynamic>.from(cached);
      rethrow;
    }
  }

  Future<Map<String, dynamic>> getDailyPlan({String? targetDate}) async {
    final res = await _api.raw.get(
      '/api/intelligence/daily-plan',
      queryParameters: {'target_date': ?targetDate},
    );
    final map = Map<String, dynamic>.from(res.data as Map);
    await _cache.putJson('daily_plan', map);
    return map;
  }

  Future<Map<String, dynamic>> regenerateDailyPlan() async {
    final res = await _api.raw.post('/api/intelligence/daily-plan/generate');
    return Map<String, dynamic>.from(res.data as Map);
  }

  Future<void> updateActivityStatus(int activityId, String status) async {
    await _api.raw.patch(
      '/api/intelligence/daily-plan/activities/$activityId',
      data: {'status': status},
    );
  }

  Future<void> addManualActivity(Map<String, dynamic> payload) async {
    await _api.raw.post('/api/intelligence/daily-plan/activities', data: payload);
  }

  Future<Map<String, dynamic>> submitMorningCheckin(
      Map<String, dynamic> payload) async {
    final res = await _api.raw.post('/api/intelligence/checkin', data: payload);
    return Map<String, dynamic>.from(res.data as Map);
  }

  Future<Map<String, dynamic>> submitEveningReview(
      Map<String, dynamic> payload) async {
    final res =
        await _api.raw.post('/api/intelligence/evening-review', data: payload);
    return Map<String, dynamic>.from(res.data as Map);
  }

  Future<Map<String, dynamic>> triggerReschedule(
      Map<String, dynamic> payload) async {
    final res =
        await _api.raw.post('/api/intelligence/reschedule', data: payload);
    return Map<String, dynamic>.from(res.data as Map);
  }

  Future<List<Map<String, dynamic>>> getPendingAdjustments() async {
    final res = await _api.raw.get('/api/intelligence/reschedule/pending');
    return List<Map<String, dynamic>>.from(
        (res.data as List).map((e) => Map<String, dynamic>.from(e as Map)));
  }

  Future<void> decideAdjustment(int id, bool approve) async {
    await _api.raw.post(
      '/api/intelligence/reschedule/$id/decide',
      data: {'approve': approve},
    );
  }

  // --- Workouts & Exercises ---
  Future<Map<String, dynamic>> getTodayWorkout() async {
    try {
      final res = await _api.raw.get('/api/workouts/today');
      final map = Map<String, dynamic>.from(res.data as Map);
      await _cache.putJson('today_workout', map);
      return map;
    } catch (e) {
      final cached = await _cache.getJson('today_workout');
      if (cached is Map) return Map<String, dynamic>.from(cached);
      rethrow;
    }
  }

  Future<List<Map<String, dynamic>>> generateWorkouts({
    String scope = 'daily',
    int? availableMinutes,
    int? sorenessLevel,
  }) async {
    final res = await _api.raw.post('/api/workouts/generate', data: {
      'scope': scope,
      'available_minutes': ?availableMinutes,
      'soreness_level': ?sorenessLevel,
    });
    return List<Map<String, dynamic>>.from(
        (res.data as List).map((e) => Map<String, dynamic>.from(e as Map)));
  }

  Future<List<Map<String, dynamic>>> getExercises() async {
    final res = await _api.raw.get('/api/exercises');
    return List<Map<String, dynamic>>.from(
        (res.data as List).map((e) => Map<String, dynamic>.from(e as Map)));
  }

  Future<Map<String, dynamic>> replaceExercise(int planId, int itemId) async {
    final res = await _api.raw
        .post('/api/workouts/$planId/exercises/$itemId/replace', data: {});
    return Map<String, dynamic>.from(res.data as Map);
  }

  Future<Map<String, dynamic>> skipExercise(int planId, int itemId) async {
    final res =
        await _api.raw.post('/api/workouts/$planId/exercises/$itemId/skip');
    return Map<String, dynamic>.from(res.data as Map);
  }

  Future<Map<String, dynamic>> startSession({int? planId, String? title}) async {
    final res = await _api.raw.post('/api/workout-sessions/start', data: {
      'workout_plan_id': ?planId,
      'title': ?title,
    });
    return Map<String, dynamic>.from(res.data as Map);
  }

  Future<Map<String, dynamic>> logSet(
      int sessionId, Map<String, dynamic> payload) async {
    final res =
        await _api.raw.post('/api/workout-sessions/$sessionId/sets', data: payload);
    return Map<String, dynamic>.from(res.data as Map);
  }

  Future<Map<String, dynamic>> completeSession(
      int sessionId, Map<String, dynamic> payload) async {
    final res = await _api.raw
        .post('/api/workout-sessions/$sessionId/complete', data: payload);
    return Map<String, dynamic>.from(res.data as Map);
  }

  Future<List<Map<String, dynamic>>> getWorkoutSessions() async {
    final res = await _api.raw.get('/api/workout-sessions');
    return List<Map<String, dynamic>>.from(
        (res.data as List).map((e) => Map<String, dynamic>.from(e as Map)));
  }

  Future<List<Map<String, dynamic>>> getEquipmentCatalog() async {
    final res = await _api.raw.get('/api/workouts/equipment/catalog');
    final items = (res.data as Map)['items'] as List? ?? const [];
    return List<Map<String, dynamic>>.from(
        items.map((e) => Map<String, dynamic>.from(e as Map)));
  }

  Future<Map<String, dynamic>> scanEquipment({
    List<int>? bytes,
    String filename = 'equipment.jpg',
    String? hint,
  }) async {
    final formData = FormData.fromMap({
      if (hint != null && hint.isNotEmpty) 'hint': hint,
      if (bytes != null && bytes.isNotEmpty)
        'image': MultipartFile.fromBytes(bytes, filename: filename),
    });
    final res =
        await _api.raw.post('/api/workouts/equipment/scan', data: formData);
    return Map<String, dynamic>.from(res.data as Map);
  }

  Future<Map<String, dynamic>> getPersonalTrainerSession({
    String? language,
  }) async {
    final res = await _api.raw.get(
      '/api/workouts/personal-trainer/session',
      queryParameters: {
        'language': ?language,
      },
    );
    return Map<String, dynamic>.from(res.data as Map);
  }

  // --- Nutrition, Food Scanner, Water ---
  Future<Map<String, dynamic>> getNutritionSummary() async {
    final res = await _api.raw.get('/api/nutrition/summary');
    return Map<String, dynamic>.from(res.data as Map);
  }

  Future<List<Map<String, dynamic>>> searchFoods(String q) async {
    final res =
        await _api.raw.get('/api/food/search', queryParameters: {'q': q});
    return List<Map<String, dynamic>>.from(
        (res.data as List).map((e) => Map<String, dynamic>.from(e as Map)));
  }

  Future<Map<String, dynamic>> scanFoodPhoto({
    List<int>? bytes,
    String filename = 'meal.jpg',
    String? hint,
  }) async {
    final formData = FormData.fromMap({
      if (hint != null && hint.isNotEmpty) 'hint': hint,
      if (bytes != null && bytes.isNotEmpty)
        'image': MultipartFile.fromBytes(bytes, filename: filename),
    });
    final res = await _api.raw.post('/api/food/scan', data: formData);
    return Map<String, dynamic>.from(res.data as Map);
  }

  Future<void> logMeal(Map<String, dynamic> payload) async {
    await _api.raw.post('/api/meals/log', data: payload);
  }

  Future<List<Map<String, dynamic>>> getMealLogs() async {
    final res = await _api.raw.get('/api/meals/logs');
    return List<Map<String, dynamic>>.from(
        (res.data as List).map((e) => Map<String, dynamic>.from(e as Map)));
  }

  Future<Map<String, dynamic>> getTodayMealPlan() async {
    final res = await _api.raw.get('/api/meals/plan/today');
    return Map<String, dynamic>.from(res.data as Map);
  }

  Future<Map<String, dynamic>> generateMealPlan({double? budgetInr}) async {
    final res = await _api.raw.post('/api/meals/plan', data: {
      'budget_inr': ?budgetInr,
    });
    return Map<String, dynamic>.from(res.data as Map);
  }

  Future<void> addWater(int amountMl) async {
    await _api.raw.post('/api/water', data: {'amount_ml': amountMl});
  }

  // --- AI Coach & Recommendations ---
  Future<Map<String, dynamic>> chatWithCoach(
      String message, String language) async {
    final res = await _api.raw.post('/api/ai/chat', data: {
      'message': message,
      'language': language,
    });
    return Map<String, dynamic>.from(res.data as Map);
  }

  Future<List<Map<String, dynamic>>> getChatHistory() async {
    final res = await _api.raw.get('/api/ai/chat/history');
    return List<Map<String, dynamic>>.from(
        (res.data as List).map((e) => Map<String, dynamic>.from(e as Map)));
  }

  Future<List<Map<String, dynamic>>> getRecommendations() async {
    final res = await _api.raw.get('/api/ai/recommendations');
    return List<Map<String, dynamic>>.from(
        (res.data as List).map((e) => Map<String, dynamic>.from(e as Map)));
  }

  // --- Reminders & Calendar ---
  Future<List<Map<String, dynamic>>> getReminders() async {
    final res = await _api.raw.get('/api/reminders');
    return List<Map<String, dynamic>>.from(
        (res.data as List).map((e) => Map<String, dynamic>.from(e as Map)));
  }

  Future<void> toggleReminder(int id) async {
    await _api.raw.patch('/api/reminders/$id/toggle');
  }

  Future<void> snoozeReminder(int id, int minutes) async {
    await _api.raw.post('/api/reminders/$id/snooze', data: {'minutes': minutes});
  }

  Future<List<Map<String, dynamic>>> getNotifications() async {
    final res = await _api.raw.get('/api/notifications');
    return List<Map<String, dynamic>>.from(
        (res.data as List).map((e) => Map<String, dynamic>.from(e as Map)));
  }

  Future<void> markNotificationRead(int id) async {
    await _api.raw.post('/api/notifications/$id/read');
  }

  Future<void> markAllNotificationsRead() async {
    await _api.raw.post('/api/notifications/read-all');
  }

  Future<Map<String, dynamic>> sendTestPush() async {
    final res = await _api.raw.post('/api/notifications/test-push');
    return Map<String, dynamic>.from(res.data as Map);
  }

  Future<Map<String, dynamic>> getCalendarConnections() async {
    final res = await _api.raw.get('/api/calendar/connections');
    return Map<String, dynamic>.from(res.data as Map);
  }

  Future<void> setCalendarConsent(String provider, bool granted) async {
    await _api.raw.post('/api/calendar/consent', data: {
      'provider': provider,
      'permission_granted': granted,
    });
  }

  // --- Health, Activity, Sleep, Progress, Reports ---
  Future<Map<String, dynamic>> getActivitySummary() async {
    final res = await _api.raw.get('/api/activity/summary');
    return Map<String, dynamic>.from(res.data as Map);
  }

  Future<void> logActivity(int steps, int activeMinutes,
      {String provenance = 'manual'}) async {
    await _api.raw.post('/api/activity', data: {
      'steps': steps,
      'active_minutes': activeMinutes,
      'provenance': provenance,
    });
  }

  Future<Map<String, dynamic>> getSleepTrends() async {
    final res = await _api.raw.get('/api/sleep/trends');
    return Map<String, dynamic>.from(res.data as Map);
  }

  Future<void> logSleep(double durationHours, int qualityScore) async {
    final now = DateTime.now().toUtc();
    final bed = now.subtract(Duration(minutes: (durationHours * 60).round()));
    await _api.raw.post('/api/sleep', data: {
      'bed_time': bed.toIso8601String(),
      'wake_time': now.toIso8601String(),
      'duration_hours': durationHours,
      'quality_score': qualityScore,
      'provenance': 'manual',
    });
  }

  Future<Map<String, dynamic>> getDevices() async {
    final res = await _api.raw.get('/api/health/devices');
    return Map<String, dynamic>.from(res.data as Map);
  }

  Future<void> connectDevice(String platform, String name, bool consent) async {
    await _api.raw.post('/api/health/devices/connect', data: {
      'platform': platform,
      'device_name': name,
      'consent_granted': consent,
    });
  }

  Future<List<Map<String, dynamic>>> getBodyMeasurements() async {
    final res = await _api.raw.get('/api/progress/measurements');
    return List<Map<String, dynamic>>.from(
        (res.data as List).map((e) => Map<String, dynamic>.from(e as Map)));
  }

  Future<void> logWeight(double weightKg, {double? waistCm}) async {
    await _api.raw.post('/api/progress/measurements', data: {
      'weight_kg': weightKg,
      'waist_cm': ?waistCm,
    });
  }

  Future<Map<String, dynamic>> getWeeklyReport() async {
    final res = await _api.raw.get('/api/reports/weekly');
    return Map<String, dynamic>.from(res.data as Map);
  }

  // --- Pose, Gamification, Wellness ---
  Future<Map<String, dynamic>> analyzePose(Map<String, dynamic> payload) async {
    final res = await _api.raw.post('/api/pose/analyze', data: payload);
    return Map<String, dynamic>.from(res.data as Map);
  }

  Future<Map<String, dynamic>> getGamification() async {
    final res = await _api.raw.get('/api/gamification/overview');
    return Map<String, dynamic>.from(res.data as Map);
  }

  Future<void> joinChallenge(int id) async {
    await _api.raw.post('/api/gamification/challenges/$id/join');
  }

  Future<List<Map<String, dynamic>>> getMoods() async {
    final res = await _api.raw.get('/api/wellness/mood');
    return List<Map<String, dynamic>>.from(
        (res.data as List).map((e) => Map<String, dynamic>.from(e as Map)));
  }

  Future<void> logMood(int score, String label, {int stress = 3}) async {
    await _api.raw.post('/api/wellness/mood', data: {
      'mood_score': score,
      'stress_level': stress,
      'mood_label': label,
    });
  }

  Future<List<Map<String, dynamic>>> getJournal() async {
    final res = await _api.raw.get('/api/wellness/journal');
    return List<Map<String, dynamic>>.from(
        (res.data as List).map((e) => Map<String, dynamic>.from(e as Map)));
  }

  Future<void> addJournal(String title, String content) async {
    await _api.raw
        .post('/api/wellness/journal', data: {'title': title, 'content': content});
  }

  // --- Super Admin ---
  Future<Map<String, dynamic>> getSuperAdminOverview() async {
    final res = await _api.raw.get('/api/super-admin/overview');
    return Map<String, dynamic>.from(res.data as Map);
  }

  Future<List<Map<String, dynamic>>> getSuperAdminLogins() async {
    final res = await _api.raw.get('/api/super-admin/logins');
    return List<Map<String, dynamic>>.from(
        (res.data as List).map((e) => Map<String, dynamic>.from(e as Map)));
  }

  Future<List<Map<String, dynamic>>> getSuperAdminActivities() async {
    final res = await _api.raw.get('/api/super-admin/activities');
    return List<Map<String, dynamic>>.from(
        (res.data as List).map((e) => Map<String, dynamic>.from(e as Map)));
  }

  Future<List<Map<String, dynamic>>> getSuperAdminUsers({String q = ''}) async {
    final res = await _api.raw
        .get('/api/super-admin/users', queryParameters: {'q': q});
    return List<Map<String, dynamic>>.from(
        (res.data as List).map((e) => Map<String, dynamic>.from(e as Map)));
  }

  Future<void> setSuperAdminUserActive(int userId, bool isActive) async {
    await _api.raw.patch(
      '/api/super-admin/users/$userId/status',
      data: {'is_active': isActive},
    );
  }

  Future<Map<String, bool>> setSuperAdminUserFeatures(
    int userId,
    Map<String, bool> featureFlags,
  ) async {
    final res = await _api.raw.patch(
      '/api/super-admin/users/$userId/features',
      data: {'feature_flags': featureFlags},
    );
    final rawFlags = (res.data as Map)['feature_flags'] as Map? ?? const {};
    return rawFlags.map((k, v) => MapEntry(k.toString(), v == true));
  }

  Future<Map<String, dynamic>> broadcastPushNotification({
    required String title,
    required String body,
    int? targetUserId,
    bool includeSuperAdmin = true,
  }) async {
    final res = await _api.raw.post(
      '/api/super-admin/notifications/broadcast',
      data: {
        'title': title,
        'body': body,
        'target_user_id': ?targetUserId,
        'include_super_admin': includeSuperAdmin,
      },
    );
    return Map<String, dynamic>.from(res.data as Map);
  }

  Future<List<Map<String, dynamic>>> getSuperAdminActiveUsers() async {
    final res = await _api.raw.get('/api/super-admin/active-users');
    return List<Map<String, dynamic>>.from(
        (res.data as List).map((e) => Map<String, dynamic>.from(e as Map)));
  }

  Future<Map<String, dynamic>> setSuperAdminServiceStatus(
    bool enabled, {
    String? message,
  }) async {
    final res = await _api.raw.post('/api/super-admin/service-status', data: {
      'service_enabled': enabled,
      if (message != null && message.trim().length >= 5)
        'maintenance_message': message.trim(),
    });
    return Map<String, dynamic>.from(res.data as Map);
  }
}
