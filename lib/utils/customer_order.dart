import '../models/customer.dart';

/// 고객사 표준 순번(주요 고객사 우선, SEC가 맨 위).
///
/// [요청 반영] 유진테크(EUGENE)/한화세미텍(HANWHA)은 운영 대상 고객사가
/// 아니므로 목록에서 제외했다(seed_data.dart에서도 함께 제거). 목록에 없는
/// 고객사(향후 추가되는 고객사 포함)는 이 순서 뒤에 이름순으로 붙는다.
const List<String> kCanonicalCustomerCodeOrder = [
  'SEC',
  'SKH',
  'CXMT',
  'SST',
  'JHICC',
  'SCS',
  'ATST',
  'CHJS',
  'K',
];

/// 고객사 목록을 표준 순서(kCanonicalCustomerCodeOrder)로 정렬한다.
/// 목록에 없는 코드(향후 추가된 고객사 등)는 뒤쪽에 이름순으로 붙는다.
List<Customer> sortCustomersCanonical(List<Customer> customers) {
  final result = List<Customer>.from(customers);
  int rank(Customer c) {
    final i = kCanonicalCustomerCodeOrder.indexOf(c.code);
    return i == -1 ? 1000 : i;
  }

  result.sort((a, b) {
    final r = rank(a).compareTo(rank(b));
    if (r != 0) return r;
    return a.name.compareTo(b.name);
  });
  return result;
}

/// 정렬된 고객사 목록에서 i번째(0-based) 항목에 붙일 "01", "02"... 번호 문자열.
String customerOrderLabel(int index) => (index + 1).toString().padLeft(2, '0');

/// 고객사 코드 하나의 전역 표준 순번 라벨("01"~"NN"). 필터링된 부분 목록
/// 에서도 항상 같은 숫자가 보이도록, 목록 내 위치가 아니라
/// kCanonicalCustomerCodeOrder 상의 전역 위치를 기준으로 번호를 매긴다.
/// 목록에 없는 코드는 빈 문자열.
String customerOrderLabelForCode(String code) {
  final i = kCanonicalCustomerCodeOrder.indexOf(code);
  return i == -1 ? '' : customerOrderLabel(i);
}
