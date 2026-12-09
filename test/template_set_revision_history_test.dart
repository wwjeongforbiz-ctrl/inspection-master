import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_app/services/data_service.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

class _FakePathProvider extends PathProviderPlatform {
  final String path;
  _FakePathProvider(this.path);

  @override
  Future<String?> getApplicationDocumentsPath() async => path;
}

/// [버그 수정 검증] group_list_screen.dart/template_edit_screen.dart의 항목
/// 추가/수정/삭제 경로가 InspectionTemplateSet을 copyWith 없이 생성자로
/// 재구성해 saveTemplateSet()을 호출하던 시절에는 revisionHistory가 매번
/// 통째로 사라지고 새 변경 내용도 전혀 기록되지 않았다. 이제
/// saveTemplateSetWithRevision()이 (1) 기존 revisionHistory를 보존하면서
/// (2) 변경 내용을 담은 새 RevisionEntry 한 줄을 자동으로 추가하는지
/// 검증한다.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'saveTemplateSetWithRevision은 기존 개정 이력을 보존한 채 새 이력을 '
    '추가하고, Rev 번호는 그 양식 자신의 이력 개수를 기준으로 독립 부여된다',
    () async {
      final dir = await Directory.systemTemp.createTemp(
        'hive_revision_history_',
      );
      PathProviderPlatform.instance = _FakePathProvider(dir.path);

      final data = DataService();
      await data.init();

      final before = data.templateSetFor('grp_lr', null)!;
      final beforeHistoryLen = before.revisionHistory.length;

      // 1) 항목 추가 시나리오: saveTemplateSetWithRevision으로 저장.
      final afterAdd = await data.saveTemplateSetWithRevision(
        before.copyWith(items: [...before.items]),
        content: '테스트: 항목 추가',
        author: '테스터',
      );

      expect(
        afterAdd.revisionHistory.length,
        beforeHistoryLen + 1,
        reason: '기존 이력은 보존된 채 1건만 추가되어야 한다',
      );
      expect(afterAdd.revisionHistory.last.content, '테스트: 항목 추가');
      expect(afterAdd.revisionHistory.last.author, '테스터');
      expect(
        afterAdd.revisionHistory.last.revNo,
        'Rev. E${beforeHistoryLen.toString().padLeft(2, '0')}',
      );
      // 기존 이력 내용이 사라지지 않았는지 확인(앞부분 그대로 유지).
      for (var i = 0; i < beforeHistoryLen; i++) {
        expect(
          afterAdd.revisionHistory[i].toJson(),
          before.revisionHistory[i].toJson(),
        );
      }

      // 2) 저장소에서 다시 읽어도(실제 DataService 상태) 동일하게 반영되어
      //    있는지 확인 — 화면이 반환값으로 로컬 상태를 갱신하는 것과
      //    별개로, Hive에도 정상적으로 영속화되었는지 검증.
      final reloaded = data.templateSetById(before.id)!;
      expect(reloaded.revisionHistory.length, beforeHistoryLen + 1);
      expect(reloaded.revisionHistory.last.content, '테스트: 항목 추가');

      // 3) 연속 저장 시 Rev 번호가 계속 독립적으로 1씩 증가하는지 확인.
      final afterSecond = await data.saveTemplateSetWithRevision(
        reloaded,
        content: '테스트: 항목 수정',
        author: '테스터2',
      );
      expect(afterSecond.revisionHistory.length, beforeHistoryLen + 2);
      expect(
        afterSecond.revisionHistory.last.revNo,
        'Rev. E${(beforeHistoryLen + 1).toString().padLeft(2, '0')}',
      );

      await dir.delete(recursive: true);
    },
  );
}
