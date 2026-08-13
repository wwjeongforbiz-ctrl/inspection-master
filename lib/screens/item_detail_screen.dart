import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/inspection_item_template.dart';
import '../models/inspection_result.dart';
import '../services/data_service.dart';
import '../theme/app_theme.dart';
import '../widgets/photo_slot_widget.dart';
import '../widgets/measurement_diagram.dart';

class ItemDetailScreen extends StatefulWidget {
  final String sessionId;
  final int itemIndex;

  /// true일 때 태블릿 마스터-디테일 분할 화면에 삽입되는 형태로 렌더링됨
  /// (자체 Scaffold/뒤로가기 버튼 없이 콘텐츠만 반환, 다음/이전 항목 이동 시
  /// Navigator push 대신 [onIndexChanged] 콜백으로 부모 화면에 알림)
  final bool embedded;
  final ValueChanged<int>? onIndexChanged;
  const ItemDetailScreen({
    super.key,
    required this.sessionId,
    required this.itemIndex,
    this.embedded = false,
    this.onIndexChanged,
  });

  @override
  State<ItemDetailScreen> createState() => _ItemDetailScreenState();
}

class _ItemDetailScreenState extends State<ItemDetailScreen> {
  late InspectionItemResult item;
  late DataService data;
  late InspectionSession session;
  int _tabIndex = 0;
  final Map<String, TextEditingController> _measCtrls = {};
  final TextEditingController _ngDetailCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    data = context.read<DataService>();
    session = data.sessionById(widget.sessionId)!;
    item = session.items[widget.itemIndex];
    _ngDetailCtrl.text = item.ngDetail;
  }

  @override
  void didUpdateWidget(covariant ItemDetailScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 태블릿 분할 화면에서 목록의 다른 항목을 선택하면 itemIndex만 바뀌고
    // 위젯이 재사용되므로, 여기서 최신 세션/항목으로 다시 로드해야 함.
    if (oldWidget.itemIndex != widget.itemIndex ||
        oldWidget.sessionId != widget.sessionId) {
      session = data.sessionById(widget.sessionId)!;
      item = session.items[widget.itemIndex];
      _ngDetailCtrl.text = item.ngDetail;
      _tabIndex = 0;
      for (final c in _measCtrls.values) {
        c.dispose();
      }
      _measCtrls.clear();
    }
  }

  @override
  void dispose() {
    _ngDetailCtrl.dispose();
    for (final c in _measCtrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    item.ngDetail = _ngDetailCtrl.text;
    await data.updateSession(session);
    if (mounted) setState(() {});
  }

  bool get _canComplete {
    final type = itemTypeFromStr(item.typeStr);
    switch (type) {
      case InspectionItemType.simpleOkNg:
        if (item.overallResult == JudgeResult.none) return false;
        if (item.overallResult == JudgeResult.ng && item.ngCauses.isEmpty)
          return false;
        return true;
      case InspectionItemType.checklistTable:
        return item.checklistRows.every((r) => r.result != JudgeResult.none);
      case InspectionItemType.measurement:
        return item.measurementTabs.every((m) => m.isComplete);
      case InspectionItemType.photoLog:
        return true; // 사진은 선택 사항으로 완료 가능
      case InspectionItemType.dataTable:
        return item.tableRows.every((r) => r.isComplete);
    }
  }

  @override
  Widget build(BuildContext context) {
    final type = itemTypeFromStr(item.typeStr);
    final content = Column(
      children: [
        Container(
          width: double.infinity,
          decoration: const BoxDecoration(
            color: Colors.white,
            border: Border(
              bottom: BorderSide(color: AppColors.cardBorder),
              left: BorderSide(color: AppColors.accentDark, width: 3),
            ),
          ),
          padding: const EdgeInsets.fromLTRB(14, 12, 16, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                item.title,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: AppColors.primary,
                  letterSpacing: 0.1,
                ),
              ),
              if (item.description.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  item.description,
                  style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
                ),
              ],
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: _buildBody(type),
          ),
        ),
        _bottomBar(),
      ],
    );

    if (widget.embedded) {
      // 태블릿 분할 화면에서는 Scaffold 없이 콘텐츠만 반환 (뒤로가기/헤더는 부모가 담당)
      return Container(color: AppColors.bg, child: content);
    }

    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: _navyAppBar(),
      body: SafeArea(top: false, child: content),
    );
  }

  PreferredSizeWidget _navyAppBar() {
    return PreferredSize(
      preferredSize: const Size.fromHeight(58),
      child: Container(
        color: AppColors.primary,
        child: SafeArea(
          bottom: false,
          child: SizedBox(
            height: 58,
            child: Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.arrow_back, color: Colors.white),
                  onPressed: () => Navigator.of(context).pop(),
                ),
                Expanded(
                  child: Text(
                    item.shortTitle,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Container(
                  margin: const EdgeInsets.only(right: 12),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    '${widget.itemIndex + 1} / ${session.items.length}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBody(InspectionItemType type) {
    switch (type) {
      case InspectionItemType.simpleOkNg:
        return _simpleOkNgBody();
      case InspectionItemType.checklistTable:
        return _checklistBody();
      case InspectionItemType.measurement:
        return _measurementBody();
      case InspectionItemType.photoLog:
        return _photoLogBody();
      case InspectionItemType.dataTable:
        return _dataTableBody();
    }
  }

  // -------------------- Simple OK/NG --------------------
  Widget _simpleOkNgBody() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (item.photoSlots.isNotEmpty) ...[
          const Text('참고 사진 촬영', style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: item.photoSlots
                .map(
                  (slot) => PhotoSlotWidget(
                    label: slot.label,
                    base64Data: slot.base64Data,
                    onChanged: (v) {
                      slot.base64Data = v;
                      _save();
                    },
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 20),
        ],
        const Text('결과 선택', style: TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(child: _okNgButton(JudgeResult.ok)),
            const SizedBox(width: 12),
            Expanded(child: _okNgButton(JudgeResult.ng)),
            const SizedBox(width: 12),
            Expanded(child: _okNgButton(JudgeResult.na)),
          ],
        ),
        if (item.overallResult == JudgeResult.ng) ...[
          const SizedBox(height: 20),
          _ngPanel(),
        ],
      ],
    );
  }

  Widget _okNgButton(JudgeResult result) {
    final selected = item.overallResult == result;
    final color = switch (result) {
      JudgeResult.ok => AppColors.ok,
      JudgeResult.ng => AppColors.ng,
      JudgeResult.na => AppColors.na,
      JudgeResult.none => AppColors.pending,
    };
    final label = switch (result) {
      JudgeResult.ok => 'OK',
      JudgeResult.ng => 'NG',
      JudgeResult.na => 'N/A',
      JudgeResult.none => '',
    };
    return GestureDetector(
      onTap: () {
        setState(() {
          item.overallResult = result;
          if (result != JudgeResult.ng) {
            item.ngCauses = [];
            _ngDetailCtrl.clear();
            item.ngDetail = '';
          }
        });
        _save();
      },
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          color: selected ? color : Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: color, width: 2),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: selected ? Colors.white : color,
          ),
        ),
      ),
    );
  }

  Widget _ngPanel() {
    // find ng reasons from template? We don't have template access here directly, use generic list stored via item?
    // We stored ngReasons only in template. Provide generic default list plus item-specific via description fallback.
    final reasons = _ngReasonOptions();
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.ng.withValues(alpha: 0.05),
        border: Border.all(color: AppColors.ng.withValues(alpha: 0.3)),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: const [
              Icon(Icons.warning_amber, color: AppColors.ng),
              SizedBox(width: 8),
              Text(
                'NG 선택됨',
                style: TextStyle(
                  color: AppColors.ng,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          const Text(
            'NG 사유 선택 (복수 선택 가능)',
            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
          ),
          const SizedBox(height: 6),
          ...reasons.map(
            (r) => CheckboxListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              value: item.ngCauses.contains(r),
              title: Text(r, style: const TextStyle(fontSize: 14)),
              onChanged: (v) {
                setState(() {
                  if (v == true) {
                    item.ngCauses = [...item.ngCauses, r];
                  } else {
                    item.ngCauses = item.ngCauses.where((e) => e != r).toList();
                  }
                });
                _save();
              },
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            '상세 내용 / 조치사항',
            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: _ngDetailCtrl,
            maxLines: 3,
            decoration: const InputDecoration(hintText: '상세 내용을 입력하세요.'),
            onChanged: (v) => item.ngDetail = v,
            onEditingComplete: _save,
          ),
          const SizedBox(height: 12),
          const Text(
            '사진 첨부 (필수)',
            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              ...item.ngPhotos.asMap().entries.map(
                (e) => Stack(
                  children: [
                    PhotoSlotWidget(
                      label: 'NG 사진 ${e.key + 1}',
                      base64Data: e.value,
                      onChanged: (v) {
                        if (v == null) {
                          item.ngPhotos = List.of(item.ngPhotos)
                            ..removeAt(e.key);
                        } else {
                          item.ngPhotos = List.of(item.ngPhotos)..[e.key] = v;
                        }
                        _save();
                      },
                    ),
                  ],
                ),
              ),
              PhotoSlotWidget(
                label: '사진 추가',
                base64Data: null,
                onChanged: (v) {
                  if (v != null) {
                    item.ngPhotos = [...item.ngPhotos, v];
                    _save();
                  }
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  List<String> _ngReasonOptions() {
    return item.ngReasonOptions.isNotEmpty
        ? item.ngReasonOptions
        : const ['외관 손상 / 파손', '이물질 / 오염', '구성품 누락', '기타'];
  }

  // -------------------- Checklist Table --------------------
  Widget _checklistBody() {
    final hasNg = item.checklistRows.any((r) => r.result == JudgeResult.ng);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Check Item 결과',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 10),
        Card(
          child: Column(
            children: [
              _checklistHeaderRow(),
              const Divider(height: 1),
              ...item.checklistRows.asMap().entries.map(
                (e) => Column(
                  children: [
                    _checklistRow(e.value),
                    if (e.key != item.checklistRows.length - 1)
                      const Divider(height: 1),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (item.photoSlots.isNotEmpty) ...[
          const SizedBox(height: 20),
          const Text(
            '사용 흔적(확대 사진)',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: item.photoSlots
                .map(
                  (slot) => PhotoSlotWidget(
                    label: slot.label,
                    base64Data: slot.base64Data,
                    onChanged: (v) {
                      slot.base64Data = v;
                      _save();
                    },
                  ),
                )
                .toList(),
          ),
        ],
        if (hasNg) ...[const SizedBox(height: 20), _ngPanel()],
      ],
    );
  }

  Widget _checklistHeaderRow() {
    return Container(
      color: AppColors.accentSoft.withValues(alpha: 0.35),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: const Row(
        children: [
          Expanded(
            flex: 3,
            child: Text(
              'Check Item',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
            ),
          ),
          Expanded(
            flex: 2,
            child: Text(
              '위치',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
            ),
          ),
          Expanded(
            flex: 3,
            child: Text(
              '결과',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
              textAlign: TextAlign.right,
            ),
          ),
        ],
      ),
    );
  }

  Widget _checklistRow(ChecklistRowResult row) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: Text(row.name, style: const TextStyle(fontSize: 14)),
          ),
          Expanded(
            flex: 2,
            child: Text(
              row.location,
              style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
            ),
          ),
          Expanded(
            flex: 3,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                _miniToggle(
                  'OK',
                  row.result == JudgeResult.ok,
                  AppColors.ok,
                  () {
                    setState(() => row.result = JudgeResult.ok);
                    _save();
                  },
                ),
                const SizedBox(width: 6),
                _miniToggle(
                  'NG',
                  row.result == JudgeResult.ng,
                  AppColors.ng,
                  () {
                    setState(() => row.result = JudgeResult.ng);
                    _save();
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _miniToggle(
    String label,
    bool selected,
    Color color,
    VoidCallback onTap,
  ) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? color : Colors.white,
          border: Border.all(color: color),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? Colors.white : color,
            fontWeight: FontWeight.w700,
            fontSize: 12,
          ),
        ),
      ),
    );
  }

  Future<void> _showPointInputDialog(
    MeasurementTabResult tab,
    int i,
    TextEditingController ctrl,
  ) async {
    final tempCtrl = TextEditingController(text: ctrl.text);
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('${tab.tabName} - P${i + 1} 측정값'),
        content: TextField(
          controller: tempCtrl,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            suffixText: tab.unit,
            hintText: 'Spec ${tab.specMin}~${tab.specMax}${tab.unit}',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('취소'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(tempCtrl.text),
            child: const Text('확인'),
          ),
        ],
      ),
    );
    if (result != null) {
      ctrl.text = result;
      final parsed = double.tryParse(result);
      setState(() => tab.values[i] = parsed);
      _save();
    }
  }

  // -------------------- Measurement --------------------
  Widget _measurementBody() {
    final tabs = item.measurementTabs;
    if (tabs.isEmpty) return const Text('측정 항목이 없습니다.');
    final tab = tabs[_tabIndex.clamp(0, tabs.length - 1)];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: tabs.asMap().entries.map((e) {
            final selected = e.key == _tabIndex;
            return Expanded(
              child: GestureDetector(
                onTap: () => setState(() => _tabIndex = e.key),
                child: Container(
                  margin: const EdgeInsets.only(right: 6),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    color: selected ? AppColors.primary : Colors.white,
                    border: Border.all(color: AppColors.primary),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    e.value.tabName,
                    style: TextStyle(
                      color: selected ? Colors.white : AppColors.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 14),
        Text(
          tab.specLabel.isEmpty
              ? 'Spec : ${tab.specMin}~${tab.specMax}${tab.unit}'
              : tab.specLabel,
          style: const TextStyle(
            fontWeight: FontWeight.w700,
            color: AppColors.primary,
          ),
        ),
        const SizedBox(height: 14),
        // 측정 포인트 다이어그램 (팔각형 8pt / 다이아몬드 4pt 등 정n각형 일반화)
        Center(
          child: MeasurementPointDiagram(
            pointCount: tab.values.length,
            values: tab.values,
            specMin: tab.specMin,
            specMax: tab.specMax,
            centerLabel: tab.tabName,
            onTapPoint: (i) {
              FocusScope.of(context).requestFocus(FocusNode());
              final key = '${tab.tabName}_$i';
              final ctrl = _measCtrls[key];
              if (ctrl != null) {
                _showPointInputDialog(tab, i, ctrl);
              }
            },
          ),
        ),
        const SizedBox(height: 6),
        Center(
          child: Text(
            '측정 포인트를 눌러 값을 입력하세요',
            style: TextStyle(fontSize: 12, color: Colors.grey.shade500),
          ),
        ),
        const SizedBox(height: 14),
        Card(
          child: Column(
            children: [
              Container(
                color: AppColors.accentSoft.withValues(alpha: 0.35),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                child: const Row(
                  children: [
                    Expanded(
                      child: Text(
                        '측정 번호',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        '측정값',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              ...List.generate(tab.values.length, (i) {
                final key = '${tab.tabName}_$i';
                _measCtrls.putIfAbsent(
                  key,
                  () => TextEditingController(
                    text: tab.values[i]?.toString() ?? '',
                  ),
                );
                final val = tab.values[i];
                final outOfSpec =
                    val != null && (val < tab.specMin || val > tab.specMax);
                return Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 6,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${i + 1}',
                              style: const TextStyle(fontSize: 14),
                            ),
                          ),
                          Expanded(
                            child: TextField(
                              controller: _measCtrls[key],
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              style: TextStyle(
                                color: outOfSpec
                                    ? AppColors.ng
                                    : Colors.black87,
                                fontWeight: outOfSpec
                                    ? FontWeight.w700
                                    : FontWeight.w400,
                              ),
                              decoration: InputDecoration(
                                isDense: true,
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 8,
                                ),
                                suffixText: tab.unit,
                                suffixIcon: outOfSpec
                                    ? const Icon(
                                        Icons.error,
                                        color: AppColors.ng,
                                        size: 18,
                                      )
                                    : (val != null
                                          ? const Icon(
                                              Icons.check_circle,
                                              color: AppColors.ok,
                                              size: 18,
                                            )
                                          : null),
                              ),
                              onChanged: (v) {
                                final parsed = double.tryParse(v);
                                tab.values[i] = parsed;
                                setState(() {});
                                _save();
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (i != tab.values.length - 1) const Divider(height: 1),
                  ],
                );
              }),
            ],
          ),
        ),
        const SizedBox(height: 14),
        if (tab.isComplete)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(
              color: tab.isPass
                  ? AppColors.ok.withValues(alpha: 0.1)
                  : AppColors.ng.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: tab.isPass ? AppColors.ok : AppColors.ng,
              ),
            ),
            alignment: Alignment.center,
            child: Text(
              tab.isPass
                  ? '● PASS  (평균 ${tab.average!.toStringAsFixed(3)}${tab.unit})'
                  : '● FAIL  (Spec 이탈 발생)',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                color: tab.isPass ? AppColors.ok : AppColors.ng,
              ),
            ),
          ),
        if (!tab.isComplete &&
            tab.values.any(
              (v) => v != null && (v < tab.specMin || v > tab.specMax),
            ))
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(
              color: AppColors.ng.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.ng.withValues(alpha: 0.4)),
            ),
            alignment: Alignment.center,
            child: const Text(
              '일부 측정값이 Spec을 벗어났습니다.',
              style: TextStyle(
                color: AppColors.ng,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
      ],
    );
  }

  // -------------------- Photo Log --------------------
  Widget _photoLogBody() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('정비 사진 촬영', style: TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 4),
        Text(
          '아래 항목의 정비 상태를 촬영하세요.',
          style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
        ),
        const SizedBox(height: 14),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: item.photoSlots.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            childAspectRatio: 0.85,
          ),
          itemBuilder: (context, i) {
            final slot = item.photoSlots[i];
            return PhotoSlotWidget(
              label: slot.label,
              base64Data: slot.base64Data,
              size: 100,
              onChanged: (v) {
                slot.base64Data = v;
                setState(() {});
                _save();
              },
            );
          },
        ),
      ],
    );
  }

  // -------------------- Data Table (PM1/PM2/PM3 등 다중 컬럼) --------------------
  Widget _dataTableBody() {
    final cols = item.tableColumns;
    final hasNg = item.tableRows.any((r) => r.hasNg);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Check Result 입력',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 4),
        Text(
          '항목을 눌러 ${cols.join(" / ")} 값을 입력하세요.',
          style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
        ),
        const SizedBox(height: 10),
        LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: ConstrainedBox(
                constraints: BoxConstraints(minWidth: constraints.maxWidth),
                child: Card(
                  child: Column(
                    children: [
                      _dataTableHeaderRow(cols),
                      const Divider(height: 1),
                      ...item.tableRows.asMap().entries.map(
                        (e) => Column(
                          children: [
                            _dataTableRow(e.value, cols),
                            if (e.key != item.tableRows.length - 1)
                              const Divider(height: 1),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
        if (item.photoSlots.isNotEmpty) ...[
          const SizedBox(height: 20),
          const Text('사진 참조', style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: item.photoSlots.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
              childAspectRatio: 0.85,
            ),
            itemBuilder: (context, i) {
              final slot = item.photoSlots[i];
              return PhotoSlotWidget(
                label: slot.label,
                base64Data: slot.base64Data,
                size: 100,
                onChanged: (v) {
                  slot.base64Data = v;
                  setState(() {});
                  _save();
                },
              );
            },
          ),
        ],
        if (hasNg) ...[const SizedBox(height: 20), _ngPanel()],
      ],
    );
  }

  Widget _dataTableHeaderRow(List<String> cols) {
    return Container(
      color: AppColors.accentSoft.withValues(alpha: 0.35),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          const SizedBox(
            width: 130,
            child: Text(
              'Check Point',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
            ),
          ),
          const SizedBox(
            width: 90,
            child: Text(
              'Spec',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
            ),
          ),
          ...cols.map(
            (c) => SizedBox(
              width: 96,
              child: Text(
                c,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _dataTableRow(TableRowResult row, List<String> cols) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          SizedBox(
            width: 130,
            child: Text(
              row.label,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
            ),
          ),
          SizedBox(
            width: 90,
            child: Text(
              row.specText,
              style: TextStyle(fontSize: 11.5, color: Colors.grey.shade600),
            ),
          ),
          if (row.merged)
            SizedBox(
              width: 96.0 * cols.length,
              child: Center(child: _dataCellWidget(row, 0)),
            )
          else
            ...List.generate(cols.length, (ci) {
              return SizedBox(
                width: 96,
                child: Center(child: _dataCellWidget(row, ci)),
              );
            }),
        ],
      ),
    );
  }

  Widget _dataCellWidget(TableRowResult row, int ci) {
    final cell = row.cells[ci];
    switch (row.cellKindStr) {
      case 'number':
        return _numberCell(row, ci, cell);
      case 'text':
        return _textCell(row, ci, cell);
      case 'okNg':
      default:
        return _okNgCell(row, ci, cell);
    }
  }

  Widget _okNgCell(TableRowResult row, int ci, TableCellResult cell) {
    final color = switch (cell.judge) {
      JudgeResult.ok => AppColors.ok,
      JudgeResult.ng => AppColors.ng,
      JudgeResult.na => AppColors.na,
      JudgeResult.none => AppColors.pending,
    };
    final label = switch (cell.judge) {
      JudgeResult.ok => 'OK',
      JudgeResult.ng => 'NG',
      JudgeResult.na => 'N/A',
      JudgeResult.none => '-',
    };
    return GestureDetector(
      onTap: () {
        setState(() {
          // OK -> NG -> N/A -> 미선택 순환 토글 (한 번의 탭으로 빠르게 순환)
          final next = switch (cell.judge) {
            JudgeResult.none => JudgeResult.ok,
            JudgeResult.ok => JudgeResult.ng,
            JudgeResult.ng => JudgeResult.na,
            JudgeResult.na => JudgeResult.none,
          };
          cell.judge = next;
          // 병합된 행이면 나머지 컬럼의 셀도 동일하게 동기화
          if (row.merged) {
            for (final c in row.cells) {
              c.judge = next;
            }
          }
        });
        _save();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        width: 68,
        height: 40,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(9),
          boxShadow: cell.judge == JudgeResult.none
              ? null
              : [
                  BoxShadow(
                    color: color.withValues(alpha: 0.3),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ],
        ),
        child: Text(
          label,
          style: TextStyle(
            color: cell.judge == JudgeResult.none
                ? AppColors.pendingText
                : Colors.white,
            fontWeight: FontWeight.w800,
            fontSize: 13,
            letterSpacing: 0.2,
          ),
        ),
      ),
    );
  }

  Widget _numberCell(TableRowResult row, int ci, TableCellResult cell) {
    final outOfSpec =
        cell.numberValue != null &&
        ((row.specMin != null && cell.numberValue! < row.specMin!) ||
            (row.specMax != null && cell.numberValue! > row.specMax!));
    return GestureDetector(
      onTap: () async {
        final ctrl = TextEditingController(
          text: cell.numberValue?.toString() ?? '',
        );
        final result = await showDialog<String>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text(row.label),
            content: TextField(
              controller: ctrl,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                suffixText: row.unit,
                hintText: row.specText.isEmpty ? null : 'Spec ${row.specText}',
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('취소'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.of(ctx).pop(ctrl.text),
                child: const Text('확인'),
              ),
            ],
          ),
        );
        if (result != null) {
          setState(() => cell.numberValue = double.tryParse(result));
          _save();
        }
      },
      child: Container(
        width: 68,
        height: 40,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: cell.numberValue == null
              ? AppColors.pending
              : (outOfSpec ? AppColors.ng : AppColors.ok),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          cell.numberValue?.toStringAsFixed(2) ?? '-',
          style: TextStyle(
            color: cell.numberValue == null
                ? AppColors.pendingText
                : Colors.white,
            fontWeight: FontWeight.w700,
            fontSize: 11.5,
          ),
        ),
      ),
    );
  }

  Widget _textCell(TableRowResult row, int ci, TableCellResult cell) {
    return GestureDetector(
      onTap: () async {
        final ctrl = TextEditingController(text: cell.textValue);
        final result = await showDialog<String>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text(row.label),
            content: TextField(controller: ctrl, autofocus: true),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('취소'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.of(ctx).pop(ctrl.text),
                child: const Text('확인'),
              ),
            ],
          ),
        );
        if (result != null) {
          setState(() => cell.textValue = result);
          _save();
        }
      },
      child: Container(
        width: 84,
        height: 40,
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 4),
        decoration: BoxDecoration(
          color: cell.textValue.isEmpty
              ? AppColors.pending
              : AppColors.selectedBg,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppColors.cardBorder),
        ),
        child: Text(
          cell.textValue.isEmpty ? '입력' : cell.textValue,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: cell.textValue.isEmpty
                ? AppColors.pendingText
                : AppColors.primary,
            fontWeight: FontWeight.w700,
            fontSize: 11.5,
          ),
        ),
      ),
    );
  }

  // -------------------- Bottom bar --------------------
  Widget _bottomBar() {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 8,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            if (widget.itemIndex > 0)
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _goToIndex(widget.itemIndex - 1),
                  icon: const Icon(Icons.arrow_back),
                  label: const Text('이전'),
                ),
              ),
            if (widget.itemIndex > 0) const SizedBox(width: 12),
            Expanded(
              flex: 2,
              child: ElevatedButton.icon(
                onPressed: !_canComplete
                    ? null
                    : () async {
                        item.completed = true;
                        await data.updateSession(session);
                        if (!mounted) return;
                        if (widget.itemIndex < session.items.length - 1) {
                          _goToIndex(widget.itemIndex + 1);
                        } else if (widget.embedded) {
                          setState(() {});
                        } else {
                          Navigator.of(context).pop();
                        }
                      },
                icon: const Icon(Icons.check),
                label: Text(
                  widget.itemIndex < session.items.length - 1
                      ? '다음'
                      : (widget.embedded ? '완료' : '목록으로'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _goToIndex(int newIndex) {
    if (widget.embedded) {
      widget.onIndexChanged?.call(newIndex);
    } else {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => ItemDetailScreen(
            sessionId: widget.sessionId,
            itemIndex: newIndex,
          ),
        ),
      );
    }
  }
}
