import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/equip.dart';
import '../../models/inspection_item_template.dart';
import '../../services/data_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/group_order.dart';
import '../../widgets/app_shell.dart';
import '../../widgets/responsive_layout.dart';

/// [버그 수정: 개정 이력 출처 표기 혼동] 고객사 전용 양식의 출처 라벨에
/// "MP (KORONA RTP-12MP) SKH 검수 양식"처럼 원본 파일명 전체를 그대로
/// 보여주던 것이, "이 개정 이력이 실제로 어느 문서 것인지 헷갈린다"는
/// 지적으로 이어졌다(예: 공통 문서 이름에 이미 "SEC"가 들어있어 SKH 전용
/// 문서의 이력인데도 SEC 문서처럼 보이는 혼동). 양식 관리 화면
/// (group_list_screen.dart)에서 이미 통일한 "공통"/"{고객사코드}" 짧은
/// 표기를 이 화면에도 그대로 적용해 출처를 명확히 한다.
///
/// [요청 반영] 양식 관리 메뉴에서 "공통(기본)"이라는 명칭을 없애고 "공통"
/// (또는 실제 기준 고객사가 있으면 "{코드} 공통")으로 바꾼 것과 동일하게,
/// 이 화면도 "공통(기본)"을 쓰지 않고 group_list_screen._tabLabelForSet()와
/// 같은 규칙을 그대로 적용한다(화면마다 라벨이 다르면 다시 혼동을 준다).
String? _qualifierFromSetName(InspectionTemplateSet s) {
  if (s.name.contains('국내')) return '국내';
  if (s.name.contains('해외')) return '해외';
  return null;
}

String? _commonDocCustomerCode(DataService data, InspectionTemplateSet s) {
  if (s.customerId != null) return null;
  final hasOtherOverride = data
      .templateSetsForGroup(s.groupId)
      .any((t) => t.customerId != null);
  if (!hasOtherOverride) return null;
  final codes = data.customers
      .map((c) => c.code)
      .where((c) => c.isNotEmpty)
      .toList()
    ..sort((a, b) => b.length.compareTo(a.length));
  for (final code in codes) {
    final pattern = RegExp(
      '(?<![A-Za-z0-9])${RegExp.escape(code)}(?![A-Za-z0-9])',
    );
    if (pattern.hasMatch(s.name)) return code;
  }
  final usingSec = data.customersForGroup(s.groupId).any((c) => c.code == 'SEC');
  return usingSec ? 'SEC' : null;
}

String _setSourceLabel(DataService data, InspectionTemplateSet s) {
  final qualifier = _qualifierFromSetName(s);
  if (s.customerId == null) {
    if (qualifier != null) return qualifier;
    final commonCustomer = _commonDocCustomerCode(data, s);
    return commonCustomer == null ? '공통' : '$commonCustomer 공통';
  }
  if (qualifier != null) return qualifier;
  final customer = data.customerById(s.customerId!);
  final code = customer?.code.trim();
  return (code == null || code.isEmpty) ? (customer?.name ?? s.name) : code;
}

/// 개정 이력(Revision History) 관리 화면.
///
/// [요청 반영] "원래는 이렇게 양식마다 Revision 관리를 했었다"며 서버의
/// 실제 "INSPECTION CHECK SHEET" 문서 2페이지 History 표(페일 Rev No. /
/// 개정 내용 / 개정 일자 / 담당자 4개 컬럼) 캡처를 제시, 좌측 메뉴에
/// "Revision 메뉴"를 신설해 이력을 조회할 수 있게 해달라는 요청에 따라
/// 만든 화면이다. 좌측에서 설비군(공통 양식 기준)을 고르면 우측에 해당
/// 양식의 History 표가 원본 문서와 동일한 형태(Rev No./개정 내용/개정
/// 일자/담당자)로 표시되며, "개정 이력 추가"로 새 개정 건을 바로 등록할
/// 수 있다(데이터는 InspectionTemplateSet.revisionHistory에 저장, 기존
/// DataService.saveTemplateSet을 그대로 재사용해 중복 로직 없음).
class RevisionHistoryScreen extends StatefulWidget {
  const RevisionHistoryScreen({super.key});

