import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/fitlife_tokens.dart';
import '../../../core/widgets/glass_card.dart';
import '../../../core/widgets/web_layout.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final isWeb = useWebsiteLayout(context);

    final pillarsCard = GlassCard(
      useBlur: true,
      blurSigma: 14,
      accentBorder: FitTokens.softViolet.withValues(alpha: 0.35),
      child: const Column(
        children: [
          _PillarRow(
            icon: Icons.auto_awesome_rounded,
            color: FitTokens.electricLime,
            title: 'AI Daily Life Intelligence Engine',
            subtitle: 'Smart schedule for workouts, meals & sleep.',
          ),
          Divider(height: 24),
          _PillarRow(
            icon: Icons.qr_code_scanner_rounded,
            color: FitTokens.softViolet,
            title: 'Equipment & Food Scanner',
            subtitle: 'Instant workout steps & calorie burn.',
          ),
          Divider(height: 24),
          _PillarRow(
            icon: Icons.record_voice_over_rounded,
            color: FitTokens.emeraldSuccess,
            title: 'Speaking Trainer & Music',
            subtitle: 'Live voice encouragement & BPM beats.',
          ),
        ],
      ),
    );

    if (isWeb) {
      return GlassBackdrop.ensure(
        context: context,
        child: Scaffold(
          body: SafeArea(
            child: Column(
              children: [
                // Website Top Bar
                Container(
                  height: 72,
                  padding:
                      const EdgeInsets.symmetric(horizontal: FitTokens.s32),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1120),
                      child: Row(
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
                            ),
                            child: const Icon(Icons.bolt_rounded,
                                color: FitTokens.darkBg),
                          ),
                          const SizedBox(width: FitTokens.s12),
                          Text('FITLIFE AI', style: textTheme.titleLarge),
                          const Spacer(),
                          OutlinedButton(
                            onPressed: () => context.go('/auth?mode=login'),
                            child: const Text('Sign In'),
                          ),
                          const SizedBox(width: FitTokens.s12),
                          FilledButton(
                            onPressed: () => context.go('/auth?mode=register'),
                            child: const Text('Get Started'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                // Website 2-Column Split Hero
                Expanded(
                  child: Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(FitTokens.s32),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1120),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Expanded(
                              flex: 6,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const GlassPill(
                                    label: 'AI Fitness Web Portal',
                                    icon: Icons.blur_on_rounded,
                                    accentColor: FitTokens.softViolet,
                                  ),
                                  const SizedBox(height: FitTokens.s20),
                                  Text(
                                    'Fit, nourished & organized — built for your day.',
                                    style: textTheme.displaySmall
                                        ?.copyWith(fontSize: 42, height: 1.12),
                                  ),
                                  const SizedBox(height: FitTokens.s16),
                                  Text(
                                    'Workouts, equipment scan, meals, music & speaking personal trainer in one website.',
                                    style: textTheme.bodyLarge,
                                  ),
                                  const SizedBox(height: FitTokens.s24),
                                  Wrap(
                                    spacing: FitTokens.s12,
                                    runSpacing: FitTokens.s12,
                                    children: [
                                      FilledButton(
                                        onPressed: () =>
                                            context.go('/auth?mode=register'),
                                        child: const Text('Start Free Account'),
                                      ),
                                      OutlinedButton(
                                        onPressed: () =>
                                            context.go('/auth?mode=login'),
                                        child: const Text(
                                            'I already have an account'),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: FitTokens.s40),
                            Expanded(flex: 5, child: pillarsCard),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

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
                            'Fit, nourished & organized — one simple tap away.',
                            style: textTheme.displaySmall
                                ?.copyWith(fontSize: 28, height: 1.15),
                          ),
                          const SizedBox(height: FitTokens.s8),
                          Text(
                            'Workouts, equipment scan, meals, music & voice coach.',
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
                                      'Smart schedule for workouts, meals & sleep.',
                                ),
                                Divider(height: 24),
                                _PillarRow(
                                  icon: Icons.qr_code_scanner_rounded,
                                  color: FitTokens.softViolet,
                                  title: 'Equipment & Food Scanner',
                                  subtitle:
                                      'Instant workout steps & calorie burn.',
                                ),
                                Divider(height: 24),
                                _PillarRow(
                                  icon: Icons.record_voice_over_rounded,
                                  color: FitTokens.emeraldSuccess,
                                  title: 'Speaking Trainer & Music',
                                  subtitle:
                                      'Live voice encouragement & BPM beats.',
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
