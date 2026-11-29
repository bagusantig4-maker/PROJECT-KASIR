import 'package:flutter/material.dart';
import '../theme/app_typography.dart';
import 'motion_tokens.dart';

/// Komponen counter teks dengan animasi transisi angka geser (slide & roll)
/// dan efek scale bounce ketika angka berubah.
class AnimatedCounter extends StatelessWidget {
  final String value;
  final TextStyle? style;
  final Duration duration;
  final Curve curve;
  final bool enablePunch;

  const AnimatedCounter({
    required this.value,
    super.key,
    this.style,
    this.duration = MotionTokens.durationNormal,
    this.curve = Curves.easeOutCubic,
    this.enablePunch = true,
  });

  @override
  Widget build(BuildContext context) {
    final effectiveStyle = (style ?? AppTypography.priceLarge).copyWith(
      fontFeatures: AppTypography.tabularFigures,
    );

    return AnimatedSwitcher(
      duration: duration,
      switchInCurve: curve,
      switchOutCurve: Curves.easeInCubic,
      transitionBuilder: (Widget child, Animation<double> animation) {
        final inAnimation = Tween<Offset>(
          begin: const Offset(0.0, 0.4),
          end: Offset.zero,
        ).animate(animation);

        final scaleAnimation = enablePunch
            ? Tween<double>(begin: 0.85, end: 1.0).animate(
                CurvedAnimation(parent: animation, curve: MotionTokens.springBounce),
              )
            : const AlwaysStoppedAnimation(1.0);

        return SlideTransition(
          position: inAnimation,
          child: ScaleTransition(
            scale: scaleAnimation,
            child: FadeTransition(
              opacity: animation,
              child: child,
            ),
          ),
        );
      },
      child: Text(
        value,
        key: ValueKey<String>(value),
        style: effectiveStyle,
      ),
    );
  }
}

/// Badge counter bulat yang membal (punch) saat jumlah berubah
class AnimatedBadgeCounter extends StatelessWidget {
  final int count;
  final String? text;
  final Color? backgroundColor;
  final Color? textColor;
  final double size;

  const AnimatedBadgeCounter({
    required this.count,
    super.key,
    this.text,
    this.backgroundColor,
    this.textColor,
    this.size = 22.0,
  });

  @override
  Widget build(BuildContext context) {
    if (count <= 0 && (text == null || text == '0')) return const SizedBox.shrink();

    final theme = Theme.of(context);
    final bgColor = backgroundColor ?? theme.colorScheme.primary;
    final fgColor = textColor ?? Colors.white;
    final displayValue = text ?? (count > 99 ? '99+' : '$count');

    return RepaintBoundary(
      child: AnimatedSwitcher(
        duration: MotionTokens.durationNormal,
        transitionBuilder: (child, animation) {
          return ScaleTransition(
            scale: CurvedAnimation(
              parent: animation,
              curve: MotionTokens.springBounce,
            ),
            child: FadeTransition(
              opacity: animation,
              child: child,
            ),
          );
        },
        child: Container(
          key: ValueKey<String>(displayValue),
          constraints: BoxConstraints(minWidth: size, minHeight: size),
          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(size / 2),
            boxShadow: [
              BoxShadow(
                color: bgColor.withValues(alpha: 0.4),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          alignment: Alignment.center,
          child: Text(
            displayValue,
            style: TextStyle(
              color: fgColor,
              fontSize: 11,
              fontWeight: FontWeight.w800,
              fontFeatures: AppTypography.tabularFigures,
            ),
          ),
        ),
      ),
    );
  }
}
