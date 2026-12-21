import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('measure teaching labels', (tester) async {
    final labels = [
      'PM1(Position3) A arm',
      'PM1(Position3) B arm',
      'PM2(Position4) A arm',
      'PM3(Position5) A arm',
      'LLA A arm',
    ];
    for (final label in labels) {
      final tp = TextPainter(
        text: TextSpan(
          text: label,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
        textDirection: ui.TextDirection.ltr,
        maxLines: 1,
      )..layout();
      // ignore: avoid_print
      print('LABEL_WIDTH: $label => ${tp.width}');
    }
  });
}
