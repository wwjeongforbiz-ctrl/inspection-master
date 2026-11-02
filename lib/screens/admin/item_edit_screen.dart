import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../models/inspection_item_template.dart';
import '../../theme/app_theme.dart';
import '../../widgets/reference_image_thumb.dart';

class ItemEditScreen extends StatefulWidget {
  final InspectionItemTemplate item;
  final bool isNew;
  final bool readOnly;
  const ItemEditScreen({
    super.key,
    required this.item,
    required this.isNew,
    this.readOnly = false,
  });

  @override
  State<ItemEditScreen> createState() => _ItemEditScreenState();
}

class _ItemEditScreenState extends State<ItemEditScreen> {
  late TextEditingController _titleCtrl;
  late TextEditingController _shortTitleCtrl;
  late TextEditingController _descCtrl;
  late InspectionItemType _type;
  late List<String> _ngReasons;
  late List<ChecklistRowTemplate> _rows;
  late List<MeasurementTabTemplate> _tabs;
  late List<String> _photoLabels;
  late List<TableRowTemplate> _tableRows;

  @override
  void initState() {
    super.initState();
    _titleCtrl = TextEditingController(text: widget.item.title);
    _shortTitleCtrl = TextEditingController(text: widget.item.shortTitle);
    _descCtrl = TextEditingController(text: widget.item.description);
    _type = widget.item.type;
    _ngReasons = [...widget.item.ngReasons];
    _rows = [...widget.item.checklistRows];
    _tabs = [...widget.item.measurementTabs];
    _photoLabels = [...widget.item.photoSlotLabels];
    _tableRows = [...widget.item.tableRows];
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _shortTitleCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  void _save() {
    final result = InspectionItemTemplate(
      id: widget.item.id,
      order: widget.item.order,
      title: _titleCtrl.text.trim().isEmpty ? '검사 항목' : _titleCtrl.text.trim(),
      shortTitle: _shortTitleCtrl.text.trim().isEmpty
          ? _titleCtrl.text.trim()
          : _shortTitleCtrl.text.trim(),
      type: _type,
      description: _descCtrl.text.trim(),
      ngReasons: _ngReasons,
      checklistRows: _rows,
      measurementTabs: _tabs,
      photoSlotLabels: _photoLabels,
      referenceImageUrls: widget.item.referenceImageUrls,
      tableColumns: widget.item.tableColumns,
      tableRows: _tableRows,
      specColumnHeader: widget.item.specColumnHeader,
      hideSpecColumn: widget.item.hideSpecColumn,
      checkPointColumnHeader: widget.item.checkPointColumnHeader,
    );
    Navigator.of(context).pop(result);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.readOnly ? '항목 보기 (읽기 전용)' : (widget.isNew ? '항목 추가' : '항목 편집'),
        ),
        actions: widget.readOnly
            ? null
            : [
                TextButton(
                  onPressed: _save,
                  child: const Text(
                    '저장',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
      ),
      body: SafeArea(
        child: AbsorbPointer(
          absorbing: widget.readOnly,
          child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _label('항목 제목 (예: 1.1 Slider 외관 확인 (OK / NG))'),
            TextField(controller: _titleCtrl),
            const SizedBox(height: 12),
            _label('목록 표시명 (짧은 이름)'),
            TextField(controller: _shortTitleCtrl),
            const SizedBox(height: 12),
            _label('검사 방법 설명'),
            TextField(controller: _descCtrl, maxLines: 2),
            const SizedBox(height: 16),
            _label('항목 유형'),
            DropdownButtonFormField<InspectionItemType>(
              initialValue: _type,
              items: InspectionItemType.values
                  .map(
                    (t) =>
                        DropdownMenuItem(value: t, child: Text(_typeLabel(t))),
                  )
                  .toList(),
              onChanged: (v) => setState(() => _type = v!),
            ),
            const SizedBox(height: 20),
            _buildTypeSpecificEditor(),
            const SizedBox(height: 20),
            _label('사진 항목 (라벨, 쉼표로 구분)'),
            TextField(
              controller: TextEditingController(text: _photoLabels.join(', ')),
              decoration: const InputDecoration(
                hintText: '예: EFEM Front, EFEM Side',
              ),
              onChanged: (v) => _photoLabels = v
                  .split(',')
                  .map((e) => e.trim())
                  .where((e) => e.isNotEmpty)
                  .toList(),
            ),
          ],
          ),
        ),
      ),
    );
  }

  Widget _buildTypeSpecificEditor() {
    switch (_type) {
      case InspectionItemType.simpleOkNg:
        return _ngReasonEditor();
      case InspectionItemType.checklistTable:
        return _checklistRowEditor();
      case InspectionItemType.measurement:
        return _measurementEditor();
      case InspectionItemType.photoLog:
        return const SizedBox.shrink();
      case InspectionItemType.dataTable:
        return _dataTableEditorNote();
    }
  }

  Widget _dataTableEditorNote() {
    final rowsWithRef = _tableRows
        .asMap()
        .entries
        .where((e) => e.value.referenceImageUrls.isNotEmpty)
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.selectedBg,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: AppColors.cardBorder),
          ),
          child: const Text(
            'PM1/PM2/PM3 등 다중 컬럼 테이블 항목입니다.\n'
            '아래에서 행(Check Point)을 추가/삭제하고 Spec 문구·셀 타입'
            '(OK/NG, 숫자, 텍스트, 선택)을 수정할 수 있습니다.\n'
            '(일괄적용(Maker/P·N/S·N), 컬럼별 개별 Spec 등 고급 설정은 '
            '시드 데이터 코드에서만 구성 가능합니다)',
            style: TextStyle(fontSize: 12, color: AppColors.pendingText),
          ),
        ),
        const SizedBox(height: 16),
        _label('Check Point 행 목록'),
        ..._tableRows.asMap().entries.map(
          (e) => _dataTableRowEditor(e.key, e.value),
        ),
        TextButton.icon(
          onPressed: () => setState(
            () => _tableRows.add(
              TableRowTemplate(label: '새 Check Point', cellKind: CellKind.okNg),
            ),
          ),
          icon: const Icon(Icons.add),
          label: const Text('행 추가'),
        ),
        if (rowsWithRef.isNotEmpty) ...[
          const SizedBox(height: 16),
          _label('행별 고정 참고 사진 (예: Lift Pin Type)'),
          ...rowsWithRef.map((e) => _referenceImageEditor(e.key, e.value)),
        ],
      ],
    );
  }

  // 행 하나(label/specText/cellKind, 필요 시 number의 min·max·unit,
  // choice의 옵션 목록)를 편집하는 카드. Maker/P·N/S·N 일괄적용, 컬럼별
  // 개별 Spec, 그래프 입력 등 고급 필드는 여기서 다루지 않고 기존 값을
  // 그대로 보존한다(시드 데이터 코드에서만 설정 가능).
  Widget _dataTableRowEditor(int rowIndex, TableRowTemplate row) {
    void update(TableRowTemplate Function() build) {
      setState(() => _tableRows[rowIndex] = build());
    }

    TableRowTemplate copyWith({
      String? label,
      String? specText,
      CellKind? cellKind,
      double? specMin,
      bool clearSpecMin = false,
      double? specMax,
      bool clearSpecMax = false,
      String? unit,
      List<String>? choiceOptions,
    }) => TableRowTemplate(
      label: label ?? row.label,
      specText: specText ?? row.specText,
      cellKind: cellKind ?? row.cellKind,
      specMin: clearSpecMin ? null : (specMin ?? row.specMin),
      specMax: clearSpecMax ? null : (specMax ?? row.specMax),
      unit: unit ?? row.unit,
      merged: row.merged,
      makerPnSn: row.makerPnSn,
      prefillText: row.prefillText,
      makerLabel: row.makerLabel,
      modelLabel: row.modelLabel,
      groupKey: row.groupKey,
      pmIndex: row.pmIndex,
      cellSpecMin: row.cellSpecMin,
      cellSpecMax: row.cellSpecMax,
      photoSlotLabels: row.photoSlotLabels,
      referenceImageUrls: row.referenceImageUrls,
      referenceImageLabels: row.referenceImageLabels,
      choiceOptions: choiceOptions ?? row.choiceOptions,
      imageNote: row.imageNote,
      graphInput: row.graphInput,
      fullWidthImage: row.fullWidthImage,
    );

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: TextEditingController(text: row.label),
                    decoration: const InputDecoration(
                      labelText: 'Check Point (라벨)',
                      isDense: true,
                    ),
                    onChanged: (v) => update(() => copyWith(label: v)),
                  ),
                ),
                IconButton(
                  icon: const Icon(
                    Icons.remove_circle_outline,
                    color: Colors.red,
                  ),
                  onPressed: () =>
                      setState(() => _tableRows.removeAt(rowIndex)),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: TextEditingController(text: row.specText),
                    decoration: const InputDecoration(
                      labelText: 'Spec 문구',
                      isDense: true,
                    ),
                    onChanged: (v) => update(() => copyWith(specText: v)),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: DropdownButtonFormField<CellKind>(
                    initialValue: row.cellKind,
                    decoration: const InputDecoration(
                      labelText: '셀 타입',
                      isDense: true,
                    ),
                    items: CellKind.values
                        .map(
                          (k) => DropdownMenuItem(
                            value: k,
                            child: Text(_cellKindLabel(k)),
                          ),
                        )
                        .toList(),
                    onChanged: (v) => update(() => copyWith(cellKind: v)),
                  ),
                ),
              ],
            ),
            if (row.cellKind == CellKind.number) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: TextEditingController(
                        text: row.specMin?.toString() ?? '',
                      ),
                      decoration: const InputDecoration(
                        labelText: 'Spec Min (미지정 가능)',
                        isDense: true,
                      ),
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                        signed: true,
                      ),
                      onChanged: (v) => update(
                        () => copyWith(
                          specMin: double.tryParse(v),
                          clearSpecMin: v.trim().isEmpty,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: TextEditingController(
                        text: row.specMax?.toString() ?? '',
                      ),
                      decoration: const InputDecoration(
                        labelText: 'Spec Max (미지정 가능)',
                        isDense: true,
                      ),
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                        signed: true,
                      ),
                      onChanged: (v) => update(
                        () => copyWith(
                          specMax: double.tryParse(v),
                          clearSpecMax: v.trim().isEmpty,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: TextEditingController(text: row.unit),
                      decoration: const InputDecoration(
                        labelText: '단위',
                        isDense: true,
                      ),
                      onChanged: (v) => update(() => copyWith(unit: v)),
                    ),
                  ),
                ],
              ),
            ],
            if (row.cellKind == CellKind.choice) ...[
              const SizedBox(height: 8),
              TextField(
                controller: TextEditingController(
                  text: row.choiceOptions.join(', '),
                ),
                decoration: const InputDecoration(
                  labelText: '선택 옵션 (쉼표로 구분, 예: I, Fork)',
                  isDense: true,
                ),
                onChanged: (v) => update(
                  () => copyWith(
                    choiceOptions: v
                        .split(',')
                        .map((e) => e.trim())
                        .where((e) => e.isNotEmpty)
                        .toList(),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  String _cellKindLabel(CellKind k) {
    switch (k) {
      case CellKind.okNg:
        return 'OK / NG 토글';
      case CellKind.number:
        return '숫자 입력 (Spec 판정)';
      case CellKind.text:
        return '자유 텍스트';
      case CellKind.choice:
        return '옵션 선택';
    }
  }

  Future<void> _pickReferenceImage(int rowIndex, TableRowTemplate row) async {
    final picker = ImagePicker();
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera),
              title: const Text('카메라로 촬영'),
              onTap: () => Navigator.pop(ctx, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text('갤러리에서 선택'),
              onTap: () => Navigator.pop(ctx, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null) return;
    try {
      final file = await picker.pickImage(
        source: source,
        maxWidth: 1600,
        imageQuality: 80,
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      final b64 = base64Encode(bytes);
      final dataUrl = 'data:image/jpeg;base64,$b64';
      setState(() {
        final urls = List.of(row.referenceImageUrls)..add(dataUrl);
        _tableRows[rowIndex] = _copyRowWithRefs(row, urls);
      });
    } catch (_) {
      // 촬영/선택 취소 또는 권한 거부 등은 무시
    }
  }

  Widget _referenceImageEditor(int rowIndex, TableRowTemplate row) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              row.label,
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ...row.referenceImageUrls.asMap().entries.map(
                  (img) => referenceImageThumb(
                    img.value,
                    size: 80,
                    onRemove: () => setState(() {
                      final urls = List.of(row.referenceImageUrls)
                        ..removeAt(img.key);
                      _tableRows[rowIndex] = _copyRowWithRefs(row, urls);
                    }),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                OutlinedButton.icon(
                  onPressed: () => _pickReferenceImage(rowIndex, row),
                  icon: const Icon(Icons.upload_file, size: 18),
                  label: const Text('사진 업로드'),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    decoration: const InputDecoration(
                      isDense: true,
                      hintText: '또는 이미지 URL 입력 후 Enter',
                    ),
                    onSubmitted: (v) {
                      if (v.trim().isEmpty) return;
                      setState(() {
                        final urls = List.of(row.referenceImageUrls)
                          ..add(v.trim());
                        _tableRows[rowIndex] = _copyRowWithRefs(row, urls);
                      });
                    },
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  TableRowTemplate _copyRowWithRefs(TableRowTemplate row, List<String> urls) =>
      TableRowTemplate(
        label: row.label,
        specText: row.specText,
        cellKind: row.cellKind,
        specMin: row.specMin,
        specMax: row.specMax,
        unit: row.unit,
        merged: row.merged,
        makerPnSn: row.makerPnSn,
        prefillText: row.prefillText,
        makerLabel: row.makerLabel,
        modelLabel: row.modelLabel,
        groupKey: row.groupKey,
        pmIndex: row.pmIndex,
        cellSpecMin: row.cellSpecMin,
        cellSpecMax: row.cellSpecMax,
        photoSlotLabels: row.photoSlotLabels,
        referenceImageUrls: urls,
        // 참고 사진 URL만 바뀌는 편집이므로 그 외 필드(캡션, 선택 옵션,
        // 이미지 설명, 그래프/전체폭 여부)는 원본 그대로 보존해야 한다.
        // 과거에는 이 필드들이 누락되어 "참고 사진 편집" 후 저장하면
        // choiceOptions/referenceImageLabels 등이 조용히 사라지는 문제가
        // 있었다.
        referenceImageLabels: row.referenceImageLabels,
        choiceOptions: row.choiceOptions,
        imageNote: row.imageNote,
        graphInput: row.graphInput,
        fullWidthImage: row.fullWidthImage,
      );

  Widget _ngReasonEditor() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _label('NG 사유 선택지'),
        ..._ngReasons.asMap().entries.map(
          (e) => Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: TextEditingController(text: e.value),
                    onChanged: (v) => _ngReasons[e.key] = v,
                  ),
                ),
                IconButton(
                  icon: const Icon(
                    Icons.remove_circle_outline,
                    color: Colors.red,
                  ),
                  onPressed: () => setState(() => _ngReasons.removeAt(e.key)),
                ),
              ],
            ),
          ),
        ),
        TextButton.icon(
          onPressed: () => setState(() => _ngReasons.add('새 사유')),
          icon: const Icon(Icons.add),
          label: const Text('사유 추가'),
        ),
      ],
    );
  }

  Widget _checklistRowEditor() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _label('Check Item 목록'),
        ..._rows.asMap().entries.map(
          (e) => Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: TextField(
                      controller: TextEditingController(text: e.value.name),
                      decoration: const InputDecoration(
                        labelText: 'Check Item',
                      ),
                      onChanged: (v) => _rows[e.key] = ChecklistRowTemplate(
                        name: v,
                        location: e.value.location,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: TextEditingController(text: e.value.location),
                      decoration: const InputDecoration(labelText: '위치'),
                      onChanged: (v) => _rows[e.key] = ChecklistRowTemplate(
                        name: e.value.name,
                        location: v,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(
                      Icons.remove_circle_outline,
                      color: Colors.red,
                    ),
                    onPressed: () => setState(() => _rows.removeAt(e.key)),
                  ),
                ],
              ),
            ),
          ),
        ),
        TextButton.icon(
          onPressed: () =>
              setState(() => _rows.add(ChecklistRowTemplate(name: '새 항목'))),
          icon: const Icon(Icons.add),
          label: const Text('Check Item 추가'),
        ),
      ],
    );
  }

  Widget _measurementEditor() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _label('측정 탭 (PM1/PM2/PM3 등)'),
        ..._tabs.asMap().entries.map(
          (e) => Card(
            margin: const EdgeInsets.only(bottom: 10),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: TextEditingController(
                            text: e.value.tabName,
                          ),
                          decoration: const InputDecoration(labelText: '탭 이름'),
                          onChanged: (v) =>
                              _tabs[e.key] = MeasurementTabTemplate(
                                tabName: v,
                                pointCount: e.value.pointCount,
                                specMin: e.value.specMin,
                                specMax: e.value.specMax,
                                unit: e.value.unit,
                                specLabel: e.value.specLabel,
                                referenceImageUrl: e.value.referenceImageUrl,
                              ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton(
                        icon: const Icon(
                          Icons.remove_circle_outline,
                          color: Colors.red,
                        ),
                        onPressed: () => setState(() => _tabs.removeAt(e.key)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: TextEditingController(
                            text: e.value.pointCount.toString(),
                          ),
                          decoration: const InputDecoration(
                            labelText: '포인트 개수',
                          ),
                          keyboardType: TextInputType.number,
                          onChanged: (v) =>
                              _tabs[e.key] = MeasurementTabTemplate(
                                tabName: e.value.tabName,
                                pointCount:
                                    int.tryParse(v) ?? e.value.pointCount,
                                specMin: e.value.specMin,
                                specMax: e.value.specMax,
                                unit: e.value.unit,
                                specLabel: e.value.specLabel,
                                referenceImageUrl: e.value.referenceImageUrl,
                              ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: TextEditingController(
                            text: e.value.specMin.toString(),
                          ),
                          decoration: const InputDecoration(
                            labelText: 'Spec Min',
                          ),
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          onChanged: (v) =>
                              _tabs[e.key] = MeasurementTabTemplate(
                                tabName: e.value.tabName,
                                pointCount: e.value.pointCount,
                                specMin: double.tryParse(v) ?? e.value.specMin,
                                specMax: e.value.specMax,
                                unit: e.value.unit,
                                specLabel: e.value.specLabel,
                                referenceImageUrl: e.value.referenceImageUrl,
                              ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: TextEditingController(
                            text: e.value.specMax.toString(),
                          ),
                          decoration: const InputDecoration(
                            labelText: 'Spec Max',
                          ),
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          onChanged: (v) =>
                              _tabs[e.key] = MeasurementTabTemplate(
                                tabName: e.value.tabName,
                                pointCount: e.value.pointCount,
                                specMin: e.value.specMin,
                                specMax: double.tryParse(v) ?? e.value.specMax,
                                unit: e.value.unit,
                                specLabel: e.value.specLabel,
                                referenceImageUrl: e.value.referenceImageUrl,
                              ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: TextEditingController(text: e.value.unit),
                          decoration: const InputDecoration(
                            labelText: '단위 (mm, ℃ 등)',
                          ),
                          onChanged: (v) =>
                              _tabs[e.key] = MeasurementTabTemplate(
                                tabName: e.value.tabName,
                                pointCount: e.value.pointCount,
                                specMin: e.value.specMin,
                                specMax: e.value.specMax,
                                unit: v,
                                specLabel: e.value.specLabel,
                                referenceImageUrl: e.value.referenceImageUrl,
                              ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        flex: 2,
                        child: TextField(
                          controller: TextEditingController(
                            text: e.value.specLabel,
                          ),
                          decoration: const InputDecoration(
                            labelText: '화면 표시 Spec 문구',
                          ),
                          onChanged: (v) =>
                              _tabs[e.key] = MeasurementTabTemplate(
                                tabName: e.value.tabName,
                                pointCount: e.value.pointCount,
                                specMin: e.value.specMin,
                                specMax: e.value.specMax,
                                unit: e.value.unit,
                                specLabel: v,
                                referenceImageUrl: e.value.referenceImageUrl,
                              ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  _measurementTabReferenceImageEditor(e.key, e.value),
                ],
              ),
            ),
          ),
        ),
        TextButton.icon(
          onPressed: () => setState(
            () => _tabs.add(
              MeasurementTabTemplate(
                tabName: 'PM${_tabs.length + 1}',
                pointCount: 4,
                specMin: 0,
                specMax: 100,
                specLabel: '',
              ),
            ),
          ),
          icon: const Icon(Icons.add),
          label: const Text('측정 탭 추가'),
        ),
      ],
    );
  }

  Widget _measurementTabReferenceImageEditor(
    int tabIndex,
    MeasurementTabTemplate tab,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '고정 참고 사진 (측정 결과지 등, 항상 화면에 표시됨)',
          style: TextStyle(fontSize: 11.5, color: Colors.grey.shade600),
        ),
        const SizedBox(height: 6),
        if (tab.referenceImageUrl != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: referenceImageThumb(
              tab.referenceImageUrl!,
              size: 100,
              onRemove: () => setState(() {
                _tabs[tabIndex] = _copyTabWithRef(tab, null);
              }),
            ),
          ),
        Row(
          children: [
            OutlinedButton.icon(
              onPressed: () => _pickMeasurementTabReferenceImage(tabIndex, tab),
              icon: const Icon(Icons.upload_file, size: 18),
              label: const Text('사진 업로드'),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                decoration: const InputDecoration(
                  isDense: true,
                  hintText: '또는 이미지 URL 입력 후 Enter',
                ),
                onSubmitted: (v) {
                  if (v.trim().isEmpty) return;
                  setState(() {
                    _tabs[tabIndex] = _copyTabWithRef(tab, v.trim());
                  });
                },
              ),
            ),
          ],
        ),
      ],
    );
  }

  MeasurementTabTemplate _copyTabWithRef(
    MeasurementTabTemplate tab,
    String? url,
  ) => MeasurementTabTemplate(
    tabName: tab.tabName,
    pointCount: tab.pointCount,
    specMin: tab.specMin,
    specMax: tab.specMax,
    unit: tab.unit,
    specLabel: tab.specLabel,
    referenceImageUrl: url,
  );

  Future<void> _pickMeasurementTabReferenceImage(
    int tabIndex,
    MeasurementTabTemplate tab,
  ) async {
    final picker = ImagePicker();
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera),
              title: const Text('카메라로 촬영'),
              onTap: () => Navigator.pop(ctx, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text('갤러리에서 선택'),
              onTap: () => Navigator.pop(ctx, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null) return;
    try {
      final file = await picker.pickImage(
        source: source,
        maxWidth: 1600,
        imageQuality: 80,
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      final b64 = base64Encode(bytes);
      final dataUrl = 'data:image/jpeg;base64,$b64';
      setState(() {
        _tabs[tabIndex] = _copyTabWithRef(tab, dataUrl);
      });
    } catch (_) {
      // 촬영/선택 취소 또는 권한 거부 등은 무시
    }
  }

  Widget _label(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 6, top: 4),
    child: Text(
      text,
      style: const TextStyle(
        fontWeight: FontWeight.w700,
        fontSize: 13,
        color: AppColors.primaryDark,
      ),
    ),
  );

  String _typeLabel(InspectionItemType t) {
    switch (t) {
      case InspectionItemType.simpleOkNg:
        return '단순 OK/NG (외관, Cable 등)';
      case InspectionItemType.checklistTable:
        return '체크리스트 테이블 (Mark, Cover, Door, Label 등)';
      case InspectionItemType.measurement:
        return '측정값 입력 (Heater Block, Clamp Ring 등)';
      case InspectionItemType.photoLog:
        return '사진 기록 (정비 사진)';
      case InspectionItemType.dataTable:
        return 'PM 컬럼 테이블 (실제 문서 기반 OK/NG·숫자·S/N)';
    }
  }
}
