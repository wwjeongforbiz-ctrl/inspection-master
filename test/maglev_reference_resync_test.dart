import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:flutter_app/services/data_service.dart';
import 'package:flutter_app/models/inspection_result.dart';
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
    '2.11 K-Maglev Check: v29 요청으로 Stator Align/SCB Check 참고사진 행이 '
    '삭제된 이후, 그 이전(11행 + photoSlots)에 생성된 기존 세션도 재기동 시 '
    '9행으로 정리되고 예전 "미촬영" 촬영 슬롯은 제거된다',
    () async {
      final dir = await Directory.systemTemp.createTemp('hive_maglev_test_');
      PathProviderPlatform.instance = _FakePathProvider(dir.path);

      // 1단계: 정상적으로 init()하여 최신 템플릿으로 시딩되게 한다.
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

      final maglevItem = session.items.firstWhere(
        (i) => i.templateId == 'rtp_2_11_maglev',
      );
      // v29 요청 반영: Stator Align/SCB Check 참고사진 2행은 삭제되어
      // 기본 9행만 남는다.
      expect(maglevItem.tableRows.length, 9, reason: '최신 시딩 상태는 9행이어야 한다');
      expect(maglevItem.photoSlots, isEmpty, reason: '최신 시딩 상태는 항목 레벨 촬영 슬롯이 없어야 한다');

      // 값을 입력해서 보존 여부를 확인 (0번 행: Stator Alignment 상태)
      maglevItem.tableRows[0].cells[0].judge = JudgeResult.ok;
      await data1.updateSession(session);

      // 2단계: 전환 이전 버전에서 생성됐던 것처럼 강제로 되돌린다.
      // - tableRows를 9행(참고사진 행 2개 제거)으로 축소
      // - photoSlots를 예전 촬영 슬롯(['Stator Align', 'SCB Check'], 미촬영)으로 설정
      final sessionsBox = await Hive.openBox('inspection_sessions');
      final rawSession = Map<dynamic, dynamic>.from(
        sessionsBox.get(session.id) as Map,
      );
      final rawItems = (rawSession['items'] as List)
          .map((e) => Map<dynamic, dynamic>.from(e as Map))
          .toList();
      final rawMaglevItem = rawItems.firstWhere(
        (i) => i['templateId'] == 'rtp_2_11_maglev',
      );
      final rawRows = (rawMaglevItem['tableRows'] as List)
          .map((e) => Map<dynamic, dynamic>.from(e as Map))
          .toList();
      expect(rawRows.length, 9);
      // v29 이전(aa08a15) 상태처럼 참고사진 2행을 다시 추가해 "전환 이전
      // 세션"을 재현한다.
      final buggyRows = [
        ...rawRows,
        {
          'label': 'Stator Align',
          'specText': '사진 참조',
          'merged': true,
          'referenceImageUrls': ['assets/reference/maglev_stator_align.jpg'],
          'cells': [
            {},
          ],
        },
        {
          'label': 'SCB Check',
          'specText': '사진 참조',
          'merged': true,
          'referenceImageUrls': ['assets/reference/maglev_scb_check.jpg'],
          'cells': [
            {},
          ],
        },
      ];
      expect(buggyRows.length, 11);
      rawMaglevItem['tableRows'] = buggyRows;
      // 과거 방식의 항목 레벨 촬영 슬롯(미촬영) 강제 주입
      rawMaglevItem['photoSlots'] = [
        {'label': 'Stator Align', 'base64Data': null},
        {'label': 'SCB Check', 'base64Data': null},
      ];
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
      final restoredMaglevItem = restoredSession.items.firstWhere(
        (i) => i.templateId == 'rtp_2_11_maglev',
      );

      // v29 요청대로 Stator Align/SCB Check 참고사진 행은
      // _removeMaglevStatorScbRows()가 제거해 9행으로 정리되어야 한다.
      expect(
        restoredMaglevItem.tableRows.length,
        9,
        reason: '재기동 후 Stator Align/SCB Check 행이 제거되어 9행이 되어야 한다',
      );
      final labels = restoredMaglevItem.tableRows.map((r) => r.label).toList();
      expect(labels.contains('Stator Align'), isFalse);
      expect(labels.contains('SCB Check'), isFalse);

      // 예전 "미촬영" 항목 레벨 촬영 슬롯은 제거되어야 한다
      expect(
        restoredMaglevItem.photoSlots,
        isEmpty,
        reason: '더 이상 사용하지 않는 항목 레벨 촬영 슬롯("미촬영")은 제거되어야 한다',
      );

      // 기존에 입력해두었던 값(0번 행)은 보존되어야 한다
      expect(restoredMaglevItem.tableRows[0].cells[0].judge, JudgeResult.ok);
    },
  );
}
