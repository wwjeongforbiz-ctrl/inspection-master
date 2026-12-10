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

  test('[요청 반영] ATM 공통 Pool에 48개 항목이 최초 1회 자동 시드되고, 각 항목의 '
      'setItemIds가 5개 양식(MP/MP_SKH/MPn/LPO/LPO_SKH)의 실제 항목 id를 '
      '정확히 가리켜야 한다', () async {
    final dir = await Directory.systemTemp.createTemp('hive_atm_pool_seed_');
    PathProviderPlatform.instance = _FakePathProvider(dir.path);

    final data = DataService();
    await data.init();

    final poolItems = data.commonPoolItemsForPool(CommonPoolId.atm);
    expect(poolItems.length, 48, reason: 'ATM 공통 Pool 시드 항목 수는 48개여야 함');

    final mp = data.templateSetFor('grp_mp', null)!;
    final mpSkh = data.templateSetFor('grp_mp', 'cust_skh')!;
    final mpn = data.templateSetFor('grp_mpn', null)!;
    final lpo = data.templateSetFor('grp_lpo', null)!;
    final lpoSkh = data.templateSetFor('grp_lpo', 'cust_skh')!;
    final sets = {
      mp.id: mp,
      mpSkh.id: mpSkh,
      mpn.id: mpn,
      lpo.id: lpo,
      lpoSkh.id: lpoSkh,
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
      // linkedGroupIds는 ATM 3개 설비군이어야 한다.
      expect(common.linkedGroupIds.toSet(), {'grp_mp', 'grp_mpn', 'grp_lpo'});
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

  test('[검증] ATM 공통 Pool 항목을 "전체 반영"으로 저장하면 연결된 5개 양식 '
      '전체(MP/MP_SKH/MPn/LPO/LPO_SKH)에 동일하게 전파되어야 한다', () async {
    final dir = await Directory.systemTemp.createTemp(
      'hive_atm_pool_propagate_',
    );
    PathProviderPlatform.instance = _FakePathProvider(dir.path);

    final data = DataService();
    await data.init();

    final common = data.commonPoolItemById('common_atm_sticker')!;
    await data.saveCommonPoolItem(
      common.copyWith(
        item: common.item.copyWith(
          description: '${common.item.description}\n[ATM Pool 전파 테스트]',
        ),
      ),
      revisionContent: '테스트: ATM 공통 항목 전파 확인',
      author: '테스터',
    );

    final mp = data.templateSetFor('grp_mp', null)!;
    final mpSkh = data.templateSetFor('grp_mp', 'cust_skh')!;
    final mpn = data.templateSetFor('grp_mpn', null)!;
    final lpo = data.templateSetFor('grp_lpo', null)!;
    final lpoSkh = data.templateSetFor('grp_lpo', 'cust_skh')!;

    for (final entry in {
      mp: 'mp_1_1_sticker',
      mpSkh: 'mp_skh_1_1_sticker',
      mpn: 'mpn_1_1_sticker',
      lpo: 'lpo_1_1_sticker',
      lpoSkh: 'lpo_skh_1_1_sticker',
    }.entries) {
      final item = entry.key.items.firstWhere((it) => it.id == entry.value);
      expect(
        item.description,
        contains('[ATM Pool 전파 테스트]'),
        reason: '${entry.key.id}/${entry.value}에 전파되어야 함',
      );
    }

    await dir.delete(recursive: true);
  });
}
