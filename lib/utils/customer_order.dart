import '../models/customer.dart';

/// 주요 고객사 → 기타 고객사 순서 (SEC가 맨 위).
const List<String> kCanonicalCustomerCodeOrder = [
  'SEC',
  'SKH',
  'EUGENE',
  'CXMT',
  'HANWHA',
  'JHICC',
  'SST',
  'SCS',
  'ATST',
  'CHJS',
  'K',
];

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
