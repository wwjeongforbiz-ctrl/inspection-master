import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_app/data/seed_data.dart';

void main() {
  test('rpnaKrTemplateSet basic checks', () {
    final set = SeedData.rpnaKrTemplateSet();
    expect(set.id, 'tpl_rpna_kr');
    // groupId는 실제 EquipGroup.id('grp_rpna')와 일치해야 화면에
    // 노출된다(v46 버그 수정: 과거 'grp_rpna_kr'는 고아 데이터였음).
    expect(set.groupId, 'grp_rpna');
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

    // RPNA는 PM1/PM2(2모듈)로만 출하되므로 Particle Test에 PM3 행이
    // 없어야 한다(PM1×3 + PM2×3 = 6행).
    final particleTest = set.items.firstWhere(
      (e) => e.id == 'rpna_kr_4_5_particle_test',
    );
    expect(particleTest.tableRows.length, 6);
    expect(particleTest.tableRows.any((r) => r.label.contains('PM3')), false);

    // 2.22 Maglev Cover / 2.25 Wafer Slip / 2.26 양산 Config도 PM3가
    // 존재하지 않아야 한다(원본 Summary 집계표 기준 PM3=N/A).
    final maglevCover = set.items.firstWhere(
      (e) => e.id == 'rpna_kr_2_22_maglev_cover',
    );
    expect(maglevCover.tableColumns, ['PM1', 'PM2']);

    final waferSlip = set.items.firstWhere(
      (e) => e.id == 'rpna_kr_2_25_wafer_slip',
    );
    expect(waferSlip.tableColumns, ['PM1', 'PM2']);

    final productionConfig = set.items.firstWhere(
      (e) => e.id == 'rpna_kr_2_26_production_config',
    );
    expect(productionConfig.tableColumns, ['PM1', 'PM2']);
  });
}
