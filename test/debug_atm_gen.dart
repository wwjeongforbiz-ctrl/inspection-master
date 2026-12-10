import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_app/data/seed_data.dart';
import 'package:flutter_app/models/inspection_item_template.dart';

String stripNum(String t) =>
    t.replaceFirst(RegExp(r'^[0-9]+(\.[0-9]+)*\s*'), '').trim();

void main() {
  test('generate atm common pool specs', () {
    final mp = SeedData.mpTemplateSet();
    final mpSkh = SeedData.mpSkhTemplateSet();
    final mpn = SeedData.mpnTemplateSet();
    final lpo = SeedData.lpoTemplateSet();
    final lpoSkh = SeedData.lpoSkhTemplateSet();

    final sets = {
      'mp': mp,
      'mpSkh': mpSkh,
      'mpn': mpn,
      'lpo': lpo,
      'lpoSkh': lpoSkh,
    };

    final byTitle = <String, Map<String, InspectionItemTemplate>>{
      for (final e in sets.entries)
        e.key: {for (final it in e.value.items) stripNum(it.title): it},
    };

    final allTitleSets = byTitle.values.map((m) => m.keys.toSet()).toList();
    var common = allTitleSets[0];
    for (final s in allTitleSets.skip(1)) {
      common = common.intersection(s);
    }

    // Keep insertion order based on 'mp' set's order field
    final orderedTitles = common.toList()
      ..sort((a, b) => byTitle['mp']![a]!.order.compareTo(byTitle['mp']![b]!.order));

    final results = <Map<String, String>>[];
    for (final t in orderedTitles) {
      final items = sets.map((k, v) => MapEntry(k, byTitle[k]![t]!));
      final base = items['mp']!;
      bool allEqual = true;
      for (final e in items.entries) {
        if (e.key == 'mp') continue;
        if (!base.contentEqualsIgnoringPmCount(e.value)) {
          allEqual = false;
          break;
        }
      }
      if (allEqual) {
        results.add({
          'title': t,
          'mpId': items['mp']!.id,
          'mpSkhId': items['mpSkh']!.id,
          'mpnId': items['mpn']!.id,
          'lpoId': items['lpo']!.id,
          'lpoSkhId': items['lpoSkh']!.id,
        });
      }
    }

    print('=== TOTAL common candidates: ${results.length} ===');
    var idx = 1;
    for (final r in results) {
      final slug = r['title']!
          .toLowerCase()
          .replaceAll(RegExp(r'[^a-z0-9가-힣]+'), '_')
          .replaceAll(RegExp(r'_+'), '_')
          .replaceAll(RegExp(r'^_|_\$'), '');
      print('    {');
      print("      'id': 'common_atm_${idx.toString().padLeft(2,'0')}_$slug',");
      print("      // title: ${r['title']}");
      print("      'mpId': '${r['mpId']}',");
      print("      'mpSkhId': '${r['mpSkhId']}',");
      print("      'mpnId': '${r['mpnId']}',");
      print("      'lpoId': '${r['lpoId']}',");
      print("      'lpoSkhId': '${r['lpoSkhId']}',");
      print('    },');
      idx++;
    }
  });
}
