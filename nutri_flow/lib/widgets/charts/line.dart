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
  });

  final List<double> values;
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
      _eq(other.values, values);

  @override
  int get hashCode =>
      Object.hash(line, fill, dot, grid, Object.hashAll(values));

  static bool _eq(List<double> a, List<double> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

class _LinePainter extends CustomPainter {
  _LinePainter(this.scene, this.progress);

  final LineScene scene;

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
  final Path _path = Path();
  final Path _fillPath = Path();

  @override
  void paint(Canvas canvas, Size size) {
    final v = scene.values;
    if (v.isEmpty) return;
    var lo = v.reduce((a, b) => a < b ? a : b);
    var hi = v.reduce((a, b) => a > b ? a : b);
    if (hi - lo < 1) {
      lo -= 0.5;
      hi += 0.5;
    }
    const pad = 8.0;
    final w = size.width - pad * 2;
    final h = size.height - pad * 2;
    Offset at(int i) => Offset(
      pad + (v.length == 1 ? w / 2 : w * i / (v.length - 1)),
      pad + h * (1 - (v[i] - lo) / (hi - lo)),
    );

    _grid.color = scene.grid;
    for (final f in const [0.0, 0.5, 1.0]) {
      final y = pad + h * f;
      canvas.drawLine(Offset(pad, y), Offset(size.width - pad, y), _grid);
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
  bool shouldRepaint(_LinePainter old) =>
      old.scene != scene || old.progress != progress;
}

/// A small trend line. The time axis is data, so it never mirrors in RTL;
/// [semanticLabel] states the trend in words.
class TrendLine extends StatelessWidget {
  const TrendLine({
    required this.scene,
    required this.semanticLabel,
    super.key,
    this.height = 120,
  });

  final LineScene scene;
  final String semanticLabel;
  final double height;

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
              painter: _LinePainter(scene, t),
            ),
          ),
        ),
      ),
    );
  }
}
