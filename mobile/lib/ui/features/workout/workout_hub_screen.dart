import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/services/music_player_service.dart';
import '../../../core/theme/fitlife_tokens.dart';
import '../../../core/widgets/glass_card.dart';
import '../../../core/widgets/state_views.dart';
import '../../core/fitlife_providers.dart';
import '../auth/auth_provider.dart';
import 'music_session_sheet.dart';

class WorkoutHubScreen extends ConsumerStatefulWidget {
  const WorkoutHubScreen({super.key});

  @override
  ConsumerState<WorkoutHubScreen> createState() => _WorkoutHubScreenState();
}

class _WorkoutHubScreenState extends ConsumerState<WorkoutHubScreen> {
  String _scope = 'daily';
  bool _generating = false;

  Future<void> _regenerate(String scope) async {
    setState(() {
      _scope = scope;
      _generating = true;
    });
    try {
      await ref.read(fitLifeRepositoryProvider).generateWorkouts(scope: scope);
      ref.invalidate(todayWorkoutProvider);
      ref.invalidate(dashboardProvider);
    } finally {
      if (mounted) setState(() => _generating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final planAsync = ref.watch(todayWorkoutProvider);
    final user = ref.watch(authProvider).user;
    final canScanEquip = user?.hasFeature('equipment_scanner') ?? true;
    final canTrainer = user?.hasFeature('personal_trainer') ?? true;
    final canMusic = user?.hasFeature('music_session') ?? true;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Workouts'),
        actions: [
          if (canScanEquip)
            IconButton(
              tooltip: 'Scan Equipment',
              icon: const Icon(Icons.qr_code_scanner_rounded),
              onPressed: () => context.push('/equipment-scan'),
            ),
          if (canTrainer)
            IconButton(
              tooltip: 'Personal Trainer',
              icon: const Icon(Icons.record_voice_over_rounded),
              onPressed: () => context.push('/trainer'),
            ),
          if (canMusic)
            IconButton(
              tooltip: 'Music Session',
              icon: const Icon(Icons.music_note_rounded),
              onPressed: () => showMusicSessionSheet(context),
            ),
          IconButton(
            tooltip: 'Pose Coach',
            icon: const Icon(Icons.accessibility_new_rounded),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const PoseCoachScreen()),
            ),
          ),
        ],
      ),
      body: planAsync.when(
        loading: () => const Padding(
          padding: EdgeInsets.all(FitTokens.s16),
          child: FitSkeletonBox(height: 220, borderRadius: FitTokens.r20),
        ),
        error: (err, _) => Center(
          child: FitErrorState(
            message: 'Could not load workout plan: $err',
            onRetry: () => ref.invalidate(todayWorkoutProvider),
          ),
        ),
        data: (plan) {
          final exercises = List<Map<String, dynamic>>.from(
              plan['exercises'] as List? ?? const []);
          return ListView(
            padding: const EdgeInsets.all(FitTokens.s16),
            children: [
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'daily', label: Text('Daily')),
                  ButtonSegment(value: 'weekly', label: Text('Weekly')),
                  ButtonSegment(value: 'monthly', label: Text('Monthly')),
                ],
                selected: {_scope},
                onSelectionChanged: (s) => _regenerate(s.first),
              ),
              const SizedBox(height: FitTokens.s16),
              GlassCard(
                accentBorder: FitTokens.electricLime.withValues(alpha: 0.4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            plan['title'] as String,
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                        ),
                        Chip(label: Text('${plan['intensity']}'.toUpperCase())),
                      ],
                    ),
                    const SizedBox(height: FitTokens.s8),
                    Text(
                      plan['adaptation_reason'] as String? ?? '',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: FitTokens.s16),
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: _generating
                                ? null
                                : () => Navigator.of(context).push(
                                      MaterialPageRoute(
                                        builder: (_) =>
                                            WorkoutPlayerScreen(plan: plan),
                                      ),
                                    ),
                            icon: const Icon(Icons.play_arrow_rounded),
                            label: const Text('Start Guided Session'),
                          ),
                        ),
                        const SizedBox(width: FitTokens.s8),
                        IconButton.outlined(
                          tooltip: 'Pose Analysis',
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute(
                                builder: (_) => const PoseCoachScreen()),
                          ),
                          icon: const Icon(Icons.videocam_outlined),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (canScanEquip || canTrainer) ...[
                const SizedBox(height: FitTokens.s16),
                Row(
                  children: [
                    if (canScanEquip)
                      Expanded(
                        child: GlassCard(
                          tintColor: FitTokens.hydrationCyan,
                          onTap: () => context.push('/equipment-scan'),
                          child: const Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(Icons.qr_code_scanner_rounded,
                                  color: FitTokens.hydrationCyan),
                              SizedBox(height: 6),
                              Text(
                                'Scan Equipment',
                                style: TextStyle(fontWeight: FontWeight.w700),
                              ),
                              Text(
                                'Workouts & calories',
                                style: TextStyle(fontSize: 12),
                              ),
                            ],
                          ),
                        ),
                      ),
                    if (canScanEquip && canTrainer)
                      const SizedBox(width: FitTokens.s12),
                    if (canTrainer)
                      Expanded(
                        child: GlassCard(
                          tintColor: FitTokens.softViolet,
                          onTap: () => context.push('/trainer'),
                          child: const Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(Icons.record_voice_over_rounded,
                                  color: FitTokens.softViolet),
                              SizedBox(height: 6),
                              Text(
                                'Personal Trainer',
                                style: TextStyle(fontWeight: FontWeight.w700),
                              ),
                              Text(
                                'Voice coach & boost',
                                style: TextStyle(fontSize: 12),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ],
              if (canMusic) ...[
                const SizedBox(height: FitTokens.s16),
                const MusicSessionCard(compact: true),
              ],
              const SizedBox(height: FitTokens.s16),
              Text('Workout Steps',
                  style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: FitTokens.s8),
              ...exercises.map((item) {
                final ex = Map<String, dynamic>.from(item['exercise'] as Map);
                final skipped = item['is_skipped'] as bool? ?? false;
                return Padding(
                  padding: const EdgeInsets.only(bottom: FitTokens.s12),
                  child: GlassCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: FitTokens.softViolet.withValues(alpha: 0.16),
                                borderRadius:
                                    BorderRadius.circular(FitTokens.rPill),
                              ),
                              child: Text(
                                '${item['phase']}'.toUpperCase(),
                                style: const TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    color: FitTokens.softViolet),
                              ),
                            ),
                            const SizedBox(width: FitTokens.s8),
                            Expanded(
                              child: Text(
                                ex['name'] as String,
                                style: Theme.of(context)
                                    .textTheme
                                    .titleMedium
                                    ?.copyWith(
                                      decoration: skipped
                                          ? TextDecoration.lineThrough
                                          : null,
                                    ),
                              ),
                            ),
                            PopupMenuButton<String>(
                              onSelected: (action) async {
                                final repo =
                                    ref.read(fitLifeRepositoryProvider);
                                if (action == 'replace') {
                                  await repo.replaceExercise(
                                      plan['id'] as int, item['id'] as int);
                                } else if (action == 'skip') {
                                  await repo.skipExercise(
                                      plan['id'] as int, item['id'] as int);
                                }
                                ref.invalidate(todayWorkoutProvider);
                              },
                              itemBuilder: (_) => const [
                                PopupMenuItem(
                                    value: 'replace',
                                    child: Text('Replace Exercise')),
                                PopupMenuItem(
                                    value: 'skip',
                                    child: Text('Skip Exercise')),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: FitTokens.s8),
                        Text(
                          '${item['sets']} sets × ${item['reps']} reps • Rest ${item['rest_sec']}s • Target: ${(ex['target_muscles'] as List).join(', ')}',
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                        const SizedBox(height: FitTokens.s8),
                        Text(
                          'Safety: ${ex['safety_instructions']}',
                          style: const TextStyle(
                              fontSize: 12, color: FitTokens.recoveryAmber),
                        ),
                      ],
                    ),
                  ),
                );
              }),
            ],
          );
        },
      ),
    );
  }
}

