import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_app/data/seed_data.dart';
import 'package:flutter_app/models/inspection_item_template.dart';

String stripNum(String t) =>
    t.replaceFirst(RegExp(r'^[0-9]+(\.[0-9]+)*\s*'), '').trim();

void main() {
  test('dump ATM sets', () {
    final mp = SeedData.mpTemplateSet();
    final mpSkh = SeedData.mpSkhTemplateSet();
    final mpn = SeedData.mpnTemplateSet();
    final lpo = SeedData.lpoTemplateSet();
    final lpoSkh = SeedData.lpoSkhTemplateSet();

    final sets = {
      'MP': mp,
      'MP_SKH': mpSkh,
      'MPn': mpn,
      'LPO': lpo,
      'LPO_SKH': lpoSkh,
    };

    final byTitle = <String, Map<String, InspectionItemTemplate>>{
      for (final e in sets.entries)
        e.key: {for (final it in e.value.items) stripNum(it.title): it},
    };

    // Find titles present in ALL 5 sets
    final allTitleSets = byTitle.values.map((m) => m.keys.toSet()).toList();
    var common = allTitleSets[0];
    for (final s in allTitleSets.skip(1)) {
      common = common.intersection(s);
    }
    print('=== Titles present in ALL 5 ATM sets (${common.length}) ===');
    for (final t in common) {
      print('  - $t');
    }

    // For each common title, check strict equality & PM-count-only equality
    print('\n=== Strict equality check (ignoring id/order) ===');
    for (final t in common) {
      final items = sets.keys.map((k) => byTitle[k]![t]!).toList();
      final base = items[0];
      bool allStrictEqual = true;
      bool allPmIgnoreEqual = true;
      for (final it in items.skip(1)) {
        if (!base.contentEqualsIgnoringPmCount(it)) {
          allPmIgnoreEqual = false;
        }
        // strict: compare tableColumns & tableRows length too
        if (base.tableColumns.length != it.tableColumns.length ||
            base.tableRows.length != it.tableRows.length) {
          allStrictEqual = false;
        }
      }
      print('  "$t": pmIgnoreEqual=$allPmIgnoreEqual strictColsRowsEqual=$allStrictEqual');
    }
  });
}
