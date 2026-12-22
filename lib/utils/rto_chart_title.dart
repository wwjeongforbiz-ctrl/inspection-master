import '../data/rto_profile_data.dart';
import '../models/chart_input_data.dart';
import '../models/inspection_result.dart';
import 'equip_cover_label.dart';

/// RTO Profile 그래프 제목의 앞부분(고객사/공정명/호기명)을 검수자가 검수
/// 시작 시 실제로 선택한 세션 정보로부터 동적으로 만들어낸다.
///
/// 예: "CXMT ISSG #1호기 PM 간 RTO Matching_" (뒤에 사용자가 입력하는
/// "Pyro1~5번 Measured설정" 같은 자유 텍스트가 이어 붙는다).
/// 공정명(ISSG/RTS)은 기존에 표지/문서 제목에 쓰이던 [resolveEquipCoverLabel]
/// 로직을 그대로 재사용해 설비군 이름으로부터 판단한다(중복 로직 없음).
String rtoProfileTitlePrefix(InspectionSession session, {String? unitLocation}) {
  final process = resolveEquipCoverLabel(session.groupName).process;
  final unit = (unitLocation != null && unitLocation.isNotEmpty)
      ? unitLocation
      : session.equipSerial;
  return '${session.customerName} $process #$unit PM 간 RTO Matching_';
}

/// 동적 접두부 + 사용자가 입력한 두 자유 텍스트(예: "Pyro1~5번", "Measured")를
/// 합쳐 최종 그래프 제목을 만든다. 끝에는 항상 "설정"을 붙인다
/// (원본 문서 제목 형식: "...RTO Matching_Pyro1~5번 Measured설정").
String buildRtoProfileTitle(
  InspectionSession session,
  String suffix1,
  String suffix2, {
  String? unitLocation,
}) {
  final prefix = rtoProfileTitlePrefix(session, unitLocation: unitLocation);
  return '$prefix$suffix1 $suffix2설정';
}

/// 검사자가 아직 측정값(PM1/PM2/PM3)을 하나도 입력하지 않은 상태의
/// "빈 틀" RTO Profile 그래프 데이터를 만든다.
///
/// [요청 반영] "그래프가 데이터 안 넣었을 때도 기본적으로 X·Y축, 범례,
/// 기본 제목은 적혀 있어야 돼. 기본 틀은 있어야지": X축/Reference/
/// 상한·하한은 항상 고정값이므로 미리 채워두고, PM1/PM2/PM3만 비워둔 채로
/// 반환한다. 제목도 세션 정보로 즉시 만들어 비어있지 않게 한다.
/// item_detail_screen.dart(값 입력 다이얼로그 초기값)과
/// rto_profile_chart.dart(값 입력 전 빈 틀 미리보기)가 이 함수 하나를
/// 공유해 서로 다른 기본값을 쓰지 않도록 한다(중복 로직 없음).
ChartInputData emptyRtoProfileChart(
  InspectionSession session, {
  String? unitLocation,
  String suffix1 = 'Pyro1~5번',
  String suffix2 = 'Measured',
}) {
  return ChartInputData(
    title: buildRtoProfileTitle(
      session,
      suffix1,
      suffix2,
      unitLocation: unitLocation,
    ),
    xValues: RtoProfileData.xValues,
    series: {
      'Reference': List<double?>.from(RtoProfileData.reference),
      'PM1': List<double?>.filled(RtoProfileData.pointCount, null),
      'PM2': List<double?>.filled(RtoProfileData.pointCount, null),
      'PM3': List<double?>.filled(RtoProfileData.pointCount, null),
    },
    tolUpper: List<double?>.from(RtoProfileData.upperLimit),
    tolLower: List<double?>.from(RtoProfileData.lowerLimit),
    titleSuffix1: suffix1,
    titleSuffix2: suffix2,
    // 기본 허용오차 폭은 원본 엑셀 고정값 기준 Reference ± 3.0으로 동일하므로
    // 첫 포인트 값으로 역산해 기본값을 채워둔다(검수자가 다르게 쓰고 싶으면
    // 입력 다이얼로그에서 직접 수정 가능).
    toleranceMargin: RtoProfileData.upperLimit[0] - RtoProfileData.reference[0],
  );
}

/// 4.4 Process Profile Check 등 "목표 두께(Å)가 고정 상수인 공정 Profile"
/// 전용 빈 틀 그래프 데이터를 만든다. RTO Profile(4.2)처럼 굴곡진 Reference
/// 곡선을 쓰지 않고, 목표값(targetValue)을 가로로 평평하게 그은 기준선만
/// 사용한다. X축(포인트 위치)은 동일 측정 세트를 공유하므로
/// RtoProfileData.xValues(49개, -147~147mm)를 그대로 재사용한다.
///
/// [요청 반영] "Flat RTO Tuning만 상하한 1Å 이내(기본값 있음), 나머지는
/// 상하한 표시하지 말고 데이터만... 상하한 적으면 그래프도 보이게, 사용
/// 안 하면 안 보이게": defaultTolerance가 null이면 tolUpper/tolLower도
/// null로 두어(ChartInputData/RtoExcelChartPainter가 이미 null-safe) 상하한
/// 선을 그리지 않는다. 제목은 세션 정보와 무관하게 row.graphTitle을 그대로
/// 사용한다(검사자가 필요하면 직접 수정 가능).
ChartInputData emptyFlatTargetChart({
  required String title,
  required double targetValue,
  double? defaultTolerance,
}) {
  final n = RtoProfileData.pointCount;
  final flatReference = List<double?>.filled(n, targetValue);
  return ChartInputData(
    title: title,
    xValues: RtoProfileData.xValues,
    series: {
      'Reference': flatReference,
      'PM1': List<double?>.filled(n, null),
      'PM2': List<double?>.filled(n, null),
      'PM3': List<double?>.filled(n, null),
    },
    tolUpper: defaultTolerance == null
        ? null
        : List<double?>.filled(n, targetValue + defaultTolerance),
    tolLower: defaultTolerance == null
        ? null
        : List<double?>.filled(n, targetValue - defaultTolerance),
    toleranceMargin: defaultTolerance,
  );
}
