import 'package:flutter/cupertino.dart';
import 'package:go_router/go_router.dart';
import 'motion_tokens.dart';

/// Transisi halaman bergaya iOS/Cupertino dengan kurva pegas halus
/// dan gesture geser kembali (swipe-back / pop gesture).
class PremiumSlidePageRoute<T> extends PageRoute<T>
    with CupertinoRouteTransitionMixin<T> {
  final WidgetBuilder builder;
  @override
  final String? title;

  PremiumSlidePageRoute({
    required this.builder,
    this.title,
    super.settings,
  });

  @override
  Widget buildContent(BuildContext context) => builder(context);

  @override
  Duration get transitionDuration => MotionTokens.durationNormal;

  @override
  Duration get reverseTransitionDuration => MotionTokens.durationNormal;

  @override
  bool get maintainState => true;
}

/// Helper transisi fade & slide untuk GoRouter CustomTransitionPage
CustomTransitionPage<T> buildPremiumPageTransition<T>({
  required Widget child,
  required LocalKey key,
  bool isModal = false,
}) {
  return CustomTransitionPage<T>(
    key: key,
    child: child,
    transitionDuration: MotionTokens.durationNormal,
    reverseTransitionDuration: MotionTokens.durationNormal,
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      if (isModal) {
        final slideTween = Tween<Offset>(
          begin: const Offset(0.0, 0.15),
          end: Offset.zero,
        ).chain(CurveTween(curve: MotionTokens.easeOutDecel));

        final fadeTween = Tween<double>(begin: 0.0, end: 1.0)
            .chain(CurveTween(curve: Curves.easeOut));

        return SlideTransition(
          position: animation.drive(slideTween),
          child: FadeTransition(
            opacity: animation.drive(fadeTween),
            child: child,
          ),
        );
      } else {
        // Horizontal slide with subtle scale & fade
        final slideTween = Tween<Offset>(
          begin: const Offset(0.2, 0.0),
          end: Offset.zero,
        ).chain(CurveTween(curve: MotionTokens.easeOutDecel));

        final fadeTween = Tween<double>(begin: 0.0, end: 1.0)
            .chain(CurveTween(curve: Curves.easeOut));

        return SlideTransition(
          position: animation.drive(slideTween),
          child: FadeTransition(
            opacity: animation.drive(fadeTween),
            child: child,
          ),
        );
      }
    },
  );
}
