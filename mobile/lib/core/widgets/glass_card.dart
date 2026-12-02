import 'dart:ui';
import 'package:flutter/material.dart';
import '../theme/fitlife_tokens.dart';

/// Ambient liquid-aurora backdrop so frosted glass surfaces blur luminous depth underneath.
class GlassBackdrop extends StatelessWidget {
  const GlassBackdrop({super.key, required this.child});

  final Widget child;

  /// Wraps [child] in [GlassBackdrop] only if no ancestor [GlassBackdrop] exists.
  static Widget ensure({required BuildContext context, required Widget child}) {
    if (context.findAncestorWidgetOfExactType<GlassBackdrop>() != null) {
      return child;
    }
    return GlassBackdrop(child: child);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return RepaintBoundary(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: isDark
                ? const [
                    Color(0xFF090C14),
                    Color(0xFF0E1322),
                    Color(0xFF0B0F19),
                  ]
                : const [
                    Color(0xFFF1F5FD),
                    Color(0xFFE7EEFA),
                    Color(0xFFF6F8FE),
                  ],
          ),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Positioned(
              top: -110,
              left: -80,
              child: _AuroraOrb(
                size: 320,
                color: (isDark ? FitTokens.softViolet : FitTokens.softVioletLight)
                    .withValues(alpha: isDark ? 0.24 : 0.16),
              ),
            ),
            Positioned(
              top: 120,
              right: -90,
              child: _AuroraOrb(
                size: 270,
                color: (isDark
                        ? FitTokens.electricLime
                        : FitTokens.electricLimeAccessible)
                    .withValues(alpha: isDark ? 0.14 : 0.13),
              ),
            ),
            Positioned(
              bottom: -90,
              left: -40,
              child: _AuroraOrb(
                size: 290,
                color: FitTokens.hydrationCyan
                    .withValues(alpha: isDark ? 0.14 : 0.13),
              ),
            ),
            child,
          ],
        ),
      ),
    );
  }
}

class _AuroraOrb extends StatelessWidget {
  const _AuroraOrb({required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: [
              color,
              color.withValues(alpha: color.a * 0.35),
              Colors.transparent,
            ],
            stops: const [0.0, 0.48, 1.0],
          ),
        ),
      ),
    );
  }
}

/// Frosted crystal glassmorphism surface with specular sheen, hairline border, and press scale.
///
/// Uses lightweight layered frosted gradients by default so scrolling lists do not allocate
/// dozens of offscreen GPU blur passes; set [useBlur] to true for standalone hero/modal overlays.
class GlassCard extends StatefulWidget {
  const GlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(FitTokens.s16),
    this.margin,
    this.borderRadius = FitTokens.r20,
    this.accentBorder,
    this.tintColor,
    this.blurSigma = 12,
    this.useBlur = false,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final double borderRadius;
  final Color? accentBorder;
  final Color? tintColor;
  final double blurSigma;
  final bool useBlur;
  final VoidCallback? onTap;

  @override
  State<GlassCard> createState() => _GlassCardState();
}

class _GlassCardState extends State<GlassCard> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final tint = widget.tintColor;
    final topColor = tint != null
        ? tint.withValues(alpha: isDark ? 0.18 : 0.22)
        : (isDark
            ? const Color(0xFF1A2133).withValues(alpha: widget.useBlur ? 0.62 : 0.80)
            : Colors.white.withValues(alpha: widget.useBlur ? 0.78 : 0.88));
    final bottomColor = tint != null
        ? tint.withValues(alpha: isDark ? 0.07 : 0.09)
        : (isDark
            ? const Color(0xFF111624).withValues(alpha: widget.useBlur ? 0.48 : 0.72)
            : Colors.white.withValues(alpha: widget.useBlur ? 0.56 : 0.72));

    final borderColor = widget.accentBorder ??
        (isDark
            ? Colors.white.withValues(alpha: 0.17)
            : Colors.white.withValues(alpha: 0.85));

    final decorated = AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      padding: widget.padding,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [topColor, bottomColor],
        ),
        borderRadius: BorderRadius.circular(widget.borderRadius),
        border: Border.all(color: borderColor, width: 1.1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.30 : 0.07),
            blurRadius: _pressed ? 12 : 20,
            offset: Offset(0, _pressed ? 4 : 8),
          ),
          if (widget.accentBorder != null)
            BoxShadow(
              color: widget.accentBorder!.withValues(alpha: 0.16),
              blurRadius: 18,
              spreadRadius: -4,
            ),
        ],
      ),
      child: widget.child,
    );

    final content = widget.useBlur
        ? ClipRRect(
            borderRadius: BorderRadius.circular(widget.borderRadius),
            child: BackdropFilter(
              filter: ImageFilter.blur(
                sigmaX: widget.blurSigma,
                sigmaY: widget.blurSigma,
              ),
              child: decorated,
            ),
          )
        : decorated;

    if (widget.onTap == null) {
      return Container(margin: widget.margin, child: content);
    }
    return Container(
      margin: widget.margin,
      child: AnimatedScale(
        scale: _pressed ? 0.975 : 1.0,
        duration: const Duration(milliseconds: 130),
        curve: Curves.easeOutCubic,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(widget.borderRadius),
            onHighlightChanged: (v) => setState(() => _pressed = v),
            onTap: widget.onTap,
            child: content,
          ),
        ),
      ),
    );
  }
}

/// Compact frosted glass pill button or chip.
class GlassPill extends StatefulWidget {
  const GlassPill({
    super.key,
    required this.label,
    this.icon,
    this.accentColor,
    this.onTap,
  });

  final String label;
  final IconData? icon;
  final Color? accentColor;
  final VoidCallback? onTap;

  @override
  State<GlassPill> createState() => _GlassPillState();
}

class _GlassPillState extends State<GlassPill> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = widget.accentColor ?? Theme.of(context).colorScheme.primary;
    final pill = Container(
      padding: const EdgeInsets.symmetric(
        horizontal: FitTokens.s12,
        vertical: FitTokens.s8,
      ),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? [
                  Colors.white.withValues(alpha: 0.13),
                  accent.withValues(alpha: 0.09),
                ]
              : [
                  Colors.white.withValues(alpha: 0.88),
                  accent.withValues(alpha: 0.12),
                ],
        ),
        borderRadius: BorderRadius.circular(FitTokens.rPill),
        border: Border.all(
          color: accent.withValues(alpha: isDark ? 0.34 : 0.28),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (widget.icon != null) ...[
            Icon(widget.icon, size: 17, color: accent),
            const SizedBox(width: 6),
          ],
          Text(
            widget.label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: isDark
                  ? FitTokens.textPrimaryDark
                  : FitTokens.textPrimaryLight,
            ),
          ),
        ],
      ),
    );

    if (widget.onTap == null) return pill;
    return AnimatedScale(
      scale: _pressed ? 0.96 : 1.0,
      duration: const Duration(milliseconds: 120),
      curve: Curves.easeOutCubic,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(FitTokens.rPill),
          onHighlightChanged: (v) => setState(() => _pressed = v),
          onTap: widget.onTap,
          child: pill,
        ),
      ),
    );
  }
}
