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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('DataService.init() 경로로 RPNA 국내/해외 템플릿이 실제 화면 조회 흐름과 '
      '동일하게(groupId+customerId) 정상 시딩/조회된다 (v46 고아 데이터 버그 '
      '수정 검증)', () async {
    final dir = await Directory.systemTemp.createTemp('hive_rpna_smoke_');
    PathProviderPlatform.instance = _FakePathProvider(dir.path);

    final data = DataService();
    await data.init();

    // 1) groupId가 실제 EquipGroup으로 등록되어 있어야 한다(화면 노출의
    // 전제조건). v44~v45에서는 'grp_rpna_kr'로 등록되어 이 조건이
    // 실패했었다.
    final group = data.groups.firstWhere((g) => g.id == 'grp_rpna');
    expect(group.id, 'grp_rpna');
    expect(group.name, 'RPNA');

    // 2) SEC(국내, customerId: null 공통양식) 조회 - home_screen.dart 등
    // 실제 화면이 쓰는 templateSetFor(groupId, customerId)와 동일한
    // 방식으로 조회한다(customerId는 'cust_sec'와 같은 실제 id).
    final secTemplate = data.templateSetFor('grp_rpna', 'cust_sec');
    expect(secTemplate, isNotNull);
    expect(secTemplate!.id, 'tpl_rpna_kr');
    expect(secTemplate.items, isNotEmpty);
    // ignore: avoid_print
    print(
      '[DataService] grp_rpna/cust_sec(국내) 템플릿 항목 수: '
      '${secTemplate.items.length}',
    );

    // 3) SKH(해외) 조회 - customerId 오버라이드로 rpna_os가 나와야 한다.
    final skhTemplate = data.templateSetFor('grp_rpna', 'cust_skh');
    expect(skhTemplate, isNotNull);
    expect(skhTemplate!.id, 'tpl_rpna_os');
    expect(skhTemplate.items, isNotEmpty);
    expect(skhTemplate.items.length, secTemplate.items.length);
    // ignore: avoid_print
    print(
      '[DataService] grp_rpna/cust_skh(해외) 템플릿 항목 수: '
      '${skhTemplate.items.length}',
    );

    // 4) CXMT 등 RPNA에 전용 오버라이드가 없는 고객사로 조회해도 폴백으로
    // 공통(국내) 양식이 나오는지 확인(templateSetFor의 폴백 로직 검증).
    final fallback = data.templateSetFor('grp_rpna', 'cust_cxmt');
    expect(fallback, isNotNull);
    expect(fallback!.id, 'tpl_rpna_kr');

    await dir.delete(recursive: true);
  });
}
