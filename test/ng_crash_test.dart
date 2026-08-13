import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

import 'package:flutter_app/services/data_service.dart';
import 'package:flutter_app/screens/item_detail_screen.dart';

class _FakePathProvider extends PathProviderPlatform {
  @override
  Future<String?> getApplicationDocumentsPath() async {
    final dir = await Directory.systemTemp.createTemp('hive_test_');
    return dir.path;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  PathProviderPlatform.instance = _FakePathProvider();

  testWidgets('Tapping NG on Lamp item (okNg dataTable) does not crash', (
    tester,
  ) async {
    final data = DataService();
    await data.init();

    final customer = data.customerById('cust_cxmt')!;
    final group = data.groupById('grp_lprr')!;
    final unit = data.units.firstWhere((u) => u.groupId == group.id);
    final templateSet = data.templateSetFor(group.id, customer.id)!;

    final session = data.createSession(
      customer: customer,
      group: group,
      unit: unit,
      templateSet: templateSet,
      inspectorName: 'tester',
    );

    final lampIndex = session.items.indexWhere(
      (i) => i.templateId == 'rtp_1_10_lamp',
    );
    expect(lampIndex, greaterThanOrEqualTo(0));

    print('STEP1: pumping widget');
    await tester.pumpWidget(
      ChangeNotifierProvider<DataService>.value(
        value: data,
        child: MaterialApp(
          home: ItemDetailScreen(sessionId: session.id, itemIndex: lampIndex),
        ),
      ),
    );
    print('STEP2: pump(500ms)');
    await tester.pump(const Duration(milliseconds: 500));
    print('STEP3: pumped ok');

    // Find the OK/NG toggle cell widget and tap it twice (none->ok->ng)
    final cellFinder = find.text('-'); // initial label of _okNgCell
    print('STEP4: cellFinder count=${cellFinder.evaluate().length}');
    expect(cellFinder, findsWidgets);

    print('STEP5: tapping cell (none->ok)');
    await tester.tap(cellFinder.first);
    await tester.pump(const Duration(milliseconds: 300));
    print('STEP6: tapped, now tap again (ok->ng)');
    await tester.tap(find.text('OK').first);
    await tester.pump(const Duration(milliseconds: 300));
    print('STEP7: tapped ng, checking for NG panel');

    // Now should show NG panel
    expect(find.textContaining('NG 사유'), findsWidgets);
    print('STEP8: NG panel found, no crash');

    // Verify no exception occurred
    expect(tester.takeException(), isNull);
  }, timeout: const Timeout(Duration(seconds: 30)));

  testWidgets('Tapping NG on Pressure item (number dataTable, out of spec) does not crash', (
    tester,
  ) async {
    final data = DataService();
    await data.init();

    final customer = data.customerById('cust_cxmt')!;
    final group = data.groupById('grp_lprr')!;
    final unit = data.units.firstWhere((u) => u.groupId == group.id);
    final templateSet = data.templateSetFor(group.id, customer.id)!;

    final session = data.createSession(
      customer: customer,
      group: group,
      unit: unit,
      templateSet: templateSet,
      inspectorName: 'tester',
    );

    final pressureIndex = session.items.indexWhere(
      (i) => i.templateId == 'rtp_2_1_pressure',
    );
    expect(pressureIndex, greaterThanOrEqualTo(0));

    print('P-STEP1: pumping widget');
    await tester.pumpWidget(
      ChangeNotifierProvider<DataService>.value(
        value: data,
        child: MaterialApp(
          home: ItemDetailScreen(
            sessionId: session.id,
            itemIndex: pressureIndex,
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));
    print('P-STEP2: pumped');

    // Tap first number cell (Foreline Pressure, max 9.00e-3)
    final numberCellFinder = find.text('-');
    print('P-STEP3: numberCellFinder count=${numberCellFinder.evaluate().length}');
    expect(numberCellFinder, findsWidgets);
    await tester.tap(numberCellFinder.first);
    await tester.pump(const Duration(milliseconds: 300));
    print('P-STEP4: dialog should be open now');

    // Enter a value that is out of spec to trigger NG (hasNg=true) path
    final textFieldFinder = find.byType(TextField);
    print('P-STEP5: textFieldFinder count=${textFieldFinder.evaluate().length}');
    expect(textFieldFinder, findsWidgets);
    await tester.enterText(textFieldFinder.first, '999');
    await tester.pump(const Duration(milliseconds: 300));
    print('P-STEP6: entered text, tapping confirm');
    await tester.tap(find.text('확인'));
    await tester.pump(const Duration(milliseconds: 300));
    print('P-STEP7: confirmed, checking exceptions');

    expect(tester.takeException(), isNull);
    print('P-STEP8: no exception, done');
  }, timeout: const Timeout(Duration(seconds: 30)));
}
