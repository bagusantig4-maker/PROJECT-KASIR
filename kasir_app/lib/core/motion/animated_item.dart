import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'motion_tokens.dart';

/// Pembungkus item daftar dengan animasi masuk bertahap (staggered entrance)
/// menggunakan slide halus dari bawah dan fade in.
class AnimatedItem extends StatelessWidget {
  final Widget child;
  final int index;
  final Duration? delay;
  final Duration duration;
  final double slideOffset;

  const AnimatedItem({
    required this.child,
    super.key,
    this.index = 0,
    this.delay,
    this.duration = MotionTokens.durationNormal,
    this.slideOffset = 18.0,
  });

  @override
  Widget build(BuildContext context) {
    // Batasi delay maksimum agar item di bawah tetap cepat muncul saat scroll
    final cappedIndex = index.clamp(0, 10);
    final effectiveDelay = delay ?? Duration(milliseconds: cappedIndex * 35);

    return child
        .animate(delay: effectiveDelay)
        .fadeIn(
          duration: duration,
          curve: Curves.easeOut,
        )
        .slideY(
          begin: slideOffset / 100.0,
          end: 0.0,
          duration: duration,
          curve: MotionTokens.easeOutDecel,
        );
  }
}
