import 'dart:io';

import 'package:flutter/services.dart';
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

  test('DataService.init() 경로로 MP 템플릿이 정상 시딩/조회된다', () async {
    final dir = await Directory.systemTemp.createTemp('hive_mp_smoke_');
    PathProviderPlatform.instance = _FakePathProvider(dir.path);

    final data = DataService();
    await data.init();

    final group = data.groups.firstWhere((g) => g.id == 'grp_mp');
    expect(group.id, 'grp_mp');

    // SEC 고객사 기준 MP 템플릿 조회
    final secTemplate = data.templateSetFor('grp_mp', 'SEC');
    expect(secTemplate, isNotNull);
    expect(secTemplate!.items, isNotEmpty);
    // ignore: avoid_print
    print('[DataService] grp_mp/SEC 템플릿 항목 수: ${secTemplate.items.length}');
    // ignore: avoid_print
    print(
      '[DataService] revisionHistory 수: ${secTemplate.revisionHistory.length}',
    );

    await dir.delete(recursive: true);
  });
}
