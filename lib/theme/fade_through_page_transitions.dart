import 'package:flutter/material.dart';
import 'package:fox/theme/motion.dart';

/// Fade-through route transition: the outgoing page fades out while the
/// incoming one fades in and settles from 96% scale.
///
/// Honours reduced motion by returning the child untouched, so the route swaps
/// without animating.
class FadeThroughPageTransitionsBuilder extends PageTransitionsBuilder {
  const FadeThroughPageTransitionsBuilder();

  @override
  Duration get transitionDuration => Motion.long;

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) return child;
    return FadeTransition(
      opacity: CurvedAnimation(parent: animation, curve: Motion.decelerate),
      child: FadeTransition(
        opacity: Tween<double>(begin: 1, end: 0).animate(
          CurvedAnimation(parent: secondaryAnimation, curve: Motion.accelerate),
        ),
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.96, end: 1).animate(
            CurvedAnimation(parent: animation, curve: Motion.decelerate),
          ),
          child: child,
        ),
      ),
    );
  }
}
