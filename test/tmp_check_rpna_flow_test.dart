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
  test('check rpna selection flow', () async {
    final dir = await Directory.systemTemp.createTemp('hive_rpna_flow_');
    PathProviderPlatform.instance = _FakePathProvider(dir.path);
    final data = DataService();
    await data.init();

    // 홈 화면 흐름: customer -> site(sitesForCustomer) -> group(groupsForSite) -> templateSetFor(group.id, customer.id)
    final secSites = data.sitesForCustomer('cust_sec');
    print('SEC sites: ${secSites.map((s) => s.name).toList()}');
    final p2d = secSites.firstWhere((s) => s.code == 'P2D');
    final secGroups = data.groupsForSite(p2d.id);
    print('SEC/P2D groups: ${secGroups.map((g) => g.code).toList()}');
    final rpnaGroup = secGroups.firstWhere((g) => g.code == 'RPNA');
    final secTemplate = data.templateSetFor(rpnaGroup.id, 'cust_sec');
    print('SEC RPNA template id: ${secTemplate?.id} name: ${secTemplate?.name}');

    final skhSites = data.sitesForCustomer('cust_skh');
    print('SKH sites: ${skhSites.map((s) => s.name).toList()}');
    final m14 = skhSites.firstWhere((s) => s.code == 'M14');
    final skhGroups = data.groupsForSite(m14.id);
    print('SKH/M14 groups: ${skhGroups.map((g) => g.code).toList()}');
    final rpnaGroup2 = skhGroups.firstWhere((g) => g.code == 'RPNA');
    final skhTemplate = data.templateSetFor(rpnaGroup2.id, 'cust_skh');
    print('SKH RPNA template id: ${skhTemplate?.id} name: ${skhTemplate?.name}');

    // LR2/LR3 설비군에 실제 양식이 있는지 확인
    for (final code in ['LR', 'LR2', 'LR3', 'RPA2', 'RTH2', 'RTP600']) {
      final g = data.groups.where((g) => g.code == code).toList();
      if (g.isEmpty) { print('$code: 설비군 자체가 없음'); continue; }
      final t = data.templateSetForGroup(g.first.id);
      print('$code (groupId=${g.first.id}): templateSet=${t?.id ?? "없음!!"}');
    }

    await dir.delete(recursive: true);
  });
}