class WorkoutPlayerScreen extends ConsumerStatefulWidget {
  const WorkoutPlayerScreen({super.key, required this.plan});
  final Map<String, dynamic> plan;

  @override
  ConsumerState<WorkoutPlayerScreen> createState() =>
      _WorkoutPlayerScreenState();
}

class _WorkoutPlayerScreenState extends ConsumerState<WorkoutPlayerScreen>
    with WidgetsBindingObserver {
  int? _sessionId;
  int _exerciseIdx = 0;
  int _elapsedSec = 0;
  int _restSecLeft = 0;
  bool _paused = false;
  bool _inBackground = false;
  DateTime? _backgroundedAt;
  bool _voiceGuidance = true;
  Timer? _timer;
  final _weightCtrl = TextEditingController(text: '0');
  final _repsCtrl = TextEditingController(text: '12');

  List<Map<String, dynamic>> get _items =>
      List<Map<String, dynamic>>.from(widget.plan['exercises'] as List);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _startBackendSession();
    WidgetsBinding.instance.addPostFrameCallback((_) => _syncMusicToExercise());
    _startTicker();
  }

  void _startTicker() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_paused || _inBackground || !mounted) return;
      setState(() {
        _elapsedSec++;
        if (_restSecLeft > 0) _restSecLeft--;
      });
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) {
      if (!_inBackground) {
        _inBackground = true;
        _backgroundedAt = DateTime.now();
        _timer?.cancel();
      }
    } else if (state == AppLifecycleState.resumed && _inBackground) {
      _inBackground = false;
      final bgAt = _backgroundedAt;
      _backgroundedAt = null;
      if (bgAt != null && !_paused && mounted) {
        final delta = DateTime.now().difference(bgAt).inSeconds;
        if (delta > 0) {
          setState(() {
            _elapsedSec += delta;
            _restSecLeft = (_restSecLeft - delta).clamp(0, _restSecLeft);
          });
        }
      }
      _startTicker();
    }
  }

  void _syncMusicToExercise({bool autoPlay = true}) {
    if (_items.isEmpty) return;
    final current = _items[_exerciseIdx];
    final phase = current['phase'] as String? ?? 'main';
    final intensity = widget.plan['intensity'] as String? ?? 'moderate';
    final focus = widget.plan['focus_area'] as String? ?? '';
    ref.read(musicSessionProvider.notifier).autoMapToPhase(
          phase: phase,
          intensity: intensity,
          focusArea: focus,
          autoPlay: autoPlay,
        );
  }

  Future<void> _startBackendSession() async {
    final session = await ref.read(fitLifeRepositoryProvider).startSession(
          planId: widget.plan['id'] as int,
          title: widget.plan['title'] as String,
        );
    if (mounted) {
      setState(() => _sessionId = session['id'] as int);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _weightCtrl.dispose();
    _repsCtrl.dispose();
    super.dispose();
  }

  Future<void> _logSet() async {
    if (_sessionId == null) return;
    final current = _items[_exerciseIdx];
    final ex = Map<String, dynamic>.from(current['exercise'] as Map);
    final res = await ref.read(fitLifeRepositoryProvider).logSet(_sessionId!, {
      'exercise_id': ex['id'],
      'set_number': 1,
      'reps_completed': int.tryParse(_repsCtrl.text) ?? 10,
      'weight_kg': double.tryParse(_weightCtrl.text) ?? 0,
      'duration_sec': 30,
    });
    if (!mounted) return;
    setState(() => _restSecLeft = (current['rest_sec'] as num).toInt());
    final pr = res['is_personal_record'] == true;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(pr
            ? 'New Personal Record logged! Rest timer started.'
            : 'Set logged! Rest ${_restSecLeft}s.'),
      ),
    );
  }

  Future<void> _finishSession() async {
    if (_sessionId == null) return;
    await ref.read(fitLifeRepositoryProvider).completeSession(_sessionId!, {
      'duration_sec': _elapsedSec,
      'perceived_exertion': 6,
      'soreness_after': 2,
    });
    ref.invalidate(todayWorkoutProvider);
    ref.invalidate(dashboardProvider);
    if (mounted) {
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Workout completed! Points & streak updated.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final current = _items[_exerciseIdx];
    final ex = Map<String, dynamic>.from(current['exercise'] as Map);
    final mins = (_elapsedSec ~/ 60).toString().padLeft(2, '0');
    final secs = (_elapsedSec % 60).toString().padLeft(2, '0');

    return Scaffold(
      appBar: AppBar(
        title: Text('Live Session • $mins:$secs'),
        actions: [
          IconButton(
            tooltip: 'Toggle Voice Cue',
            icon: Icon(_voiceGuidance
                ? Icons.volume_up_rounded
                : Icons.volume_off_rounded),
            onPressed: () => setState(() => _voiceGuidance = !_voiceGuidance),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(FitTokens.s20),
        children: [
          GlassCard(
            accentBorder: FitTokens.electricLime.withValues(alpha: 0.4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Exercise ${_exerciseIdx + 1}/${_items.length} (${current['phase']})',
                  style: const TextStyle(
                      color: FitTokens.electricLime,
                      fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: FitTokens.s8),
                Text(ex['name'] as String,
                    style: Theme.of(context).textTheme.headlineMedium),
                const SizedBox(height: FitTokens.s8),
                Text(
                  'Target: ${current['sets']} sets × ${current['reps']} reps',
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
                if (_restSecLeft > 0) ...[
                  const SizedBox(height: FitTokens.s12),
                  Chip(
                    avatar: const Icon(Icons.timer_outlined,
                        color: FitTokens.hydrationCyan),
                    label: Text('Rest Countdown: ${_restSecLeft}s'),
                  ),
                ],
                const SizedBox(height: FitTokens.s16),
                ...List<String>.from(ex['instructions'] as List)
                    .map((step) => Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Text('• $step'),
                        )),
              ],
            ),
          ),
          const SizedBox(height: FitTokens.s16),
          GlassCard(
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _repsCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Reps Done'),
                      ),
                    ),
                    const SizedBox(width: FitTokens.s12),
                    Expanded(
                      child: TextField(
                        controller: _weightCtrl,
                        keyboardType: TextInputType.number,
                        decoration:
                            const InputDecoration(labelText: 'Weight (kg)'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: FitTokens.s12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => setState(() => _paused = !_paused),
                        icon: Icon(_paused
                            ? Icons.play_arrow_rounded
                            : Icons.pause_rounded),
                        label: Text(_paused ? 'Resume' : 'Pause'),
                      ),
                    ),
                    const SizedBox(width: FitTokens.s12),
                    Expanded(
                      child: FilledButton(
                        onPressed: _logSet,
                        child: const Text('Log Set'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: FitTokens.s16),
          const MusicSessionCard(compact: true),
          const SizedBox(height: FitTokens.s16),
          Row(
            children: [
              if (_exerciseIdx > 0)
                OutlinedButton(
                  onPressed: () {
                    setState(() => _exerciseIdx--);
                    _syncMusicToExercise(autoPlay: false);
                  },
                  child: const Text('Previous'),
                ),
              const Spacer(),
              if (_exerciseIdx < _items.length - 1)
                FilledButton(
                  onPressed: () {
                    setState(() => _exerciseIdx++);
                    _syncMusicToExercise(autoPlay: false);
                  },
                  child: const Text('Next Exercise'),
                )
              else
                FilledButton.icon(
                  onPressed: _finishSession,
                  icon: const Icon(Icons.check_rounded),
                  label: const Text('Complete Workout'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class PoseCoachScreen extends ConsumerStatefulWidget {
  const PoseCoachScreen({super.key});

  @override
  ConsumerState<PoseCoachScreen> createState() => _PoseCoachScreenState();
}

class _PoseCoachScreenState extends ConsumerState<PoseCoachScreen> {
  String _exerciseType = 'squat';
  String _phase = 'up';
  int _reps = 0;
  double _angle = 170;
  bool _cameraConsent = false;
  String _feedback =
      'Grant on-device camera consent to activate MediaPipe pose analysis.';

  Future<void> _evaluateFrame(double newAngle) async {
    setState(() => _angle = newAngle);
    final res = await ref.read(fitLifeRepositoryProvider).analyzePose({
      'exercise_type': _exerciseType,
      if (_exerciseType == 'squat') 'knee_angle_deg': newAngle,
      if (_exerciseType == 'pushup') 'elbow_angle_deg': newAngle,
      if (_exerciseType == 'plank') 'hip_alignment_deg': newAngle,
      'hold_seconds': 25,
      'current_phase': _phase,
    });
    if (!mounted) return;
    setState(() {
      _phase = res['next_phase'] as String;
      if (res['rep_detected'] == true) _reps++;
      _feedback = (res['feedback'] as List).join(' ');
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('AI Camera Pose Analysis')),
      body: ListView(
        padding: const EdgeInsets.all(FitTokens.s16),
        children: [
          GlassCard(
            accentBorder: FitTokens.softViolet.withValues(alpha: 0.45),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('On-Device MediaPipe Pose Privacy',
                    style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: FitTokens.s8),
                const Text(
                  'Pose landmarks are processed locally without storing camera video on servers. '
                  'Feedback is basic posture guidance and never medical-grade injury prevention.',
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Enable Camera Pose Tracking'),
                  value: _cameraConsent,
                  onChanged: (v) => setState(() => _cameraConsent = v),
                ),
              ],
            ),
          ),
          const SizedBox(height: FitTokens.s16),
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'squat', label: Text('Squat')),
              ButtonSegment(value: 'pushup', label: Text('Push-Up')),
              ButtonSegment(value: 'plank', label: Text('Plank')),
            ],
            selected: {_exerciseType},
            onSelectionChanged: (s) => setState(() {
              _exerciseType = s.first;
              _reps = 0;
              _phase = 'up';
            }),
          ),
          const SizedBox(height: FitTokens.s16),
          GlassCard(
            child: Column(
              children: [
                Text('Rep Counter: $_reps',
                    style: Theme.of(context).textTheme.displaySmall),
                const SizedBox(height: FitTokens.s8),
                Text('Phase: $_phase • Joint Angle: ${_angle.round()}°'),
                const SizedBox(height: FitTokens.s12),
                Text(_feedback, textAlign: TextAlign.center),
                if (_cameraConsent) ...[
                  const SizedBox(height: FitTokens.s16),
                  Text('Test Landmark Angle (${_angle.round()}°)'),
                  Slider(
                    value: _angle,
                    min: 70,
                    max: 180,
                    onChanged: (v) => setState(() => _angle = v),
                    onChangeEnd: _evaluateFrame,
                  ),
                  Wrap(
                    spacing: 8,
                    children: [
                      OutlinedButton(
                        onPressed: () => _evaluateFrame(92),
                        child: const Text('Bottom Position (92°)'),
                      ),
                      FilledButton(
                        onPressed: () => _evaluateFrame(172),
                        child: const Text('Top Lockout (172°)'),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
