import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// 측정 포인트를 도형(정다각형) 둘레에 배치하여 시각화하는 위젯.
/// pointCount == 4  → 다이아몬드(마름모) 형태로 표시 (Clamp Ring 등)
/// pointCount == 8  → 팔각형 형태로 표시 (Heater Block 등)
/// 그 외 값도 정n각형으로 일반화하여 표시한다.
class MeasurementPointDiagram extends StatelessWidget {
  final int pointCount;
  final List<double?> values;
  final double specMin;
  final double specMax;
  final ValueChanged<int> onTapPoint;
  final double size;
  final String? centerLabel;

  const MeasurementPointDiagram({
    super.key,
    required this.pointCount,
    required this.values,
    required this.specMin,
    required this.specMax,
    required this.onTapPoint,
    this.size = 250,
    this.centerLabel,
  });

  @override
  Widget build(BuildContext context) {
    final radius = size / 2 - 30;
    final center = size / 2;
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CustomPaint(
            size: Size(size, size),
            painter: _PolygonPainter(sides: pointCount == 0 ? 4 : pointCount),
          ),
          if (centerLabel != null)
            Text(
              centerLabel!,
              style: const TextStyle(
                color: AppColors.primary,
                fontWeight: FontWeight.w800,
                fontSize: 16,
              ),
            ),
          for (int i = 0; i < pointCount; i++) _buildBadge(i, center, radius),
        ],
      ),
    );
  }

  Widget _buildBadge(int i, double center, double radius) {
    final angle = -math.pi / 2 + i * (2 * math.pi / pointCount);
    final dx = center + radius * math.cos(angle);
    final dy = center + radius * math.sin(angle);
    final val = values[i];
    final outOfSpec = val != null && (val < specMin || val > specMax);
    Color color;
    if (val == null) {
      color = AppColors.pending;
    } else if (outOfSpec) {
      color = AppColors.ng;
    } else {
      color = AppColors.ok;
    }
    final textColor = val == null ? AppColors.pendingText : Colors.white;

    return Positioned(
      left: dx - 23,
      top: dy - 23,
      child: GestureDetector(
        onTap: () => onTapPoint(i),
        child: Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 2.5),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.18),
                blurRadius: 4,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          alignment: Alignment.center,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'P${i + 1}',
                style: TextStyle(
                  color: textColor,
                  fontWeight: FontWeight.w800,
                  fontSize: 11,
                  height: 1.0,
                ),
              ),
              if (val != null)
                Text(
                  val.toStringAsFixed(2),
                  style: TextStyle(color: textColor, fontSize: 9, height: 1.1),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PolygonPainter extends CustomPainter {
  final int sides;
  const _PolygonPainter({required this.sides});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2 - 6;
    final path = Path();
    for (int i = 0; i < sides; i++) {
      final angle = -math.pi / 2 + i * (2 * math.pi / sides);
      final pt = Offset(
        center.dx + radius * math.cos(angle),
        center.dy + radius * math.sin(angle),
      );
      if (i == 0) {
        path.moveTo(pt.dx, pt.dy);
      } else {
        path.lineTo(pt.dx, pt.dy);
      }
    }
    path.close();

    final fillPaint = Paint()
      ..color = AppColors.primary.withValues(alpha: 0.04)
      ..style = PaintingStyle.fill;
    canvas.drawPath(path, fillPaint);

    final strokePaint = Paint()
      ..color = AppColors.primary.withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    canvas.drawPath(path, strokePaint);
  }

  @override
  bool shouldRepaint(covariant _PolygonPainter oldDelegate) =>
      oldDelegate.sides != sides;
}
