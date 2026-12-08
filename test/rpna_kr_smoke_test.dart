import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_app/data/seed_data.dart';

void main() {
  test('rpnaKrTemplateSet basic checks', () {
    final set = SeedData.rpnaKrTemplateSet();
    expect(set.id, 'tpl_rpna_kr');
    expect(set.groupId, 'grp_rpna_kr');
    expect(set.customerId, null);
    expect(set.items.length, 51);
    final orders = set.items.map((e) => e.order).toList()..sort();
    expect(orders, List.generate(51, (i) => i + 1));

    final ids = set.items.map((e) => e.id).toSet();
    // EFEM/TM 관련 항목 없어야 함
    expect(ids.any((id) => id.contains('efem')), false);
    expect(ids.any((id) => id.contains('tm_robot')), false);
    // RPNA 전용 신규 항목 존재해야 함
    expect(ids.contains('rpna_kr_2_14_pyro_sn_ip'), true);
    expect(ids.contains('rpna_kr_2_24_baratron_gauge'), true);
    expect(ids.contains('rpna_kr_2_25_wafer_slip'), true);
    expect(ids.contains('rpna_kr_2_26_production_config'), true);

    final sw = set.items.firstWhere((e) => e.id == 'rpna_kr_3_1_sw');
    expect(sw.tableRows.length, 12);
    expect(sw.tableColumns, ['PM1', 'PM2', 'PM3']);

    final hotCycle = set.items.firstWhere(
      (e) => e.id == 'rpna_kr_4_1_hot_cycle',
    );
    expect(hotCycle.tableColumns, ['PM1', 'PM2']);

    final particleTest = set.items.firstWhere(
      (e) => e.id == 'rpna_kr_4_5_particle_test',
    );
    expect(particleTest.tableRows.length, 9);
  });
}
