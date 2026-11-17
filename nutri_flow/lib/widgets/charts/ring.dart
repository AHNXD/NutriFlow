import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:nutri_flow/theme/ink_tokens.dart';

/// One arc of a ring: a share of the full circle, and its colour.
@immutable
class RingSegment {
  const RingSegment(this.fraction, this.color);
  final double fraction;
  final Color color;

  @override
  bool operator ==(Object other) =>
      other is RingSegment &&
      other.fraction == fraction &&
      other.color == color;
  @override
  int get hashCode => Object.hash(fraction, color);
}

/// Everything the ring painter draws, already resolved to colours and
/// fractions. Value equality makes `shouldRepaint` one compare.
@immutable
class RingScene {
  const RingScene({
    required this.segments,
    required this.track,
    required this.stroke,
    this.gap = 0,
  });

  final List<RingSegment> segments;
  final Color track;
  final double stroke;

  /// Gap between segments, in radians.
  final double gap;

  @override
  bool operator ==(Object other) =>
      other is RingScene &&
      other.track == track &&
      other.stroke == stroke &&
      other.gap == gap &&
      _listEq(other.segments, segments);

  @override
  int get hashCode => Object.hash(track, stroke, gap, Object.hashAll(segments));

  static bool _listEq(List<RingSegment> a, List<RingSegment> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  RingScene scaled(double t) => RingScene(
    segments: [for (final s in segments) RingSegment(s.fraction * t, s.color)],
    track: track,
    stroke: stroke,
    gap: gap,
  );
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.scene);
  final RingScene scene;

  final Paint _track = Paint()..style = PaintingStyle.stroke;
  final Paint _arc = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;

  @override
  void paint(Canvas canvas, Size size) {
    final r = (math.min(size.width, size.height) - scene.stroke) / 2;
    final rect = Rect.fromCircle(center: size.center(Offset.zero), radius: r);
    _track
      ..color = scene.track
      ..strokeWidth = scene.stroke;
    canvas.drawArc(rect, 0, math.pi * 2, false, _track);
    // Clockwise from 12 o'clock. A ring has no handedness, so it does not
    // mirror in RTL.
    var start = -math.pi / 2;
    final multi = scene.segments.length > 1;
    for (final s in scene.segments) {
      final sweep = (s.fraction.clamp(0.0, 1.0)) * math.pi * 2;
      final drawn = multi ? math.max<double>(0, sweep - scene.gap) : sweep;
      if (drawn > 0.001) {
        _arc
          ..color = s.color
          ..strokeWidth = scene.stroke;
        canvas.drawArc(rect, start, drawn, false, _arc);
      }
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.scene != scene;
}

/// A ring that animates its arcs to new values (300 ms ease-out; instant
/// under reduced motion). [semanticLabel] says the value in words; the
/// painting itself is silent.
class InkRing extends StatelessWidget {
  const InkRing({
    required this.scene,
    required this.size,
    required this.semanticLabel,
    super.key,
    this.child,
  });

  final RingScene scene;
  final double size;
  final String semanticLabel;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: semanticLabel,
      container: true,
      child: SizedBox.square(
        dimension: size,
        child: Stack(
          alignment: Alignment.center,
          children: [
            ExcludeSemantics(
              child: RepaintBoundary(
                child: TweenAnimationBuilder<double>(
                  key: ValueKey(scene),
                  tween: Tween(begin: 0, end: 1),
                  duration: context.motionFor(context.motion.change * 2),
                  curve: context.motion.easeOut,
                  builder: (context, t, _) => CustomPaint(
                    size: Size.square(size),
                    painter: _RingPainter(scene.scaled(t)),
                  ),
                ),
              ),
            ),
            ?child,
          ],
        ),
      ),
    );
  }
}

/// A ring that eases between progress values instead of redrawing from
/// zero — for values that change while the user types.
class LiveRing extends StatelessWidget {
  const LiveRing({
    required this.segments,
    required this.track,
    required this.stroke,
    required this.size,
    required this.semanticLabel,
    super.key,
    this.gap = 0.06,
    this.child,
  });

  final List<RingSegment> segments;
  final Color track;
  final double stroke;
  final double size;
  final String semanticLabel;
  final double gap;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final duration = context.motionFor(context.motion.change);
    final curve = context.motion.easeOut;
    return Semantics(
      label: semanticLabel,
      container: true,
      child: SizedBox.square(
        dimension: size,
        child: Stack(
          alignment: Alignment.center,
          children: [
            ExcludeSemantics(
              child: RepaintBoundary(
                child: _TweenSegments(
                  segments: segments,
                  duration: duration,
                  curve: curve,
                  builder: (s) => CustomPaint(
                    size: Size.square(size),
                    painter: _RingPainter(
                      RingScene(
                        segments: s,
                        track: track,
                        stroke: stroke,
                        gap: gap,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            ?child,
          ],
        ),
      ),
    );
  }
}

/// Tweens each segment's fraction from where it was to where it is now.
class _TweenSegments extends StatelessWidget {
  const _TweenSegments({
    required this.segments,
    required this.duration,
    required this.curve,
    required this.builder,
  });

  final List<RingSegment> segments;
  final Duration duration;
  final Curve curve;
  final Widget Function(List<RingSegment>) builder;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<List<double>>(
      tween: _ListTween(end: [for (final s in segments) s.fraction]),
      duration: duration,
      curve: curve,
      builder: (context, values, _) => builder([
        for (var i = 0; i < segments.length; i++)
          RingSegment(
            i < values.length ? values[i] : segments[i].fraction,
            segments[i].color,
          ),
      ]),
    );
  }
}

class _ListTween extends Tween<List<double>> {
  _ListTween({required List<double> super.end});

  @override
  List<double> lerp(double t) {
    final b = begin ?? List.filled(end!.length, 0);
    return [
      for (var i = 0; i < end!.length; i++)
        (i < b.length ? b[i] : 0) + (end![i] - (i < b.length ? b[i] : 0)) * t,
    ];
  }
}
