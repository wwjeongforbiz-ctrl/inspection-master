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
