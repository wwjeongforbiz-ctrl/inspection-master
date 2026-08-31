import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_app/data/seed_data.dart';
import 'package:flutter_app/models/inspection_result.dart';
import 'package:flutter_app/models/inspection_item_template.dart';
import 'package:flutter_app/services/document_export_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('verify', () async {
    final tpl = SeedData.rtpTemplateSet();
    final items = tpl.items.map((t) => InspectionItemResult(
      templateId: t.id, title: t.title, shortTitle: t.shortTitle,
      typeStr: itemTypeToStr(t.type), description: t.description,
      ngReasonOptions: t.ngReasons,
      photoSlots: t.photoSlotLabels.map((l) => PhotoSlotResult(label: l)).toList(),
      checklistRows: t.checklistRows.map((r) => ChecklistRowResult(name: r.name, location: r.location)).toList(),
      measurementTabs: t.measurementTabs.map((m) => MeasurementTabResult(
        tabName: m.tabName,
        values: List<double?>.generate(m.pointCount, (i) => 14.970 + i*0.001),
        specMin: m.specMin, specMax: m.specMax, unit: m.unit,
        specLabel: m.specLabel, referenceImageUrl: m.referenceImageUrl,
      )).toList(),
      tableColumns: t.tableColumns, specColumnHeader: t.specColumnHeader,
      hideSpecColumn: t.hideSpecColumn, checkPointColumnHeader: t.checkPointColumnHeader,
      tableRows: t.tableRows.map((r) => TableRowResult(
        label: r.label, specText: r.specText, cellKindStr: cellKindToStr(r.cellKind),
        specMin: r.specMin, specMax: r.specMax, unit: r.unit, merged: r.merged,
        makerPnSn: r.makerPnSn, makerLabel: r.makerLabel, modelLabel: r.modelLabel,
        groupKey: r.groupKey, pmIndex: r.pmIndex, cellSpecMin: r.cellSpecMin,
        cellSpecMax: r.cellSpecMax, photoSlotLabels: r.photoSlotLabels,
        referenceImageUrls: r.referenceImageUrls, graphInput: r.graphInput,
        cells: List.generate(r.merged ? 1 : t.tableColumns.length, (_) => TableCellResult()),
        photoSlots: r.photoSlotLabels.map((l) => PhotoSlotResult(label: l)).toList(),
      )).toList(),
    )).toList();

    final session = InspectionSession(
      id: 'test_session', customerId: 'c1', customerName: 'CXMT', siteId: 's1', siteName: 'Site A',
      groupId: 'g1', groupName: 'RTP-12LPRR', equipUnitId: 'u1', equipSerial: 'SN-001',
      templateSetId: tpl.id, inspectorName: '홍길동', startedAt: DateTime.now(),
      items: items, partLabel: '검사 항목 (PART 1)',
    );

    final pdfBytes = await DocumentExportService.buildPdfBytes(session, equipModel: 'KORONA RTP-12LPRR');
    await File('/home/user/r5v.pdf').writeAsBytes(pdfBytes);
    final docxBytes = await DocumentExportService.buildDocxBytes(session, equipModel: 'KORONA RTP-12LPRR');
    await File('/home/user/r5v.docx').writeAsBytes(docxBytes);
  });
}
