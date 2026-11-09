import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// 그래프(라인차트) 입력 데이터. 사용자가 사진(원본 그래프)을 보고 각 지점의
/// 실측값을 숫자로 입력하면, 이 데이터를 바탕으로 원본과 유사한 스타일의
/// 그래프 이미지를 앱이 직접 "그려서" PNG로 만들어낸다(사진을 그대로 첨부하는
/// 것이 아니라, 값으로부터 재생성된 벡터 스타일 이미지).
///
/// RTO Profile처럼 X축(Position mm)에 대해 여러 계열(Reference/PM1/PM2/PM3)의
/// Thickness(Å) 값과, 위/아래 허용 오차(Spec) 밴드를 함께 표시하는 그래프에
/// 사용된다. 다른 항목에도 재사용할 수 있도록 필드 이름은 범용적으로 유지한다.
class ChartInputData {
  String title;
  String xLabel;
  String yLabel;
  List<double> xValues; // 예: -150, -125, ... 150 (13개)
  Map<String, List<double?>> series; // 계열명 -> 값 목록 (xValues와 동일 길이)
  List<double?>? tolUpper; // 상한 허용선 (xValues와 동일 길이, null이면 미표시)
  List<double?>? tolLower; // 하한 허용선
  // 요청(제목 자유 입력): 제목 중 고객사/공정명/호기명(맨 앞 3단어)은 검수
  // 세션 정보로부터 자동으로 만들어지지만(rto_chart_title.dart), 뒤에 붙는
  // "Pyro1~5번"/"Measured" 같은 부분은 설비/현장마다 달라서 검수자가 직접
  // 입력해야 한다. 재수정 시에도 그대로 불러올 수 있도록 별도 필드로 저장한다.
  String titleSuffix1; // 예: "Pyro1~5번"
  String titleSuffix2; // 예: "Measured"
  // 요청(레퍼런스/허용오차 직접 입력): 상한/하한선은 보통 "레퍼런스 ± 고정폭"
  // 형태로 결정되므로, 그 폭(허용오차)을 숫자 하나로 입력받아 저장해둔다.
  // 재수정 시 입력창에 그대로 복원하기 위한 용도이며, 실제 상한/하한 값은
  // 여전히 tolUpper/tolLower에 저장된다(그래프 생성 로직은 변경 없음).
  double? toleranceMargin; // 예: 3.0 (Reference ± 3.0)

  ChartInputData({
    required this.title,
    this.xLabel = 'X-axis (mm)',
    this.yLabel = 'Thickness (Å)',
    required this.xValues,
    required this.series,
    this.tolUpper,
    this.tolLower,
    this.titleSuffix1 = '',
    this.titleSuffix2 = '',
    this.toleranceMargin,
  });

  Map<String, dynamic> toJson() => {
    'title': title,
    'xLabel': xLabel,
    'yLabel': yLabel,
    'xValues': xValues,
    'series': series.map((k, v) => MapEntry(k, v)),
    'tolUpper': tolUpper,
    'tolLower': tolLower,
    'titleSuffix1': titleSuffix1,
    'titleSuffix2': titleSuffix2,
    'toleranceMargin': toleranceMargin,
  };

  factory ChartInputData.fromJson(Map<dynamic, dynamic> j) => ChartInputData(
    title: j['title'] as String? ?? '',
    xLabel: j['xLabel'] as String? ?? 'X-axis (mm)',
    yLabel: j['yLabel'] as String? ?? 'Thickness (Å)',
    xValues: (j['xValues'] as List).map((e) => (e as num).toDouble()).toList(),
    series: (j['series'] as Map).map(
      (k, v) => MapEntry(
        k as String,
        (v as List).map((e) => (e as num?)?.toDouble()).toList(),
      ),
    ),
    tolUpper: (j['tolUpper'] as List?)
        ?.map((e) => (e as num?)?.toDouble())
        .toList(),
    tolLower: (j['tolLower'] as List?)
        ?.map((e) => (e as num?)?.toDouble())
        .toList(),
    titleSuffix1: j['titleSuffix1'] as String? ?? '',
    titleSuffix2: j['titleSuffix2'] as String? ?? '',
    toleranceMargin: (j['toleranceMargin'] as num?)?.toDouble(),
  );

