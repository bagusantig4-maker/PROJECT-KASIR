import 'package:flutter/material.dart';
import '../theme/app_radii.dart';

/// Shimmer Skeleton Loader premium untuk placeholder pemuatan data asinkron.
class ShimmerSkeleton extends StatefulWidget {
  final double? width;
  final double? height;
  final BorderRadius? borderRadius;
  final BoxShape shape;
  final Color? baseColor;
  final Color? highlightColor;

  const ShimmerSkeleton({
    super.key,
    this.width,
    this.height,
    this.borderRadius,
    this.shape = BoxShape.rectangle,
    this.baseColor,
    this.highlightColor,
  });

  /// Factory untuk membuat baris teks kerangka (placeholder baris)
  factory ShimmerSkeleton.line({
    Key? key,
    double width = double.infinity,
    double height = 14.0,
    BorderRadius? borderRadius,
  }) {
    return ShimmerSkeleton(
      key: key,
      width: width,
      height: height,
      borderRadius: borderRadius ?? AppRadii.borderSm,
    );
  }

  /// Factory untuk membuat avatar kerangka bulat
  factory ShimmerSkeleton.avatar({
    Key? key,
    double size = 44.0,
  }) {
    return ShimmerSkeleton(
      key: key,
      width: size,
      height: size,
      shape: BoxShape.circle,
    );
  }

  /// Factory untuk membuat kartu kerangka produk/transaksi
  factory ShimmerSkeleton.card({
    Key? key,
    double? width,
    double? height,
    BorderRadius? borderRadius,
  }) {
    return ShimmerSkeleton(
      key: key,
      width: width,
      height: height,
      borderRadius: borderRadius ?? AppRadii.borderLg,
    );
  }

  @override
  State<ShimmerSkeleton> createState() => _ShimmerSkeletonState();
}

class _ShimmerSkeletonState extends State<ShimmerSkeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final defaultBase = isDark ? const Color(0xFF1E232B) : const Color(0xFFE5E9EE);
    final defaultHighlight = isDark ? const Color(0xFF2C323C) : const Color(0xFFF4F6F9);

    final base = widget.baseColor ?? defaultBase;
    final highlight = widget.highlightColor ?? defaultHighlight;

    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          return Container(
            width: widget.width,
            height: widget.height,
            decoration: BoxDecoration(
              shape: widget.shape,
              borderRadius: widget.shape == BoxShape.circle ? null : (widget.borderRadius ?? AppRadii.borderMd),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                stops: [
                  _controller.value - 0.3,
                  _controller.value,
                  _controller.value + 0.3,
                ],
                colors: [
                  base,
                  highlight,
                  base,
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
