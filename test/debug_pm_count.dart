import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_app/data/seed_data.dart';

void main() {
  test('check pm counts', () {
    final mp = SeedData.mpTemplateSet();
    final mpn = SeedData.mpnTemplateSet();
    final lpo = SeedData.lpoTemplateSet();
    for (final id in ['mp_2_19_maglev']) {
      final it = mp.items.firstWhere((i) => i.id == id);
      print('mp $id cols=${it.tableColumns}');
    }
    for (final id in ['mpn_2_18_maglev']) {
      final it = mpn.items.firstWhere((i) => i.id == id);
      print('mpn $id cols=${it.tableColumns}');
    }
    for (final id in ['lpo_2_16_maglev']) {
      final it = lpo.items.firstWhere((i) => i.id == id);
      print('lpo $id cols=${it.tableColumns}');
    }
  });
}
