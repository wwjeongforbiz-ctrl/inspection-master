import '../models/inspection_result.dart';

/// 항목을 처음 열었을 때(또는 Summary 화면에서 행을 그릴 때) 기본으로
/// 선택되어 있을 검수자 이름을 계산한다. item_detail_screen.dart와
/// summary_screen.dart가 동일한 기준으로 초기값을 정해야 두 화면이 서로
/// 어긋나 보이지 않는다.
/// 우선순위: 최종 수정자 > 최초 작성자 > PART별 자동 매핑 담당자.
/// 선택지(options)에 없는 이름이면 자동 매핑 담당자로, 그래도 없으면
/// 선택지의 첫 번째 이름으로 대체한다.
String initialSelectedInspector(
  InspectionSession session,
  InspectionItemResult item,
  List<String> options,
) {
  final auto = session.inspectorNameForItem(item);
  final current = item.lastEditedBy.isNotEmpty
      ? item.lastEditedBy
      : (item.recordedBy.isNotEmpty ? item.recordedBy : auto);
  if (options.contains(current)) return current;
  if (auto.isNotEmpty) return auto;
  return options.isNotEmpty ? options.first : '';
}

/// 세션에 입력된 제조/SW/전장 담당자 중 비어있지 않은 이름만 중복 없이
/// 나열한 목록(드롭다운 선택지). item_detail_screen.dart와
/// summary_screen.dart가 공통으로 사용한다.
List<String> inspectorOptionsForSession(InspectionSession session) {
  return <String>{
    session.inspectorName,
    session.engineerSw,
    session.engineerElectric,
  }.where((n) => n.trim().isNotEmpty).toList();
}

/// [검수자/검수일 기록 공용 유틸]
/// item_detail_screen.dart(개별 검수 항목 화면)과 summary_screen.dart(Summary
/// 화면) 양쪽에서 동일한 로직으로 검수자/검수일을 기록해야 두 화면이 서로
/// 어긋나지 않는다. 두 화면이 같은 InspectionItemResult 객체 참조를 공유하고
/// 이 함수들로만 값을 변경하므로, 한쪽에서 수정하면 다른 쪽에도 그대로
/// 반영된다(별도의 동기화 로직 불필요).
///
/// 최초/최종 2단계만 기록: recordedBy/recordedAt은 비어있을 때 1회만
/// 채워지고, lastEditedBy/lastEditedAt은 호출할 때마다 갱신된다.
void recordInspectorName(InspectionItemResult item, String name) {
  final trimmed = name.trim();
  if (trimmed.isEmpty) return;
  final now = DateTime.now();
  if (item.recordedBy.isEmpty) {
    item.recordedBy = trimmed;
    item.recordedAt = now;
  }
  item.lastEditedBy = trimmed;
  item.lastEditedAt = now;
}

/// 검수일(isFinal=false) 또는 최종 검수일(isFinal=true)을 사용자가 고른
/// 날짜로 교체한다. 시/분은 기존 값을 유지하고 날짜만 바꾼다. 아직 이름이
/// 기록되지 않은 상태라면 fallbackName(현재 선택된 검수자)으로 채운다.
void setInspectorDate(
  InspectionItemResult item, {
  required bool isFinal,
  required DateTime date,
  required String fallbackName,
}) {
  final current =
      (isFinal ? item.lastEditedAt : item.recordedAt) ?? DateTime.now();
  final newDate = DateTime(
    date.year,
    date.month,
    date.day,
    current.hour,
    current.minute,
  );
  final name = fallbackName.trim();
  if (isFinal) {
    item.lastEditedAt = newDate;
    if (item.lastEditedBy.isEmpty && name.isNotEmpty) {
      item.lastEditedBy = name;
    }
  } else {
    item.recordedAt = newDate;
    if (item.recordedBy.isEmpty && name.isNotEmpty) {
      item.recordedBy = name;
    }
  }
}
