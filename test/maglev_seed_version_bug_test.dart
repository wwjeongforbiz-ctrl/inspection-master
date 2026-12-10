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
    '[진짜 근본 원인] seedVersion을 올리지 않고 seed_data.dart만 수정하면, '
    '이미 구버전 seedVersion으로 시딩되어 있던 기기/브라우저는 _templatesBox '
    '(템플릿 저장소) 자체가 재시딩되지 않아 K-Maglev 참고사진 행이 영원히 '
    '복원되지 않는다 — seedVersion을 올려야만 해결된다',
    () async {
      final dir = await Directory.systemTemp.createTemp(
        'hive_maglev_seedver_bug_',
      );
      PathProviderPlatform.instance = _FakePathProvider(dir.path);

      // 1단계: 정상적으로 init()하여 최신(올바른) 템플릿/세션을 만든다.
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
      // v29 요청으로 Stator Align/SCB Check 참고사진 행이 삭제되어
      // 현재 최신 사양은 9행이다.
      expect(maglevItem.tableRows.length, 9);
      maglevItem.tableRows[0].cells[0].judge = JudgeResult.ok;
      await data1.updateSession(session);

      // 2단계: "이미 seedVersion=10으로 시딩되어 있던 기존 사용자 브라우저"를
      // 재현한다. 즉, _templatesBox 안의 rtp_2_11_maglev 템플릿 자체를
      // (aa08a15 이전의) 구버전 구조로 강제로 되돌리고, meta의 seedVersion도
      // 10으로 되돌린다. 세션도 그 구버전 템플릿에 맞춰 9행 + photoSlots로
      // 되돌린다(이전 회귀 테스트와 동일).
      final templatesBox = await Hive.openBox('template_sets');
      final metaBox = await Hive.openBox('meta');
      final sessionsBox = await Hive.openBox('inspection_sessions');

      // rtp 템플릿셋을 찾아서 그 안의 rtp_2_11_maglev 항목을 구버전으로 되돌림
      String? rtpSetKey;
      Map<dynamic, dynamic>? rtpSetJson;
      for (final key in templatesBox.keys) {
        final raw = Map<dynamic, dynamic>.from(templatesBox.get(key) as Map);
        final items = (raw['items'] as List)
            .map((e) => Map<dynamic, dynamic>.from(e as Map))
            .toList();
        if (items.any((it) => it['id'] == 'rtp_2_11_maglev')) {
          rtpSetKey = key as String;
          rtpSetJson = raw;
          break;
        }
      }
      expect(rtpSetKey, isNotNull, reason: 'rtp_2_11_maglev 템플릿을 찾지 못함');

      final items = (rtpSetJson!['items'] as List)
          .map((e) => Map<dynamic, dynamic>.from(e as Map))
          .toList();
      final idx = items.indexWhere((it) => it['id'] == 'rtp_2_11_maglev');
      final buggyItem = Map<dynamic, dynamic>.from(items[idx]);
      final correctRows = (buggyItem['tableRows'] as List)
          .map((e) => Map<dynamic, dynamic>.from(e as Map))
          .toList();
      expect(correctRows.length, 9);
      // aa08a15 당시(v10) 상태처럼 참고사진 행 2개(Stator Align, SCB
      // Check)을 다시 추가해 11행으로 재현한다.
      buggyItem['tableRows'] = [
        ...correctRows,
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
      // 항목 레벨 photoSlotLabels를 예전 방식으로 복원(구버전 템플릿 재현)
      buggyItem['photoSlotLabels'] = ['Stator Align', 'SCB Check'];
      items[idx] = buggyItem;
      rtpSetJson['items'] = items;
      await templatesBox.put(rtpSetKey, rtpSetJson);

      // meta의 seedVersion을 "이미 v10으로 시딩된 기존 브라우저" 상태로 되돌림
      await metaBox.put('seedVersion', 10);

      // 세션도 구버전 템플릿에 맞춰 9행 + 미촬영 photoSlots로 되돌림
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
      rawMaglevItem['tableRows'] = rawRows;
      rawMaglevItem['photoSlots'] = [
        {'label': 'Stator Align', 'base64Data': null},
        {'label': 'SCB Check', 'base64Data': null},
      ];
      rawSession['items'] = rawItems;
      await sessionsBox.put(session.id, rawSession);

      await templatesBox.close();
      await metaBox.close();
      await sessionsBox.close();
      await Hive.close();

      // 3단계: 앱을 재기동한 것처럼(=이 버그를 겪던 실제 사용자 브라우저처럼)
      // 새 DataService로 다시 init()한다. seedVersion이 10(저장된 값) !=
      // 11(코드상 최신값)이므로 _templatesBox가 강제로 재시딩되어야 한다.
      final data2 = DataService();
      await data2.init();

      // 템플릿 자체가 올바른 최신 구조(11행, photoSlotLabels 빈 배열)로
      // 복원되었는지 확인 (이것이 바로 실제 버그의 핵심이었음: 세션이 아니라
      // 템플릿 저장소가 재시딩되지 않았던 것)
      final restoredTemplateSet = data2.templateSetFor(group.id, customer.id)!;
      final restoredTemplate = restoredTemplateSet.items.firstWhere(
        (t) => t.id == 'rtp_2_11_maglev',
      );
      // v29 요청 반영: 최신 템플릿은 Stator Align/SCB Check 행이 없는
      // 9행이어야 한다(_templatesBox 재시딩이 정상 작동했는지 확인).
      expect(
        restoredTemplate.tableRows.length,
        9,
        reason: '_templatesBox가 재시딩되어 템플릿 자체가 9행이어야 한다',
      );
      expect(
        restoredTemplate.photoSlotLabels,
        isEmpty,
        reason: '템플릿의 항목 레벨 photoSlotLabels도 빈 배열로 복원되어야 한다',
      );

      // 기존 세션도 정상적으로 복원되었는지 확인
      final restoredSession = data2.sessions.firstWhere(
        (s) => s.id == session.id,
      );
      final restoredMaglevItem = restoredSession.items.firstWhere(
        (i) => i.templateId == 'rtp_2_11_maglev',
      );
      expect(restoredMaglevItem.tableRows.length, 9);
      final restoredLabels = restoredMaglevItem.tableRows
          .map((r) => r.label)
          .toList();
      expect(restoredLabels.contains('Stator Align'), isFalse);
      expect(restoredLabels.contains('SCB Check'), isFalse);
      expect(restoredMaglevItem.photoSlots, isEmpty);
      expect(restoredMaglevItem.tableRows[0].cells[0].judge, JudgeResult.ok);

      // 새로 생성하는 세션도 이제 올바른 구조(11행, photoSlots 없음)여야 한다
      final newSession = data2.createSession(
        customer: customer,
        group: group,
        unit: unit,
        templateSet: restoredTemplateSet,
        inspectorName: '테스트 검사자2',
      );
      final newMaglevItem = newSession.items.firstWhere(
        (i) => i.templateId == 'rtp_2_11_maglev',
      );
      expect(newMaglevItem.tableRows.length, 9);
      expect(newMaglevItem.photoSlots, isEmpty);
    },
  );
}
