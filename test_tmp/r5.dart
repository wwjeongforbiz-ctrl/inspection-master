import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_app/data/seed_data.dart';
import 'package:flutter_app/models/inspection_result.dart';
import 'package:flutter_app/models/inspection_item_template.dart';
import 'package:flutter_app/services/docx_builder.dart';
import 'package:flutter_app/services/document_export_service.dart';
import 'package:flutter_app/services/reference_image_loader.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('render check', () async {
    final tplSet = SeedData.rtpTemplateSet();
    final items = tplSet.items
        .map((t) => InspectionItemResult(
              templateId: t.id,
              title: t.title,
              shortTitle: t.shortTitle,
              typeStr: itemTypeToStr(t.type),
              description: t.description,
              ngReasonOptions: t.ngReasons.isEmpty
                  ? const ['외관 손상 / 파손', '이물질 / 오염', '구성품 누락', '기타']
                  : t.ngReasons,
              photoSlots: t.photoSlotLabels.map((l) => PhotoSlotResult(label: l)).toList(),
              checklistRows: t.checklistRows
                  .map((r) => ChecklistRowResult(name: r.name, location: r.location))
                  .toList(),
              measurementTabs: t.measurementTabs
                  .map((m) => MeasurementTabResult(
                        tabName: m.tabName,
                        values: List<double?>.generate(m.pointCount, (i) => (m.specMin ?? 0) + (i % 3) * 0.01),
                        specMin: m.specMin,
                        specMax: m.specMax,
                        unit: m.unit,
                        specLabel: m.specLabel,
                        referenceImageUrl: m.referenceImageUrl,
                      ))
                  .toList(),
              tableColumns: t.tableColumns,
              specColumnHeader: t.specColumnHeader,
              hideSpecColumn: t.hideSpecColumn,
              checkPointColumnHeader: t.checkPointColumnHeader,
              tableRows: t.tableRows
                  .map((r) => TableRowResult(
                        label: r.label,
                        specText: r.specText,
                        cellKindStr: cellKindToStr(r.cellKind),
                        specMin: r.specMin,
                        specMax: r.specMax,
                        unit: r.unit,
                        merged: r.merged,
                        makerPnSn: r.makerPnSn,
                        makerLabel: r.makerLabel,
                        modelLabel: r.modelLabel,
                        groupKey: r.groupKey,
                        pmIndex: r.pmIndex,
                        cellSpecMin: r.cellSpecMin,
                        cellSpecMax: r.cellSpecMax,
                        photoSlotLabels: r.photoSlotLabels,
                        referenceImageUrls: r.referenceImageUrls,
                        graphInput: r.graphInput,
                        cells: List.generate(
                          r.merged ? 1 : t.tableColumns.length,
                          (ci) => TableCellResult(
                            judge: JudgeResult.ok,
                            textValue: '',
                            numberValue: null,
                          ),
                        ),
                        photoSlots: r.photoSlotLabels.map((l) => PhotoSlotResult(label: l)).toList(),
                      ))
                  .toList(),
            ))
        .toList();

    final session = InspectionSession(
      id: 'test_session',
      customerId: 'c1',
      customerName: 'CXMT',
      siteId: 's1',
      siteName: 'Fab1',
      groupId: 'g1',
      groupName: 'LPRR',
      equipUnitId: 'u1',
      equipSerial: 'SKRT2112013',
      templateSetId: tplSet.id,
      inspectorName: '정상우',
      startedAt: DateTime.now(),
      items: items,
      partLabel: '검사 항목 (PART 1)',
    );

    final refUrls = <String>{};
    for (final it in items) {
      for (final m in it.measurementTabs) {
        if (m.referenceImageUrl != null) refUrls.add(m.referenceImageUrl!);
      }
      for (final r in it.tableRows) {
        refUrls.addAll(r.referenceImageUrls);
      }
    }
    final referenceImages = await ReferenceImageLoader.loadAll(refUrls);

    final docxBytes = await DocxBuilder.build(session, equipModel: 'KORONA RTP-12LPRR', referenceImages: referenceImages);
    File('/home/user/r5.docx').writeAsBytesSync(docxBytes);

    final pdfBytes = await DocumentExportService.buildPdfBytes(session, equipModel: 'KORONA RTP-12LPRR');
    File('/home/user/r5.pdf').writeAsBytesSync(pdfBytes);
  });
}
