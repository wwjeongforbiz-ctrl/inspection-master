import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_app/services/data_service.dart';
import 'package:flutter_app/models/common_inspection_item.dart';
import 'package:flutter_app/models/inspection_item_template.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

class _FakePathProvider extends PathProviderPlatform {
  final String path;
  _FakePathProvider(this.path);

  @override
  Future<String?> getApplicationDocumentsPath() async => path;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    '[버그 수정 검증] 공통 Pool 항목을 LR/LPRR/RPNA에 전파해도 각 설비군의 '
    '기존 항목 order가 설비군마다 보존되고(섞이지 않고), 반복 저장해도 '
    '중복 생성 없이 같은 항목이 교체되며, 신규 삽입 시 제목 번호 위치에 '
    '정확히 들어간다',
    () async {
      final dir = await Directory.systemTemp.createTemp('hive_common_pool_');
      PathProviderPlatform.instance = _FakePathProvider(dir.path);

      final data = DataService();
      await data.init();

      // LR, LPRR, RPNA(국내) 각 템플릿을 가져와 전체 항목 수/순서 스냅샷.
      final lrBefore = data.templateSetFor('grp_lr', null)!;
      final lprrBefore = data.templateSetFor('grp_lprr', null)!;
      final rpnaBefore = data.templateSetFor('grp_rpna', 'cust_sec')!;

      final lrOrdersBefore = {
        for (final it in lrBefore.items) it.id: it.order,
      };
      final lprrOrdersBefore = {
        for (final it in lprrBefore.items) it.id: it.order,
      };
      final rpnaOrdersBefore = {
        for (final it in rpnaBefore.items) it.id: it.order,
      };

      // 실제 4개 완전동일 항목 중 하나인 "1.7 Process Kit"에 해당하는 기존
      // 항목 id를 각 설비군에서 찾는다(제목에 "1.7"과 "Process Kit" 포함).
      InspectionItemTemplate findByTitle(InspectionTemplateSet set, String kw) =>
          set.items.firstWhere((it) => it.title.contains(kw));

      final lrItem = findByTitle(lrBefore, 'Process Kit');
      final lprrItem = findByTitle(lprrBefore, 'Process Kit');
      final rpnaItem = findByTitle(rpnaBefore, 'Process Kit');

      // 공통 Pool 항목 생성: setItemIds로 세 설비군의 기존 항목을 미리
      // 매핑해둔 상태(이미 Pool에 등록되어 있던 상황을 재현).
      var common = CommonInspectionItem(
        id: 'common_test_processkit',
        poolId: CommonPoolId.vac,
        item: lrItem.copyWith(
          id: 'common_test_processkit',
          description: '${lrItem.description}\n[공통 Pool 수정 테스트]',
        ),
        linkedGroupIds: const ['grp_lr', 'grp_lprr', 'grp_rpna'],
        setItemIds: {
          lrBefore.id: lrItem.id,
          lprrBefore.id: lprrItem.id,
          rpnaBefore.id: rpnaItem.id,
        },
      );

      await data.saveCommonPoolItem(
        common,
        revisionContent: '테스트: Process Kit 내용 수정',
        author: '테스터',
      );

      // --- 검증 1: 각 설비군의 "기존" 항목 order가 전혀 바뀌지 않아야 한다 ---
      final lrAfter = data.templateSetFor('grp_lr', null)!;
      final lprrAfter = data.templateSetFor('grp_lprr', null)!;
      final rpnaAfter = data.templateSetFor('grp_rpna', 'cust_sec')!;

      for (final it in lrAfter.items) {
        expect(
          it.order,
          lrOrdersBefore[it.id],
          reason: 'LR 항목 ${it.id}의 order가 전파 후 바뀌면 안 됨',
        );
      }
      for (final it in lprrAfter.items) {
        expect(
          it.order,
          lprrOrdersBefore[it.id],
          reason: 'LPRR 항목 ${it.id}의 order가 전파 후 바뀌면 안 됨',
        );
      }
      for (final it in rpnaAfter.items) {
        expect(
          it.order,
          rpnaOrdersBefore[it.id],
          reason: 'RPNA 항목 ${it.id}의 order가 전파 후 바뀌면 안 됨',
        );
      }

      // --- 검증 2: 항목 개수가 전혀 늘어나지 않아야 한다(중복 생성 없음) ---
      expect(lrAfter.items.length, lrBefore.items.length);
      expect(lprrAfter.items.length, lprrBefore.items.length);
      expect(rpnaAfter.items.length, rpnaBefore.items.length);

      // --- 검증 3: 내용이 실제로 갱신되었는지 ---
      final lrUpdated = lrAfter.items.firstWhere((it) => it.id == lrItem.id);
      expect(lrUpdated.description, contains('[공통 Pool 수정 테스트]'));
      final lprrUpdated =
          lprrAfter.items.firstWhere((it) => it.id == lprrItem.id);
      expect(lprrUpdated.description, contains('[공통 Pool 수정 테스트]'));
      final rpnaUpdated =
          rpnaAfter.items.firstWhere((it) => it.id == rpnaItem.id);
      expect(rpnaUpdated.description, contains('[공통 Pool 수정 테스트]'));

      // --- 검증 4: commonPoolItemByTemplateItemId가 setItemIds 기반으로
      // 정상 동작하는지(전파 후 재조회) ---
      final foundViaLr = data.commonPoolItemByTemplateItemId(lrItem.id);
      expect(foundViaLr, isNotNull);
      expect(foundViaLr!.id, 'common_test_processkit');
      final foundViaRpna = data.commonPoolItemByTemplateItemId(rpnaItem.id);
      expect(foundViaRpna, isNotNull);
      expect(foundViaRpna!.id, 'common_test_processkit');

      // --- 검증 5: usageCount가 5(linkedGroupIds 3개 설비군에 속한 모든
      // 양식 수 - LR 1개(tpl_lr) + LPRR 2개(tpl_lprr, tpl_lprr_cxmt) +
      // RPNA 2개(tpl_rpna_kr, tpl_rpna_os) = 5)여야 한다. "일괄 반영"은
      // 설비군 단위가 아니라 그 설비군에 속한 고객사 전용 양식까지 포함한
      // "양식(TemplateSet)" 단위로 전파되는 것이 의도된 동작이다. ---
      final latestCommon =
          data.commonPoolItems.firstWhere((c) => c.id == 'common_test_processkit');
      expect(data.commonPoolItemUsageCount(latestCommon), 5);

      // --- 검증 6: 반복 저장해도 항목 수가 늘지 않아야 한다(멱등성) ---
      await data.saveCommonPoolItem(
        latestCommon,
        revisionContent: '테스트: 두 번째 수정(멱등성 확인)',
        author: '테스터',
      );
      final lrAfter2 = data.templateSetFor('grp_lr', null)!;
      final rpnaAfter2 = data.templateSetFor('grp_rpna', 'cust_sec')!;
      expect(lrAfter2.items.length, lrBefore.items.length);
      expect(rpnaAfter2.items.length, rpnaBefore.items.length);
      // 두 번째 저장에서도 order는 그대로.
      for (final it in lrAfter2.items) {
        expect(it.order, lrOrdersBefore[it.id]);
      }

      // --- 검증 7: 신규 항목 삽입 시 제목 번호 위치에 정확히 들어가는지 ---
      // LR에서 "4.4"로 시작하는 기존 항목 바로 앞에 "4.3.5" 신규 항목을
      // 추가하면, 4.3과 4.4 사이에 삽입되어야 한다.
      final lrBeforeInsert = data.templateSetFor('grp_lr', null)!;
      final item43 = lrBeforeInsert.items.firstWhere(
        (it) => it.title.trim().startsWith('4.3 '),
      );
      final item44 = lrBeforeInsert.items.firstWhere(
        (it) => it.title.trim().startsWith('4.4 '),
      );

      final newCommon = CommonInspectionItem(
        id: 'common_test_new_435',
        poolId: CommonPoolId.vac,
        item: item44.copyWith(
          id: 'common_test_new_435',
          title: '4.3.5 신규 테스트 항목',
        ),
        linkedGroupIds: const ['grp_lr'],
      );
      await data.saveCommonPoolItem(
        newCommon,
        revisionContent: '테스트: 신규 항목 삽입',
        author: '테스터',
      );

      final lrAfterInsert = data.templateSetFor('grp_lr', null)!;
      final sortedAfterInsert = [...lrAfterInsert.items]
        ..sort((a, b) => a.order.compareTo(b.order));
      final idx43 =
          sortedAfterInsert.indexWhere((it) => it.id == item43.id);
      final idxNew = sortedAfterInsert
          .indexWhere((it) => it.title == '4.3.5 신규 테스트 항목');
      final idx44 = sortedAfterInsert.indexWhere((it) => it.id == item44.id);

      expect(idxNew, idx43 + 1, reason: '신규 항목(4.3.5)은 4.3 바로 다음에 와야 함');
      expect(idx44, idxNew + 1, reason: '4.4는 신규 항목 바로 다음으로 밀려야 함');

      // 4.3 이전 항목들의 상대 순서는 그대로 유지되는지(처음 몇 개만 샘플 확인).
      final firstFewBefore = [...lrBeforeInsert.items]
        ..sort((a, b) => a.order.compareTo(b.order));
      for (var i = 0; i < 3; i++) {
        expect(sortedAfterInsert[i].id, firstFewBefore[i].id);
      }

      await dir.delete(recursive: true);
    },
  );
}
