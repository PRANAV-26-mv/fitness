import 'dart:ui';
import 'package:flutter/material.dart';
import '../theme/fitlife_tokens.dart';

/// Spatial glassmorphism surface with subtle 3D elevation, hairline border, and smooth press scale.
class GlassCard extends StatefulWidget {
  const GlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(FitTokens.s16),
    this.margin,
    this.borderRadius = FitTokens.r20,
    this.accentBorder,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final double borderRadius;
  final Color? accentBorder;
  final VoidCallback? onTap;

  @override
  State<GlassCard> createState() => _GlassCardState();
}

class _GlassCardState extends State<GlassCard> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark
        ? FitTokens.darkSurface.withValues(alpha: 0.78)
        : FitTokens.lightSurface.withValues(alpha: 0.88);
    final borderColor = widget.accentBorder ??
        (isDark
            ? Colors.white.withValues(alpha: 0.09)
            : FitTokens.lightBorder);

    final content = ClipRRect(
      borderRadius: BorderRadius.circular(widget.borderRadius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          padding: widget.padding,
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(widget.borderRadius),
            border: Border.all(color: borderColor, width: 1),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.28 : 0.06),
                blurRadius: _pressed ? 12 : 20,
                offset: Offset(0, _pressed ? 4 : 8),
              ),
            ],
          ),
          child: widget.child,
        ),
      ),
    );

    if (widget.onTap == null) {
      return Container(margin: widget.margin, child: content);
    }
    return Container(
      margin: widget.margin,
      child: AnimatedScale(
        scale: _pressed ? 0.98 : 1.0,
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