  ChartInputData clone() => ChartInputData(
    title: title,
    xLabel: xLabel,
    yLabel: yLabel,
    xValues: List<double>.from(xValues),
    series: series.map((k, v) => MapEntry(k, List<double?>.from(v))),
    tolUpper: tolUpper == null ? null : List<double?>.from(tolUpper!),
    tolLower: tolLower == null ? null : List<double?>.from(tolLower!),
    titleSuffix1: titleSuffix1,
    titleSuffix2: titleSuffix2,
    toleranceMargin: toleranceMargin,
  );
}

/// [ChartInputData]로부터 원본 문서의 그래프와 유사한 스타일의 라인차트를
/// dart:ui로 직접 렌더링하여 PNG 바이트로 만들어내는 서비스.
/// (Flutter 위젯 트리 없이 Canvas에 직접 그리므로 Web/모바일 어디서나 동작)
class ChartImageGenerator {
  static const _seriesColors = <String, Color>{
    'Reference': Colors.black,
    'PM1': Color(0xFF1565C0), // blue
    'PM2': Color(0xFF2E7D32), // green
    'PM3': Color(0xFFC62828), // red
  };

  static Color _colorFor(String name, int fallbackIndex) {
    if (_seriesColors.containsKey(name)) return _seriesColors[name]!;
    const palette = [
      Colors.black,
      Color(0xFF1565C0),
      Color(0xFF2E7D32),
      Color(0xFFC62828),
      Colors.orange,
      Colors.purple,
    ];
    return palette[fallbackIndex % palette.length];
  }

