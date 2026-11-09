import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../services/chart_image_generator.dart';
import '../theme/app_theme.dart';

/// 요청("RTO Profile 도 Clamp Ring 측정 그래프 같은 디자인으로 그려줘"):
/// 기존에는 RTO Profile 그래프를 ChartImageGenerator가 그린 PNG 이미지를
/// 그대로 화면에 박아 넣어, 제목/테두리/격자가 모두 이미지 안에 들어있는
/// 무거운 "엑셀스러운" 톤이었다. 측정(Heater Block/Clamp Ring) 항목의
/// SimpleTrendChart처럼 테두리 없이 얇은 선 + 점선 Spec 상/하한 + 가벼운
/// 범례만 있는 네이티브(CustomPainter) 스타일로 다시 그린다. PNG는 Word/PDF
/// 출력용으로는 그대로 유지하므로 document_export_service.dart/
/// docx_builder.dart는 변경하지 않는다(화면 표시만 전환).
class RtoProfileChart extends StatelessWidget {
  final ChartInputData data;
  final double height;

  const RtoProfileChart({super.key, required this.data, this.height = 220});

  static const _seriesColors = <String, Color>{
    'Reference': Colors.black87,
    'PM1': Color(0xFF1565C0),
    'PM2': Color(0xFF2E7D32),
    'PM3': Color(0xFFC62828),
  };

  static Color _colorFor(String name, int idx) {
    if (_seriesColors.containsKey(name)) return _seriesColors[name]!;
    const palette = [
      Colors.black87,
      Color(0xFF1565C0),
      Color(0xFF2E7D32),
      Color(0xFFC62828),
      Colors.orange,
      Colors.purple,
    ];
    return palette[idx % palette.length];
  }

  @override
  Widget build(BuildContext context) {
    final legendEntries = <MapEntry<String, Color>>[];
    var idx = 0;
    for (final key in data.series.keys) {
      legendEntries.add(MapEntry(key, _colorFor(key, idx)));
      idx++;
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 14,
          runSpacing: 6,
          children: [
            for (final e in legendEntries) _legendDot(e.value, e.key),
            if (data.tolUpper != null || data.tolLower != null)
              _legendDash(Colors.grey.shade500, 'Spec 상/하한'),
          ],
        ),
        const SizedBox(height: 10),
        SizedBox(
          width: double.infinity,
          height: height,
          child: CustomPaint(painter: _RtoChartPainter(data: data)),
        ),
      ],
    );
  }

  Widget _legendDot(Color color, String label) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 9,
        height: 9,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      ),
      const SizedBox(width: 5),
      Text(
        label,
        style: TextStyle(
          fontSize: 11.5,
          color: Colors.grey.shade700,
          fontWeight: FontWeight.w600,
        ),
      ),
    ],
  );

  Widget _legendDash(Color color, String label) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 14,
        height: 0,
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: color, width: 1.4)),
        ),
      ),
      const SizedBox(width: 5),
      Text(label, style: TextStyle(fontSize: 11.5, color: Colors.grey.shade700)),
    ],
  );
}

class _RtoChartPainter extends CustomPainter {
  final ChartInputData data;
  _RtoChartPainter({required this.data});

