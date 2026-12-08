import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_app/data/seed_data.dart';

void main() {
  test('lprrTemplateSet basic checks', () {
    final set = SeedData.lprrTemplateSet();
    expect(set.id, 'tpl_lprr');
    expect(set.groupId, 'grp_lprr');
    expect(set.customerId, null);
    expect(set.items.length, 68);

    final orders = set.items.map((e) => e.order).toList()..sort();
    expect(orders, List.generate(68, (i) => i + 1));

    // CXMT 전용 3항목이 제외되었는지 확인
    final ids = set.items.map((e) => e.id).toSet();
    expect(ids.contains('lprr_2_6a_gas_rear_time'), false);
    expect(ids.contains('lprr_2_6b_mfc_flow_match'), false);
    expect(ids.contains('lprr_2_25a_t3bi_param'), false);

    // 1.11 5D 사진 포함 확인
    expect(ids.contains('lprr_1_11_photo5d'), true);

    // S/W(2) 11/12번 포함 확인 (CXMT 버그 수정과 공통 반영 확인)
    final swItem = set.items.firstWhere((e) => e.id == 'lprr_3_2_sw_process');
    expect(swItem.tableRows.length, 12);

    // Particle Test / Process Profile / Particle Mgmt 포함 확인
    expect(ids.contains('lprr_4_4_process_profile'), true);
    expect(ids.contains('lprr_4_5_particle_management'), true);
    expect(ids.contains('lprr_4_6_particle_test'), true);

    // CXMT와 비교: rtpTemplateSet은 71개(3항목 더 많음)
    final rtp = SeedData.rtpTemplateSet();
    expect(rtp.items.length, 71);
  });
}
