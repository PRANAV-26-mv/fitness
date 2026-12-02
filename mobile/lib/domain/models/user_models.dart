class UserModel {
  const UserModel({
    required this.id,
    required this.email,
    required this.fullName,
    required this.authProvider,
    this.role = 'user',
    required this.onboardingCompleted,
    required this.preferredLanguage,
    required this.themeMode,
    this.emergencyContactName,
    this.emergencyContactPhone,
    this.featureFlags = const {
      'equipment_scanner': true,
      'personal_trainer': true,
      'music_session': true,
      'ai_coach': true,
      'nutrition_scanner': true,
      'health_tracking': true,
    },
  });

  final int id;
  final String email;
  final String fullName;
  final String authProvider;
  final String role;
  final bool onboardingCompleted;
  final String preferredLanguage;
  final String themeMode;
  final String? emergencyContactName;
  final String? emergencyContactPhone;
  final Map<String, bool> featureFlags;

  bool get isSuperAdmin =>
      role == 'super_admin' &&
      email.toLowerCase() == 'pranavmv2007@gmail.com';

  bool hasFeature(String key) => isSuperAdmin || (featureFlags[key] ?? true);

  factory UserModel.fromJson(Map<String, dynamic> json) {
    final rawFlags = json['feature_flags'];
    final parsedFlags = <String, bool>{
      'equipment_scanner': true,
      'personal_trainer': true,
      'music_session': true,
      'ai_coach': true,
      'nutrition_scanner': true,
      'health_tracking': true,
    };
    if (rawFlags is Map) {
      for (final entry in rawFlags.entries) {
        parsedFlags[entry.key.toString()] = entry.value == true;
      }
    }
    return UserModel(
      id: json['id'] as int,
      email: json['email'] as String,
      fullName: json['full_name'] as String,
      authProvider: json['auth_provider'] as String? ?? 'email',
      role: json['role'] as String? ?? 'user',
      onboardingCompleted: json['onboarding_completed'] as bool? ?? false,
      preferredLanguage: json['preferred_language'] as String? ?? 'en',
      themeMode: json['theme_mode'] as String? ?? 'dark',
      emergencyContactName: json['emergency_contact_name'] as String?,
      emergencyContactPhone: json['emergency_contact_phone'] as String?,
      featureFlags: parsedFlags,
    );
  }
}

class ProfileModel {
  const ProfileModel({
    required this.id,
    required this.userId,
    this.age,
    this.gender,
    this.heightCm,
    this.weightKg,
    this.targetWeightKg,
    required this.fitnessLevel,
    required this.workoutLocation,
    required this.availableEquipment,
    required this.workoutDurationMin,
    required this.preferredExerciseTime,
    required this.dietaryPreference,
    required this.foodAllergies,
    this.dailyFoodBudgetInr,
    required this.sleepScheduleBed,
    required this.sleepScheduleWake,
    required this.activityLevel,
    required this.exerciseLimitations,
    this.injuriesOrRestrictions,
    required this.autoSchedulingEnabled,
    required this.requireMajorChangeApproval,
    required this.fitnessPoints,
    required this.currentStreak,
    required this.longestStreak,
    required this.fitnessLevelTier,
    required this.avatarStyle,
  });

  final int id;
  final int userId;
  final int? age;
  final String? gender;
  final double? heightCm;
  final double? weightKg;
  final double? targetWeightKg;
  final String fitnessLevel;
  final String workoutLocation;
  final List<String> availableEquipment;
  final int workoutDurationMin;
  final String preferredExerciseTime;
  final String dietaryPreference;
  final List<String> foodAllergies;
  final double? dailyFoodBudgetInr;
  final String sleepScheduleBed;
  final String sleepScheduleWake;
  final String activityLevel;
  final List<String> exerciseLimitations;
  final String? injuriesOrRestrictions;
  final bool autoSchedulingEnabled;
  final bool requireMajorChangeApproval;
  final int fitnessPoints;
  final int currentStreak;
  final int longestStreak;
  final int fitnessLevelTier;
  final String avatarStyle;

  factory ProfileModel.fromJson(Map<String, dynamic> json) {
    return ProfileModel(
      id: json['id'] as int,
      userId: json['user_id'] as int,
      age: json['age'] as int?,
      gender: json['gender'] as String?,
      heightCm: (json['height_cm'] as num?)?.toDouble(),
      weightKg: (json['weight_kg'] as num?)?.toDouble(),
      targetWeightKg: (json['target_weight_kg'] as num?)?.toDouble(),
      fitnessLevel: json['fitness_level'] as String? ?? 'beginner',
      workoutLocation: json['workout_location'] as String? ?? 'home',
      availableEquipment: List<String>.from(json['available_equipment'] ?? const []),
      workoutDurationMin: json['workout_duration_min'] as int? ?? 30,
      preferredExerciseTime: json['preferred_exercise_time'] as String? ?? 'morning',
      dietaryPreference: json['dietary_preference'] as String? ?? 'balanced',
      foodAllergies: List<String>.from(json['food_allergies'] ?? const []),
      dailyFoodBudgetInr: (json['daily_food_budget_inr'] as num?)?.toDouble(),
      sleepScheduleBed: json['sleep_schedule_bed'] as String? ?? '22:30',
      sleepScheduleWake: json['sleep_schedule_wake'] as String? ?? '06:30',
      activityLevel: json['activity_level'] as String? ?? 'moderate',
      exerciseLimitations: List<String>.from(json['exercise_limitations'] ?? const []),
      injuriesOrRestrictions: json['injuries_or_restrictions'] as String?,
      autoSchedulingEnabled: json['auto_scheduling_enabled'] as bool? ?? true,
      requireMajorChangeApproval:
          json['require_major_change_approval'] as bool? ?? true,
      fitnessPoints: json['fitness_points'] as int? ?? 0,
      currentStreak: json['current_streak'] as int? ?? 0,
      longestStreak: json['longest_streak'] as int? ?? 0,
      fitnessLevelTier: json['fitness_level_tier'] as int? ?? 1,
      avatarStyle: json['avatar_style'] as String? ?? 'kinetic_spark',
    );
  }
}

class RoutineModel {
  const RoutineModel({
    required this.id,
    required this.title,
    required this.category,
    required this.startTime,
    required this.endTime,
    required this.daysOfWeek,
    required this.isFixed,
    required this.priority,
  });

  final int id;
  final String title;
  final String category;
  final String startTime;
  final String endTime;
  final List<int> daysOfWeek;
  final bool isFixed;
  final int priority;

  factory RoutineModel.fromJson(Map<String, dynamic> json) {
    return RoutineModel(
      id: json['id'] as int,
      title: json['title'] as String,
      category: json['category'] as String,
      startTime: json['start_time'] as String,
      endTime: json['end_time'] as String,
      daysOfWeek: List<int>.from(json['days_of_week'] ?? const []),
      isFixed: json['is_fixed'] as bool? ?? false,
      priority: json['priority'] as int? ?? 2,
    );
  }
}
