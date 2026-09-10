import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_app/widgets/measurement_diagram.dart';

void main() {
  testWidgets('clampring diagram golden', (tester) async {
    tester.view.physicalSize = const Size(500, 500);
    tester.view.devicePixelRatio = 1.0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: MeasurementPointDiagram(
              pointCount: 12,
              values: List<double?>.filled(12, null),
              specMin: 14.95,
              specMax: 15.00,
              centerLabel: 'PM1',
              referenceLabels: const [
                MeasurementReferenceLabel(text: 'Exhaust', angleDeg: 0),
                MeasurementReferenceLabel(text: 'Gate', angleDeg: 180),
              ],
              rotationOffset: 0.5,
              polygonVertexAngles: const [
                -22.5, 22.5, 67.5, 112.5, 157.5, 202.5, 247.5, 292.5,
              ],
              onTapPoint: (i) {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MeasurementPointDiagram),
      matchesGoldenFile('clampring_diagram.png'),
    );
  });
}
