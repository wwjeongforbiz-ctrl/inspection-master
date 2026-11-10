import '../models/equip.dart';

/// 설비군 표준 순번(서버 "Inspection Check Sheet" 폴더 체계와 동일하게 정렬).
///
/// [요청 반영] 서버에는 01_MP, 02_MPn, 03_LPO, 04_LR, 05_LPRR, 06_RPNA,
/// 07_RPA, 08_RTH2, 09_LR2, 10_RPNA2, 11_HTA, 12_LR3, 13_RTP600 순으로
/// 번호가 매겨진 폴더 체계가 있다. 앱의 "양식 관리"/"고객사·사이트·설비군
/// 관리" 화면에서도 설비군 목록에 동일한 번호를 붙여, 현장에서 서버 폴더와
/// 1:1로 바로 대조할 수 있게 한다.
///
/// 주의: 서버의 RPA(07)/RPNA2(10)/HTA(11)는 현재 앱에 그대로 대응되는
/// 설비군이 없다(앱은 RPA2 하나만 보유 — 서버의 RPA/RPNA2 중 어느 것과
/// 같은 설비군인지 확인 필요, HTA는 앱에 설비군 자체가 없음). 확인 전까지는
/// RPA2를 서버 10번(RPNA2) 자리에 임시 배치했다. 목록에 없는 설비군(향후
/// 추가되는 설비군 포함)은 이 순서 뒤에 코드순으로 붙는다.
const List<String> kCanonicalGroupCodeOrder = [
  'MP', // 01
  'MPn', // 02
  'LPO', // 03
  'LR', // 04
  'LPRR', // 05
  'RPNA', // 06
  'RPA2', // 07/10 (서버 RPA 또는 RPNA2 중 확인 필요 — 임시로 이 자리)
  'RTH2', // 08
  'LR2', // 09
  'LR3', // 12
  'RTP600', // 13
];

/// 설비군 목록을 표준 순서(kCanonicalGroupCodeOrder)로 정렬한다.
/// 목록에 없는 코드(향후 추가된 설비군 등)는 뒤쪽에 코드명 알파벳순으로 붙는다.
List<EquipGroup> sortGroupsCanonical(List<EquipGroup> groups) {
  final result = List<EquipGroup>.from(groups);
  int rank(EquipGroup g) {
    final i = kCanonicalGroupCodeOrder.indexOf(g.code);
    return i == -1 ? 1000 : i;
  }

  result.sort((a, b) {
    final r = rank(a).compareTo(rank(b));
    if (r != 0) return r;
    return a.code.compareTo(b.code);
  });
  return result;
}

/// 정렬된 설비군 목록에서 i번째(0-based) 항목에 붙일 "01", "02"... 번호 문자열.
String groupOrderLabel(int index) => (index + 1).toString().padLeft(2, '0');

/// 설비군 코드 하나의 전역 표준 순번 라벨("01"~"NN"). 필터링된 부분 목록
/// (예: 특정 사이트에 속한 설비군만)에서도 서버 폴더 번호와 항상 같은
/// 숫자가 보이도록, 목록 내 위치가 아니라 kCanonicalGroupCodeOrder 상의
/// 전역 위치를 기준으로 번호를 매긴다. 목록에 없는 코드는 빈 문자열.
String groupOrderLabelForCode(String code) {
  final i = kCanonicalGroupCodeOrder.indexOf(code);
  return i == -1 ? '' : groupOrderLabel(i);
}
