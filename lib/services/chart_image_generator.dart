import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../models/chart_input_data.dart';
import '../utils/rto_excel_chart_painter.dart';

export '../models/chart_input_data.dart';

/// [ChartInputData]로부터 원본 문서의 그래프와 유사한 스타일의 라인차트를
/// dart:ui로 직접 렌더링하여 PNG 바이트로 만들어내는 서비스.
/// (Flutter 위젯 트리 없이 Canvas에 직접 그리므로 Web/모바일 어디서나 동작)
///
/// [요청 반영] "엑셀 그래프처럼 나오게 해줘(사각 플롯 테두리, 중앙 Y축,
/// 격자, 범례 색상 일치)": 실제 그리기 로직은 화면 미리보기
/// (widgets/rto_profile_chart.dart)와 완전히 동일한 [RtoExcelChartPainter]를
/// 공유한다(중복 로직 없이 한 곳에서만 스타일을 관리). 이 클래스는 그
/// Painter를 PNG 바이트로 래스터화하는 역할만 한다.
class ChartImageGenerator {
  static Future<Uint8List> generatePng(
    ChartInputData data, {
    double width = 1200,
    double height = 800,
  }) async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder, Rect.fromLTWH(0, 0, width, height));
    RtoExcelChartPainter(data: data).paint(canvas, Size(width, height));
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
}
