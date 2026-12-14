import 'dart:math';
import 'package:flutter/material.dart';
import '../theme.dart';

/// 轻量级实时曲线组件（无外部图表库依赖）
class TrendChartCard extends StatelessWidget {
  final String title;
  final String unit;
  final List<double> values;
  final Color lineColor;
  final double? threshold;

  const TrendChartCard({
    super.key,
    required this.title,
    required this.unit,
    required this.values,
    required this.lineColor,
    this.threshold,
  });

  @override
  Widget build(BuildContext context) {
    final latest = values.isEmpty ? '--' : '${values.last.toStringAsFixed(1)} $unit';
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: AppColors.textHi,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const Spacer(),
              Text(
                latest,
                style: TextStyle(
                  color: lineColor,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 76,
            width: double.infinity,
            child: CustomPaint(
              painter: _SparklinePainter(
                values: values,
                color: lineColor,
                threshold: threshold,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SparklinePainter extends CustomPainter {
  final List<double> values;
  final Color color;
  final double? threshold;

  _SparklinePainter({
    required this.values,
    required this.color,
    this.threshold,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // 背景辅助网格线
    final gridPaint = Paint()
      ..color = AppColors.border.withValues(alpha: 0.6)
      ..strokeWidth = 0.7;
    for (var i = 0; i <= 2; i++) {
      final y = size.height * i / 2;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    if (values.length < 2) {
      return;
    }

    var minVal = values.reduce(min);
    var maxVal = values.reduce(max);
    if (threshold != null) {
      minVal = min(minVal, threshold!);
      maxVal = max(maxVal, threshold!);
    }
    if ((maxVal - minVal).abs() < 1e-3) {
      minVal -= 1;
      maxVal += 1;
    } else {
      final pad = (maxVal - minVal) * 0.12;
      minVal -= pad;
      maxVal += pad;
    }

    double toY(double v) {
      final t = (v - minVal) / (maxVal - minVal);
      return size.height - t * size.height;
    }

    // 报警阈值虚线
    if (threshold != null) {
      final ty = toY(threshold!);
      final thPaint = Paint()
        ..color = AppColors.danger.withValues(alpha: 0.65)
        ..strokeWidth = 1.0;
      const dash = 5.0;
      double x = 0;
      while (x < size.width) {
        canvas.drawLine(Offset(x, ty), Offset(min(x + dash, size.width), ty), thPaint);
        x += dash * 2;
      }
    }

    final path = Path();
    final fillPath = Path();
    final dx = size.width / (values.length - 1);

    for (var i = 0; i < values.length; i++) {
      final x = i * dx;
      final y = toY(values[i]);
      if (i == 0) {
        path.moveTo(x, y);
        fillPath.moveTo(x, size.height);
        fillPath.lineTo(x, y);
      } else {
        path.lineTo(x, y);
        fillPath.lineTo(x, y);
      }
    }
    fillPath.lineTo(size.width, size.height);
    fillPath.close();

    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          color.withValues(alpha: 0.28),
          color.withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));
    canvas.drawPath(fillPath, fillPaint);

    final linePaint = Paint()
      ..color = color
      ..strokeWidth = 2.0
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(path, linePaint);
  }

  @override
  bool shouldRepaint(covariant _SparklinePainter oldDelegate) => true;
}
