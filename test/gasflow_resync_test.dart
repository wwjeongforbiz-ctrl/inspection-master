import 'dart:io';

import 'package:flutter/services.dart';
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
    '과거 seedVersion(8 이하)으로 저장된 7행 Gas Flow Test 세션이 재기동 시 '
    '9행으로 자동 복원되고, 이미 입력된 값은 보존된다',
    () async {
      final dir = await Directory.systemTemp.createTemp('hive_gasflow_test_');
      PathProviderPlatform.instance = _FakePathProvider(dir.path);

      // 1단계: 정상적으로 init()하여 최신(9행) 템플릿으로 시딩되게 한다.
      final data1 = DataService();
      await data1.init();

      // rtp_2_5_gasflow 템플릿을 찾아 세션을 하나 생성한다.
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

      final gasItem = session.items.firstWhere(
        (i) => i.templateId == 'rtp_2_5_gasflow',
      );
      expect(
        gasItem.tableRows.length,
        9,
        reason: '정상 시딩된 상태에서는 9행이어야 한다',
      );

      // 값을 입력해서 보존 여부를 확인할 것 (0번 행에 값 입력)
      gasItem.tableRows[0].cells[0].numberValue = 49.9;
      gasItem.tableRows[0].cells[0].numberRawText = '49.9';
      await data1.updateSession(session);

      // 2단계: seedVersion을 과거(8)로 되돌리고, tableRows를 과거 버그처럼
      // 7행(N2 30SLM 2번째, N2 50SLM 마지막 누락)으로 강제 축소한 뒤 저장한다.
      final metaBox = await Hive.openBox('meta');
      await metaBox.put('seedVersion', 8);

      final sessionsBox = await Hive.openBox('inspection_sessions');
      final rawSession = Map<dynamic, dynamic>.from(
        sessionsBox.get(session.id) as Map,
      );
      final rawItems = (rawSession['items'] as List)
          .map((e) => Map<dynamic, dynamic>.from(e as Map))
          .toList();
      final rawGasItem = rawItems.firstWhere(
        (i) => i['templateId'] == 'rtp_2_5_gasflow',
      );
      final rawRows = (rawGasItem['tableRows'] as List)
          .map((e) => Map<dynamic, dynamic>.from(e as Map))
          .toList();
      expect(rawRows.length, 9);
      // "N2 (30SLM)" 2번째(index 5)와 "N2 (50SLM)" 마지막(index 8) 행을 제거
      // -> 과거 버그와 동일한 7행 상태 재현
      final buggyRows = [...rawRows];
      buggyRows.removeAt(8); // N2 (50SLM) 마지막
      buggyRows.removeAt(5); // N2 (30SLM) 2번째
      expect(buggyRows.length, 7);
      rawGasItem['tableRows'] = buggyRows;
      rawSession['items'] = rawItems;
      await sessionsBox.put(session.id, rawSession);
      await metaBox.close();
      await sessionsBox.close();

      // 박스들을 모두 닫아서 새 DataService 인스턴스가 다시 열 수 있게 한다.
      await Hive.close();

      // 3단계: 앱을 재기동한 것처럼 새 DataService로 다시 init()한다.
      final data2 = DataService();
      await data2.init();

      final restoredSession = data2.sessions.firstWhere(
        (s) => s.id == session.id,
      );
      final restoredGasItem = restoredSession.items.firstWhere(
        (i) => i.templateId == 'rtp_2_5_gasflow',
      );

      expect(
        restoredGasItem.tableRows.length,
        9,
        reason: '재기동 후 9행으로 자동 복원되어야 한다 (중복 제거 금지)',
      );
      final labels = restoredGasItem.tableRows.map((r) => r.label).toList();
      expect(labels, [
        'N2 (50SLM) N/O',
        'N2 (50SLM)',
        'N2 (30SLM)',
        'O2 (50SLM)',
        'O2 (3SLM)',
        'N2 (30SLM)',
        'H2 (30SLM)',
        'H2 (1SLM)',
        'N2 (50SLM)',
      ]);
      // 동일 라벨("N2 (30SLM)", "N2 (50SLM)")이 여러 번 나와도 모두 유지되어야 함
      expect(labels.where((l) => l == 'N2 (30SLM)').length, 2);
      expect(labels.where((l) => l == 'N2 (50SLM)').length, 2);

      // 기존에 입력해두었던 값(0번 행)은 보존되어야 한다
      expect(restoredGasItem.tableRows[0].cells[0].numberValue, 49.9);
    },
  );
}
