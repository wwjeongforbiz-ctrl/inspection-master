import 'dart:math' as math;

/// 엑셀 차트처럼 데이터 범위를 보기 좋은(둥근) 숫자로 감싸는 Y축 눈금을
/// 계산하는 범용 유틸리티("nice numbers" 알고리즘, Paul Heckbert 방식).
///
/// RTO Profile 그래프(rto_profile_chart.dart, chart_image_generator.dart)의
/// Y축(Thickness) 눈금 계산에 공통으로 사용해 두 렌더러(화면용
/// CustomPainter / Word·PDF용 PNG 생성기)가 항상 동일한 축 범위를 쓰도록
/// 한다(중복 로직 없이 한 곳에서 관리).
List<double> niceAxisTicks(
  double dataMin,
  double dataMax, {
  int targetTicks = 7,
}) {
  var min = dataMin;
  var max = dataMax;
  if (max <= min) {
    max = min + 1;
  }
  final range = max - min;
  final rawStep = range / (targetTicks - 1).clamp(1, 999);
  final mag = math.pow(10, (math.log(rawStep) / math.ln10).floor()).toDouble();
  final norm = rawStep / mag;
  double niceNorm;
  if (norm < 1.5) {
    niceNorm = 1;
  } else if (norm < 3) {
    niceNorm = 2;
  } else if (norm < 7) {
    niceNorm = 5;
  } else {
    niceNorm = 10;
  }
  final step = niceNorm * mag;
  final niceMin = (min / step).floorToDouble() * step;
  final niceMax = (max / step).ceilToDouble() * step;
  final ticks = <double>[];
  for (var v = niceMin; v <= niceMax + step * 0.5; v += step) {
    // 부동소수점 누적 오차(예: 105.99999999)를 제거해 라벨이 깔끔하게
    // 표시되도록 한다.
    ticks.add(double.parse(v.toStringAsFixed(6)));
  }
  return ticks;
}
