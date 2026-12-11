import 'package:flutter/cupertino.dart'
    show CupertinoPageTransitionsBuilder, CupertinoRouteTransitionMixin;
import 'package:flutter/material.dart';
import 'package:fox/theme/motion.dart';

/// Fade-through route transition: the outgoing page fades out while the
/// incoming one fades in and settles from 96% scale.
///
/// [duration] defaults to [Motion.long]. A zero [duration] means reduced
/// motion: the route swaps immediately and the child is returned untouched.
/// Reduced motion is resolved by the caller, because the duration getter has
/// no context to read the platform setting from.
class FadeThroughPageTransitionsBuilder extends PageTransitionsBuilder {
  const FadeThroughPageTransitionsBuilder({this.duration = Motion.long});

  final Duration duration;

  @override
  Duration get transitionDuration => duration;

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (duration == Duration.zero) return child;
    // Drive the animation instead of building a CurvedAnimation: Flutter
    // re-invokes buildTransitions per frame, and each CurvedAnimation would
    // register an undisposed status listener.
    final curved = animation.drive(CurveTween(curve: Motion.decelerate));
    final leaving = Tween<double>(begin: 1, end: 0)
        .chain(CurveTween(curve: Motion.accelerate));
    return FadeTransition(
      opacity: curved,
      child: FadeTransition(
        opacity: leaving.animate(secondaryAnimation),
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.96, end: 1).animate(curved),
          child: child,
        ),
      ),
    );
  }
}

/// [CupertinoPageTransitionsBuilder] with the same interactive edge-swipe back
/// gesture, but a [duration] the caller can zero for reduced motion.
class ReducedMotionCupertinoPageTransitionsBuilder
    extends CupertinoPageTransitionsBuilder {
  const ReducedMotionCupertinoPageTransitionsBuilder({
    this.duration = CupertinoRouteTransitionMixin.kTransitionDuration,
  });

  final Duration duration;

  @override
  Duration get transitionDuration => duration;
}
