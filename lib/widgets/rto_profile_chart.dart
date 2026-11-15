import 'dart:convert';

import 'package:flutter/material.dart';

import '../models/chart_input_data.dart';
import '../utils/rto_excel_chart_painter.dart';

/// 요청("엑셀 그래프처럼 나오게 해줘. 범례 색깔도 실제 선 색과 맞게,
/// 데이터가 없을 때도 X·Y축/범례/기본 제목은 있어야 돼"): 화면에 보여주는
/// RTO Profile 그래프는 [RtoExcelChartPainter] 하나로 그려지며, 이 Painter는
/// Word/PDF 출력용 PNG 생성기(chart_image_generator.dart)와 완전히 동일한
/// 스타일(사각 플롯 테두리, 중앙 Y축, 격자, 색상이 일치하는 범례)을
/// 공유한다(중복 로직 없음). 값을 아직 입력하지 않았어도 이 위젯은 항상
/// 표시되어 "빈 틀"(Reference/상하한 고정값 + PM1~3 빈 선 + 축/범례/제목)을
/// 보여준다.
class RtoProfileChart extends StatelessWidget {
  final ChartInputData data;
  final double height;

  const RtoProfileChart({super.key, required this.data, this.height = 260});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: height,
      child: CustomPaint(painter: _RtoChartPainterAdapter(data: data)),
    );
  }
}

class _RtoChartPainterAdapter extends CustomPainter {
  final ChartInputData data;
  _RtoChartPainterAdapter({required this.data});

  @override
  void paint(Canvas canvas, Size size) {
    RtoExcelChartPainter(data: data).paint(canvas, size);
  }

  @override
  bool shouldRepaint(covariant _RtoChartPainterAdapter oldDelegate) =>
      oldDelegate.data != data;
}

/// row.chartDataJson(ChartInputData.toJson() 문자열)을 파싱해 [RtoProfileChart]
/// 위젯을 만든다. 구버전 데이터 등으로 파싱에 실패하면 null을 반환해,
/// 호출부가 [emptyFallback]으로 빈 틀 차트를 대신 보여줄 수 있게 한다.
Widget? tryBuildRtoProfileChart(String? chartDataJson, {double height = 260}) {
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
