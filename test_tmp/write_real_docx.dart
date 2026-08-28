import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_app/services/docx_builder.dart';
import 'package:flutter_app/data/seed_data.dart';
import 'package:flutter_app/data/demo_seed.dart';
import 'package:flutter_app/models/inspection_result.dart';
import 'package:flutter_app/models/inspection_item_template.dart';

const tinyPngB64 =
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=';

InspectionSession buildSession(InspectionTemplateSet templateSet) {
  final items = templateSet.items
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
                    (_) => TableCellResult(),
                  ),
                  photoSlots: r.photoSlotLabels
                      .map((l) => PhotoSlotResult(label: l))
                      .toList(),
                ),
              )
              .toList(),
        ),
      )
      .toList();

  return InspectionSession(
    id: 'sess_test',
    customerId: 'cust_1',
    customerName: 'CXMT Customer',
    groupId: templateSet.groupId,
    groupName: templateSet.name,
    equipUnitId: 'unit_1',
    equipSerial: 'SKRT2112013',
    templateSetId: templateSet.id,
    inspectorName: '홍길동',
    startedAt: DateTime.now(),
    items: items,
  );
}

void main() {
  test('write real full docx for visual inspection', () {
    final templateSet = SeedData.rtpTemplateSet();
    final session = buildSession(templateSet);
    DemoSeed.fillFullDemo(session);

    // Mix: some photos present, most missing (realistic scenario)
    var counter = 0;
    for (final item in session.items) {
      for (final p in item.photoSlots) {
        p.base64Data = (counter % 4 == 0) ? tinyPngB64 : null;
        counter++;
      }
      for (final r in item.tableRows) {
        for (final p in r.photoSlots) {
          p.base64Data = (counter % 4 == 0) ? tinyPngB64 : null;
          counter++;
        }
      }
    }

    // 측정포인트 다이어그램 참고 이미지(Heater Block/Clamp Ring 등)도 실제로
    // 채워서 이미지+표 통합 블록 레이아웃을 확인할 수 있도록 한다.
    final referenceImages = <String, List<int>>{};
    for (final item in session.items) {
      for (final tab in item.measurementTabs) {
        final url = tab.referenceImageUrl;
        if (url != null) {
          referenceImages[url] = base64Decode(tinyPngB64);
        }
      }
    }

    final bytes = DocxBuilder.build(
      session,
      equipModel: 'RTP-12LPRR',
      referenceImages: referenceImages.map(
        (k, v) => MapEntry(k, Uint8List.fromList(v)),
      ),
    );
    File('/home/user/preview.docx').writeAsBytesSync(bytes);
    print('Wrote /home/user/preview.docx, size=${bytes.length}');
  });
}
