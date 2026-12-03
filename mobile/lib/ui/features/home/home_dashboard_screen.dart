import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/fitlife_tokens.dart';
import '../../../core/widgets/glass_card.dart';
import '../../../core/widgets/progress_ring.dart';
import '../../../core/widgets/state_views.dart';
import '../../../core/widgets/web_layout.dart';
import '../../../l10n/app_localizations.dart';
import '../../core/fitlife_providers.dart';
import '../../core/notification_bell_sheet.dart';
import '../auth/auth_provider.dart';

class HomeDashboardScreen extends ConsumerWidget {
  const HomeDashboardScreen({super.key});

  String _greeting(AppLocalizations l10n) {
    final h = DateTime.now().hour;
    if (h < 12) return l10n.goodMorning;
    if (h < 17) return l10n.goodAfternoon;
    return l10n.goodEvening;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final dashAsync = ref.watch(dashboardProvider);
    final planAsync = ref.watch(dailyPlanProvider);
    final user = ref.watch(authProvider).user;
    final canScanEquip = user?.hasFeature('equipment_scanner') ?? true;
    final canTrainer = user?.hasFeature('personal_trainer') ?? true;
    final canCoach = user?.hasFeature('ai_coach') ?? true;
    final canNutrition = user?.hasFeature('nutrition_scanner') ?? true;

    return Scaffold(
      appBar: AppBar(
        title: const Text('FITLIFE AI'),
        actions: [
          const NotificationBellButton(),
          IconButton(
            tooltip: l10n.morningCheckIn,
            icon: const Icon(Icons.wb_sunny_outlined),
            onPressed: () => _showMorningCheckinDialog(context, ref),
          ),
          IconButton(
            tooltip: l10n.eveningReview,
            icon: const Icon(Icons.nights_stay_outlined),
            onPressed: () => _showEveningReviewDialog(context, ref),
          ),
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: () {
              ref.read(authProvider.notifier).refreshCurrentUser();
              ref.invalidate(dashboardProvider);
              ref.invalidate(dailyPlanProvider);
            },
          ),
        ],
      ),
      body: dashAsync.when(
        loading: () => ListView(
          padding: const EdgeInsets.all(FitTokens.s16),
          children: const [
            FitSkeletonBox(height: 150, borderRadius: FitTokens.r24),
            SizedBox(height: FitTokens.s16),
            FitSkeletonBox(height: 110, borderRadius: FitTokens.r20),
            SizedBox(height: FitTokens.s16),
            FitSkeletonBox(height: 160, borderRadius: FitTokens.r20),
          ],
        ),
        error: (err, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(FitTokens.s24),
            child: FitErrorState(
              message: 'Could not load dashboard: $err',
              onRetry: () => ref.invalidate(dashboardProvider),
            ),
          ),
        ),
        data: (dash) {
          final scoreMap = Map<String, dynamic>.from(dash['fitness_score'] as Map);
          final score = (scoreMap['score'] as num).toInt();
          final nutrition = Map<String, dynamic>.from(dash['nutrition'] as Map);
          final workout = dash['today_workout'] as Map<String, dynamic>?;
          final sleep = dash['sleep'] as Map<String, dynamic>?;
          final tasks = Map<String, dynamic>.from(dash['daily_tasks'] as Map);
          final gamification =
              Map<String, dynamic>.from(dash['gamification'] as Map);
          final waterMl = (dash['water_ml'] as num).toInt();
          final waterTarget = (dash['water_target_ml'] as num).toInt();
          final steps = (dash['steps'] as num).toInt();
          final isWeb = useWebsiteLayout(context);

          final scoreHeroCard = GlassCard(
            tintColor: FitTokens.electricLime,
            accentBorder: FitTokens.electricLime.withValues(alpha: 0.42),
            onTap: () => _showScoreExplanation(context, scoreMap),
            child: Row(
              children: [
                AnimatedProgressRing(
                  progress: score / 100.0,
                  size: 92,
                  strokeWidth: 10,
                  color: FitTokens.electricLime,
                  secondaryColor: FitTokens.softViolet,
                  center: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '$score',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      Text('SCORE',
                          style: Theme.of(context)
                              .textTheme
                              .labelMedium
                              ?.copyWith(fontSize: 10)),
                    ],
                  ),
                ),
                const SizedBox(width: FitTokens.s16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(l10n.fitnessScore,
                          style: Theme.of(context).textTheme.titleLarge),
                      const SizedBox(height: 4),
                      Text(
                        'Tap for score details',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                      const SizedBox(height: FitTokens.s8),
                      Text(
                        'Tasks: ${tasks['completed']}/${tasks['total']} done',
                        style: const TextStyle(
                          color: FitTokens.electricLime,
                          fontWeight: FontWeight.w600,
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );

          final quickActionWidgets = <Widget>[
            _QuickActionChip(
              icon: Icons.play_arrow_rounded,
              label: l10n.startWorkout,
              color: FitTokens.electricLime,
              onTap: () => context.go('/workout'),
            ),
            if (canScanEquip)
              _QuickActionChip(
                icon: Icons.qr_code_scanner_rounded,
                label: 'Scan Equipment',
                color: FitTokens.hydrationCyan,
                onTap: () => context.push('/equipment-scan'),
              ),
            if (canTrainer)
              _QuickActionChip(
                icon: Icons.record_voice_over_rounded,
                label: 'Trainer Voice',
                color: FitTokens.softViolet,
                onTap: () => context.push('/trainer'),
              ),
            if (canNutrition)
              _QuickActionChip(
                icon: Icons.camera_alt_outlined,
                label: l10n.scanFood,
                color: FitTokens.softViolet,
                onTap: () => context.go('/nutrition'),
              ),
            _QuickActionChip(
              icon: Icons.water_drop_outlined,
              label: '+250ml Water',
              color: FitTokens.hydrationCyan,
              onTap: () async {
                await ref.read(fitLifeRepositoryProvider).addWater(250);
                ref.invalidate(dashboardProvider);
              },
            ),
            _QuickActionChip(
              icon: Icons.monitor_weight_outlined,
              label: l10n.recordWeight,
              color: FitTokens.emeraldSuccess,
              onTap: () => _showWeightDialog(context, ref),
            ),
            if (canCoach) ...[
              _QuickActionChip(
                icon: Icons.auto_awesome_rounded,
                label: l10n.askAiCoach,
                color: FitTokens.recoveryAmber,
                onTap: () => context.go('/coach'),
              ),
              _QuickActionChip(
                icon: Icons.calendar_today_outlined,
                label: l10n.viewSchedule,
                color: FitTokens.electricLime,
                onTap: () => context.go('/coach'),
              ),
            ],
          ];

          final metricsGridSection = Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: GlassCard(
                      tintColor: FitTokens.recoveryAmber,
                      onTap: () => context.go('/nutrition'),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Row(
                            children: [
                              Icon(Icons.local_fire_department_rounded,
                                  color: FitTokens.recoveryAmber, size: 18),
                              SizedBox(width: 6),
                              Text('Calories'),
                            ],
                          ),
                          const SizedBox(height: FitTokens.s8),
                          Text(
                            '${(nutrition['calories_consumed'] as num).round()}',
                            style: Theme.of(context).textTheme.headlineMedium,
                          ),
                          Text(
                            'of ${(nutrition['calories_target'] as num).round()} kcal',
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: FitTokens.s12),
                  Expanded(
                    child: GlassCard(
                      tintColor: FitTokens.hydrationCyan,
                      onTap: () async {
                        await ref.read(fitLifeRepositoryProvider).addWater(250);
                        ref.invalidate(dashboardProvider);
                      },
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Row(
                            children: [
                              Icon(Icons.water_drop_rounded,
                                  color: FitTokens.hydrationCyan, size: 18),
                              SizedBox(width: 6),
                              Text('Water'),
                            ],
                          ),
                          const SizedBox(height: FitTokens.s8),
                          Text(
                            '$waterMl ml',
                            style: Theme.of(context).textTheme.headlineMedium,
                          ),
                          Text(
                            'Target $waterTarget ml (+tap)',
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: FitTokens.s12),
              Row(
                children: [
                  Expanded(
                    child: GlassCard(
                      onTap: () => context.go('/health'),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text('Steps'),
                              DataProvenancePill(
                                source: dash['steps_provenance'] as String? ?? 'manual',
                              ),
                            ],
                          ),
                          const SizedBox(height: FitTokens.s8),
                          Text('$steps',
                              style: Theme.of(context).textTheme.headlineMedium),
                          Text('Recorded today',
                              style: Theme.of(context).textTheme.bodyMedium),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: FitTokens.s12),
                  Expanded(
                    child: GlassCard(
                      onTap: () => context.go('/health'),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text('Sleep'),
                              if (sleep != null)
                                DataProvenancePill(
                                    source: sleep['provenance'] as String),
                            ],
                          ),
                          const SizedBox(height: FitTokens.s8),
                          Text(
                            sleep != null
                                ? '${(sleep['duration_hours'] as num).toStringAsFixed(1)}h'
                                : '--',
                            style: Theme.of(context).textTheme.headlineMedium,
                          ),
                          Text(
                            sleep != null
                                ? 'Quality ${sleep['quality_score']}%'
                                : 'Tap to log sleep',
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ],
          );

          final workoutCardSection = GlassCard(
            onTap: () => context.go('/workout'),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(FitTokens.s12),
                  decoration: BoxDecoration(
                    color: FitTokens.electricLime.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(FitTokens.r16),
                  ),
                  child: const Icon(Icons.fitness_center_rounded,
                      color: FitTokens.electricLime),
                ),
                const SizedBox(width: FitTokens.s12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        workout?['title'] ?? 'Generate Today\'s Workout',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      Text(
                        workout != null
                            ? '${workout['status']} • ${workout['intensity']} • ${workout['duration_min']} min'
                            : 'Ready in Workouts',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right_rounded),
              ],
            ),
          );

          final dailyTimelineSection = planAsync.when(
            loading: () => const FitSkeletonBox(height: 120),
            error: (_, _) => const SizedBox.shrink(),
            data: (plan) {
              final activities = List<Map<String, dynamic>>.from(
                  plan['activities'] as List? ?? const []);
              return GlassCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(l10n.dailyIntelligence,
                            style: Theme.of(context).textTheme.titleMedium),
                        TextButton(
                          onPressed: () => context.go('/coach'),
                          child: const Text('Manage'),
                        ),
                      ],
                    ),
                    Text(
                      plan['summary'] as String? ?? '',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: FitTokens.s12),
                    ...activities.take(4).map((a) {
                      final done = a['status'] == 'completed';
                      return ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(
                          done
                              ? Icons.check_circle_rounded
                              : Icons.radio_button_unchecked_rounded,
                          color: done
                              ? FitTokens.emeraldSuccess
                              : FitTokens.textSecondaryDark,
                        ),
                        title: Text(a['activity_title'] as String),
                        subtitle: Text(
                          '${(a['start_time'] as String).substring(0, 5)} – ${(a['end_time'] as String).substring(0, 5)}',
                        ),
                        onTap: () async {
                          await ref
                              .read(fitLifeRepositoryProvider)
                              .updateActivityStatus(
                                a['id'] as int,
                                done ? 'pending' : 'completed',
                              );
                          ref.invalidate(dailyPlanProvider);
                          ref.invalidate(dashboardProvider);
                        },
                      );
                    }),
                  ],
                ),
              );
            },
          );

          final breakdownChartSection = GlassCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Fitness Score Breakdown',
                    style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: FitTokens.s16),
                SizedBox(
                  height: 150,
                  child: BarChart(
                    BarChartData(
                      maxY: 25,
                      gridData: const FlGridData(show: false),
                      borderData: FlBorderData(show: false),
                      titlesData: FlTitlesData(
                        topTitles: const AxisTitles(
                            sideTitles: SideTitles(showTitles: false)),
                        rightTitles: const AxisTitles(
                            sideTitles: SideTitles(showTitles: false)),
                        leftTitles: const AxisTitles(
                            sideTitles: SideTitles(showTitles: false)),
                        bottomTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            getTitlesWidget: (val, _) {
                              const labels = [
                                'Workout',
                                'Water',
                                'Nutrition',
                                'Sleep'
                              ];
                              return Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Text(labels[val.toInt()],
                                    style: const TextStyle(fontSize: 11)),
                              );
                            },
                          ),
                        ),
                      ),
                      barGroups: [
                        _bar(0, (scoreMap['breakdown']['workout'] as num).toDouble(), FitTokens.electricLime),
                        _bar(1, (scoreMap['breakdown']['hydration'] as num).toDouble(), FitTokens.hydrationCyan),
                        _bar(2, (scoreMap['breakdown']['nutrition'] as num).toDouble(), FitTokens.softViolet),
                        _bar(3, (scoreMap['breakdown']['sleep'] as num).toDouble(), FitTokens.emeraldSuccess),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );

