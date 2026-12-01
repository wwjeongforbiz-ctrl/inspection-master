import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_app/data/seed_data.dart';

void main() {
  test('mpTemplateSet() 구조 스모크 테스트', () {
    final set = SeedData.mpTemplateSet();

    expect(set.id, 'tpl_mp');
    expect(set.groupId, 'grp_mp');
    expect(set.items, isNotEmpty);

    // order 중복 체크
    final orders = set.items.map((e) => e.order).toList();
    final uniqueOrders = orders.toSet();
    expect(
      orders.length,
      uniqueOrders.length,
      reason: 'order 중복 발견: ${orders..sort()}',
    );

    // id 중복 체크
    final ids = set.items.map((e) => e.id).toList();
    final uniqueIds = ids.toSet();
    expect(ids.length, uniqueIds.length, reason: 'id 중복 발견');

    // 모든 item id가 비어있지 않은지
    for (final item in set.items) {
      expect(item.id, isNotEmpty);
      expect(item.title, isNotEmpty);
    }

    // revisionHistory 체크
    expect(set.revisionHistory, isNotEmpty);
    // eslint: Rev E00~E12 = 13건
    expect(set.revisionHistory.length, 13);

    // eslint: referenceImageLabels가 있는데 referenceImageUrls가 비어있는 항목 수집(경고용, 실패 아님)
    final labelOnlyItems = <String>[];
    for (final item in set.items) {
      if (item.itemReferenceImageLabels.isNotEmpty &&
          item.referenceImageUrls.isEmpty) {
        labelOnlyItems.add(item.id);
      }
    }
    // ignore: avoid_print
    print(
      '[MP] 참고사진 URL 없이 라벨만 있는 항목(${labelOnlyItems.length}개): $labelOnlyItems',
    );

    // tableRows 안의 referenceImageUrls 없이 photoSlotLabels만 있는 행도 체크
    final rowLabelOnly = <String>[];
    for (final item in set.items) {
      for (final row in item.tableRows) {
        if (row.photoSlotLabels.isNotEmpty && row.referenceImageUrls.isEmpty) {
          rowLabelOnly.add('${item.id}/${row.label}');
        }
      }
    }
    // ignore: avoid_print
    print('[MP] 행 단위 참고사진 URL 없는 항목(${rowLabelOnly.length}개): $rowLabelOnly');

    // ignore: avoid_print
    print('[MP] 총 검사항목 수: ${set.items.length}');
    for (final item in set.items) {
      // ignore: avoid_print
      print('  order=${item.order} id=${item.id} title=${item.title}');
    }
  });
}
