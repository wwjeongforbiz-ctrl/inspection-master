import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_app/data/seed_data.dart';

void main() {
  test('inspect wire connection labels', () {
    final tplSet = SeedData.rtpTemplateSet();
    final wireItem = tplSet.items.firstWhere((e) => e.id == 'rtp_5_wire_connection_check');
    for (final r in wireItem.tableRows.take(15)) {
      // ignore: avoid_print
      print('LABEL: ${r.label}');
    }
  });
}