          return RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(dashboardProvider);
              ref.invalidate(dailyPlanProvider);
            },
            child: isWeb
                ? SingleChildScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    child: WebPageContainer(
                      maxWidth: 1160,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${_greeting(l10n)}, ${dash['user_name']}',
                            style: Theme.of(context).textTheme.headlineMedium,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${dash['date']} • Streak ${gamification['streak']}d • ${gamification['points']} pts (Lv.${gamification['level']})',
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                          const SizedBox(height: FitTokens.s16),
                          Wrap(
                            spacing: FitTokens.s8,
                            runSpacing: FitTokens.s8,
                            children: quickActionWidgets,
                          ),
                          const SizedBox(height: FitTokens.s24),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                flex: 5,
                                child: Column(
                                  children: [
                                    scoreHeroCard,
                                    const SizedBox(height: FitTokens.s16),
                                    metricsGridSection,
                                  ],
                                ),
                              ),
                              const SizedBox(width: FitTokens.s20),
                              Expanded(
                                flex: 6,
                                child: Column(
                                  children: [
                                    workoutCardSection,
                                    const SizedBox(height: FitTokens.s16),
                                    dailyTimelineSection,
                                    const SizedBox(height: FitTokens.s16),
                                    breakdownChartSection,
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  )
                : ListView(
                    padding: const EdgeInsets.all(FitTokens.s16),
                    children: [
                      Text(
                        '${_greeting(l10n)}, ${dash['user_name']}',
                        style: Theme.of(context).textTheme.headlineMedium,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${dash['date']} • Streak ${gamification['streak']}d • ${gamification['points']} pts (Lv.${gamification['level']})',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                      const SizedBox(height: FitTokens.s16),
                      scoreHeroCard,
                      const SizedBox(height: FitTokens.s16),
                      Text(l10n.quickActions,
                          style: Theme.of(context).textTheme.titleMedium),
                      const SizedBox(height: FitTokens.s8),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(children: quickActionWidgets),
                      ),
                      const SizedBox(height: FitTokens.s16),
                      metricsGridSection,
                      const SizedBox(height: FitTokens.s16),
                      workoutCardSection,
                      const SizedBox(height: FitTokens.s16),
                      dailyTimelineSection,
                      const SizedBox(height: FitTokens.s16),
                      breakdownChartSection,
                    ],
                  ),
          );
        },
      ),
    );
  }

  BarChartGroupData _bar(int x, double y, Color color) {
    return BarChartGroupData(
      x: x,
      barRods: [
        BarChartRodData(
          toY: y,
          width: 22,
          color: color,
          borderRadius: BorderRadius.circular(8),
        ),
      ],
    );
  }

  void _showScoreExplanation(BuildContext context, Map<String, dynamic> scoreMap) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Fitness Score: ${scoreMap['score']}/100'),
        content: Text(scoreMap['explanation'] as String),
        actions: [
          FilledButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Got it')),
        ],
      ),
    );
  }

  Future<void> _showWeightDialog(BuildContext context, WidgetRef ref) async {
    final ctrl = TextEditingController();
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Record Weight'),
        content: TextField(
          controller: ctrl,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Weight (kg)'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            onPressed: () async {
              final w = double.tryParse(ctrl.text);
              if (w != null && w > 20) {
                await ref.read(fitLifeRepositoryProvider).logWeight(w);
                ref.invalidate(dashboardProvider);
              }
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  Future<void> _showMorningCheckinDialog(
      BuildContext context, WidgetRef ref) async {
    int sleepQ = 4;
    int soreness = 2;
    int avail = 30;
    String mood = 'energized';
    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: const Text('Morning Check-In'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Sleep Quality: $sleepQ/5'),
              Slider(
                value: sleepQ.toDouble(),
                min: 1,
                max: 5,
                divisions: 4,
                onChanged: (v) => setD(() => sleepQ = v.round()),
              ),
              Text('Muscle Soreness: $soreness/5'),
              Slider(
                value: soreness.toDouble(),
                min: 1,
                max: 5,
                divisions: 4,
                onChanged: (v) => setD(() => soreness = v.round()),
              ),
              Text('Time Available: $avail min'),
              Slider(
                value: avail.toDouble(),
                min: 15,
                max: 75,
                divisions: 4,
                onChanged: (v) => setD(() => avail = v.round()),
              ),
              DropdownButtonFormField<String>(
                initialValue: mood,
                decoration: const InputDecoration(labelText: 'How are you feeling?'),
                items: const [
                  DropdownMenuItem(value: 'energized', child: Text('Energized')),
                  DropdownMenuItem(value: 'calm', child: Text('Calm')),
                  DropdownMenuItem(value: 'tired', child: Text('Tired')),
                  DropdownMenuItem(value: 'stressed', child: Text('Stressed')),
                ],
                onChanged: (v) => setD(() => mood = v ?? 'energized'),
              ),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancel')),
            FilledButton(
              onPressed: () async {
                final res = await ref
                    .read(fitLifeRepositoryProvider)
                    .submitMorningCheckin({
                  'sleep_quality': sleepQ,
                  'mood_feeling': mood,
                  'available_minutes': avail,
                  'muscle_soreness': soreness,
                  'energy_level': sleepQ,
                });
                ref.invalidate(dailyPlanProvider);
                ref.invalidate(todayWorkoutProvider);
                ref.invalidate(dashboardProvider);
                if (ctx.mounted) {
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(res['summary'] as String)),
                  );
                }
              },
              child: const Text('Adapt My Day'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showEveningReviewDialog(
      BuildContext context, WidgetRef ref) async {
    int energy = 3;
    final noteCtrl = TextEditingController();
    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: const Text('Evening Review'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Evening Energy: $energy/5'),
              Slider(
                value: energy.toDouble(),
                min: 1,
                max: 5,
                divisions: 4,
                onChanged: (v) => setD(() => energy = v.round()),
              ),
              TextField(
                controller: noteCtrl,
                decoration: const InputDecoration(
                    labelText: 'Reflection note (optional)'),
              ),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancel')),
            FilledButton(
              onPressed: () async {
                final res = await ref
                    .read(fitLifeRepositoryProvider)
                    .submitEveningReview({
                  'evening_energy': energy,
                  'reflection_note': noteCtrl.text.trim(),
                });
                if (ctx.mounted) {
                  Navigator.pop(ctx);
                  final recs = List<String>.from(
                      res['tomorrow_recommendations'] as List? ?? const []);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(recs.isNotEmpty
                          ? recs.first
                          : 'Evening review saved!'),
                    ),
                  );
                }
              },
              child: const Text('Save Review'),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickActionChip extends StatelessWidget {
  const _QuickActionChip({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: FitTokens.s8),
      child: GlassPill(
        icon: icon,
        label: label,
        accentColor: color,
        onTap: onTap,
      ),
    );
  }
}
