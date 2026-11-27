import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'package:nutri_flow/theme/ink_tokens.dart';

/// Points already in display order (oldest first) and display units.
@immutable
class LineScene {
  const LineScene({
    required this.values,
    required this.line,
    required this.fill,
    required this.dot,
    required this.grid,
    this.xs,
    this.reference,
    this.referenceColor,
  }) : assert(xs == null || xs.length == values.length, 'one x per value');

  final List<double> values;

  /// Where each value sits along the axis (a day number, say), in the
  /// same order; null spaces the points evenly. With them, the gap
  /// between two visits shows as a gap.
  final List<double>? xs;

  /// A level drawn across the chart as a dashed line (a target), kept
  /// inside the scale.
  final double? reference;
  final Color? referenceColor;
  final Color line;
  final Color fill;
  final Color dot;
  final Color grid;

  @override
  bool operator ==(Object other) =>
      other is LineScene &&
      other.line == line &&
      other.fill == fill &&
      other.dot == dot &&
      other.grid == grid &&
      other.reference == reference &&
      other.referenceColor == referenceColor &&
      _eq(other.values, values) &&
      _eq(other.xs ?? const [], xs ?? const []);

  @override
  int get hashCode => Object.hash(
    line,
    fill,
    dot,
    grid,
    reference,
    referenceColor,
    Object.hashAll(values),
    Object.hashAll(xs ?? const <double>[]),
  );

  /// Where each point sits across the width, 0 (left) to 1 (right):
  /// evenly spaced, or by [xs]; [mirrored] puts the first at the right.
  List<double> xFractions({bool mirrored = false}) {
    final n = values.length;
    final x = xs;
    final x0 = x == null || x.isEmpty ? 0.0 : x.first;
    final span = x == null || x.length < 2 ? 0.0 : x.last - x0;
    return [
      for (var i = 0; i < n; i++)
        switch (n == 1
            ? 0.5
            : x == null || span <= 0
            ? i / (n - 1)
            : ((x[i] - x0) / span).clamp(0.0, 1.0)) {
          final f => mirrored ? 1 - f : f,
        },
    ];
  }

  static bool _eq(List<double> a, List<double> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

/// Draws a [LineScene]; public so a test can read what it was given.
class LinePainter extends CustomPainter {
  LinePainter(this.scene, this.progress, {required this.mirrored});

  final LineScene scene;

  /// The axis runs right to left (the oldest point at the right).
  final bool mirrored;

  /// 0..1: how much of the line is drawn (animates on change).
  final double progress;

  final Paint _stroke = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.5
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
  final Paint _area = Paint()..style = PaintingStyle.fill;
  final Paint _dot = Paint()..style = PaintingStyle.fill;
  final Paint _grid = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1;
  final Paint _reference = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.5;
  final Path _path = Path();
  final Path _fillPath = Path();

  @override
  void paint(Canvas canvas, Size size) {
    final v = scene.values;
    if (v.isEmpty) return;
    final ref = scene.reference;
    var lo = v.reduce((a, b) => a < b ? a : b);
    var hi = v.reduce((a, b) => a > b ? a : b);
    if (ref != null && ref.isFinite) {
      if (ref < lo) lo = ref;
      if (ref > hi) hi = ref;
    }
    if (hi - lo < 1) {
      lo -= 0.5;
      hi += 0.5;
    }
    const pad = 8.0;
    final w = size.width - pad * 2;
    final h = size.height - pad * 2;
    final fractions = scene.xFractions(mirrored: mirrored);
    double yOf(double value) => pad + h * (1 - (value - lo) / (hi - lo));
    Offset at(int i) => Offset(pad + w * fractions[i], yOf(v[i]));

    _grid.color = scene.grid;
    for (final f in const [0.0, 0.5, 1.0]) {
      final y = pad + h * f;
      canvas.drawLine(Offset(pad, y), Offset(size.width - pad, y), _grid);
    }
    if (ref != null && ref.isFinite) {
      _reference.color = scene.referenceColor ?? scene.grid;
      final y = yOf(ref);
      const dash = 6.0;
      for (var x = pad; x < size.width - pad; x += dash * 2) {
        final end = x + dash > size.width - pad ? size.width - pad : x + dash;
        canvas.drawLine(Offset(x, y), Offset(end, y), _reference);
      }
    }

    final shown = (v.length - 1) * progress;
    _path.reset();
    _fillPath.reset();
    final first = at(0);
    _path.moveTo(first.dx, first.dy);
    _fillPath
      ..moveTo(first.dx, size.height - pad)
      ..lineTo(first.dx, first.dy);
    var last = first;
    for (var i = 1; i < v.length && i - 1 < shown; i++) {
      final a = at(i - 1);
      final b = at(i);
      final t = (shown - (i - 1)).clamp(0.0, 1.0);
      last = Offset.lerp(a, b, t)!;
      _path.lineTo(last.dx, last.dy);
      _fillPath.lineTo(last.dx, last.dy);
    }
    _fillPath
      ..lineTo(last.dx, size.height - pad)
      ..close();
    _area.shader = ui.Gradient.linear(
      const Offset(0, pad),
      Offset(0, size.height),
      [scene.fill, scene.fill.withValues(alpha: 0)],
    );
    canvas.drawPath(_fillPath, _area);
    _stroke.color = scene.line;
    canvas.drawPath(_path, _stroke);
    _dot.color = scene.dot;
    canvas.drawCircle(last, 4.5, _dot);
  }

  @override
  bool shouldRepaint(LinePainter old) =>
      old.scene != scene ||
      old.progress != progress ||
      old.mirrored != mirrored;
}

/// A small trend line; [semanticLabel] states the trend in words.
///
/// By default the time axis runs left to right in either language. With
/// [followDirection] it runs in the reading direction (oldest first at
/// the start: the right in Arabic), for a chart whose date labels sit
/// under it in a row that mirrors too.
class TrendLine extends StatelessWidget {
  const TrendLine({
    required this.scene,
    required this.semanticLabel,
    super.key,
    this.height = 120,
    this.followDirection = false,
  });

  final LineScene scene;
  final String semanticLabel;
  final double height;
  final bool followDirection;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: semanticLabel,
      container: true,
      child: ExcludeSemantics(
        child: RepaintBoundary(
          child: TweenAnimationBuilder<double>(
            key: ValueKey(scene),
            tween: Tween(begin: 0, end: 1),
            duration: context.motionFor(context.motion.change * 2),
            curve: context.motion.easeOut,
            builder: (context, t, _) => CustomPaint(
              size: Size.fromHeight(height),
              painter: LinePainter(
                scene,
                t,
                mirrored:
                    followDirection &&
                    Directionality.of(context) == TextDirection.rtl,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
