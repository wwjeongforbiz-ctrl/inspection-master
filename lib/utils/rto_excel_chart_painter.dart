import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../data/rto_profile_data.dart';
import '../models/chart_input_data.dart';
import 'chart_axis_utils.dart';

/// RTO Profile 그래프를 원본 엑셀 그래프와 동일한 스타일로 그리는 공용
/// 드로잉 로직.
///
/// [요청 반영] "엑셀 그래프처럼 나오게 해줘(사각 플롯 테두리/중앙 Y축/격자),
/// 범례 색상이 실제 선 색과 다르다, 데이터가 없을 때도 축/범례/제목은
/// 기본으로 있어야 한다": 화면 미리보기(widgets/rto_profile_chart.dart)와
/// Word/PDF 출력용 PNG(services/chart_image_generator.dart)가 항상 똑같은
/// 모양으로 보이도록, 제목/플롯 테두리/격자/축/계열선/UCL·LCL/범례를 모두
/// 이 한 곳에서만 그린다(중복 로직 없음). 두 렌더러는 이 클래스의
/// [paint]를 각자의 Canvas에 호출하기만 하면 된다.
class RtoExcelChartPainter {
  final ChartInputData data;
  RtoExcelChartPainter({required this.data});

  // 원본 엑셀 색상/마커 구성: Reference=검정 원, PM1=파랑 다이아몬드,
  // PM2=올리브그린 사각형, PM3=진빨강 사각형 (사용자 제공 원본 그래프
  // 스크린샷 분석 결과를 그대로 반영).
  static const _seriesStyle = <String, (Color, _MarkerShape)>{
    'Reference': (Colors.black, _MarkerShape.circle),
    'PM1': (Color(0xFF1565C0), _MarkerShape.diamond),
    'PM2': (Color(0xFF9BBB59), _MarkerShape.square),
    'PM3': (Color(0xFFC00000), _MarkerShape.square),
  };
  static const _fallbackPalette = [
    Colors.black,
    Color(0xFF1565C0),
    Color(0xFF9BBB59),
    Color(0xFFC00000),
    Colors.orange,
    Colors.purple,
  ];
  // 요청(범례 색상 불일치 수정): 상한(UCL)/하한(LCL) 점선은 기존에
  // AppColors.ng(빨강)/AppColors.accentDark(청회색)로 서로 다르게 그려져
  // 범례의 회색 점선 표시와 맞지 않았다. 원본 엑셀처럼 상/하한 모두 동일한
  // 회색 점선으로 통일한다.
  static const _tolColor = Color(0xFF9E9E9E); // Colors.grey.shade500 상당

  (Color, _MarkerShape) _styleFor(String name, int idx) {
    final preset = _seriesStyle[name];
    if (preset != null) return preset;
    return (_fallbackPalette[idx % _fallbackPalette.length], _MarkerShape.circle);
  }

