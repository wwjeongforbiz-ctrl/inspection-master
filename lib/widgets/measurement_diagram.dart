import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// 다이어그램 위에 표시할 참조(위치) 라벨 (예: "Exhaust", "Gate").
/// [position]은 포인트 인덱스 기준 각도 위치이며 소수점 사용 가능
/// (예: 0 → ①번 포인트와 같은 각도, 0.5 → ①과 ② 사이).
class MeasurementReferenceLabel {
  final String text;
  final double position;

  const MeasurementReferenceLabel({required this.text, required this.position});
}

/// 측정 포인트를 도형(정다각형) 둘레에 배치하여 시각화하는 위젯.
/// pointCount == 4  → 다이아몬드(마름모) 형태로 표시
/// pointCount == 8  → 팔각형 형태로 표시
/// pointCount == 12 → 12각형 형태로 표시 (Heater Block / Clamp Ring 등)
/// 그 외 값도 정n각형으로 일반화하여 표시한다.
///
/// [size]는 다각형 자체의 지름이며, Exhaust/Gate 등 참조 라벨을 위한
/// 여백([_labelMargin])이 사방으로 추가되어 최종 위젯 크기가 결정된다.
/// (라벨이 위젯 경계 밖으로 밀려나 잘리는 것을 방지하기 위함)
class MeasurementPointDiagram extends StatelessWidget {
  final int pointCount;
  final List<double?> values;
  final double specMin;
  final double specMax;
  final ValueChanged<int> onTapPoint;
  final double size;
  final String? centerLabel;
  final List<MeasurementReferenceLabel> referenceLabels;

  /// 다이어그램 전체(포인트 배지 + 다각형 테두리)를 회전시키는 오프셋.
  /// 단위는 "포인트 한 칸"이며 소수점 사용 가능 (예: 0.5 → 반 칸(한 스텝의 절반)
  /// 만큼 회전). 예를 들어 Clamp Ring처럼 ①번과 ②번 사이가 Exhaust 위치인
  /// 경우 rotationOffset: 0.5 를 주면 ①번과 ②번이 정상단(12시 방향)을
  /// 사이에 두고 대칭으로 배치된다. 기본값 0은 ①번이 정확히 12시 방향에
  /// 오는 기존 동작(예: Heater Block)과 동일하다.
  final double rotationOffset;

  static const double _labelMargin = 50;

  const MeasurementPointDiagram({
    super.key,
    required this.pointCount,
    required this.values,
    required this.specMin,
    required this.specMax,
    required this.onTapPoint,
    this.size = 250,
    this.centerLabel,
    this.referenceLabels = const [],
    this.rotationOffset = 0,
  });

  @override
  Widget build(BuildContext context) {
    final effectivePoints = pointCount == 0 ? 4 : pointCount;
    final totalSize = size + _labelMargin * 2;
    final center = totalSize / 2;
    final badgeRadius = size / 2 - 30;
    final labelRadius = size / 2 + 16;

    return SizedBox(
      width: totalSize,
      height: totalSize,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: _labelMargin,
            top: _labelMargin,
            child: CustomPaint(
              size: Size(size, size),
              painter: _PolygonPainter(
                sides: effectivePoints,
                rotationOffset: rotationOffset,
              ),
            ),
          ),
          if (centerLabel != null)
            Positioned(
              left: 0,
              top: center - 12,
              width: totalSize,
              child: Text(
                centerLabel!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppColors.primary,
                  fontWeight: FontWeight.w800,
                  fontSize: 16,
                ),
              ),
            ),
          for (int i = 0; i < pointCount; i++)
            _buildBadge(i, center, badgeRadius),
          for (final label in referenceLabels)
            _buildReferenceLabel(label, center, labelRadius),
        ],
      ),
    );
  }

  Widget _buildReferenceLabel(
    MeasurementReferenceLabel label,
    double center,
    double labelRadius,
  ) {
    final angle =
        -math.pi / 2 +
        (label.position - rotationOffset) * (2 * math.pi / pointCount);
    final dx = center + labelRadius * math.cos(angle);
    final dy = center + labelRadius * math.sin(angle);
    return Positioned(
      left: dx - 28,
      top: dy - 10,
      child: Container(
        width: 56,
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: Colors.black87, width: 1),
          borderRadius: BorderRadius.circular(4),
        ),
        alignment: Alignment.center,
        child: Text(
          label.text,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 9,
            fontWeight: FontWeight.w700,
            color: Colors.black87,
          ),
        ),
      ),
    );
  }

  Widget _buildBadge(int i, double center, double radius) {
    final angle =
        -math.pi / 2 + (i - rotationOffset) * (2 * math.pi / pointCount);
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
  final double rotationOffset;
  const _PolygonPainter({required this.sides, this.rotationOffset = 0});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2 - 6;
    final path = Path();
    for (int i = 0; i < sides; i++) {
      final angle = -math.pi / 2 + (i - rotationOffset) * (2 * math.pi / sides);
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
      oldDelegate.sides != sides ||
      oldDelegate.rotationOffset != rotationOffset;
}
