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
    '과거 버전(커밋 127dc9b 이전)에 makerPnSn=false 단순 text 행으로 저장된 '
    'L/L N2 (50SLM), TM N2 (30SLM) 행이 재기동 시 makerPnSn=true 3필드 '
    '구조로 마이그레이션되고, 뭉쳐진 "Maker / P·N / S·N" 문자열이 3개 '
    '필드로 올바르게 분리된다',
    () async {
      final dir = await Directory.systemTemp.createTemp('hive_mfcsn_mig_test_');
      PathProviderPlatform.instance = _FakePathProvider(dir.path);

      // 1단계: 정상적으로 init()하여 최신 템플릿으로 시딩 + 세션 생성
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
      final llRow = mfcItem.tableRows.firstWhere(
        (r) => r.label == 'L/L N2 (50SLM)',
      );
      final tmRow = mfcItem.tableRows.firstWhere(
        (r) => r.label == 'TM N2 (30SLM)',
      );
      // 최신 템플릿에서는 이미 makerPnSn=true여야 정상.
      expect(llRow.makerPnSn, true);
      expect(tmRow.makerPnSn, true);
      await data1.updateSession(session);

      // 2단계: 과거 버그 상태를 강제로 재현 — makerPnSn=false로 되돌리고,
      // Maker/P·N/S·N 값을 하나의 textValue 문자열로 뭉쳐서 저장한다.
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

      void buggify(String label, String combined) {
        final row = rawRows.firstWhere((r) => r['label'] == label);
        row['makerPnSn'] = false;
        final cells = (row['cells'] as List)
            .map((e) => Map<dynamic, dynamic>.from(e as Map))
            .toList();
        cells[0]['textValue'] = combined;
        cells[0]['makerValue'] = '';
        cells[0]['pnValue'] = '';
        cells[0]['snValue'] = '';
        row['cells'] = cells;
      }

      buggify('L/L N2 (50SLM)', 'MKS / GE50A-CN2AV / MFC2024001');
      buggify('TM N2 (30SLM)', 'MKS / GE50A-CN2AV / MFC2024002');

      rawMfcItem['tableRows'] = rawRows;
      rawSession['items'] = rawItems;
      await sessionsBox.put(session.id, rawSession);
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
      final restoredLl = restoredMfcItem.tableRows.firstWhere(
        (r) => r.label == 'L/L N2 (50SLM)',
      );
      final restoredTm = restoredMfcItem.tableRows.firstWhere(
        (r) => r.label == 'TM N2 (30SLM)',
      );

      expect(restoredLl.makerPnSn, true, reason: 'L/L 행이 makerPnSn 구조로 마이그레이션되어야 한다');
      expect(restoredLl.cells[0].makerValue, 'MKS');
      expect(restoredLl.cells[0].pnValue, 'GE50A-CN2AV');
      expect(restoredLl.cells[0].snValue, 'MFC2024001');
      expect(restoredLl.cells[0].textValue, '');

      expect(restoredTm.makerPnSn, true, reason: 'TM 행이 makerPnSn 구조로 마이그레이션되어야 한다');
      expect(restoredTm.cells[0].makerValue, 'MKS');
      expect(restoredTm.cells[0].pnValue, 'GE50A-CN2AV');
      expect(restoredTm.cells[0].snValue, 'MFC2024002');
      expect(restoredTm.cells[0].textValue, '');

      // CH#A 등 채널 행들은 원래부터 정상이었으므로 영향 없어야 함
      final chA = restoredMfcItem.tableRows.firstWhere(
        (r) => r.label == 'CH#A N2 (50SLM) N/O',
      );
      expect(chA.makerPnSn, true);
    },
  );
}