  void paint(Canvas canvas, Size size) {
    // 화면 미리보기(작은 폭)와 PDF/Word용 PNG(1200x800 고정)가 같은
    // 비율로 보이도록, 1200px 기준 폰트/여백 크기를 캔버스 폭에 맞춰
    // 비례 축소/확대한다.
    final scale = (size.width / 1200).clamp(0.35, 1.3);
    double sp(double v) => v * scale;

    // ---- 바깥 테두리 (요청: 엑셀 이미지 전체를 감싸는 얇은 외곽선) ----
    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.width, size.height),
      Paint()
        ..color = Colors.grey.shade400
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );

    // ---- 레이아웃 계산 ----
    final titleH = sp(40);
    final xLabelH = sp(20);
    final xTitleH = sp(22);
    final legendH = sp(28);
    const marginLeft0 = 0.0;
    final marginLeft = sp(56);
    final marginRight = sp(22);
    final plotTop = titleH;
    final plotBottom = size.height - xLabelH - xTitleH - legendH;
    final plotRect = Rect.fromLTRB(
      marginLeft0 + marginLeft,
      plotTop,
      size.width - marginRight,
      plotBottom,
    );

    // ---- 제목 ----
    _drawText(
      canvas,
      data.title.isEmpty ? 'RTO Profile' : data.title,
      Offset(size.width / 2, titleH / 2),
      fontSize: sp(18),
      weight: FontWeight.w700,
      maxWidth: size.width - sp(24),
    );

    // ---- Y축 범위 (Reference/PM1-3/상하한 전체 값 기준, "nice" 눈금) ----
    final allValues = <double>[
      for (final v in data.series.values) ...v.whereType<double>(),
      if (data.tolUpper != null) ...data.tolUpper!.whereType<double>(),
      if (data.tolLower != null) ...data.tolLower!.whereType<double>(),
    ];
    final rawMin = allValues.isEmpty
        ? 100.0
        : allValues.reduce((a, b) => a < b ? a : b);
    final rawMax = allValues.isEmpty
        ? 110.0
        : allValues.reduce((a, b) => a > b ? a : b);
    final yTicks = niceAxisTicks(rawMin, rawMax, targetTicks: 7);
    final yMin = yTicks.first;
    final yMax = yTicks.last;

    // ---- X축 범위: RTO Profile은 원본 엑셀과 동일하게 항상 -150~150mm를
    // 25mm 간격(13개 눈금)으로 고정 표시한다. ----
    final xTicks = RtoProfileData.displayXTicks;
    final xMin = RtoProfileData.displayXMin;
    final xMax = RtoProfileData.displayXMax;

    double xToPx(double x) =>
        plotRect.left + (x - xMin) / (xMax - xMin) * plotRect.width;
    double yToPx(double y) => yMax == yMin
        ? plotRect.bottom
        : plotRect.bottom -
            ((y - yMin) / (yMax - yMin)).clamp(0.0, 1.0) * plotRect.height;

    // ---- 플롯 영역 사각 테두리 (요청: 엑셀처럼 격자를 감싸는 네모 틀) ----
    canvas.drawRect(
      plotRect,
      Paint()
        ..color = Colors.grey.shade500
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );

    // ---- 가로/세로 격자선 ----
    final gridPaint = Paint()
      ..color = Colors.grey.shade300
      ..strokeWidth = 1;
    for (final yt in yTicks) {
      final py = yToPx(yt);
      canvas.drawLine(
        Offset(plotRect.left, py),
        Offset(plotRect.right, py),
        gridPaint,
      );
    }
    for (final xt in xTicks) {
      final px = xToPx(xt);
      canvas.drawLine(
        Offset(px, plotRect.top),
        Offset(px, plotRect.bottom),
        gridPaint,
      );
    }

    // ---- 중앙 Y축(X=0 지점) 실선: 원본 엑셀처럼 세로축이 플롯 중앙을
    // 지난다 ----
    final zeroPx = xToPx(0);
    canvas.drawLine(
      Offset(zeroPx, plotRect.top),
      Offset(zeroPx, plotRect.bottom),
      Paint()
        ..color = Colors.grey.shade600
        ..strokeWidth = 1.2,
    );

    // ---- Y축 눈금 라벨: 원본처럼 X=0 축 선 위에 중앙 정렬로 표시 ----
    for (final yt in yTicks) {
      _drawText(
        canvas,
        _fmtNum(yt),
        Offset(zeroPx, yToPx(yt)),
        fontSize: sp(11),
        color: Colors.black87,
        maxWidth: sp(60),
      );
    }

    // ---- X축 눈금 라벨 ----
    for (final xt in xTicks) {
      _drawText(
        canvas,
        _fmtNum(xt),
        Offset(xToPx(xt), plotRect.bottom + xLabelH / 2),
        fontSize: sp(10.5),
        color: Colors.grey.shade700,
        maxWidth: sp(50),
      );
    }

    // ---- 축 제목 ----
    _drawText(
      canvas,
      data.xLabel,
      Offset(
        plotRect.center.dx,
        plotRect.bottom + xLabelH + xTitleH / 2,
      ),
      fontSize: sp(12),
      weight: FontWeight.w600,
      color: Colors.black87,
      maxWidth: sp(200),
    );
    canvas.save();
    canvas.translate(sp(16), plotRect.center.dy);
    canvas.rotate(-1.5708);
    _drawText(
      canvas,
      data.yLabel,
      Offset.zero,
      fontSize: sp(12),
      weight: FontWeight.w600,
      color: Colors.black87,
      maxWidth: plotRect.height,
    );
    canvas.restore();

    // ---- 상한/하한(UCL/LCL) 점선: 범례와 동일한 회색으로 통일 ----
    void dashedPolyline(List<double?> values, Color color) {
      final pts = <Offset>[];
      for (var i = 0; i < data.xValues.length; i++) {
        final v = i < values.length ? values[i] : null;
        if (v == null) continue;
        pts.add(Offset(xToPx(data.xValues[i]), yToPx(v)));
      }
      _dashedPolyline(canvas, pts, color, sp(1.4), sp(5), sp(3));
    }

    if (data.tolUpper != null) dashedPolyline(data.tolUpper!, _tolColor);
    if (data.tolLower != null) dashedPolyline(data.tolLower!, _tolColor);

    // ---- 데이터 계열선 + 마커 ----
    final dotRadius = sp(data.xValues.length > 30 ? 2.2 : 3.0);
    var colorIdx = 0;
    for (final entry in data.series.entries) {
      final (color, shape) = _styleFor(entry.key, colorIdx);
      colorIdx++;
      final linePaint = Paint()
        ..color = color
        ..strokeWidth = sp(2.0)
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round;
      Offset? prev;
      for (var i = 0; i < data.xValues.length && i < entry.value.length; i++) {
        final v = entry.value[i];
        if (v == null) {
          prev = null;
          continue;
        }
        final p = Offset(xToPx(data.xValues[i]), yToPx(v));
        if (prev != null) canvas.drawLine(prev, p, linePaint);
        _drawMarker(canvas, p, shape, color, dotRadius);
        prev = p;
      }
    }

    // ---- 범례 (하단 중앙, 원본처럼 Reference/PM1/PM2/PM3 + Spec 상하한) ----
    final legendEntries = <(String, Color, _MarkerShape?)>[
      for (var i = 0; i < data.series.length; i++)
        (
          data.series.keys.elementAt(i),
          _styleFor(data.series.keys.elementAt(i), i).$1,
          _styleFor(data.series.keys.elementAt(i), i).$2,
        ),
      if (data.tolUpper != null || data.tolLower != null)
        ('Spec 상/하한', _tolColor, null),
    ];
    final legendFontSize = sp(12);
    final entryWidths = <double>[];
    for (final e in legendEntries) {
      final tp = TextPainter(
        text: TextSpan(
          text: e.$1,
          style: TextStyle(fontSize: legendFontSize, color: Colors.black87),
        ),
        textDirection: ui.TextDirection.ltr,
      )..layout();
      entryWidths.add(sp(28) + tp.width);
    }
    final gap = sp(18);
    final totalW =
        entryWidths.fold<double>(0, (a, b) => a + b) + gap * (legendEntries.length - 1);
    var lx = (size.width - totalW) / 2;
    final legendY = size.height - legendH / 2;
    for (var i = 0; i < legendEntries.length; i++) {
      final (label, color, shape) = legendEntries[i];
      final lineY = legendY;
      canvas.drawLine(
        Offset(lx, lineY),
        Offset(lx + sp(20), lineY),
        Paint()
          ..color = color
          ..strokeWidth = shape == null ? sp(1.4) : sp(2.0)
          ..style = PaintingStyle.stroke,
      );
      if (shape != null) {
        _drawMarker(canvas, Offset(lx + sp(10), lineY), shape, color, sp(2.6));
      }
      _drawText(
        canvas,
        label,
        Offset(lx + sp(24), lineY),
        fontSize: legendFontSize,
        color: Colors.black87,
        alignLeft: true,
        maxWidth: sp(110),
      );
      lx += entryWidths[i] + gap;
    }
  }

  String _fmtNum(double v) =>
      v % 1 == 0 ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

  void _drawMarker(
    Canvas canvas,
    Offset center,
    _MarkerShape shape,
    Color color,
    double r,
  ) {
    final paint = Paint()..color = color;
    switch (shape) {
      case _MarkerShape.circle:
        canvas.drawCircle(center, r, paint);
        break;
      case _MarkerShape.square:
        canvas.drawRect(
          Rect.fromCenter(center: center, width: r * 2, height: r * 2),
          paint,
        );
        break;
      case _MarkerShape.diamond:
        final path = Path()
          ..moveTo(center.dx, center.dy - r * 1.25)
          ..lineTo(center.dx + r * 1.25, center.dy)
          ..lineTo(center.dx, center.dy + r * 1.25)
          ..lineTo(center.dx - r * 1.25, center.dy)
          ..close();
        canvas.drawPath(path, paint);
        break;
    }
  }

  void _dashedPolyline(
    Canvas canvas,
    List<Offset> points,
    Color color,
    double strokeWidth,
    double dashLen,
    double gapLen,
  ) {
    if (points.length < 2) return;
    final paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke;
    for (var i = 0; i < points.length - 1; i++) {
      final start = points[i];
      final end = points[i + 1];
      final segment = end - start;
      final segLen = segment.distance;
      if (segLen == 0) continue;
      final dir = segment / segLen;
      var travelled = 0.0;
      var draw = true;
      while (travelled < segLen) {
        final step = draw ? dashLen : gapLen;
        final next = (travelled + step).clamp(0, segLen);
        if (draw) {
          canvas.drawLine(
            start + dir * travelled,
            start + dir * next.toDouble(),
            paint,
          );
        }
        travelled = next.toDouble();
        draw = !draw;
      }
    }
  }

  void _drawText(
    Canvas canvas,
    String text,
    Offset anchor, {
    double fontSize = 12,
    FontWeight weight = FontWeight.normal,
    Color color = Colors.black87,
    double maxWidth = 100,
    bool alignLeft = false,
  }) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(fontSize: fontSize, fontWeight: weight, color: color),
      ),
      textAlign: alignLeft ? TextAlign.left : TextAlign.center,
      textDirection: ui.TextDirection.ltr,
    )..layout(maxWidth: maxWidth);
    final dx = alignLeft ? anchor.dx : anchor.dx - painter.width / 2;
    painter.paint(canvas, Offset(dx, anchor.dy - painter.height / 2));
  }
}

enum _MarkerShape { circle, diamond, square }