  @override
  void paint(Canvas canvas, Size size) {
    final xValues = data.xValues;
    if (xValues.isEmpty) return;

    final allValues = <double>[
      for (final v in data.series.values) ...v.whereType<double>(),
      if (data.tolUpper != null) ...data.tolUpper!.whereType<double>(),
      if (data.tolLower != null) ...data.tolLower!.whereType<double>(),
    ];
    double yMin = allValues.isEmpty
        ? 0
        : allValues.reduce((a, b) => a < b ? a : b);
    double yMax = allValues.isEmpty
        ? 1
        : allValues.reduce((a, b) => a > b ? a : b);
    if (yMax == yMin) {
      yMax += 1;
      yMin -= 1;
    }
    final yPad = (yMax - yMin) * 0.12;
    yMin -= yPad;
    yMax += yPad;

    final xMin = xValues.first;
    final xMax = xValues.last;

    const leftPad = 4.0;
    const rightPad = 46.0;
    const topPad = 8.0;
    const bottomPad = 20.0;
    final chartW = size.width - leftPad - rightPad;
    final chartH = size.height - topPad - bottomPad;

    double xToPx(double x) =>
        xMax == xMin ? leftPad : leftPad + (x - xMin) / (xMax - xMin) * chartW;
    double yToPx(double y) => yMax == yMin
        ? topPad + chartH
        : topPad + chartH * (1 - ((y - yMin) / (yMax - yMin)).clamp(0.0, 1.0));

    void dashedPolyline(List<double?> values, Color color, {String? label}) {
      final pts = <Offset>[];
      for (var i = 0; i < xValues.length && i < values.length; i++) {
        final v = values[i];
        if (v == null) continue;
        pts.add(Offset(xToPx(xValues[i]), yToPx(v)));
      }
      if (pts.length < 2) return;
      final paint = Paint()
        ..color = color
        ..strokeWidth = 1.3
        ..style = PaintingStyle.stroke;
      const dash = 5.0, gap = 3.0;
      for (var i = 0; i < pts.length - 1; i++) {
        final start = pts[i];
        final end = pts[i + 1];
        final segment = end - start;
        final segLen = segment.distance;
        if (segLen == 0) continue;
        final dir = segment / segLen;
        var travelled = 0.0;
        var draw = true;
        while (travelled < segLen) {
          final step = draw ? dash : gap;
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
      if (label != null) {
        _text(
          canvas,
          label,
          Offset(size.width - rightPad + 4, pts.last.dy),
          fontSize: 10,
          color: color,
          alignLeft: true,
        );
      }
    }

    if (data.tolUpper != null) {
      dashedPolyline(data.tolUpper!, AppColors.ng, label: 'UCL');
    }
    if (data.tolLower != null) {
      dashedPolyline(data.tolLower!, AppColors.accentDark, label: 'LCL');
    }

    var colorIdx = 0;
    for (final entry in data.series.entries) {
      final color = RtoProfileChart._colorFor(entry.key, colorIdx);
      colorIdx++;
      final linePaint = Paint()
        ..color = color
        ..strokeWidth = 1.8
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round;
      Offset? prev;
      for (var i = 0; i < xValues.length && i < entry.value.length; i++) {
        final v = entry.value[i];
        if (v == null) {
          prev = null;
          continue;
        }
        final p = Offset(xToPx(xValues[i]), yToPx(v));
        if (prev != null) canvas.drawLine(prev, p, linePaint);
        prev = p;
      }
    }

    // x축 라벨: Clamp Ring처럼 처음/끝 값만 표시해 과도한 라벨로 복잡해지지
    // 않게 한다.
    _text(
      canvas,
      _fmt(xMin),
      Offset(leftPad, size.height - bottomPad + 4),
      fontSize: 10.5,
      color: Colors.grey.shade500,
    );
    _text(
      canvas,
      _fmt(xMax),
      Offset(size.width - rightPad, size.height - bottomPad + 4),
      fontSize: 10.5,
      color: Colors.grey.shade500,
      alignRight: true,
    );
  }

  String _fmt(double v) => v % 1 == 0 ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

  void _text(
    Canvas canvas,
    String text,
    Offset anchor, {
    double fontSize = 11,
    Color color = Colors.black87,
    bool alignRight = false,
    bool alignLeft = false,
  }) {
    final tp = TextPainter(
      text: TextSpan(text: text, style: TextStyle(fontSize: fontSize, color: color)),
      textDirection: ui.TextDirection.ltr,
    )..layout();
    double dx;
    if (alignRight) {
      dx = anchor.dx - tp.width;
    } else if (alignLeft) {
      dx = anchor.dx;
    } else {
      dx = anchor.dx - tp.width / 2;
    }
    tp.paint(canvas, Offset(dx, anchor.dy - tp.height / 2));
  }

  @override
  bool shouldRepaint(covariant _RtoChartPainter oldDelegate) =>
      oldDelegate.data != data;
}

/// row.chartDataJson(ChartInputData.toJson() 문자열)을 파싱해 [RtoProfileChart]
/// 위젯을 만든다. 아직 그래프 값을 입력하지 않아 chartDataJson이 없거나
/// 파싱에 실패하면(구버전 데이터 등) null을 반환해, 호출부가 기존 PNG/원본
/// 참고 사진으로 폴백할 수 있게 한다.
Widget? tryBuildRtoProfileChart(String? chartDataJson, {double height = 220}) {
  if (chartDataJson == null) return null;
  try {
    final map = Map<dynamic, dynamic>.from(jsonDecode(chartDataJson) as Map);
    final data = ChartInputData.fromJson(map);
    if (data.xValues.isEmpty || data.series.isEmpty) return null;
    return RtoProfileChart(data: data, height: height);
  } catch (_) {
    return null;
  }
}
