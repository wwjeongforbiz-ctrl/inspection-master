import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_app/data/seed_data.dart';

double measure(String s) {
  final tp = TextPainter(
    text: TextSpan(
      text: s,
      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
    ),
    textDirection: ui.TextDirection.ltr,
    maxLines: 1,
  )..layout();
  return tp.width;
}

void main() {
  testWidgets('check width overflow', (tester) async {
    final sets = [
      SeedData.lrTemplateSet(),
      SeedData.lprrTemplateSet(),
      SeedData.rpnaKrTemplateSet(),
      SeedData.rpnaOsTemplateSet(),
      SeedData.rtpTemplateSet(),
      SeedData.mpTemplateSet(),
      SeedData.mpSkhTemplateSet(),
      SeedData.mpnTemplateSet(),
      SeedData.lpoTemplateSet(),
      SeedData.lpoSkhTemplateSet(),
    ];
    for (final set in sets) {
      for (final item in set.items) {
        if (item.tableRows.isEmpty) continue;
        final base = 130.0 * item.labelColumnScale;
        double maxW = 0;
        for (final r in item.tableRows) {
          if (r.label.isEmpty) continue;
          final w = measure(r.label);
          if (w > maxW) maxW = w;
        }
        final needed = maxW + 12;
        final cap = base * 2.2;
        if (needed > cap) {
          // ignore: avoid_print
          print('OVERFLOW: ${item.id} needed=$needed cap=$cap base=$base');
        }
      }
    }
  });
}
