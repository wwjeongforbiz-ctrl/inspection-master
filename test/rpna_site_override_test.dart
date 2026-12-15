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

  test(
    '[버그 수정] RPNA는 SKH 고객사 전체가 아니라 SKH의 Wuxi 사이트(C2/C2F)'
    '에서만 해외판이 적용되고, SKH의 다른 사이트(M14/M16/R4/M15X)는'
    '국내판을 그대로 써야 한다',
    () async {
      final dir = await Directory.systemTemp.createTemp(
        'hive_rpna_site_override_',
      );
      PathProviderPlatform.instance = _FakePathProvider(dir.path);

      final data = DataService();
      await data.init();

      // SKH의 Wuxi 사이트(C2, C2F) -> 해외판(tpl_rpna_os)
      final c2 = data.sites.firstWhere((s) => s.id == 'site_skh_c2');
      final wuxiC2 = data.templateSetFor(
        'grp_rpna',
        'cust_skh',
        siteId: c2.id,
      );
      expect(wuxiC2, isNotNull);
      expect(wuxiC2!.id, 'tpl_rpna_os');

      final c2f = data.sites.firstWhere((s) => s.id == 'site_skh_c2f');
      final wuxiC2f = data.templateSetFor(
        'grp_rpna',
        'cust_skh',
        siteId: c2f.id,
      );
      expect(wuxiC2f, isNotNull);
      expect(wuxiC2f!.id, 'tpl_rpna_os');

      // SKH의 다른 사이트(M14/M16/R4/M15X) -> 국내판(tpl_rpna_kr)으로 폴백
      for (final siteCode in ['m14', 'm16', 'r4', 'm15x']) {
        final site = data.sites.firstWhere(
          (s) => s.id == 'site_skh_$siteCode',
        );
        final tpl = data.templateSetFor(
          'grp_rpna',
          'cust_skh',
          siteId: site.id,
        );
        expect(
          tpl,
          isNotNull,
          reason: 'SKH/$siteCode 사이트에 RPNA 양식이 있어야 함',
        );
        expect(
          tpl!.id,
          'tpl_rpna_kr',
          reason: 'SKH/$siteCode 사이트는 국내판이어야 함(해외판 아님)',
        );
      }

      // siteId를 넘기지 않으면(기존 호출부와의 하위호환) 기존처럼 SKH
      // 고객사 전용 양식(해외판)이 그대로 나온다(group_list_screen.dart 등
      // 사이트 개념이 없는 관리자 화면용 동작 보존).
      final noSite = data.templateSetFor('grp_rpna', 'cust_skh');
      expect(noSite, isNotNull);
      expect(noSite!.id, 'tpl_rpna_os');

      await dir.delete(recursive: true);
    },
  );
}
