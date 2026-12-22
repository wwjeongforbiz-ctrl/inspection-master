import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:flutter_app/services/data_service.dart';

class _FakePathProviderPlatform extends PathProviderPlatform
    with MockPlatformInterfaceMixin {
  @override
  Future<String?> getApplicationDocumentsPath() async => '.dart_tool/test_hive_hc';
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  PathProviderPlatform.instance = _FakePathProviderPlatform();

  test('old session without T3B Position gets resynced with new row', () async {
    final ds = DataService();
    await ds.init();

    // Simulate an old session created BEFORE T3B Position was added:
    // find an rtp_4_1_hot_cycle-based unit/session, or construct one.
    final item = ds.sessions
        .expand((s) => s.items)
        .where((i) => i.templateId == 'rtp_4_1_hot_cycle')
        .toList();
    print('found items: ${item.length}');

    final tpl = ds.templateSets
        .expand((s) => s.items)
        .firstWhere((t) => t.id == 'rtp_4_1_hot_cycle');
    print('template rows: ${tpl.tableRows.map((r) => r.label).toList()}');
  });
}
