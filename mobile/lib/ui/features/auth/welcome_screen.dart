import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/fitlife_tokens.dart';
import '../../../core/widgets/glass_card.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return GlassBackdrop.ensure(
      context: context,
      child: Scaffold(
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              padding: const EdgeInsets.all(FitTokens.s24),
              child: Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: 520,
                    minHeight: constraints.maxHeight - FitTokens.s48,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(FitTokens.s12),
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(
                                    colors: [
                                      FitTokens.electricLime,
                                      FitTokens.hydrationCyan,
                                    ],
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                  ),
                                  borderRadius:
                                      BorderRadius.circular(FitTokens.r16),
                                  boxShadow: [
                                    BoxShadow(
                                      color: FitTokens.electricLime
                                          .withValues(alpha: 0.35),
                                      blurRadius: 18,
                                      offset: const Offset(0, 4),
                                    ),
                                  ],
                                ),
                                child: const Icon(Icons.bolt_rounded,
                                    color: FitTokens.darkBg),
                              ),
                              const SizedBox(width: FitTokens.s12),
                              Text('FITLIFE AI', style: textTheme.titleLarge),
                              const Spacer(),
                              const GlassPill(
                                label: 'AI Engine',
                                icon: Icons.blur_on_rounded,
                                accentColor: FitTokens.softViolet,
                              ),
                            ],
                          ),
                          const SizedBox(height: FitTokens.s24),
                          Text(
                            'Your day, body & nutrition synchronized by one intelligent engine.',
                            style: textTheme.displaySmall
                                ?.copyWith(fontSize: 28, height: 1.15),
                          ),
                          const SizedBox(height: FitTokens.s12),
                          Text(
                            'Adaptive workouts, Indian & global nutrition scanning, smart daily scheduling, and Tamil/English AI coaching.',
                            style: textTheme.bodyMedium,
                          ),
                          const SizedBox(height: FitTokens.s24),
                          GlassCard(
                            useBlur: true,
                            blurSigma: 14,
                            accentBorder:
                                FitTokens.softViolet.withValues(alpha: 0.35),
                            child: const Column(
                              children: [
                                _PillarRow(
                                  icon: Icons.auto_awesome_rounded,
                                  color: FitTokens.electricLime,
                                  title: 'AI Daily Life Intelligence Engine',
                                  subtitle:
                                      'Coordinates college, work, workouts, meals & sleep without overload.',
                                ),
                                Divider(height: 24),
                                _PillarRow(
                                  icon: Icons.restaurant_menu_rounded,
                                  color: FitTokens.softViolet,
                                  title: 'Indian & Budget-Smart Nutrition',
                                  subtitle:
                                      'Idli, dosa, sambar, chapati, dal & photo-guided calorie macros.',
                                ),
                                Divider(height: 24),
                                _PillarRow(
                                  icon: Icons.fitness_center_rounded,
                                  color: FitTokens.emeraldSuccess,
                                  title: 'Recovery-Aware Training & Pose AI',
                                  subtitle:
                                      'Live guided sessions with soreness & sleep protection.',
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: FitTokens.s24),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          FilledButton(
                            onPressed: () => context.go('/auth?mode=register'),
                            child: const Text('Get Started'),
                          ),
                          const SizedBox(height: FitTokens.s12),
                          OutlinedButton(
                            onPressed: () => context.go('/auth?mode=login'),
                            child: const Text('I already have an account'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PillarRow extends StatelessWidget {
  const _PillarRow({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(FitTokens.r12),
          ),
          child: Icon(icon, color: color, size: 20),
        ),
        const SizedBox(width: FitTokens.s12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 2),
              Text(subtitle, style: Theme.of(context).textTheme.bodyMedium),
            ],
          ),
        ),
      ],
    );
  }
}
