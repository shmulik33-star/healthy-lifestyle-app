import 'package:flutter/material.dart';

import '../../core/theme/design_tokens.dart';
import '../../shared/models/app_state.dart';

/// Line chart of the weigh-in history, drawn with a CustomPainter (no chart
/// library). Time runs left to right, the usual convention for charts even
/// in an RTL app; surrounding text stays RTL.
class WeightChart extends StatelessWidget {
  const WeightChart({super.key, required this.entries, this.target = 0});

  /// Any order; sorted by date here.
  final List<WeightEntry> entries;

  /// Goal weight; drawn as a dashed orange line when > 0.
  final double target;

  static String _date(DateTime d) => '${d.day}/${d.month}';

  @override
  Widget build(BuildContext context) {
    final sorted = [...entries]..sort((a, b) => a.date.compareTo(b.date));
    if (sorted.isEmpty) return const SizedBox.shrink();
    final weights = sorted.map((e) => e.weight);
    final low = weights.reduce((a, b) => a < b ? a : b);
    final high = weights.reduce((a, b) => a > b ? a : b);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Directionality(
          textDirection: TextDirection.ltr,
          child: SizedBox(
            height: 150,
            child: LayoutBuilder(
              builder: (context, box) {
                final painter = WeightChartPainter(
                  sorted,
                  line: FitDesign.teal,
                  grid: FitDesign.track,
                  target: target,
                );
                final size = Size(box.maxWidth, box.maxHeight);
                return Stack(
                  children: [
                    Positioned.fill(
                      child: CustomPaint(
                        key: const Key('weight_chart'),
                        painter: painter,
                      ),
                    ),
                    if (target > 0)
                      Positioned(
                        right: 0,
                        top: (painter.targetY(size) - 24).clamp(0.0, 126.0).toDouble(),
                        child: FitDesign.chip(
                          'יעד ${target.toStringAsFixed(target == target.roundToDouble() ? 0 : 1)} ק״ג',
                          FitDesign.orangeSoft,
                          FitDesign.orange,
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ),
        const SizedBox(height: 6),
        Directionality(
          textDirection: TextDirection.ltr,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(_date(sorted.first.date)),
              if (sorted.length > 1) Text(_date(sorted.last.date)),
            ],
          ),
        ),
        Text(
          'בין ${low.toStringAsFixed(1)} ל־${high.toStringAsFixed(1)} ק״ג',
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}

class WeightChartPainter extends CustomPainter {
  WeightChartPainter(
    this.sorted, {
    required this.line,
    required this.grid,
    this.target = 0,
  });

  final List<WeightEntry> sorted;
  final Color line;
  final Color grid;
  final double target;

  static const _pad = 12.0;

  /// The weight range the chart covers, widened to include the goal line
  /// so it is always on screen.
  (double, double) _range() {
    final weights = sorted.map((e) => e.weight).toList();
    var lo = weights.reduce((a, b) => a < b ? a : b);
    var hi = weights.reduce((a, b) => a > b ? a : b);
    if (target > 0) {
      if (target < lo) lo = target;
      if (target > hi) hi = target;
    }
    if (hi - lo < 0.5) {
      lo -= 0.5;
      hi += 0.5;
    }
    return (lo, hi);
  }

  double _y(double weight, Size size) {
    final (lo, hi) = _range();
    return _pad + (1 - (weight - lo) / (hi - lo)) * (size.height - 2 * _pad);
  }

  /// Vertical position of the goal line (only meaningful when target > 0).
  double targetY(Size size) => _y(target, size);

  /// Point positions inside [size] (with padding). Exposed for tests.
  List<Offset> points(Size size) {
    final t0 = sorted.first.date.millisecondsSinceEpoch.toDouble();
    final span = sorted.last.date.millisecondsSinceEpoch - t0;
    final w = size.width - 2 * _pad;
    return [
      for (var i = 0; i < sorted.length; i++)
        Offset(
          _pad +
              (sorted.length == 1 || span == 0
                  ? w / 2
                  : (sorted[i].date.millisecondsSinceEpoch - t0) / span * w),
          _y(sorted[i].weight, size),
        ),
    ];
  }

  /// Smooth through the points: horizontal control handles at the midpoint
  /// keep the curve monotone between neighbours (no overshoot).
  Path _smooth(List<Offset> pts) {
    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (var i = 1; i < pts.length; i++) {
      final mid = (pts[i - 1].dx + pts[i].dx) / 2;
      path.cubicTo(mid, pts[i - 1].dy, mid, pts[i].dy, pts[i].dx, pts[i].dy);
    }
    return path;
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (sorted.isEmpty) return;
    final pts = points(size);

    if (pts.length > 1) {
      final curve = _smooth(pts);
      final fill = Path.from(curve)
        ..lineTo(pts.last.dx, size.height)
        ..lineTo(pts.first.dx, size.height)
        ..close();
      canvas.drawPath(
        fill,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [line.withValues(alpha: .28), line.withValues(alpha: 0)],
          ).createShader(Offset.zero & size),
      );
      canvas.drawPath(
        curve,
        Paint()
          ..color = line
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.5
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
    }

    if (target > 0) {
      final y = _y(target, size);
      final dash = Paint()
        ..color = FitDesign.orange
        ..strokeWidth = 2;
      for (var x = 0.0; x < size.width; x += 12) {
        canvas.drawLine(Offset(x, y), Offset(x + 6, y), dash);
      }
    }

    final dot = Paint()..color = line;
    final ring = Paint()..color = Colors.white;
    for (final p in pts) {
      canvas.drawCircle(p, 6.5, ring);
      canvas.drawCircle(p, 4.5, dot);
    }
  }

  @override
  bool shouldRepaint(WeightChartPainter old) =>
      old.sorted != sorted ||
      old.line != line ||
      old.target != target ||
      old.grid != grid;
}
