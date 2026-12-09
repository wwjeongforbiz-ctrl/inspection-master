import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_app/services/data_service.dart';
import 'package:flutter_app/models/common_inspection_item.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

class _FakePathProvider extends PathProviderPlatform {
  final String path;
  _FakePathProvider(this.path);

  @override
  Future<String?> getApplicationDocumentsPath() async => path;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('[요청 반영] VAC 공통 Pool에 17개 항목이 최초 1회 자동 시드되고, 각 항목의 '
      'setItemIds가 5개 양식(LR/LPRR/LPRR_CXMT/RPNA_KR/RPNA_OS)의 실제 '
      '항목 id를 정확히 가리켜야 한다', () async {
    final dir = await Directory.systemTemp.createTemp('hive_vac_pool_seed_');
    PathProviderPlatform.instance = _FakePathProvider(dir.path);

    final data = DataService();
    await data.init();

    final poolItems = data.commonPoolItemsForPool(CommonPoolId.vac);
    expect(poolItems.length, 17, reason: 'VAC 공통 Pool 시드 항목 수는 17개여야 함');

    final lr = data.templateSetFor('grp_lr', null)!;
    final lprr = data.templateSetFor('grp_lprr', null)!;
    final lprrCxmt = data.templateSetFor('grp_lprr', 'cust_cxmt')!;
    final rpnaKr = data.templateSetFor('grp_rpna', 'cust_sec')!;
    final rpnaOs = data.templateSetFor('grp_rpna', 'cust_skh')!;
    final sets = {
      lr.id: lr,
      lprr.id: lprr,
      lprrCxmt.id: lprrCxmt,
      rpnaKr.id: rpnaKr,
      rpnaOs.id: rpnaOs,
    };

    for (final common in poolItems) {
      // 5개 양식 모두에 setItemIds 매핑이 있어야 한다.
      expect(
        common.setItemIds.keys.toSet(),
        sets.keys.toSet(),
        reason: '"${common.item.title}": 5개 양식 모두에 setItemIds 매핑이 있어야 함',
      );
      // 매핑된 id가 실제로 그 양식 안에 존재해야 한다.
      for (final entry in common.setItemIds.entries) {
        final set = sets[entry.key]!;
        expect(
          set.items.any((it) => it.id == entry.value),
          isTrue,
          reason:
              '"${common.item.title}": ${entry.key} 양식에 ${entry.value} 항목이 '
              '실제로 존재해야 함',
        );
      }
      // linkedGroupIds는 VAC 3개 설비군이어야 한다.
      expect(common.linkedGroupIds.toSet(), {'grp_lr', 'grp_lprr', 'grp_rpna'});
    }

    // usageCount는 모두 5(5개 양식 전부에 이미 존재)여야 한다.
    for (final common in poolItems) {
      expect(
        data.commonPoolItemUsageCount(common),
        5,
        reason: '"${common.item.title}": 시드 직후 5개 양식 모두에 존재해야 함',
      );
    }

    await dir.delete(recursive: true);
  });

  test('[버그 수정 검증] PM 챔버 개수가 다른 설비군(LR 3개 vs RPNA 2개)에 공통 '
      'Pool 항목을 "전체 반영"으로 저장해도, 각 양식에 원래 있던 PM 컬럼 개수가 '
      '그대로 보존되어야 한다(Pool 원본을 그대로 덮어써 컬럼이 생기거나 '
      '사라지면 안 됨)', () async {
    final dir = await Directory.systemTemp.createTemp('hive_vac_pm_preserve_');
    PathProviderPlatform.instance = _FakePathProvider(dir.path);

    final data = DataService();
    await data.init();

    final lr = data.templateSetFor('grp_lr', null)!;
    final rpnaKr = data.templateSetFor('grp_rpna', 'cust_sec')!;

    // PM 개수가 실제로 다른 17개 중 하나("APC Serial Number Check").
    final common = data.commonPoolItemById('common_vac_apc_sn')!;
    expect(common.item.tableColumns.length, 3, reason: 'Pool 원본은 LR 기준 PM3개');

    final lrColsBefore = lr.items
        .firstWhere((it) => it.id == 'lr_2_10_apc_sn')
        .tableColumns;
    final rpnaColsBefore = rpnaKr.items
        .firstWhere((it) => it.id == 'rpna_kr_2_10_apc_sn')
        .tableColumns;
    expect(lrColsBefore.length, 3);
    expect(rpnaColsBefore.length, 2);

    // 설명만 살짝 바꿔 "전체 반영" 저장을 수행(내용 갱신 + 전파).
    await data.saveCommonPoolItem(
      common.copyWith(
        item: common.item.copyWith(
          description: '${common.item.description}\n[PM 보존 테스트]',
        ),
      ),
      revisionContent: '테스트: PM 컬럼 보존 확인',
      author: '테스터',
    );

    final lrAfter = data.templateSetFor('grp_lr', null)!;
    final rpnaAfter = data.templateSetFor('grp_rpna', 'cust_sec')!;
    final lrItemAfter = lrAfter.items.firstWhere(
      (it) => it.id == 'lr_2_10_apc_sn',
    );
    final rpnaItemAfter = rpnaAfter.items.firstWhere(
      (it) => it.id == 'rpna_kr_2_10_apc_sn',
    );

    // 내용(설명)은 갱신되었어야 한다.
    expect(lrItemAfter.description, contains('[PM 보존 테스트]'));
    expect(rpnaItemAfter.description, contains('[PM 보존 테스트]'));

    // 그러나 PM 컬럼 개수는 전파 전/후 각 양식에서 그대로여야 한다.
    expect(
      lrItemAfter.tableColumns.length,
      3,
      reason: 'LR은 전파 후에도 PM3개를 유지해야 함',
    );
    expect(
      rpnaItemAfter.tableColumns.length,
      2,
      reason: 'RPNA는 Pool 원본(PM3개)으로 덮어써지지 않고 PM2개를 유지해야 함',
    );
    expect(rpnaItemAfter.tableColumns, ['PM1', 'PM2']);
    expect(lrItemAfter.tableColumns, ['PM1', 'PM2', 'PM3']);

    await dir.delete(recursive: true);
  });
}
