import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_app/services/data_service.dart';
import 'package:flutter_app/services/document_export_service.dart';
import 'package:flutter_app/data/demo_seed.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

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

  test('Generate current PDF/DOCX for review', () async {
    final data = DataService();
    await data.init();

    final customer = data.customerById('cust_cxmt');
    final group = data.groupById('grp_lprr');
    final unit = data.unitById('eq_4');
    final site = unit != null && unit.siteId.isNotEmpty
        ? data.siteById(unit.siteId)
        : null;
    final templateSet = (group != null && customer != null)
        ? data.templateSetFor(group.id, customer.id)
        : null;

    expect(customer, isNotNull);
    expect(group, isNotNull);
    expect(unit, isNotNull);
    expect(templateSet, isNotNull);

    final session = data.createSession(
      customer: customer!,
      site: site,
      group: group!,
      unit: unit!,
      templateSet: templateSet!,
      inspectorName: '데모 검사자',
    );

    await DemoSeed.fillFullDemo(session);
    session.completedAt = DateTime.now();
    // 요청 #3: Acceptance of the Test 페이지 검증을 위한 샘플 서명값
    session.engineerManufacture = '정상우';
    session.engineerElectric = '배민영';
    session.engineerSw = '이혜린';
    session.engineerProcess = '정상우';
    session.manufactureConfirmer = '오양택';
    session.fsConfirmer = '장대기';
    await data.updateSession(session);

    print('Session items: ${session.items.length}');
    for (final item in session.items) {
      print('  - ${item.templateId}: ${item.title}');
    }

    final pdfBytes = await DocumentExportService.buildPdfBytes(session);
    File('/tmp/current_pdf_output.pdf').writeAsBytesSync(pdfBytes);
    print('PDF size: ${pdfBytes.length}');

    final docxBytes = await DocumentExportService.buildDocxBytes(session);
    File('/tmp/current_docx_output.docx').writeAsBytesSync(docxBytes);
    print('DOCX size: ${docxBytes.length}');
  });
}