  static Future<Uint8List> generatePng(
    ChartInputData data, {
    // [개선] 원본 참고 사진의 2:1 비율(1400x700)을 그대로 따를 필요가 없다.
    // 이 차트는 사진이 아니라 앱이 직접 그리는 것이므로, 카드 폭에 맞춰
    // 세로 공간을 더 확보해(3:2 비율) PM1/PM2/PM3 계열 간 변화 폭이
    // 좁은 Y축 범위 안에서도 더 잘 구분되어 보이도록 한다.
    double width = 1200,
    double height = 800,
  }) async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder, Rect.fromLTWH(0, 0, width, height));

    // 배경
    canvas.drawRect(
      Rect.fromLTWH(0, 0, width, height),
      Paint()..color = Colors.white,
    );

    const marginLeft = 80.0;
    const marginRight = 40.0;
    const marginTop = 90.0;
    const marginBottom = 70.0;
    final plotRect = Rect.fromLTWH(
      marginLeft,
      marginTop,
      width - marginLeft - marginRight,
      height - marginTop - marginBottom,
    );

    // 제목
    _drawText(
      canvas,
      data.title,
      Offset(width / 2, 28),
      fontSize: 20,
      weight: FontWeight.w700,
      align: TextAlign.center,
      maxWidth: width - 40,
    );

    // Y축 범위 계산 (모든 계열 + 허용선 값 포함, 여유 10%)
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
    final yPad = (yMax - yMin) * 0.15;
    yMin -= yPad;
    yMax += yPad;

    final xMin = data.xValues.isEmpty ? 0.0 : data.xValues.first;
    final xMax = data.xValues.isEmpty ? 1.0 : data.xValues.last;

    double xToPx(double x) {
      if (xMax == xMin) return plotRect.left;
      return plotRect.left + (x - xMin) / (xMax - xMin) * plotRect.width;
    }

    double yToPx(double y) {
      if (yMax == yMin) return plotRect.bottom;
      return plotRect.bottom - (y - yMin) / (yMax - yMin) * plotRect.height;
    }

    // 플롯 영역 테두리(윤곽선만, 채우기 아님) + 가로 그리드라인
    final axisPaint = Paint()
      ..color = Colors.grey.shade400
      ..strokeWidth = 1
      ..style = PaintingStyle.stroke;
    final gridPaint = Paint()
      ..color = Colors.grey.shade300
      ..strokeWidth = 1;
    canvas.drawRect(plotRect, axisPaint);

    // 원본 이미지처럼 Y축(세로축)이 플롯 중앙(X=0 지점)을 지나도록 배치한다.
    // X값 범위 안에 0이 포함되어 있으면 그 지점에, 아니면 플롯 왼쪽 끝에 둔다.
    final hasZeroCrossing = xMin <= 0 && xMax >= 0;
    final yAxisPx = hasZeroCrossing ? xToPx(0) : plotRect.left;

    const gridLines = 6;
    for (var i = 0; i <= gridLines; i++) {
      final y = yMin + (yMax - yMin) * i / gridLines;
      final py = yToPx(y);
      canvas.drawLine(
        Offset(plotRect.left, py),
        Offset(plotRect.right, py),
        gridPaint,
      );
      _drawText(
        canvas,
        y.toStringAsFixed(1),
        Offset(yAxisPx - 8, py),
        fontSize: 12,
        align: TextAlign.right,
        anchorRight: true,
        maxWidth: 60,
      );
    }
    // Y축(세로) 실제 축선을 X=0 위치에 그린다(원본 이미지와 동일하게 중앙 배치).
    final yAxisLinePaint = Paint()
      ..color = Colors.grey.shade500
      ..strokeWidth = 1.2;
    canvas.drawLine(
      Offset(yAxisPx, plotRect.top),
      Offset(yAxisPx, plotRect.bottom),
      yAxisLinePaint,
    );

    // X축 눈금/라벨
    // 포인트 수가 많을 때(예: 49개) 모든 라벨을 다 표시하면 서로 겹쳐서
    // 읽을 수 없게 되므로, 세로 그리드선은 모든 포인트에 그리되 텍스트
    // 라벨은 일정 간격으로만 표시한다(최대 약 14개 라벨).
    const maxLabels = 14;
    final n = data.xValues.length;
    final labelStep = n <= maxLabels ? 1 : (n / maxLabels).ceil();
    for (var i = 0; i < n; i++) {
      final x = data.xValues[i];
      final px = xToPx(x);
      canvas.drawLine(
        Offset(px, plotRect.top),
        Offset(px, plotRect.bottom),
        gridPaint,
      );
      final showLabel = i % labelStep == 0 || i == n - 1;
      if (showLabel) {
        _drawText(
          canvas,
          x % 1 == 0 ? x.toStringAsFixed(0) : x.toStringAsFixed(1),
          Offset(px, plotRect.bottom + 8),
          fontSize: 11,
          align: TextAlign.center,
          maxWidth: 60,
        );
      }
    }

    // 축 제목
    _drawText(
      canvas,
      data.xLabel,
      Offset(plotRect.center.dx, height - 24),
      fontSize: 13,
      weight: FontWeight.w600,
      align: TextAlign.center,
      maxWidth: 200,
    );
    canvas.save();
    canvas.translate(20, plotRect.center.dy);
    canvas.rotate(-1.5708); // -90deg
    _drawText(
      canvas,
      data.yLabel,
      Offset.zero,
      fontSize: 13,
      weight: FontWeight.w600,
      align: TextAlign.center,
      maxWidth: 200,
    );
    canvas.restore();

    // 허용 오차 밴드 (점선)
    void drawDashed(List<double?> values, Color color) {
      final path = <Offset>[];
      for (var i = 0; i < data.xValues.length && i < values.length; i++) {
        final v = values[i];
        if (v == null) continue;
        path.add(Offset(xToPx(data.xValues[i]), yToPx(v)));
      }
      _drawDashedPolyline(canvas, path, color);
    }

    if (data.tolUpper != null) {
      drawDashed(data.tolUpper!, Colors.grey.shade600);
    }
    if (data.tolLower != null) {
      drawDashed(data.tolLower!, Colors.grey.shade600);
    }

    // 데이터 계열 (실선 + 점 마커)
    // 포인트가 많을수록(예: 49개) 점 마커가 너무 크면 선이 두꺼운 띠처럼
    // 보이므로 포인트 수에 따라 마커 반지름을 줄인다.
    final dotRadius = n > 30 ? 1.8 : (n > 18 ? 2.4 : 3.0);
    var colorIdx = 0;
    final legendEntries = <MapEntry<String, Color>>[];
    for (final entry in data.series.entries) {
      final color = _colorFor(entry.key, colorIdx);
      colorIdx++;
      legendEntries.add(MapEntry(entry.key, color));
      final linePaint = Paint()
        ..color = color
        ..strokeWidth = 2.0
        ..style = PaintingStyle.stroke;
      final dotPaint = Paint()..color = color;
      Offset? prev;
      for (var i = 0; i < data.xValues.length && i < entry.value.length; i++) {
        final v = entry.value[i];
        if (v == null) {
          prev = null;
          continue;
        }
        final p = Offset(xToPx(data.xValues[i]), yToPx(v));
        if (prev != null) {
          canvas.drawLine(prev, p, linePaint);
        }
        canvas.drawCircle(p, dotRadius, dotPaint);
        prev = p;
      }
    }

    // 범례
    double legendX = plotRect.left;
    final legendY = marginTop - 46;
    for (final e in legendEntries) {
      canvas.drawLine(
        Offset(legendX, legendY),
        Offset(legendX + 24, legendY),
        Paint()
          ..color = e.value
          ..strokeWidth = 3,
      );
      canvas.drawCircle(Offset(legendX + 12, legendY), 3, Paint()..color = e.value);
      _drawText(
        canvas,
        e.key,
        Offset(legendX + 30, legendY),
        fontSize: 12,
        align: TextAlign.left,
        maxWidth: 90,
        anchorLeft: true,
      );
      legendX += 110;
    }
    if (data.tolUpper != null || data.tolLower != null) {
      canvas.drawLine(
        Offset(legendX, legendY),
        Offset(legendX + 24, legendY),
        Paint()
          ..color = Colors.grey.shade600
          ..strokeWidth = 2,
      );
      _drawText(
        canvas,
        'Spec 상/하한',
        Offset(legendX + 30, legendY),
        fontSize: 12,
        align: TextAlign.left,
        maxWidth: 90,
        anchorLeft: true,
      );
    }

    final picture = recorder.endRecording();
    final image = await picture.toImage(width.round(), height.round());
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    return byteData!.buffer.asUint8List();
  }

  static Future<String> generateDataUrl(
    ChartInputData data, {
    double width = 1200,
    double height = 800,
  }) async {
    final bytes = await generatePng(data, width: width, height: height);
    return 'data:image/png;base64,${base64Encode(bytes)}';
  }

  static void _drawDashedPolyline(
    Canvas canvas,
    List<Offset> points,
    Color color, {
    double dashLen = 6,
    double gapLen = 4,
  }) {
    if (points.length < 2) return;
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.6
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

  static void _drawText(
    Canvas canvas,
    String text,
    Offset anchor, {
    double fontSize = 12,
    FontWeight weight = FontWeight.normal,
    Color color = Colors.black87,
    TextAlign align = TextAlign.left,
    double maxWidth = 100,
    bool anchorRight = false,
    bool anchorLeft = false,
  }) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontSize: fontSize,
          fontWeight: weight,
          color: color,
        ),
      ),
      textAlign: align,
      textDirection: TextDirection.ltr,
    );
    painter.layout(maxWidth: maxWidth);
    double dx;
    if (anchorRight) {
      dx = anchor.dx - painter.width;
    } else if (anchorLeft) {
      dx = anchor.dx;
    } else {
      dx = anchor.dx - painter.width / 2;
    }
    painter.paint(canvas, Offset(dx, anchor.dy - painter.height / 2));
  }
}
