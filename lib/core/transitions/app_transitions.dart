import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

/// ───────────────────────────────────────────────────────────────────────────
///  App-wide page transitions ("Anni Shared-Axis Combo").
///
///  ONE-LINE SWITCH: set [kAnniPageTransitions] to `false` to go back to the
///  stock Material transitions everywhere (page push/pop, tab switch, music
///  sheets, bottom-sheet timing). Nothing else needs to change.
///
///  Everything here is transform + opacity only: no blur, no ShaderMask, no
///  gradients, no animated shadows.
/// ───────────────────────────────────────────────────────────────────────────
const bool kAnniPageTransitions = true;

/// Emphasized decelerate curve used by every transition.
const Cubic kAnniDecel = Cubic(0.2, 0, 0, 1);

/// Dim put over the page that is being covered (spec: 12 %). The spec colour is
/// a warm brown tuned for the demo palette; black is theme-neutral for the
/// app's dark/light themes.
const Color kAnniDimColor = Color(0xFF000000);

/// Page transitions theme for [ThemeData.pageTransitionsTheme].
PageTransitionsTheme anniPageTransitionsTheme() {
  if (!kAnniPageTransitions) return const PageTransitionsTheme();
  return const PageTransitionsTheme(
    builders: <TargetPlatform, PageTransitionsBuilder>{
      TargetPlatform.android: AnniPageTransitionsBuilder(),
      TargetPlatform.iOS: AnniPageTransitionsBuilder(),
      TargetPlatform.fuchsia: AnniPageTransitionsBuilder(),
      TargetPlatform.linux: AnniPageTransitionsBuilder(),
      TargetPlatform.macOS: AnniPageTransitionsBuilder(),
      TargetPlatform.windows: AnniPageTransitionsBuilder(),
    },
  );
}

/// Forward: incoming page slides 24 % of its width + fades in (first 40 % of
/// the time) over 320 ms; the page underneath scales to 0.96, shifts 8 % left
/// and dims 12 %. Back: the exact reverse over 260 ms using the flipped curve
/// (fast start, soft landing). The interactive edge-swipe back is the system
/// back gesture (the manifest has enableOnBackInvokedCallback), which drives the
/// same controller, so the page follows the finger with these visuals.
class AnniPageTransitionsBuilder extends PageTransitionsBuilder {
  const AnniPageTransitionsBuilder();

  @override
  Duration get transitionDuration => const Duration(milliseconds: 320);

  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 260);

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    // Full-screen dialog style routes keep a vertical rise instead of the
    // sideways push.
    if (route.fullscreenDialog) {
      return _anniVertical(animation, secondaryAnimation, child);
    }
    return _AnniShared(
      animation: animation,
      secondaryAnimation: secondaryAnimation,
      child: child,
    );
  }
}

Widget _anniVertical(Animation<double> animation, Animation<double> secondary, Widget child) {
  final curved = CurvedAnimation(
    parent: animation,
    curve: kAnniDecel,
    reverseCurve: kAnniDecel.flipped,
  );
  return SlideTransition(
    position: Tween<Offset>(begin: const Offset(0, 1), end: Offset.zero).animate(curved),
    child: child,
  );
}

class _AnniShared extends StatefulWidget {
  const _AnniShared({
    required this.animation,
    required this.secondaryAnimation,
    required this.child,
  });

  final Animation<double> animation;
  final Animation<double> secondaryAnimation;
  final Widget child;

  @override
  State<_AnniShared> createState() => _AnniSharedState();
}

class _AnniSharedState extends State<_AnniShared> {
  late CurvedAnimation _inCurve;
  late CurvedAnimation _outCurve;
  late CurvedAnimation _fadeIn;
  late Animation<Offset> _slideIn;
  late Animation<double> _opacity;
  late Animation<Offset> _slideOut;
  late Animation<double> _scaleOut;
  late Animation<double> _dim;

  @override
  void initState() {
    super.initState();
    _setup();
  }

  @override
  void didUpdateWidget(covariant _AnniShared old) {
    super.didUpdateWidget(old);
    if (old.animation != widget.animation || old.secondaryAnimation != widget.secondaryAnimation) {
      _dispose();
      _setup();
    }
  }

