import 'package:flutter/material.dart';
import '../theme/fitlife_tokens.dart';
import 'glass_card.dart';

class FitSkeletonBox extends StatefulWidget {
  const FitSkeletonBox({
    super.key,
    this.width = double.infinity,
    this.height = 18,
    this.borderRadius = FitTokens.r12,
  });

  final double width;
  final double height;
  final double borderRadius;

  @override
  State<FitSkeletonBox> createState() => _FitSkeletonBoxState();
}

class _FitSkeletonBoxState extends State<FitSkeletonBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final alpha = 0.06 + (_controller.value * 0.08);
          return Container(
            width: widget.width,
            height: widget.height,
            decoration: BoxDecoration(
              color: (isDark ? Colors.white : Colors.black)
                  .withValues(alpha: alpha),
              borderRadius: BorderRadius.circular(widget.borderRadius),
            ),
          );
        },
      ),
    );
  }
}

class FitEmptyState extends StatelessWidget {
  const FitEmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.all(FitTokens.s24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 42, color: Theme.of(context).colorScheme.secondary),
          const SizedBox(height: FitTokens.s12),
          Text(title, style: Theme.of(context).textTheme.titleMedium, textAlign: TextAlign.center),
          const SizedBox(height: FitTokens.s8),
          Text(subtitle, style: Theme.of(context).textTheme.bodyMedium, textAlign: TextAlign.center),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: FitTokens.s16),
            FilledButton(onPressed: onAction, child: Text(actionLabel!)),
          ],
        ],
      ),
    );
  }
}

class FitErrorState extends StatelessWidget {
  const FitErrorState({
    super.key,
    required this.message,
    this.onRetry,
  });

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      accentBorder: FitTokens.coralAlert.withValues(alpha: 0.45),
      padding: const EdgeInsets.all(FitTokens.s20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.error_outline_rounded, size: 36, color: FitTokens.coralAlert),
          const SizedBox(height: FitTokens.s8),
          Text(
            message,
            style: Theme.of(context).textTheme.bodyLarge,
            textAlign: TextAlign.center,
          ),
          if (onRetry != null) ...[
            const SizedBox(height: FitTokens.s16),
            OutlinedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Retry'),
            ),
          ],
        ],
      ),
    );
  }
}

/// Clearly labels data provenance: device_measured, manual, or estimated.
class DataProvenancePill extends StatelessWidget {
  const DataProvenancePill({super.key, required this.source});

  final String source;

  @override
  Widget build(BuildContext context) {
    final (label, color) = switch (source) {
      'device_measured' => ('Device', FitTokens.emeraldSuccess),
      'manual' => ('Manual', FitTokens.hydrationCyan),
      _ => ('Estimated', FitTokens.recoveryAmber),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            color.withValues(alpha: 0.22),
            color.withValues(alpha: 0.08),
          ],
        ),
        borderRadius: BorderRadius.circular(FitTokens.rPill),
        border: Border.all(color: color.withValues(alpha: 0.48)),
      ),
      child: Text(
        label,
        style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: color),
      ),
    );
  }
}

class FeaturePausedView extends StatelessWidget {
  const FeaturePausedView({super.key, required this.featureName});

  final String featureName;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(FitTokens.s24),
        child: GlassCard(
          accentBorder: FitTokens.recoveryAmber.withValues(alpha: 0.45),
          padding: const EdgeInsets.all(FitTokens.s24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.lock_outline_rounded,
                  size: 40, color: FitTokens.recoveryAmber),
              const SizedBox(height: FitTokens.s12),
              Text(
                '$featureName Paused',
                style: Theme.of(context).textTheme.titleLarge,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: FitTokens.s8),
              Text(
                'Disabled by admin for your session.',
                style: Theme.of(context).textTheme.bodyMedium,
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
