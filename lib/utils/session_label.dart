import '../models/inspection_result.dart';
import '../services/data_service.dart';

/// 검사 이력/시작화면 등 여러 곳에서 공통으로 쓰는 "검수 대상 요약 라벨".
///
/// [요청 반영] 기존에는 "SEC · LR"(고객사·설비군만)처럼 간략했는데, 사이트
/// 코드와 호기 정보가 빠져 있어 어떤 사이트/몇 호기인지 알 수 없었다.
/// "SEC P4D LR 4호기"처럼 고객사코드+사이트코드+설비군코드+호기를 공백으로
/// 이어붙인 한 줄 포맷으로 통일한다(값이 비어있는 항목은 자동으로 생략).
/// 중복 로직 방지를 위해 이 한 곳의 함수만 모든 화면에서 재사용한다.
String selectionSummaryLabel({
  String? customerCode,
  String? siteCode,
  String? groupCode,
  String? location,
}) {
  final parts = [customerCode, siteCode, groupCode, location]
      .map((e) => (e ?? '').trim())
      .where((e) => e.isNotEmpty)
      .toList();
  return parts.join(' ');
}

/// 저장된 [InspectionSession]으로부터 요약 라벨을 만든다. 세션에는 코드값이
/// 직접 저장되어 있지 않으므로 DataService에서 고객사/사이트/설비군/호기
/// 코드를 조회해서 조합한다. 조회에 실패하면(과거 데이터 등) 이름으로
/// 대체해 항상 보여줄 값이 있도록 한다.
String sessionSummaryLabel(InspectionSession session, DataService data) {
  final customerCode =
      data.customerById(session.customerId)?.code ?? session.customerName;
  final siteCode = session.siteId.isEmpty
      ? ''
      : (data.siteById(session.siteId)?.code ?? '');
  final groupCode =
      data.groupById(session.groupId)?.code ?? session.groupName;
  final location = data.unitById(session.equipUnitId)?.location ?? '';
  final label = selectionSummaryLabel(
    customerCode: customerCode,
    siteCode: siteCode,
    groupCode: groupCode,
    location: location,
  );
  return label.isEmpty ? session.groupName : label;
}
