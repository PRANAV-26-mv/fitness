import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/fitlife_tokens.dart';
import '../../../core/widgets/glass_card.dart';
import '../../../core/widgets/state_views.dart';
import '../../core/fitlife_providers.dart';
import '../auth/auth_provider.dart';

class AiCoachScreen extends ConsumerStatefulWidget {
  const AiCoachScreen({super.key});

  @override
  ConsumerState<AiCoachScreen> createState() => _AiCoachScreenState();
}

class _AiCoachScreenState extends ConsumerState<AiCoachScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 2, vsync: this);
  final _msgCtrl = TextEditingController();
  final List<Map<String, dynamic>> _messages = [];
  List<Map<String, dynamic>> _pendingAdjustments = [];
  String _coachLang = 'en';
  bool _sending = false;
  bool _voiceTtsOn = false;

  @override
  void initState() {
    super.initState();
    _loadHistoryAndAdjustments();
  }

  Future<void> _loadHistoryAndAdjustments() async {
    final repo = ref.read(fitLifeRepositoryProvider);
    final history = await repo.getChatHistory();
    final pending = await repo.getPendingAdjustments();
    if (mounted) {
      setState(() {
        _messages
          ..clear()
          ..addAll(history);
        _pendingAdjustments = pending;
      });
    }
  }

  @override
  void dispose() {
    _tabs.dispose();
    _msgCtrl.dispose();
    super.dispose();
  }

  Future<void> _send(String text) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;
    _msgCtrl.clear();
    setState(() {
      _messages.add({'role': 'user', 'message': trimmed});
      _sending = true;
    });
    try {
      final res = await ref
          .read(fitLifeRepositoryProvider)
          .chatWithCoach(trimmed, _coachLang);
      if (mounted) {
        setState(() {
          _messages.add({
            'role': 'assistant',
            'message': res['reply'],
            'provider': res['provider'],
          });
          _sending = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _messages.add({
            'role': 'assistant',
            'message': 'Error reaching AI Coach: $e',
          });
          _sending = false;
        });
      }
    }
  }

  Future<void> _triggerReschedule(String event) async {
    final res = await ref.read(fitLifeRepositoryProvider).triggerReschedule({
      'trigger_event': event,
      'available_minutes_now': 20,
    });
    await _loadHistoryAndAdjustments();
    ref.invalidate(dailyPlanProvider);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(res['explanation'] as String)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider).user;
    if (user != null && !user.hasFeature('ai_coach')) {
      return Scaffold(
        appBar: AppBar(title: const Text('AI Coach')),
        body: const FeaturePausedView(featureName: 'AI Coach'),
      );
    }
    final planAsync = ref.watch(dailyPlanProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('AI Coach'),
        bottom: TabBar(
          controller: _tabs,
          tabs: const [
            Tab(text: 'AI Coach'),
            Tab(text: 'Daily Intelligence'),
          ],
        ),
        actions: [
          DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: _coachLang,
              items: const [
                DropdownMenuItem(value: 'en', child: Text('EN')),
                DropdownMenuItem(value: 'ta', child: Text('தமிழ்')),
              ],
              onChanged: (v) => setState(() => _coachLang = v ?? 'en'),
            ),
          ),
          IconButton(
            tooltip: 'Text-to-Speech Output',
            icon: Icon(
                _voiceTtsOn ? Icons.record_voice_over : Icons.voice_over_off),
            onPressed: () => setState(() => _voiceTtsOn = !_voiceTtsOn),
          ),
        ],
      ),
      body: TabBarView(
        controller: _tabs,
        children: [
          // Tab 1: Conversational AI Coach
          Column(
            children: [
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.all(FitTokens.s12),
                child: Row(
                  children: [
                    ActionChip(
                      label: const Text('I missed my workout'),
                      onPressed: () => _send('I missed my workout'),
                    ),
                    const SizedBox(width: 8),
                    ActionChip(
                      label: const Text('What should I eat after exercise?'),
                      onPressed: () =>
                          _send('What should I eat after exercise?'),
                    ),
                    const SizedBox(width: 8),
                    ActionChip(
                      label: const Text('I have only 15 minutes'),
                      onPressed: () => _send('I have only 15 minutes'),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: _messages.isEmpty
                    ? const Center(
                        child: Padding(
                          padding: EdgeInsets.all(FitTokens.s24),
                          child: FitEmptyState(
                            icon: Icons.auto_awesome_rounded,
                            title: 'FitLife AI Coach (EN / தமிழ்)',
                            subtitle:
                                'Ask about workouts, Indian post-workout nutrition, or adapting your day without burnout.',
                          ),
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.all(FitTokens.s16),
                        itemCount: _messages.length,
                        itemBuilder: (context, i) {
                          final m = _messages[i];
                          final isUser = m['role'] == 'user';
                          return Align(
                            alignment: isUser
                                ? Alignment.centerRight
                                : Alignment.centerLeft,
                            child: Container(
                              margin: const EdgeInsets.only(bottom: 10),
                              padding: const EdgeInsets.all(14),
                              constraints: const BoxConstraints(maxWidth: 420),
                              decoration: BoxDecoration(
                                color: isUser
                                    ? FitTokens.electricLime
                                    : Theme.of(context).cardColor,
                                borderRadius:
                                    BorderRadius.circular(FitTokens.r16),
                              ),
                              child: Text(
                                m['message'] as String,
                                style: TextStyle(
                                  color: isUser
                                      ? FitTokens.darkBg
                                      : Theme.of(context).colorScheme.onSurface,
                                ),
                              ),
                            ),
                          );
                        },
                      ),
              ),
              Padding(
                padding: const EdgeInsets.all(FitTokens.s12),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _msgCtrl,
                        decoration: InputDecoration(
                          hintText: _coachLang == 'ta'
                              ? 'தமிழில் அல்லது ஆங்கிலத்தில் கேளுங்கள்...'
                              : 'Ask your AI Coach...',
                        ),
                        onSubmitted: _send,
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filled(
                      onPressed:
                          _sending ? null : () => _send(_msgCtrl.text),
                      icon: _sending
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.send_rounded),
                    ),
                  ],
                ),
              ),
            ],
          ),

          // Tab 2: Central Daily Life Intelligence Engine
          ListView(
            padding: const EdgeInsets.all(FitTokens.s16),
            children: [
              GlassCard(
                accentBorder: FitTokens.softViolet.withValues(alpha: 0.45),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Adaptive Schedule Triggers',
                        style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        OutlinedButton(
                          onPressed: () => _triggerReschedule('missed_workout'),
                          child: const Text('Missed Workout'),
                        ),
                        OutlinedButton(
                          onPressed: () => _triggerReschedule('fatigue'),
                          child: const Text('Feeling Fatigue'),
                        ),
                        OutlinedButton(
                          onPressed: () => _triggerReschedule('late_wake'),
                          child: const Text('Woke Up Late'),
                        ),
                        FilledButton(
                          onPressed: () async {
                            await ref
                                .read(fitLifeRepositoryProvider)
                                .regenerateDailyPlan();
                            ref.invalidate(dailyPlanProvider);
                          },
                          child: const Text('Re-Optimize Day'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: FitTokens.s12),
              ..._pendingAdjustments.map(
                (adj) => Padding(
                  padding: const EdgeInsets.only(bottom: FitTokens.s12),
                  child: GlassCard(
                    accentBorder: FitTokens.recoveryAmber,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Proposed Schedule Adjustment',
                            style: Theme.of(context).textTheme.titleMedium),
                        const SizedBox(height: 6),
                        Text(adj['explanation'] as String),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            OutlinedButton(
                              onPressed: () async {
                                await ref
                                    .read(fitLifeRepositoryProvider)
                                    .decideAdjustment(
                                        adj['adjustment_id'] as int, false);
                                _loadHistoryAndAdjustments();
                              },
                              child: const Text('Keep Current'),
                            ),
                            const SizedBox(width: 8),
                            FilledButton(
                              onPressed: () async {
                                await ref
                                    .read(fitLifeRepositoryProvider)
                                    .decideAdjustment(
                                        adj['adjustment_id'] as int, true);
                                _loadHistoryAndAdjustments();
                                ref.invalidate(dailyPlanProvider);
                              },
                              child: const Text('Approve Change'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              planAsync.when(
                loading: () => const FitSkeletonBox(height: 200),
                error: (e, _) => FitErrorState(message: e.toString()),
                data: (plan) {
                  final acts = List<Map<String, dynamic>>.from(
                      plan['activities'] as List? ?? const []);
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Timetable • ${plan['free_minutes_total']} min free buffer • Energy: ${plan['energy_forecast']}',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: FitTokens.s12),
                      ...acts.map((a) {
                        final done = a['status'] == 'completed';
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: GlassCard(
                            padding: const EdgeInsets.all(12),
                            child: ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: Checkbox(
                                value: done,
                                onChanged: (_) async {
                                  await ref
                                      .read(fitLifeRepositoryProvider)
                                      .updateActivityStatus(
                                        a['id'] as int,
                                        done ? 'pending' : 'completed',
                                      );
                                  ref.invalidate(dailyPlanProvider);
                                  ref.invalidate(dashboardProvider);
                                },
                              ),
                              title: Text(a['activity_title'] as String),
                              subtitle: Text(
                                '${(a['start_time'] as String).substring(0, 5)} – ${(a['end_time'] as String).substring(0, 5)} • ${a['category']}'
                                '${a['recommendation'] != null ? '\n${a['recommendation']}' : ''}',
                              ),
                            ),
                          ),
                        );
                      }),
                    ],
                  );
                },
              ),
            ],
          ),
        ],
      ),
    );
  }
}
