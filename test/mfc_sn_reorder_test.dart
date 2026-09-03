import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:flutter_app/services/data_service.dart';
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
    '과거 seedVersion(9 이하)으로 저장된 "가스 종류별 그룹" 순서의 MFC S/N '
    'Check 세션이 재기동 시 원본 문서와 동일한 "채널(CH#A/B/C)별 그룹" 순서로 '
    '자동 재배열되고, 이미 입력된 값은 보존된다',
    () async {
      final dir = await Directory.systemTemp.createTemp('hive_mfcsn_test_');
      PathProviderPlatform.instance = _FakePathProvider(dir.path);

      // 1단계: 정상적으로 init()하여 최신(채널별 그룹) 템플릿으로 시딩되게 한다.
      final data1 = DataService();
      await data1.init();

      final group = data1.groups.firstWhere((g) => g.id == 'grp_lprr');
      final unit = data1.units.firstWhere((u) => u.groupId == group.id);
      final customer = data1.customerById(unit.customerId)!;
      final templateSet = data1.templateSetFor(group.id, customer.id)!;
      final session = data1.createSession(
        customer: customer,
        group: group,
        unit: unit,
        templateSet: templateSet,
        inspectorName: '테스트 검사자',
      );

      final mfcItem = session.items.firstWhere(
        (i) => i.templateId == 'rtp_2_6_mfc_sn',
      );
      expect(mfcItem.tableRows.length, 29); // L/L + TM + 9*3

      final correctLabels = mfcItem.tableRows.map((r) => r.label).toList();
      // 채널 단위 그룹핑 확인: CH#A 9개 전체 -> CH#B 9개 전체 -> CH#C 9개 전체
      expect(correctLabels[2], 'CH#A N2 (50SLM) N/O');
      expect(correctLabels[10], 'CH#A N2 (50SLM)');
      expect(correctLabels[11], 'CH#B N2 (50SLM) N/O');
      expect(correctLabels[20], 'CH#C N2 (50SLM) N/O');

      // 값을 입력해서 보존 여부를 확인 (CH#A 첫 가스 행의 S/N)
      final chAFirst = mfcItem.tableRows.firstWhere(
        (r) => r.label == 'CH#A N2 (50SLM) N/O',
      );
      chAFirst.cells[0].snValue = 'TEST-SN-0001';
      await data1.updateSession(session);

      // 2단계: seedVersion을 과거(9)로 되돌리고, tableRows를 과거 버그처럼
      // "가스 종류별 그룹" 순서로 강제 재배열하여 저장한다.
      final metaBox = await Hive.openBox('meta');
      await metaBox.put('seedVersion', 9);

      final sessionsBox = await Hive.openBox('inspection_sessions');
      final rawSession = Map<dynamic, dynamic>.from(
        sessionsBox.get(session.id) as Map,
      );
      final rawItems = (rawSession['items'] as List)
          .map((e) => Map<dynamic, dynamic>.from(e as Map))
          .toList();
      final rawMfcItem = rawItems.firstWhere(
        (i) => i['templateId'] == 'rtp_2_6_mfc_sn',
      );
      final rawRows = (rawMfcItem['tableRows'] as List)
          .map((e) => Map<dynamic, dynamic>.from(e as Map))
          .toList();
      expect(rawRows.length, 29);

      // 가스 종류별 그룹 순서로 재구성: L/L, TM 그대로 두고, 나머지 27개를
      // 가스명 접미사(예: "N2 (50SLM) N/O") 기준으로 그룹핑 후 각 그룹 내
      // CH#A/B/C 순서로 재배열 (과거 버그 순서 재현)
      const gasSuffixes = [
        'N2 (50SLM) N/O',
        'N2 (50SLM)',
        'N2 (30SLM)',
        'O2 (50SLM)',
        'O2 (3SLM)',
        'N2 (30SLM)',
        'H2 (30SLM)',
        'H2 (1SLM)',
        'N2 (50SLM)',
      ];
      final byLabel = <String, List<Map<dynamic, dynamic>>>{};
      for (final r in rawRows) {
        byLabel.putIfAbsent(r['label'] as String, () => []).add(r);
      }
      final buggyRows = <Map<dynamic, dynamic>>[];
      buggyRows.add(byLabel['L/L N2 (50SLM)']!.removeAt(0));
      buggyRows.add(byLabel['TM N2 (30SLM)']!.removeAt(0));
      for (final suffix in gasSuffixes) {
        for (final ch in ['CH#A', 'CH#B', 'CH#C']) {
          final label = '$ch $suffix';
          final queue = byLabel[label];
          expect(queue, isNotNull, reason: '$label 행을 찾을 수 없음');
          expect(queue!.isNotEmpty, true, reason: '$label 행 재고 부족');
          buggyRows.add(queue.removeAt(0));
        }
      }
      expect(buggyRows.length, 29);

      rawMfcItem['tableRows'] = buggyRows;
      rawSession['items'] = rawItems;
      await sessionsBox.put(session.id, rawSession);
      await metaBox.close();
      await sessionsBox.close();

      await Hive.close();

      // 3단계: 앱을 재기동한 것처럼 새 DataService로 다시 init()한다.
      final data2 = DataService();
      await data2.init();

      final restoredSession = data2.sessions.firstWhere(
        (s) => s.id == session.id,
      );
      final restoredMfcItem = restoredSession.items.firstWhere(
        (i) => i.templateId == 'rtp_2_6_mfc_sn',
      );

      expect(
        restoredMfcItem.tableRows.length,
        29,
        reason: '행 개수는 그대로 29개여야 한다 (추가/삭제 없음)',
      );
      final restoredLabels = restoredMfcItem.tableRows
          .map((r) => r.label)
          .toList();
      expect(
        restoredLabels,
        correctLabels,
        reason: '재기동 후 채널별 그룹 순서(CH#A 9개 -> CH#B 9개 -> CH#C 9개)로 '
            '재배열되어야 한다',
      );

      // 기존에 입력해두었던 S/N 값은 라벨 매칭으로 보존되어야 한다
      final restoredChAFirst = restoredMfcItem.tableRows.firstWhere(
        (r) => r.label == 'CH#A N2 (50SLM) N/O',
      );
      expect(restoredChAFirst.cells[0].snValue, 'TEST-SN-0001');
    },
  );
}