  @override
  State<RevisionHistoryScreen> createState() => _RevisionHistoryScreenState();
}

class _RevisionHistoryScreenState extends State<RevisionHistoryScreen> {
  String? _selectedGroupId;
  // null = 공통(기본) 양식. 설비군 하위에 고객사 전용 양식이 여러 개면
  // 드롭다운으로 어느 양식의 이력을 볼지 고를 수 있다.
  String? _selectedTemplateSetId;
  String _groupSearchQuery = '';

  @override
  Widget build(BuildContext context) {
    final data = context.watch<DataService>();
    final groups = sortGroupsCanonical(data.groups);

    if (groups.isNotEmpty &&
        (_selectedGroupId == null ||
            !groups.any((g) => g.id == _selectedGroupId))) {
      _selectedGroupId = groups.first.id;
      _selectedTemplateSetId = null;
    }

    final setsOfGroup = _selectedGroupId == null
        ? const <InspectionTemplateSet>[]
        : data.templateSetsForGroup(_selectedGroupId!);
    // 공통(기본) 양식을 기본 선택으로 맨 앞에 오도록 정렬.
    final sortedSets = [...setsOfGroup]
      ..sort((a, b) {
        final ac = a.customerId == null ? 0 : 1;
        final bc = b.customerId == null ? 0 : 1;
        return ac.compareTo(bc);
      });
    if (sortedSets.isNotEmpty &&
        (_selectedTemplateSetId == null ||
            !sortedSets.any((s) => s.id == _selectedTemplateSetId))) {
      _selectedTemplateSetId = sortedSets.first.id;
    }
    final selectedSet = _selectedTemplateSetId == null
        ? null
        : sortedSets.firstWhere(
            (s) => s.id == _selectedTemplateSetId,
            orElse: () => sortedSets.first,
          );

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= kWideScreenBreakpoint;
        final body = isWide
            ? _wideBody(context, data, groups, sortedSets, selectedSet)
            : _mobileBody(context, data, groups, sortedSets, selectedSet);

        if (isWide) {
          return DesktopScaffold(
            selected: AppSection.revision,
            title: '개정 이력 (Revision)',
            body: DesktopBody(maxWidth: 1000, child: body),
          );
        }
        return Scaffold(
          appBar: AppBar(title: const Text('개정 이력 (Revision)')),
          body: SafeArea(child: body),
        );
      },
    );
  }

  // ---------------- 넓은 화면: 좌측 설비군 목록 + 우측 History 표 ----------------
  Widget _wideBody(
    BuildContext context,
    DataService data,
    List<EquipGroup> groups,
    List<InspectionTemplateSet> sortedSets,
    InspectionTemplateSet? selectedSet,
  ) {
    return SizedBox(
      height: MediaQuery.of(context).size.height - 140,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 280, child: _groupSidebar(data, groups)),
          const SizedBox(width: 16),
          Expanded(
            child: groups.isEmpty
                ? const Center(child: Text('등록된 설비군이 없습니다.'))
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _templateSetTabs(data, sortedSets),
                      const SizedBox(height: 12),
                      Expanded(
                        child: selectedSet == null
                            ? const Center(child: Text('양식을 선택하세요.'))
                            : _historyPanel(context, data, selectedSet),
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  // [요청 반영] "설비군 | 고객사 | 최신 Rev." 3열 표 형태로 재구성.
  // 설비군별로 고객사(공통 포함)마다 행을 나누고, 그 고객사 양식의 가장
  // 최신 개정 번호를 파란 배지로 보여준다(이력이 없으면 "–").
  Widget _groupSidebar(DataService data, List<EquipGroup> groups) {
    final query = _groupSearchQuery.trim();
    final filteredGroups = query.isEmpty
        ? groups
        : groups
            .where((g) => g.name.toLowerCase().contains(query.toLowerCase()))
            .toList();
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(14, 12, 14, 8),
            child: Row(
              children: [
                Icon(Icons.grid_view_rounded, size: 16, color: Colors.black87),
                SizedBox(width: 6),
                Text(
                  '양식별 최신 Rev.',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
            child: TextField(
              onChanged: (v) => setState(() => _groupSearchQuery = v),
              style: const TextStyle(fontSize: 12.5),
              decoration: InputDecoration(
                isDense: true,
                hintText: '설비군 검색',
                hintStyle: TextStyle(color: Colors.grey.shade500, fontSize: 12.5),
                prefixIcon: const Icon(Icons.search, size: 18),
                prefixIconConstraints: const BoxConstraints(minWidth: 32),
                contentPadding: const EdgeInsets.symmetric(vertical: 8),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(color: Colors.grey.shade300),
                ),
              ),
            ),
          ),
          Container(
            color: Colors.grey.shade100,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: const Row(
              children: [
                Expanded(
                  flex: 3,
                  child: Text(
                    '설비군',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 11.5),
                  ),
                ),
                Expanded(
                  flex: 3,
                  child: Text(
                    '고객사',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 11.5),
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Text(
                    '최신 Rev.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 11.5),
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: filteredGroups.isEmpty
                ? Center(
                    child: Text(
                      '검색 결과가 없습니다.',
                      style: TextStyle(color: Colors.grey.shade500, fontSize: 12.5),
                    ),
                  )
                : ListView.builder(
                    padding: EdgeInsets.zero,
                    itemCount: filteredGroups.length,
                    itemBuilder: (context, i) {
                      final g = filteredGroups[i];
                      final setsOfGroup = [...data.templateSetsForGroup(g.id)]
                        ..sort((a, b) {
                          final ac = a.customerId == null ? 0 : 1;
                          final bc = b.customerId == null ? 0 : 1;
                          return ac.compareTo(bc);
                        });
                      // (고객사 라벨, 최신 Rev No., 그 양식의 id) 목록.
                      // 양식이 하나도 없으면 "–" 한 줄만 보여준다.
                      final rows = setsOfGroup.isEmpty
                          ? const [(label: '–', revNo: '–', setId: null)]
                          : [
                              for (final s in setsOfGroup)
                                (
                                  label: _setSourceLabel(data, s),
                                  revNo: s.revisionHistory.isEmpty
                                      ? '–'
                                      : s.revisionHistory.last.revNo
                                          .replaceFirst('Rev. ', ''),
                                  setId: s.id,
                                ),
                            ];
                      final groupSelected = g.id == _selectedGroupId;
                      return Container(
                        decoration: BoxDecoration(
                          border: Border(
                            bottom: BorderSide(color: Colors.grey.shade200),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            for (var r = 0; r < rows.length; r++)
                              InkWell(
                                onTap: () => setState(() {
                                  _selectedGroupId = g.id;
                                  _selectedTemplateSetId = rows[r].setId;
                                }),
                                child: Container(
                                  color: groupSelected &&
                                          rows[r].setId == _selectedTemplateSetId
                                      ? AppColors.selectedBg
                                      : null,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 9,
                                  ),
                                  child: Row(
                                    crossAxisAlignment: CrossAxisAlignment.center,
                                    children: [
                                      Expanded(
                                        flex: 3,
                                        child: r == 0
                                            ? Text(
                                                g.name,
                                                style: TextStyle(
                                                  fontSize: 12.5,
                                                  fontWeight: FontWeight.w800,
                                                  color: groupSelected
                                                      ? AppColors.primary
                                                      : Colors.black87,
                                                ),
                                                overflow: TextOverflow.ellipsis,
                                              )
                                            : const SizedBox.shrink(),
                                      ),
                                      Expanded(
                                        flex: 3,
                                        child: Text(
                                          rows[r].label,
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: Colors.grey.shade700,
                                          ),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      Expanded(
                                        flex: 2,
                                        child: Center(
                                          child: rows[r].revNo == '–'
                                              ? Text(
                                                  '–',
                                                  style: TextStyle(
                                                    fontSize: 12,
                                                    color: Colors.grey.shade400,
                                                  ),
                                                )
                                              : Container(
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                    horizontal: 8,
                                                    vertical: 2,
                                                  ),
                                                  decoration: BoxDecoration(
                                                    color: AppColors.primary
                                                        .withValues(alpha: 0.1),
                                                    borderRadius:
                                                        BorderRadius.circular(6),
                                                  ),
                                                  child: Text(
                                                    rows[r].revNo,
                                                    style: const TextStyle(
                                                      fontSize: 11.5,
                                                      fontWeight: FontWeight.w800,
                                                      color: AppColors.primary,
                                                    ),
                                                  ),
                                                ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  // 공통(기본) / 고객사 전용 양식이 여러 개일 때 고르는 탭.
  Widget _templateSetTabs(DataService data, List<InspectionTemplateSet> sets) {
    if (sets.length <= 1) return const SizedBox.shrink();
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final s in sets)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: InkWell(
                onTap: () =>
                    setState(() => _selectedTemplateSetId = s.id),
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: s.id == _selectedTemplateSetId
                        ? AppColors.primary
                        : AppColors.primary.withValues(alpha: 0.06),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    _setSourceLabel(data, s),
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: s.id == _selectedTemplateSetId
                          ? Colors.white
                          : AppColors.primary,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  // ---------------- History 표 (원본 문서 컬럼 구성 그대로) ----------------
  Widget _historyPanel(
    BuildContext context,
    DataService data,
    InspectionTemplateSet set,
  ) {
    // 최신 개정이 위로 오도록 역순 표시(원본 문서는 과거→최신 순이지만,
    // 화면에서는 최신 변경사항을 바로 확인하는 쪽이 실무에 더 유용하다).
    final entries = set.revisionHistory.reversed.toList();
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
            child: Row(
              children: [
                const Icon(Icons.history, size: 18, color: AppColors.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    set.name,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 14.5,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Text(
                  '총 ${entries.length}건',
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                ),
                const SizedBox(width: 10),
                ElevatedButton.icon(
                  onPressed: () => _addRevision(context, data, set),
                  icon: const Icon(Icons.add, size: 16),
                  label: const Text('개정 이력 추가'),
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: entries.isEmpty
                ? Center(
                    child: Text(
                      '등록된 개정 이력이 없습니다.',
                      style: TextStyle(color: Colors.grey.shade500),
                    ),
                  )
                : SingleChildScrollView(
                    padding: const EdgeInsets.all(12),
                    child: Table(
                      columnWidths: const {
                        0: FixedColumnWidth(110),
                        1: FlexColumnWidth(),
                        2: FixedColumnWidth(120),
                        3: FixedColumnWidth(80),
                        4: FixedColumnWidth(80),
                      },
                      defaultVerticalAlignment:
                          TableCellVerticalAlignment.middle,
                      border: TableBorder.all(
                        color: Colors.grey.shade300,
                        width: 0.6,
                      ),
                      children: [
                        _historyHeaderRow(),
                        for (final e in entries)
                          _historyDataRow(context, data, set, e),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  TableRow _historyHeaderRow() {
    Widget cell(String text) => Container(
      color: Colors.grey.shade100,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      alignment: Alignment.center,
      child: Text(
        text,
        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5),
      ),
    );
    return TableRow(
      children: [
        cell('Rev No.'),
        cell('개정 내용'),
        cell('제·개정 일자'),
        cell('담당자'),
        cell('관리'),
      ],
    );
  }

  TableRow _historyDataRow(
    BuildContext context,
    DataService data,
    InspectionTemplateSet set,
    RevisionEntry e,
  ) {
    Widget cell(
      String text, {
      TextAlign align = TextAlign.left,
      FontWeight weight = FontWeight.w500,
    }) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      child: Text(
        text,
        textAlign: align,
        style: TextStyle(fontSize: 12.5, fontWeight: weight, height: 1.4),
      ),
    );
    return TableRow(
      children: [
        cell(e.revNo, align: TextAlign.center, weight: FontWeight.w800),
        cell(e.content),
        cell(e.date, align: TextAlign.center),
        cell(e.author, align: TextAlign.center),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                tooltip: '수정',
                icon: const Icon(Icons.edit, size: 15),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                onPressed: () => _editRevision(context, data, set, e),
              ),
              const SizedBox(width: 8),
              IconButton(
                tooltip: '삭제',
                icon: const Icon(Icons.delete_outline, size: 15),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                onPressed: () => _deleteRevision(context, data, set, e),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ---------------- 좁은 화면(모바일) ----------------
  Widget _mobileBody(
    BuildContext context,
    DataService data,
    List<EquipGroup> groups,
    List<InspectionTemplateSet> sortedSets,
    InspectionTemplateSet? selectedSet,
  ) {
    if (groups.isEmpty) {
      return const Center(child: Text('등록된 설비군이 없습니다.'));
    }
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
          child: DropdownButtonFormField<String>(
            initialValue: _selectedGroupId,
            decoration: const InputDecoration(labelText: '설비군'),
            items: [
              for (final g in groups)
                DropdownMenuItem(
                  value: g.id,
                  child: Text(
                    '${groupOrderLabelForCode(g.code)} ${g.name}',
                  ),
                ),
            ],
            onChanged: (v) => setState(() {
              _selectedGroupId = v;
              _selectedTemplateSetId = null;
            }),
          ),
        ),
        if (sortedSets.length > 1)
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 6),
            child: DropdownButtonFormField<String>(
              initialValue: _selectedTemplateSetId,
              decoration: const InputDecoration(labelText: '양식'),
                items: [
                for (final s in sortedSets)
                  DropdownMenuItem(
                    value: s.id,
                    child: Text(_setSourceLabel(data, s)),
                  ),
              ],
              onChanged: (v) => setState(() => _selectedTemplateSetId = v),
            ),
          ),
        Expanded(
          child: selectedSet == null
              ? const Center(child: Text('양식을 선택하세요.'))
              : _mobileHistoryList(context, data, selectedSet),
        ),
      ],
    );
  }

  Widget _mobileHistoryList(
    BuildContext context,
    DataService data,
    InspectionTemplateSet set,
  ) {
    final entries = set.revisionHistory.reversed.toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 6, 14, 6),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  '${set.name}  ·  총 ${entries.length}건',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              TextButton.icon(
                onPressed: () => _addRevision(context, data, set),
                icon: const Icon(Icons.add, size: 16),
                label: const Text('추가'),
              ),
            ],
          ),
        ),
        Expanded(
          child: entries.isEmpty
              ? Center(
                  child: Text(
                    '등록된 개정 이력이 없습니다.',
                    style: TextStyle(color: Colors.grey.shade500),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                  itemCount: entries.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, i) {
                    final e = entries[i];
                    return Card(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.primary.withValues(
                                      alpha: 0.1,
                                    ),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    e.revNo,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 12,
                                      color: AppColors.primary,
                                    ),
                                  ),
                                ),
                                const Spacer(),
                                Text(
                                  e.date,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.grey.shade600,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                IconButton(
                                  tooltip: '수정',
                                  icon: const Icon(Icons.edit, size: 17),
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints(),
                                  onPressed: () =>
                                      _editRevision(context, data, set, e),
                                ),
                                const SizedBox(width: 10),
                                IconButton(
                                  tooltip: '삭제',
                                  icon: const Icon(
                                    Icons.delete_outline,
                                    size: 17,
                                  ),
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints(),
                                  onPressed: () =>
                                      _deleteRevision(context, data, set, e),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(e.content, style: const TextStyle(fontSize: 13)),
                            const SizedBox(height: 4),
                            Text(
                              '담당자: ${e.author}',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: Colors.grey.shade600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  // ---------------- 개정 이력 추가/수정/삭제 ----------------
  // DataService.saveTemplateSet()을 그대로 재사용(중복 로직 없음).
  Future<void> _addRevision(
    BuildContext context,
    DataService data,
    InspectionTemplateSet set,
  ) =>
      _editRevisionEntry(context, data, set, null);

  Future<void> _editRevision(
    BuildContext context,
    DataService data,
    InspectionTemplateSet set,
    RevisionEntry entry,
  ) =>
      _editRevisionEntry(context, data, set, entry);

  Future<void> _editRevisionEntry(
    BuildContext context,
    DataService data,
    InspectionTemplateSet set,
    RevisionEntry? existing,
  ) async {
    final nextRevNo = existing?.revNo ??
        'Rev. E${set.revisionHistory.length.toString().padLeft(2, '0')}';
    final revCtrl = TextEditingController(text: existing?.revNo ?? nextRevNo);
    final contentCtrl = TextEditingController(text: existing?.content ?? '');
    final dateCtrl = TextEditingController(
      text: existing?.date ?? _todayString(),
    );
    final authorCtrl = TextEditingController(text: existing?.author ?? '');

    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(existing == null ? '개정 이력 추가' : '개정 이력 수정'),
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: revCtrl,
                autofocus: true,
                decoration: const InputDecoration(
                  labelText: 'Rev No.',
                  hintText: '예: Rev. E13',
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: contentCtrl,
                maxLines: 3,
                decoration: const InputDecoration(labelText: '개정 내용'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: dateCtrl,
                decoration: const InputDecoration(
                  labelText: '개정 일자',
                  hintText: 'YYYY.MM.DD',
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: authorCtrl,
                decoration: const InputDecoration(labelText: '담당자'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('취소'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(existing == null ? '추가' : '저장'),
          ),
        ],
      ),
    );
    if (result != true || contentCtrl.text.trim().isEmpty) return;

    final newEntry = RevisionEntry(
      revNo: revCtrl.text.trim(),
      content: contentCtrl.text.trim(),
      date: dateCtrl.text.trim(),
      author: authorCtrl.text.trim(),
    );
    final history = [...set.revisionHistory];
    if (existing == null) {
      history.add(newEntry);
    } else {
      final idx = history.indexOf(existing);
      if (idx >= 0) {
        history[idx] = newEntry;
      } else {
        history.add(newEntry);
      }
    }
    await data.saveTemplateSet(
      InspectionTemplateSet(
        id: set.id,
        groupId: set.groupId,
        customerId: set.customerId,
        name: set.name,
        items: set.items,
        revisionHistory: history,
      ),
    );
  }

  Future<void> _deleteRevision(
    BuildContext context,
    DataService data,
    InspectionTemplateSet set,
    RevisionEntry entry,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('개정 이력 삭제'),
        content: Text('"${entry.revNo}" 개정 이력을 삭제하시겠습니까?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('취소'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('삭제', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final history = [...set.revisionHistory]..remove(entry);
    await data.saveTemplateSet(
      InspectionTemplateSet(
        id: set.id,
        groupId: set.groupId,
        customerId: set.customerId,
        name: set.name,
        items: set.items,
        revisionHistory: history,
      ),
    );
  }

  String _todayString() {
    final now = DateTime.now();
    final m = now.month.toString().padLeft(2, '0');
    final d = now.day.toString().padLeft(2, '0');
    return '${now.year}.$m.$d';
  }
}
