import 'package:flutter/material.dart';

/// Shared Phase 3 motion helpers that automatically honor the user's
/// system reduced-motion setting (`MediaQuery.disableAnimationsOf`).
abstract final class Phase3Motion {
  static const Duration fast = Duration(milliseconds: 180);
  static const Duration standard = Duration(milliseconds: 280);
  static const Duration celebration = Duration(milliseconds: 480);

  static const Curve easeOutExpo = Curves.easeOutCubic;

  static bool isReducedMotion(BuildContext context) =>
      MediaQuery.disableAnimationsOf(context);

  static Duration effectiveDuration(BuildContext context, Duration base) {
    return isReducedMotion(context) ? Duration.zero : base;
  }

  /// Smooth fade + gentle upward slide transition for pushed screens (e.g. Quest Portal).
  static Route<T> buildPortalRoute<T>({
    required RouteSettings settings,
    required WidgetBuilder builder,
  }) {
    return PageRouteBuilder<T>(
      settings: settings,
      transitionDuration: standard,
      reverseTransitionDuration: fast,
      pageBuilder: (
        BuildContext context,
        Animation<double> animation,
        Animation<double> secondaryAnimation,
      ) => builder(context),
      transitionsBuilder:
          (
            BuildContext context,
            Animation<double> animation,
            Animation<double> secondaryAnimation,
            Widget child,
          ) {
            if (isReducedMotion(context)) {
              return child;
            }
            final CurvedAnimation curved = CurvedAnimation(
              parent: animation,
              curve: easeOutExpo,
              reverseCurve: Curves.easeInCubic,
            );
            return FadeTransition(
              opacity: curved,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0.0, 0.045),
                  end: Offset.zero,
                ).animate(curved),
                child: child,
              ),
            );
          },
    );
  }
}

/// Subtle breathing aura ring for active map stage nodes or harvestable Mana Wells.
/// Disables repeating motion automatically when reduced motion is enabled.
class BreathingGlow extends StatefulWidget {
  const BreathingGlow({
    super.key,
    required this.child,
    this.active = true,
    this.minScale = 0.96,
    this.maxScale = 1.06,
    this.duration = const Duration(milliseconds: 1800),
  });

  final Widget child;
  final bool active;
  final double minScale;
  final double maxScale;
  final Duration duration;

  @override
  State<BreathingGlow> createState() => _BreathingGlowState();
}

class _BreathingGlowState extends State<BreathingGlow>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.duration);
    _scale = Tween<double>(
      begin: widget.minScale,
      end: widget.maxScale,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncController();
  }

  @override
  void didUpdateWidget(covariant BreathingGlow oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncController();
  }

  void _syncController() {
    final bool reduced = Phase3Motion.isReducedMotion(context);
    if (widget.active && !reduced) {
      if (!_controller.isAnimating) {
        _controller.repeat(reverse: true);
      }
    } else {
      _controller.stop();
      _controller.value = 0.5;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ScaleTransition(scale: _scale, child: widget.child);
  }
}

/// Entrance fade-and-rise animation for cards, banners, and newly unlocked elements.
class FadeSlideReveal extends StatelessWidget {
  const FadeSlideReveal({
    super.key,
    required this.child,
    this.duration = Phase3Motion.standard,
    this.offsetY = 10.0,
  });

  final Widget child;
  final Duration duration;
  final double offsetY;

  @override
  Widget build(BuildContext context) {
    final Duration effective = Phase3Motion.effectiveDuration(
      context,
      duration,
    );
    if (effective == Duration.zero) {
      return child;
    }
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0.0, end: 1.0),
      duration: effective,
      curve: Phase3Motion.easeOutExpo,
      builder: (BuildContext context, double value, Widget? builtChild) {
        return Opacity(
          opacity: value,
          child: Transform.translate(
            offset: Offset(0, (1.0 - value) * offsetY),
            child: builtChild,
          ),
        );
      },
      child: child,
    );
  }
}
