import 'dart:io';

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
    '[버그 수정] 4.4 Edge Ring RTO Seasoning: Check Point 라벨에 Spec 값이 섞여 '
    '있던 구버전(예: "CH#A >20매", specText="20")으로 이미 시딩/세션이 생성된 '
    '기존 브라우저도, seedVersion을 올리고 앱을 재기동하면 템플릿과 기존 세션의 '
    '라벨/Spec이 모두 최신 구조(label="CH#A", specText=">20매")로 복원되어야 한다',
    () async {
      final dir = await Directory.systemTemp.createTemp(
        'hive_edgering_label_bug_',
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
      final edgeRingItem = session.items.firstWhere(
        (i) => i.templateId == 'rtp_4_4_edge_ring_seasoning',
      );
      expect(edgeRingItem.tableRows.length, 6);
      expect(edgeRingItem.tableRows[0].label, 'CH#A');
      expect(edgeRingItem.tableRows[0].specText, '>20매');
      edgeRingItem.tableRows[0].cells[0].judge = JudgeResult.ok;
      await data1.updateSession(session);

      // 2단계: "이미 seedVersion=12(구버전 라벨 구조)로 시딩되어 있던 기존
      // 사용자 브라우저"를 재현한다. _templatesBox 안의
      // rtp_4_4_edge_ring_seasoning 템플릿의 라벨/Spec을 구버전 값으로
      // 되돌리고, meta의 seedVersion도 12로 되돌린다. 세션도 동일하게
      // 구버전 라벨/Spec으로 되돌린다.
      final templatesBox = await Hive.openBox('template_sets');
      final metaBox = await Hive.openBox('meta');
      final sessionsBox = await Hive.openBox('inspection_sessions');

      const buggyLabelsAndSpecs = [
        ['CH#A >20매', '20'],
        ['CH#B >20매', '20'],
        ['CH#C >20매', '20'],
        ['CH#A Type(K or W)', 'W'],
        ['CH#B Type(K or W)', 'W'],
        ['CH#C Type(K or W)', 'W'],
      ];

      String? rtpSetKey;
      Map<dynamic, dynamic>? rtpSetJson;
      for (final key in templatesBox.keys) {
        final raw = Map<dynamic, dynamic>.from(templatesBox.get(key) as Map);
        final items = (raw['items'] as List)
            .map((e) => Map<dynamic, dynamic>.from(e as Map))
            .toList();
        if (items.any(
          (it) => it['id'] == 'rtp_4_4_edge_ring_seasoning',
        )) {
          rtpSetKey = key as String;
          rtpSetJson = raw;
          break;
        }
      }
      expect(
        rtpSetKey,
        isNotNull,
        reason: 'rtp_4_4_edge_ring_seasoning 템플릿을 찾지 못함',
      );

      final items = (rtpSetJson!['items'] as List)
          .map((e) => Map<dynamic, dynamic>.from(e as Map))
          .toList();
      final idx = items.indexWhere(
        (it) => it['id'] == 'rtp_4_4_edge_ring_seasoning',
      );
      final buggyItem = Map<dynamic, dynamic>.from(items[idx]);
      final rows = (buggyItem['tableRows'] as List)
          .map((e) => Map<dynamic, dynamic>.from(e as Map))
          .toList();
      expect(rows.length, 6);
      for (var i = 0; i < rows.length; i++) {
        rows[i]['label'] = buggyLabelsAndSpecs[i][0];
        rows[i]['specText'] = buggyLabelsAndSpecs[i][1];
      }
      buggyItem['tableRows'] = rows;
      items[idx] = buggyItem;
      rtpSetJson['items'] = items;
      await templatesBox.put(rtpSetKey, rtpSetJson);

      // meta의 seedVersion을 "이미 v12로 시딩된 기존 브라우저" 상태로 되돌림
      await metaBox.put('seedVersion', 12);

      // 세션도 구버전 라벨/Spec으로 되돌림
      final rawSession = Map<dynamic, dynamic>.from(
        sessionsBox.get(session.id) as Map,
      );
      final rawItems = (rawSession['items'] as List)
          .map((e) => Map<dynamic, dynamic>.from(e as Map))
          .toList();
      final rawEdgeRingItem = rawItems.firstWhere(
        (i) => i['templateId'] == 'rtp_4_4_edge_ring_seasoning',
      );
      final rawRows = (rawEdgeRingItem['tableRows'] as List)
          .map((e) => Map<dynamic, dynamic>.from(e as Map))
          .toList();
      for (var i = 0; i < rawRows.length; i++) {
        rawRows[i]['label'] = buggyLabelsAndSpecs[i][0];
        rawRows[i]['specText'] = buggyLabelsAndSpecs[i][1];
      }
      rawEdgeRingItem['tableRows'] = rawRows;
      rawSession['items'] = rawItems;
      await sessionsBox.put(session.id, rawSession);

      await templatesBox.close();
      await metaBox.close();
      await sessionsBox.close();
      await Hive.close();

      // 3단계: 앱을 재기동한 것처럼(=이 버그를 겪던 실제 사용자 브라우저처럼)
      // 새 DataService로 다시 init()한다. seedVersion이 12(저장된 값) !=
      // 13(코드상 최신값)이므로 _templatesBox가 강제로 재시딩되어야 하고,
      // _resyncEdgeRingSeasoningLabels()가 기존 세션의 라벨/Spec도
      // 위치 기준으로 최신화해야 한다.
      final data2 = DataService();
      await data2.init();

      final restoredTemplateSet = data2.templateSetFor(group.id, customer.id)!;
      final restoredTemplate = restoredTemplateSet.items.firstWhere(
        (t) => t.id == 'rtp_4_4_edge_ring_seasoning',
      );
      expect(restoredTemplate.tableRows.length, 6);
      expect(
        restoredTemplate.tableRows[0].label,
        'CH#A',
        reason: '_templatesBox가 재시딩되어 템플릿 자체의 라벨이 분리되어야 한다',
      );
      expect(restoredTemplate.tableRows[0].specText, '>20매');
      expect(restoredTemplate.tableRows[3].label, 'CH#A');
      expect(restoredTemplate.tableRows[3].specText, 'Type (K or W)');

      // 기존 세션도 라벨/Spec이 최신 구조로 복원되었는지 확인 (입력했던
      // 결과값(judge)은 그대로 보존되어야 한다)
      final restoredSession = data2.sessions.firstWhere(
        (s) => s.id == session.id,
      );
      final restoredEdgeRingItem = restoredSession.items.firstWhere(
        (i) => i.templateId == 'rtp_4_4_edge_ring_seasoning',
      );
      expect(restoredEdgeRingItem.tableRows.length, 6);
      expect(restoredEdgeRingItem.tableRows[0].label, 'CH#A');
      expect(restoredEdgeRingItem.tableRows[0].specText, '>20매');
      expect(restoredEdgeRingItem.tableRows[3].label, 'CH#A');
      expect(restoredEdgeRingItem.tableRows[3].specText, 'Type (K or W)');
      expect(
        restoredEdgeRingItem.tableRows[0].cells[0].judge,
        JudgeResult.ok,
        reason: '라벨/Spec만 갱신되고 입력했던 결과값은 보존되어야 한다',
      );

      // 새로 생성하는 세션도 이제 올바른 라벨/Spec 구조여야 한다
      final newSession = data2.createSession(
        customer: customer,
        group: group,
        unit: unit,
        templateSet: restoredTemplateSet,
        inspectorName: '테스트 검사자2',
      );
      final newEdgeRingItem = newSession.items.firstWhere(
        (i) => i.templateId == 'rtp_4_4_edge_ring_seasoning',
      );
      expect(newEdgeRingItem.tableRows[0].label, 'CH#A');
      expect(newEdgeRingItem.tableRows[0].specText, '>20매');
    },
  );
}
