import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/services/trainer_voice_service.dart';
import '../../../core/theme/fitlife_tokens.dart';
import '../../../core/widgets/glass_card.dart';

class PersonalTrainerScreen extends ConsumerStatefulWidget {
  const PersonalTrainerScreen({super.key});

  @override
  ConsumerState<PersonalTrainerScreen> createState() =>
      _PersonalTrainerScreenState();
}

class _PersonalTrainerScreenState extends ConsumerState<PersonalTrainerScreen>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  late final AnimationController _pulseCtrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 950),
  );

  static const _phases = [
    ('intro', 'Start', Icons.waving_hand_rounded),
    ('warmup', 'Warm Up', Icons.directions_walk_rounded),
    ('active', 'Push Set', Icons.bolt_rounded),
    ('rest', 'Rest', Icons.water_drop_rounded),
    ('cooldown', 'Cool Down', Icons.self_improvement_rounded),
    ('celebrate', 'Finish', Icons.emoji_events_rounded),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _pulseCtrl.stop();
      ref.read(trainerVoiceProvider.notifier).stopSpeaking();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pulseCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final trainer = ref.watch(trainerVoiceProvider);
    final notifier = ref.read(trainerVoiceProvider.notifier);

    if (trainer.isSpeaking && !_pulseCtrl.isAnimating) {
      _pulseCtrl.repeat(reverse: true);
    } else if (!trainer.isSpeaking && _pulseCtrl.isAnimating) {
      _pulseCtrl.stop();
    }

    return GlassBackdrop.ensure(
      context: context,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Personal Trainer'),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: FitTokens.s12),
              child: SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'en', label: Text('EN')),
                  ButtonSegment(value: 'ta', label: Text('தமிழ்')),
                ],
                selected: {trainer.language},
                onSelectionChanged: (s) => notifier.setLanguage(s.first),
              ),
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.all(FitTokens.s16),
          children: [
            GlassCard(
              useBlur: true,
              blurSigma: 14,
              tintColor: FitTokens.softViolet,
              accentBorder: (trainer.isSpeaking
                      ? FitTokens.electricLime
                      : FitTokens.softViolet)
                  .withValues(alpha: 0.55),
              padding: const EdgeInsets.all(FitTokens.s24),
              child: Column(
                children: [
                  RepaintBoundary(
                    child: AnimatedBuilder(
                      animation: _pulseCtrl,
                      builder: (_, _) {
                        final glow = trainer.isSpeaking ? _pulseCtrl.value : 0.0;
                        return Container(
                          width: 92,
                          height: 92,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: const LinearGradient(
                              colors: [
                                FitTokens.softViolet,
                                FitTokens.electricLime,
                              ],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: FitTokens.electricLime
                                    .withValues(alpha: 0.22 + glow * 0.28),
                                blurRadius: 18 + glow * 16,
                                spreadRadius: glow * 4,
                              ),
                            ],
                          ),
                          child: Icon(
                            trainer.isSpeaking
                                ? Icons.graphic_eq_rounded
                                : Icons.record_voice_over_rounded,
                            size: 42,
                            color: FitTokens.darkBg,
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: FitTokens.s16),
                  GlassPill(
                    icon: Icons.mic_rounded,
                    label: trainer.isSpeaking
                        ? 'Coach Nova Speaking'
                        : 'Coach Nova Ready',
                    accentColor: trainer.isSpeaking
                        ? FitTokens.electricLime
                        : FitTokens.softViolet,
                  ),
                  const SizedBox(height: FitTokens.s16),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 240),
                    child: Text(
                      '"${trainer.currentPhrase}"',
                      key: ValueKey(trainer.currentPhrase),
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                            fontSize: 20,
                            height: 1.3,
                          ),
                    ),
                  ),
                  const SizedBox(height: FitTokens.s20),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: () =>
                              notifier.speakText(trainer.currentPhrase),
                          icon: const Icon(Icons.volume_up_rounded),
                          label: const Text('Speak'),
                        ),
                      ),
                      const SizedBox(width: FitTokens.s8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => notifier.nextGoodWords(speak: true),
                          icon: const Icon(Icons.auto_awesome_rounded),
                          label: const Text('Good Word'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: FitTokens.s16),
            GlassCard(
              child: SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Auto Voice Session'),
                subtitle: const Text('Speaks motivating cues every 16s'),
                value: trainer.autoCoachActive,
                onChanged: (_) => notifier.toggleAutoCoach(),
              ),
            ),
            const SizedBox(height: FitTokens.s16),
            Text('Pick Session Step',
                style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: FitTokens.s8),
            Wrap(
              spacing: FitTokens.s8,
              runSpacing: FitTokens.s8,
              children: _phases
                  .map(
                    (p) => GlassPill(
                      icon: p.$3,
                      label: p.$2,
                      accentColor: trainer.phase == p.$1
                          ? FitTokens.electricLime
                          : FitTokens.softViolet,
                      onTap: () => notifier.setPhase(p.$1, speak: true),
                    ),
                  )
                  .toList(),
            ),
          ],
        ),
      ),
    );
  }
}