  void _setup() {
    _inCurve = CurvedAnimation(
      parent: widget.animation,
      curve: kAnniDecel,
      reverseCurve: kAnniDecel.flipped,
    );
    _outCurve = CurvedAnimation(
      parent: widget.secondaryAnimation,
      curve: kAnniDecel,
      reverseCurve: kAnniDecel.flipped,
    );
    // Time based fade (hides the seam in the first ~130 ms).
    _fadeIn = CurvedAnimation(parent: widget.animation, curve: const Interval(0, 0.4));
    _slideIn = Tween<Offset>(begin: const Offset(0.24, 0), end: Offset.zero).animate(_inCurve);
    _opacity = _fadeIn;
    _slideOut = Tween<Offset>(begin: Offset.zero, end: const Offset(-0.08, 0)).animate(_outCurve);
    _scaleOut = Tween<double>(begin: 1.0, end: 0.96).animate(_outCurve);
    _dim = Tween<double>(begin: 0.0, end: 0.12).animate(_outCurve);
  }

  void _dispose() {
    _inCurve.dispose();
    _outCurve.dispose();
    _fadeIn.dispose();
  }

  @override
  void dispose() {
    _dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // `animation` = this page arriving / leaving; `secondaryAnimation` = a newer
    // page covering this one.
    return SlideTransition(
      position: _slideIn,
      child: FadeTransition(
        opacity: _opacity,
        child: SlideTransition(
          position: _slideOut,
          child: ScaleTransition(
            scale: _scaleOut,
            child: Stack(
              fit: StackFit.passthrough,
              children: [
                widget.child,
                Positioned.fill(
                  child: IgnorePointer(
                    child: FadeTransition(
                      opacity: _dim,
                      child: const ColoredBox(color: kAnniDimColor),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ── Sheet-style routes (Now Playing, music reels) ───────────────────────────

/// Spring curve (mass 1, stiffness 210, damping 26: ratio ~0.9, overshoot
/// < 0.2 %) sampled over [seconds]; clamped to 1 so the sheet never overshoots
/// and exposes a gap.
class AnniSpringCurve extends Curve {
  AnniSpringCurve({this.seconds = 0.48})
    : _sim = SpringSimulation(
        const SpringDescription(mass: 1, stiffness: 210, damping: 26),
        0,
        1,
        0,
      );

  final double seconds;
  final SpringSimulation _sim;

  @override
  double transformInternal(double t) => math.min(1.0, _sim.x(t * seconds));
}

/// Full-screen route that rises from the bottom (spring, ~480 ms) and collapses
/// in 260 ms with the flipped emphasized curve. Falls back to the old 350 ms
/// slide when [kAnniPageTransitions] is false.
Route<T> anniSheetRoute<T>(Widget page) {
  if (!kAnniPageTransitions) {
    return PageRouteBuilder<T>(
      pageBuilder: (context, animation, secondaryAnimation) => page,
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        final tween = Tween(begin: const Offset(0.0, 1.0), end: Offset.zero)
            .chain(CurveTween(curve: Curves.easeInOutCubic));
        return SlideTransition(position: animation.drive(tween), child: child);
      },
      transitionDuration: const Duration(milliseconds: 350),
      reverseTransitionDuration: const Duration(milliseconds: 300),
    );
  }
  final spring = AnniSpringCurve();
  return PageRouteBuilder<T>(
    pageBuilder: (context, animation, secondaryAnimation) => page,
    transitionDuration: const Duration(milliseconds: 480),
    reverseTransitionDuration: const Duration(milliseconds: 260),
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: spring,
        reverseCurve: kAnniDecel.flipped,
      );
      return SlideTransition(
        position: Tween<Offset>(begin: const Offset(0, 1), end: Offset.zero).animate(curved),
        child: child,
      );
    },
  );
}

// ── Bottom sheets ───────────────────────────────────────────────────────────

/// Open 280 ms decelerate, close 220 ms accelerate. Pass as
/// `showModalBottomSheet(sheetAnimationStyle: kAnniSheetAnimationStyle)`;
/// null (= framework default) when the switch is off.
const AnimationStyle? kAnniSheetAnimationStyle = kAnniPageTransitions
    ? AnimationStyle(
        duration: Duration(milliseconds: 280),
        reverseDuration: Duration(milliseconds: 220),
        curve: kAnniDecel,
        reverseCurve: Cubic(0.3, 0, 0.8, 0.15),
      )
    : null;

// ── Tab switch (bottom navigation) ──────────────────────────────────────────

/// Keeps every visited tab alive (like IndexedStack) and cross-fades between the
/// old and new tab in 180 ms with an 8 px vertical shift. Hidden tabs are
/// off-stage and their tickers are paused. When [kAnniPageTransitions] is false
/// it behaves exactly like the previous IndexedStack.
class AnniTabSwitcher extends StatefulWidget {
  const AnniTabSwitcher({super.key, required this.index, required this.children});

  final int index;
  final List<Widget> children;

  @override
  State<AnniTabSwitcher> createState() => _AnniTabSwitcherState();
}

class _AnniTabSwitcherState extends State<AnniTabSwitcher> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 180),
    value: 1.0,
  );
  late final CurvedAnimation _curve = CurvedAnimation(parent: _c, curve: kAnniDecel);
  late List<bool> _visited;
  int? _leaving;

  @override
  void initState() {
    super.initState();
    _visited = List<bool>.filled(widget.children.length, false);
    if (widget.index >= 0 && widget.index < _visited.length) _visited[widget.index] = true;
  }

  @override
  void didUpdateWidget(covariant AnniTabSwitcher old) {
    super.didUpdateWidget(old);
    if (_visited.length != widget.children.length) {
      final ext = List<bool>.filled(widget.children.length, false);
      for (var i = 0; i < _visited.length && i < ext.length; i++) {
        ext[i] = _visited[i];
      }
      _visited = ext;
    }
    if (widget.index >= 0 && widget.index < _visited.length) _visited[widget.index] = true;
    if (old.index != widget.index && kAnniPageTransitions) {
      _leaving = old.index;
      _c.forward(from: 0).whenCompleteOrCancel(() {
        if (mounted) setState(() => _leaving = null);
      });
    } else if (old.index != widget.index) {
      _leaving = null;
    }
  }

  @override
  void dispose() {
    _curve.dispose();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!kAnniPageTransitions) {
      return IndexedStack(
        index: widget.index,
        children: [
          for (var i = 0; i < widget.children.length; i++)
            _visited[i]
                ? TickerMode(enabled: i == widget.index, child: widget.children[i])
                : const SizedBox.shrink(),
        ],
      );
    }
    return Stack(
      children: [
        for (var i = 0; i < widget.children.length; i++)
          if (!_visited[i])
            const SizedBox.shrink()
          else
            _TabSlot(
              key: ValueKey<int>(i),
              active: i == widget.index,
              leaving: i == _leaving,
              animation: _curve,
              child: widget.children[i],
            ),
      ],
    );
  }
}

class _TabSlot extends StatelessWidget {
  const _TabSlot({
    super.key,
    required this.active,
    required this.leaving,
    required this.animation,
    required this.child,
  });

  final bool active;
  final bool leaving;
  final Animation<double> animation;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final visible = active || leaving;
    // Same widget structure in every state so a tab's element (and State) is
    // never re-parented. entering: fade 0 -> 1 and 8 px up; leaving: fade 1 -> 0
    // and 8 px up. Offstage = not painted / not hit-tested; TickerMode pauses
    // animations of hidden tabs.
    final fade = active ? animation : ReverseAnimation(animation);
    return TickerMode(
      enabled: visible,
      child: Offstage(
        offstage: !visible,
        child: FadeTransition(
          opacity: fade,
          child: AnimatedBuilder(
            animation: animation,
            child: child,
            builder: (context, child) {
              final t = animation.value;
              final dy = active ? 8.0 * (1 - t) : -8.0 * t;
              return Transform.translate(offset: Offset(0, dy), child: child);
            },
          ),
        ),
      ),
    );
  }
}
