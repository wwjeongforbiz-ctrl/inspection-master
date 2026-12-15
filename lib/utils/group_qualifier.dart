import '../models/inspection_item_template.dart';

/// 양식(InspectionTemplateSet) 이름에 원본 PDF 파일명 구분어("국내"/"해외")가
/// 포함되어 있으면 그 단어를 그대로 반환한다. RPNA처럼 하나의 설비군
/// (EquipGroup)을 여러 고객사가 공유하지만 고객사에 따라 국내용/해외용으로
/// 내용이 달라지는 경우, 이 구분을 설비군 선택 드롭다운(홈 화면)과 양식
/// 관리 탭(관리자 화면)에서 동일하게 보여주기 위해 공유한다(중복 로직 없음).
String? groupQualifierFromSetName(InspectionTemplateSet s) {
  if (s.name.contains('국내')) return '국내';
  if (s.name.contains('해외')) return '해외';
  return null;
}
