import '../models/equip.dart';

/// 설비군 표준 순번(서버 "Inspection Check Sheet" 폴더 체계와 동일하게 정렬).
///
/// [요청 반영] 서버에는 01_MP, 02_MPn, 03_LPO, 04_LR, 05_LPRR, 06_RPNA,
/// 07_RPA, 08_RTH2, 09_LR2, 12_LR3, 13_RTP600 순으로 번호가 매겨진 폴더
/// 체계가 있다(서버의 RPA는 앱의 RPA2와 동일한 설비군이며, RPNA2/HTA는
/// 운영 대상이 아니라 앱에 추가하지 않는다). 앱의 "양식 관리"/"고객사·
/// 사이트·설비군 관리" 화면에서도 설비군 목록에 동일한 번호를 붙여, 현장
/// 에서 서버 폴더와 1:1로 바로 대조할 수 있게 한다. 목록에 없는 설비군
/// (향후 추가되는 설비군 포함)은 이 순서 뒤에 코드순으로 붙는다.
/// [요청 반영] MP 검수 양식/설비군은 더 이상 운영 대상이 아니므로 목록에서
/// 완전히 제거했다(seed_data.dart에서도 MP 양식·설비군·호기를 모두 제거).
const List<String> kCanonicalGroupCodeOrder = [
  'MPn', // 02
  'LPO', // 03
  'LR', // 04
  'LPRR', // 05
  'RPNA', // 06
  'RPA2', // 07 (서버 RPA와 동일)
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
