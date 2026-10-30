import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// 검사 결과 화면(완료 화면) 전용 경량 차트 위젯 모음.
/// defect_rate_screen.dart의 _DefectTrendPainter와 동일하게 외부 차트
/// 패키지(fl_chart 등) 의존성 없이 CustomPainter로 직접 그려서 신규
/// 의존성 추가 없이 최소 코드로 구현한다 (중복 코드 최소화를 위해 여러
/// 화면에서 재사용 가능한 공용 위젯으로 분리).

/// OK/NG 비율을 보여주는 도넛 차트. 중앙에 전체 건수를 표시한다.
class OkNgDonutChart extends StatelessWidget {
  final int okCount;
  final int ngCount;
  final double size;
  const OkNgDonutChart({
    super.key,
    required this.okCount,
    required this.ngCount,
    this.size = 120,
  });

  @override
  Widget build(BuildContext context) {
    final total = okCount + ngCount;
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _DonutPainter(okCount: okCount, ngCount: ngCount),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '$total',
                style: TextStyle(
                  fontSize: size * 0.2,
                  fontWeight: FontWeight.w800,
                  color: AppColors.primary,
                ),
              ),
              Text(
                '항목',
                style: TextStyle(
                  fontSize: size * 0.1,
                  color: Colors.grey.shade600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DonutPainter extends CustomPainter {
  final int okCount;
  final int ngCount;
  _DonutPainter({required this.okCount, required this.ngCount});

  @override
  void paint(Canvas canvas, Size size) {
    final total = okCount + ngCount;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;
    const strokeWidth = 14.0;
    final rect = Rect.fromCircle(
      center: center,
      radius: radius - strokeWidth / 2,
    );

    if (total == 0) {
      final paint = Paint()
        ..color = AppColors.pending
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth;
      canvas.drawArc(rect, 0, 2 * 3.14159265, false, paint);
      return;
    }

    final okSweep = 2 * 3.14159265 * (okCount / total);
    final ngSweep = 2 * 3.14159265 * (ngCount / total);
    const start = -3.14159265 / 2;

    if (okCount > 0) {
      final okPaint = Paint()
        ..color = AppColors.ok
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.butt;
      canvas.drawArc(rect, start, okSweep, false, okPaint);
    }
    if (ngCount > 0) {
      final ngPaint = Paint()
        ..color = AppColors.ng
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.butt;
      canvas.drawArc(rect, start + okSweep, ngSweep, false, ngPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter oldDelegate) =>
      oldDelegate.okCount != okCount || oldDelegate.ngCount != ngCount;
}

/// 측정값 포인트들을 선 그래프로 보여주는 경량 라인 차트.
/// 선택적으로 상한(specMax)/하한(specMin) 점선을 함께 표시한다
/// (측정값 Trend + 관리 상/하한선 용도).
class SimpleTrendChart extends StatelessWidget {
  final List<double> values;
  final double? specMin;
  final double? specMax;
  final double height;
  final Color lineColor;
  const SimpleTrendChart({
    super.key,
    required this.values,
    this.specMin,
    this.specMax,
    this.height = 140,
    this.lineColor = AppColors.ok,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: height,
      child: CustomPaint(
        painter: _TrendPainter(
          values: values,
          specMin: specMin,
          specMax: specMax,
          lineColor: lineColor,
        ),
      ),
    );
  }
}

class _TrendPainter extends CustomPainter {
  final List<double> values;
  final double? specMin;
  final double? specMax;
  final Color lineColor;
  _TrendPainter({
    required this.values,
    required this.specMin,
    required this.specMax,
    required this.lineColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;
    var lo = values.reduce((a, b) => a < b ? a : b);
    var hi = values.reduce((a, b) => a > b ? a : b);
    if (specMin != null && specMin! < lo) lo = specMin!;
    if (specMax != null && specMax! > hi) hi = specMax!;
    final span = (hi - lo).abs() < 1e-9 ? 1.0 : (hi - lo);
    // 상/하한선과 데이터가 그래프 가장자리에 딱 붙지 않도록 여유를 둔다.
    final pad = span * 0.15;
    lo -= pad;
    hi += pad;

    const leftPad = 4.0;
    const rightPad = 42.0; // 우측에 상/하한 라벨 공간
    const topPad = 10.0;
    const bottomPad = 18.0;
    final chartW = size.width - leftPad - rightPad;
    final chartH = size.height - topPad - bottomPad;

    double xAt(int i) => values.length == 1
        ? leftPad + chartW / 2
        : leftPad + chartW * (i / (values.length - 1));
    double yAt(double v) =>
        topPad + chartH * (1 - ((v - lo) / (hi - lo)).clamp(0.0, 1.0));

    void dashedLine(double y, Color color, String label) {
      final paint = Paint()
        ..color = color
        ..strokeWidth = 1.2;
      const dash = 5.0, gap = 3.0;
      var x = leftPad;
      while (x < leftPad + chartW) {
        canvas.drawLine(Offset(x, y), Offset(x + dash, y), paint);
        x += dash + gap;
      }
      final tp = TextPainter(
        text: TextSpan(
          text: label,
          style: TextStyle(fontSize: 10, color: color),
        ),
        textDirection: ui.TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(leftPad + chartW + 4, y - tp.height / 2));
    }

    if (specMax != null) {
      dashedLine(yAt(specMax!), AppColors.ng, 'UCL');
    }
    if (specMin != null) {
      dashedLine(yAt(specMin!), AppColors.accentDark, 'LCL');
    }

    final points = [
      for (var i = 0; i < values.length; i++) Offset(xAt(i), yAt(values[i])),
    ];

    final linePaint = Paint()
      ..color = lineColor
      ..strokeWidth = 2.2
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    if (points.length > 1) {
      final path = Path()..moveTo(points.first.dx, points.first.dy);
      for (final p in points.skip(1)) {
        path.lineTo(p.dx, p.dy);
      }
      canvas.drawPath(path, linePaint);
    }

    final dotFill = Paint()..color = Colors.white;
    final dotStroke = Paint()
      ..color = lineColor
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;
    for (final p in points) {
      canvas.drawCircle(p, 3.2, dotFill);
      canvas.drawCircle(p, 3.2, dotStroke);
    }

    // x축 라벨 (인덱스 1, 중간, 마지막만)
    if (points.length > 1) {
      _label(canvas, '1', Offset(points.first.dx, size.height - bottomPad + 3));
      _label(
        canvas,
        '${values.length}',
        Offset(points.last.dx, size.height - bottomPad + 3),
        alignRight: true,
      );
    }
  }

  void _label(
    Canvas canvas,
    String text,
    Offset anchor, {
    bool alignRight = false,
  }) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(fontSize: 10, color: Colors.grey.shade500),
      ),
      textDirection: ui.TextDirection.ltr,
    )..layout();
    final dx = alignRight ? anchor.dx - tp.width : anchor.dx;
    tp.paint(canvas, Offset(dx, anchor.dy));
  }

  @override
  bool shouldRepaint(covariant _TrendPainter oldDelegate) =>
      oldDelegate.values != values ||
      oldDelegate.specMin != specMin ||
      oldDelegate.specMax != specMax;
}
