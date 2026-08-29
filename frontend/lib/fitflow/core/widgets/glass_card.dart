import 'dart:ui';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// A card with a glassmorphism effect (blur) on mobile and a solid/semi-transparent
/// background on web for better performance.
class GlassCard extends StatelessWidget {
  final Widget child;
  final double borderRadius;
  final double blur;
  final double opacity;
  final Color? color;
  final Border? border;
  final EdgeInsetsGeometry? padding;
  final Clip clipBehavior;

  const GlassCard({
    super.key,
    required this.child,
    this.borderRadius = 24,
    this.blur = 12.0,
    this.opacity = 0.03,
    this.color,
    this.border,
    this.padding,
    this.clipBehavior = Clip.antiAlias,
  });

  @override
  Widget build(BuildContext context) {
    final double effectiveOpacity = kIsWeb ? (opacity + 0.05).clamp(0.0, 1.0) : opacity;
    final Color effectiveColor = color ?? Colors.white.withValues(alpha: effectiveOpacity);
    final Border effectiveBorder = border ?? Border.all(
      color: Colors.white.withValues(alpha: 0.08),
      width: 1.0,
    );

    final Widget card = Material(
      color: effectiveColor,
      borderRadius: BorderRadius.circular(borderRadius),
      child: Container(
        padding: padding,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(borderRadius),
          border: effectiveBorder,
        ),
        child: child,
      ),
    );

    if (kIsWeb) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        clipBehavior: clipBehavior,
        child: card,
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      clipBehavior: clipBehavior,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
        child: card,
      ),
    );
  }
}
