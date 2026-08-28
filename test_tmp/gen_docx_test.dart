import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_app/data/seed_data.dart';
import 'package:flutter_app/models/inspection_result.dart';
import 'package:flutter_app/models/inspection_item_template.dart';
import 'package:flutter_app/services/docx_builder.dart';

void main() {
  test('generate docx for inspection', () async {
    final tplSet = SeedData.rtpTemplateSet();
    final items = tplSet.items
        .map(
          (t) => InspectionItemResult(
            templateId: t.id,
            title: t.title,
            shortTitle: t.shortTitle,
            typeStr: itemTypeToStr(t.type),
            description: t.description,
            ngReasonOptions: t.ngReasons.isEmpty
                ? const ['외관 손상 / 파손', '이물질 / 오염', '구성품 누락', '기타']
                : t.ngReasons,
            photoSlots: t.photoSlotLabels
                .map((l) => PhotoSlotResult(label: l))
                .toList(),
            checklistRows: t.checklistRows
                .map((r) => ChecklistRowResult(name: r.name, location: r.location))
                .toList(),
            measurementTabs: t.measurementTabs
                .map(
                  (m) => MeasurementTabResult(
                    tabName: m.tabName,
                    values: List<double?>.filled(m.pointCount, null),
                    specMin: m.specMin,
                    specMax: m.specMax,
                    unit: m.unit,
                    specLabel: m.specLabel,
                    referenceImageUrl: m.referenceImageUrl,
                  ),
                )
                .toList(),
            tableColumns: t.tableColumns,
            specColumnHeader: t.specColumnHeader,
            hideSpecColumn: t.hideSpecColumn,
            checkPointColumnHeader: t.checkPointColumnHeader,
            tableRows: t.tableRows
                .map(
                  (r) => TableRowResult(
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
                      (_) => TableCellResult(
                        judge: JudgeResult.ok,
                        textValue: r.cellKind == CellKind.text ? '테스트값' : '',
                        numberValue: r.cellKind == CellKind.number ? ((r.specMin ?? 0) + (r.specMax ?? 1)) / 2 : null,
                      ),
                    ),
                    photoSlots: r.photoSlotLabels.map((l) => PhotoSlotResult(label: l)).toList(),
                  ),
                )
                .toList(),
          ),
        )
        .toList();

    final session = InspectionSession(
      id: 'test',
      customerId: 'cust_cxmt',
      customerName: 'CXMT',
      siteId: '',
      siteName: 'CXMT Site',
      groupId: 'grp_lprr',
      groupName: 'LPRR',
      equipUnitId: '',
      equipSerial: 'SKRT2112013',
      templateSetId: tplSet.id,
      inspectorName: '정상우',
      startedAt: DateTime.now(),
      completedAt: DateTime.now(),
      items: items,
      partLabel: '검사 항목',
    );
    final bytes = await DocxBuilder.build(session, equipModel: 'KORONA RTP-12LPRR');
    File('/home/user/test_output.docx').writeAsBytesSync(bytes);
    // ignore: avoid_print
    print('WROTE ${bytes.length} bytes');
  });
}
