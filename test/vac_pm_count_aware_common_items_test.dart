import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_app/services/data_service.dart';
import 'package:flutter_app/models/inspection_item_template.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

class _FakePathProvider extends PathProviderPlatform {
  final String path;
  _FakePathProvider(this.path);

  @override
  Future<String?> getApplicationDocumentsPath() async => path;
}

String _stripNum(String t) =>
    t.replaceFirst(RegExp(r'^[0-9]+(\.[0-9]+)*\s*'), '').trim();

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    '[요청 반영] InspectionItemTemplate.contentEqualsIgnoringPmCount: '
    'LR(PM1/PM2/PM3)과 RPNA(PM1/PM2)처럼 "PM 챔버 개수"만 다른 경우는 '
    '같은 항목으로 보되, 표 안의 행 개수나 Check Point/Spec/설명 등 그 외 '
    '내용이 조금이라도 다르면 반드시 다른 항목으로 판단해야 한다',
    () async {
      final dir = await Directory.systemTemp.createTemp('hive_vac_pm_');
      PathProviderPlatform.instance = _FakePathProvider(dir.path);

      final data = DataService();
      await data.init();

      final lr = data.templateSetFor('grp_lr', null)!;
      final lprr = data.templateSetFor('grp_lprr', null)!;
      final lprrCxmt = data.templateSetFor('grp_lprr', 'cust_cxmt')!;
      final rpnaKr = data.templateSetFor('grp_rpna', 'cust_sec')!;
      final rpnaOs = data.templateSetFor('grp_rpna', 'cust_skh')!;

      final sets = {
        'LR': lr,
        'LPRR': lprr,
        'LPRR_CXMT': lprrCxmt,
        'RPNA_KR': rpnaKr,
        'RPNA_OS': rpnaOs,
      };
      final byTitle = <String, Map<String, InspectionItemTemplate>>{
        for (final e in sets.entries)
          e.key: {for (final it in e.value.items) _stripNum(it.title): it},
      };

      InspectionItemTemplate itemOf(String set, String title) =>
          byTitle[set]![title]!;

      // --- 검증 1: PM 개수만 다르고 나머지는 완전히 같은 대표 사례가
      // true(동일)로 판정되어야 한다 ---
      const pmOnlyDiffTitles = [
        'APC Serial Number Check',
        'K-Maglev Check (1) - 기본 항목',
        'Lamp Check',
        'Pyrometer Setting Check (OK / NG)',
        'Black Body Calibration Check',
        'Base Plate ~ Wafer 높이 확인',
      ];
      for (final title in pmOnlyDiffTitles) {
        final a = itemOf('LR', title);
        final b = itemOf('RPNA_KR', title);
        // 전제조건: 실제로 PM 컬럼 개수만 다른 사례인지 확인.
        expect(
          a.tableColumns.length,
          isNot(b.tableColumns.length),
          reason: '"$title": 이 테스트는 PM 컬럼 개수가 실제로 다른 사례를 전제로 함',
        );
        expect(
          a.tableRows.length,
          b.tableRows.length,
          reason: '"$title": PM 개수 차이 사례는 행 개수가 같아야 함(열만 다름)',
        );
        expect(
          a.contentEqualsIgnoringPmCount(b),
          isTrue,
          reason: '"$title": PM 챔버 개수만 다르고 그 외 내용은 동일하므로 true여야 함',
        );
      }

      // --- 검증 2: 행 개수 자체가 다른 경우(진짜 설비 구조 차이)는 반드시
      // false(다름)로 판정되어야 한다 ---
      const rowCountDiffTitles = [
        'Sticker 부착 확인 (OK / NG)', // LR 5행 vs RPNA 3행
        'MFC Serial Number Check', // LR 20행 vs RPNA 14행
        'Regulator Leak Check', // LR 6행 vs RPNA 7행
        'Edge Ring RTO Seasoning', // LR 9행 vs RPNA 4행
        'WIRE CONNECTION CHECK (1)', // LR 218행 vs RPNA 214행
        '가공품 Serial Number Check', // LR 6행 vs RPNA 7행(+ description도 다름)
      ];
      for (final title in rowCountDiffTitles) {
        final a = itemOf('LR', title);
        final b = itemOf('RPNA_KR', title);
        expect(
          a.tableRows.length,
          isNot(b.tableRows.length),
          reason: '"$title": 이 테스트는 행 개수가 실제로 다른 사례를 전제로 함',
        );
        expect(
          a.contentEqualsIgnoringPmCount(b),
          isFalse,
          reason: '"$title": 행 개수 자체가 다르면 PM 개수와 무관하게 반드시 다른 항목으로 판단해야 함',
        );
      }

      // --- 검증 3: 행 개수는 같아도 설명/사진/텍스트가 다르면 false여야
      // 한다(요청: "내용 차이가 날 경우는 다르다고 판단") ---
      const sameRowCountButDifferentTitles = [
        'Cable 고정상태 확인 (OK / NG)', // description 미세 차이
        'Mux Board Power Set Check', // description "13%" vs "10%"
      ];
      for (final title in sameRowCountButDifferentTitles) {
        final a = itemOf('LR', title);
        final b = itemOf('RPNA_KR', title);
        expect(
          a.tableRows.length,
          b.tableRows.length,
          reason: '"$title": 이 테스트는 행 개수는 같되 내용(설명 등)이 다른 사례를 전제로 함',
        );
        expect(
          a.contentEqualsIgnoringPmCount(b),
          isFalse,
          reason: '"$title": 행 개수가 같아도 설명 등 실질 내용이 다르면 다른 항목으로 판단해야 함',
        );
      }

      // --- 검증 4: 완전 100% 동일(PM 개수까지 같음) 항목도 당연히 true ---
      const fullyIdenticalTitles = [
        'Process Kit 육안 확인 (OK / NG)',
        'Particle Management Action',
        'WIRE CONNECTION CHECK (2)',
        'ELEC SETTING / JUMPER CONNECTOR CHECK',
      ];
      for (final title in fullyIdenticalTitles) {
        final a = itemOf('LR', title);
        final b = itemOf('RPNA_KR', title);
        expect(a.contentEqualsIgnoringPmCount(b), isTrue);
      }

      // --- 검증 5: LPRR<->LPRR_CXMT, RPNA_KR<->RPNA_OS는 같은 설비군 내
      // 고객사 차이이므로 제목이 겹치는 항목은 전부 동일해야 한다(100%) ---
      final lprrTitles = byTitle['LPRR']!.keys
          .where((t) => byTitle['LPRR_CXMT']!.containsKey(t))
          .toList();
      for (final t in lprrTitles) {
        expect(
          itemOf('LPRR', t).contentEqualsIgnoringPmCount(
            itemOf('LPRR_CXMT', t),
          ),
          isTrue,
          reason: '"$t": LPRR와 LPRR_CXMT는 같은 설비군 내 고객사 차이이므로 완전히 같아야 함',
        );
      }
      final rpnaTitles = byTitle['RPNA_KR']!.keys
          .where((t) => byTitle['RPNA_OS']!.containsKey(t))
          .toList();
      for (final t in rpnaTitles) {
        expect(
          itemOf('RPNA_KR', t).contentEqualsIgnoringPmCount(
            itemOf('RPNA_OS', t),
          ),
          isTrue,
          reason: '"$t": RPNA_KR과 RPNA_OS는 같은 설비군 내 고객사 차이이므로 완전히 같아야 함',
        );
      }

      // --- 검증 6: 5개 양식 전체(제목 교집합 41개)에서 PM 개수 무시 기준으로
      // 완전동일한 항목 수(요청 기준 재검증 결과 고정값).
      // [업데이트: RPNA 참고 사진 PDF 기준 전면 재작업] 이전에는 RPNA의
      // "I-Mark 확인"과 "RTO Profile (Zero Offset)"에 LR과 동일한(=LR의)
      // 참고 사진을 잘못 가져다 써서 19개로 늘어나 있었으나, 사용자가
      // 제공한 실제 PDF(VAC_RPNA(국내) 복사.pdf) 기준으로 RPNA 고유의
      // 참고 사진으로 전부 교체하면서 두 항목이 다시 LR과 달라져
      // 19개 -> 17개로 돌아갔다(사진 외 다른 내용은 변경 없음). ---
      final names = sets.keys.toList();
      var intersection = byTitle[names.first]!.keys.toSet();
      for (final n in names.skip(1)) {
        intersection = intersection.intersection(byTitle[n]!.keys.toSet());
      }
      expect(intersection.length, 42, reason: '5개 양식 제목 교집합 수가 달라짐(시드 데이터 변경?)');

      final allExact = intersection.where((t) {
        final base = byTitle[names.first]![t]!;
        return names.every(
          (n) => base.contentEqualsIgnoringPmCount(byTitle[n]![t]!),
        );
      }).toList();
      expect(
        allExact.length,
        17,
        reason:
            'PM 개수 차이만 허용하고 나머지는 엄격 비교했을 때 VAC 5개 양식 공통 항목 수는 17개여야 함',
      );

      await dir.delete(recursive: true);
    },
  );
}
