import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../shared/models/app_state.dart';

/// Line chart of the weigh-in history, drawn with a CustomPainter (no chart
/// library). Time runs left to right, the usual convention for charts even
/// in an RTL app; surrounding text stays RTL.
class WeightChart extends StatelessWidget {
  const WeightChart({super.key, required this.entries});

  /// Any order; sorted by date here.
  final List<WeightEntry> entries;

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
            child: CustomPaint(
              key: const Key('weight_chart'),
              painter: WeightChartPainter(
                sorted,
                line: AppTheme.coral,
                grid: Colors.black12,
              ),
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
  WeightChartPainter(this.sorted, {required this.line, required this.grid});

  final List<WeightEntry> sorted;
  final Color line;
  final Color grid;

  /// Point positions inside [size] (with padding). Exposed for tests.
  List<Offset> points(Size size) {
    const pad = 12.0;
    final weights = sorted.map((e) => e.weight);
    var lo = weights.reduce((a, b) => a < b ? a : b);
    var hi = weights.reduce((a, b) => a > b ? a : b);
    if (hi - lo < 0.5) {
      lo -= 0.5;
      hi += 0.5;
    }
    final t0 = sorted.first.date.millisecondsSinceEpoch.toDouble();
    final span = sorted.last.date.millisecondsSinceEpoch - t0;
    final w = size.width - 2 * pad;
    final h = size.height - 2 * pad;
    return [
      for (var i = 0; i < sorted.length; i++)
        Offset(
          pad +
              (sorted.length == 1 || span == 0
                  ? w / 2
                  : (sorted[i].date.millisecondsSinceEpoch - t0) / span * w),
          pad + (1 - (sorted[i].weight - lo) / (hi - lo)) * h,
        ),
    ];
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (sorted.isEmpty) return;
    final gridPaint = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (var i = 0; i < 3; i++) {
      final y = 12 + (size.height - 24) * i / 2;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }
    final pts = points(size);
    if (pts.length > 1) {
      final path = Path()..moveTo(pts.first.dx, pts.first.dy);
      for (final p in pts.skip(1)) {
        path.lineTo(p.dx, p.dy);
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = line
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..strokeJoin = StrokeJoin.round,
      );
    }
    final dot = Paint()..color = line;
    for (final p in pts) {
      canvas.drawCircle(p, 4.5, dot);
    }
  }

  @override
  bool shouldRepaint(WeightChartPainter old) =>
      old.sorted != sorted || old.line != line;
}
