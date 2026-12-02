import 'dart:async';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/fitlife_tokens.dart';
import '../../../core/widgets/glass_card.dart';
import '../../../core/widgets/state_views.dart';
import '../../core/fitlife_providers.dart';
import '../auth/auth_provider.dart';

class HealthHubScreen extends ConsumerStatefulWidget {
  const HealthHubScreen({super.key});

  @override
  ConsumerState<HealthHubScreen> createState() => _HealthHubScreenState();
}

class _HealthHubScreenState extends ConsumerState<HealthHubScreen> {
  Map<String, dynamic>? _activity;
  Map<String, dynamic>? _sleep;
  Map<String, dynamic>? _devices;
  Map<String, dynamic>? _weeklyReport;
  List<Map<String, dynamic>> _weights = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final repo = ref.read(fitLifeRepositoryProvider);
      final results = await Future.wait([
        repo.getActivitySummary(),
        repo.getSleepTrends(),
        repo.getDevices(),
        repo.getWeeklyReport(),
        repo.getBodyMeasurements(),
      ]);
      if (!mounted) return;
      setState(() {
        _activity = results[0] as Map<String, dynamic>;
        _sleep = results[1] as Map<String, dynamic>;
        _devices = results[2] as Map<String, dynamic>;
        _weeklyReport = results[3] as Map<String, dynamic>;
        _weights = results[4] as List<Map<String, dynamic>>;
        _loading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _loading = false;
        });
      }
    }
  }

  Future<void> _logSleepDialog() async {
    double hours = 7.5;
    int quality = 80;
    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: const Text('Log Sleep (Manual)'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Duration: ${hours.toStringAsFixed(1)} hours'),
              Slider(
                value: hours,
                min: 3,
                max: 12,
                divisions: 18,
                onChanged: (v) => setD(() => hours = v),
              ),
              Text('Quality Score: $quality%'),
              Slider(
                value: quality.toDouble(),
                min: 20,
                max: 100,
                divisions: 16,
                onChanged: (v) => setD(() => quality = v.round()),
              ),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancel')),
            FilledButton(
              onPressed: () async {
                await ref
                    .read(fitLifeRepositoryProvider)
                    .logSleep(hours, quality);
                ref.invalidate(dashboardProvider);
                if (ctx.mounted) Navigator.pop(ctx);
                _load();
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _logStepsDialog() async {
    final ctrl = TextEditingController(text: '6500');
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Log Steps & Activity'),
        content: TextField(
          controller: ctrl,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Steps Today'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            onPressed: () async {
              final steps = int.tryParse(ctrl.text) ?? 0;
              await ref
                  .read(fitLifeRepositoryProvider)
                  .logActivity(steps, (steps / 100).round());
              ref.invalidate(dashboardProvider);
              if (ctx.mounted) Navigator.pop(ctx);
              _load();
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  void _openBreathingModal() {
    showDialog(
      context: context,
      builder: (_) => const _BreathingExerciseDialog(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider).user;
    if (user != null && !user.hasFeature('health_tracking')) {
      return Scaffold(
        appBar: AppBar(title: const Text('Health')),
        body: const FeaturePausedView(featureName: 'Health'),
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: const Text('Health'),
        actions: [
          IconButton(
            tooltip: 'Breathing Exercise',
            icon: const Icon(Icons.self_improvement_rounded),
            onPressed: _openBreathingModal,
          ),
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _load,
          ),
        ],
      ),
      body: _loading
          ? const Padding(
              padding: EdgeInsets.all(FitTokens.s16),
              child: FitSkeletonBox(height: 220),
            )
          : _error != null
              ? Center(
                  child: FitErrorState(message: _error!, onRetry: _load),
                )
              : ListView(
                  padding: const EdgeInsets.all(FitTokens.s16),
                  children: [
                    if (_weeklyReport != null) ...[
                      GlassCard(
                        accentBorder:
                            FitTokens.electricLime.withValues(alpha: 0.35),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('AI Weekly Fitness Report',
                                style: Theme.of(context).textTheme.titleMedium),
                            const SizedBox(height: 6),
                            Text(_weeklyReport!['ai_summary'] as String),
                          ],
                        ),
                      ),
                      const SizedBox(height: FitTokens.s16),
                    ],

                    Row(
                      children: [
                        Expanded(
                          child: GlassCard(
                            onTap: _logStepsDialog,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('7-Day Steps'),
                                const SizedBox(height: 6),
                                Text(
                                  '${_activity?['total_steps'] ?? 0}',
                                  style:
                                      Theme.of(context).textTheme.headlineMedium,
                                ),
                                const Text('Tap to log activity'),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: FitTokens.s12),
                        Expanded(
                          child: GlassCard(
                            onTap: _logSleepDialog,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('Avg Sleep'),
                                const SizedBox(height: 6),
                                Text(
                                  '${_sleep?['avg_hours'] ?? 0}h',
                                  style:
                                      Theme.of(context).textTheme.headlineMedium,
                                ),
                                const Text('Tap to log sleep'),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: FitTokens.s16),

                    // Weight Trend Chart
                    GlassCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Body Weight Trend (kg)',
                              style: Theme.of(context).textTheme.titleMedium),
                          const SizedBox(height: FitTokens.s16),
                          if (_weights.isEmpty)
                            const Text(
                                'No weight entries yet. Record your weight from Home Quick Actions.')
                          else
                            SizedBox(
                              height: 150,
                              child: LineChart(
                                LineChartData(
                                  gridData: const FlGridData(show: false),
                                  borderData: FlBorderData(show: false),
                                  titlesData: const FlTitlesData(
                                    topTitles: AxisTitles(
                                        sideTitles:
                                            SideTitles(showTitles: false)),
                                    rightTitles: AxisTitles(
                                        sideTitles:
                                            SideTitles(showTitles: false)),
                                  ),
                                  lineBarsData: [
                                    LineChartBarData(
                                      isCurved: true,
                                      color: FitTokens.electricLime,
                                      barWidth: 3,
                                      spots: _weights
                                          .asMap()
                                          .entries
                                          .map((e) => FlSpot(
                                                e.key.toDouble(),
                                                (e.value['weight_kg'] as num)
                                                    .toDouble(),
                                              ))
                                          .toList(),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: FitTokens.s16),

                    // Connected Health Platforms (Consent-gated)
                    GlassCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Health Connect, HealthKit & Wearables',
                              style: Theme.of(context).textTheme.titleMedium),
                          const SizedBox(height: 4),
                          const Text(
                            'FitLife never fabricates sensor data. Grant device permissions on Android/iOS to sync measured metrics.',
                            style: TextStyle(fontSize: 12.5),
                          ),
                          const SizedBox(height: FitTokens.s12),
                          ...List<Map<String, dynamic>>.from(
                                  _devices?['supported_platforms'] as List? ??
                                      const [])
                              .map((p) {
                            final connectedList = List<Map<String, dynamic>>.from(
                                _devices?['devices'] as List? ?? const []);
                            final active = connectedList.any((d) =>
                                d['platform'] == p['platform'] &&
                                d['consent_granted'] == true);
                            return SwitchListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(p['label'] as String),
                              subtitle: Text(active
                                  ? 'Consent granted (awaiting native sensor sync)'
                                  : 'Disconnected'),
                              value: active,
                              onChanged: (val) async {
                                await ref
                                    .read(fitLifeRepositoryProvider)
                                    .connectDevice(
                                      p['platform'] as String,
                                      p['label'] as String,
                                      val,
                                    );
                                _load();
                              },
                            );
                          }),
                        ],
                      ),
                    ),
                    const SizedBox(height: FitTokens.s16),

                    // Mood & Breathing Wellness Tools
                    GlassCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Mindfulness & Recovery Tools',
                              style: Theme.of(context).textTheme.titleMedium),
                          const SizedBox(height: FitTokens.s12),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              ActionChip(
                                avatar: const Icon(Icons.air_rounded,
                                    color: FitTokens.hydrationCyan),
                                label: const Text('4-7-8 Breathing'),
                                onPressed: _openBreathingModal,
                              ),
                              ActionChip(
                                avatar: const Icon(Icons.mood_rounded,
                                    color: FitTokens.electricLime),
                                label: const Text('Log Mood: Calm'),
                                onPressed: () async {
                                  await ref
                                      .read(fitLifeRepositoryProvider)
                                      .logMood(4, 'calm');
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                          content: Text('Mood logged!')),
                                    );
                                  }
                                },
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
    );
  }
}

class _BreathingExerciseDialog extends StatefulWidget {
  const _BreathingExerciseDialog();

  @override
  State<_BreathingExerciseDialog> createState() =>
      _BreathingExerciseDialogState();
}

class _BreathingExerciseDialogState extends State<_BreathingExerciseDialog> {
  int _sec = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _sec = (_sec + 1) % 19);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final phase = _sec < 4
        ? 'Inhale gently (${4 - _sec}s)'
        : (_sec < 11
            ? 'Hold breath (${11 - _sec}s)'
            : 'Exhale slowly (${19 - _sec}s)');
    return AlertDialog(
      title: const Text('4-7-8 Relaxation Breathing'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.spa_rounded, size: 52, color: FitTokens.softViolet),
          const SizedBox(height: FitTokens.s16),
          Text(phase, style: Theme.of(context).textTheme.titleLarge),
        ],
      ),
      actions: [
        FilledButton(
            onPressed: () => Navigator.pop(context), child: const Text('Done')),
      ],
    );
  }
}
