import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../../models/common_inspection_item.dart';
import '../../models/customer.dart';
import '../../models/equip.dart';
import '../../models/inspection_item_template.dart';
import '../../services/data_service.dart';
import '../../services/document_export_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/common_pool.dart';
import '../../utils/customer_order.dart';
import '../../utils/group_order.dart';
import '../../utils/item_category.dart';
import '../../widgets/app_shell.dart';
import '../../widgets/responsive_layout.dart';
import 'item_document_preview_screen.dart';
import 'item_edit_screen.dart';
import 'revision_history_screen.dart';

/// 검수 양식 관리 화면.
///
/// [요청 반영] 좌/우 "비교" 화면 대신, 설비군 하나를 고르면 그 설비군의
/// 공통(기본) 양식 + 고객사별 전용 양식에 들어있는 검사 항목 전부를 하나의
/// 목록으로 모아 "공통" / "설비별(고객사명)" 구분 배지, 대분류, 적용범위를
/// 보여주고 검색·필터링하면서 항목 단위로 바로 추가/수정/삭제할 수 있는
/// 통합 관리 화면으로 재구성한다.
///
/// [요청 반영: 공통/고유 항목 한 화면 통합] ATM/VAC 공통 검수 항목을 따로
/// "공통 양식 (ATM/VAC)" 화면에서 관리하면, 설비군별 고유 항목은 여전히 이
/// 화면에서 고쳐야 해서 "어디서 수정해야 하지?"라는 혼란이 생긴다. 이를
/// 없애기 위해 공통 항목 Pool(CommonInspectionItem)도 이 화면 하나에서
/// 함께 관리한다: 항목에 ATM/VAC 공유 배지를 표시하고, 그 항목을 수정할
/// 때만 "연결된 다른 설비군에도 반영할지" 확인 절차를 한 번 더 거친다.
/// 고객사 드롭다운/칩 등에 "01 SEC"처럼 표준 순번을 붙여 보여준다.
String _customerLabel(Customer c) {
  final n = customerOrderLabelForCode(c.code);
  return n.isEmpty ? c.name : '$n ${c.name}';
}

/// [공통/고유 항목 통합 관리] 공통 Pool에 연결된 설비군 이름을 "MP·MPn·LPO"
/// 형태로 조합한다(툴팁 등 간단 표시용).
String groupsForCommonPool(DataService data, CommonPoolId poolId) {
  return data.groupsForCommonPool(poolId).map((g) => g.name).join('·');
}

/// [요청 반영: "전체" 탭 제거] 탭은 항상 실존하는 양식 중 하나를 가리키므로
/// "전체(병합 보기)"를 나타낼 특수 id가 더 이상 필요 없다.
///
/// [요청 반영: 양식 탭 라벨] 원본 PDF 파일명에 이미 "국내"/"해외" 같은
/// 구분어가 들어있는 양식(RPNA 등)은 그 단어를 그대로 탭 괄호 안에
/// 보여준다(예: "RPNA(국내)", "RPNA(해외)"). 그런 구분어가 없는 양식
/// (LR, LPRR, MP 등)의 공통(기본) 문서는 "LR 공통"처럼 표기한다.
String? _tabQualifierFromSetName(InspectionTemplateSet s) {
  if (s.name.contains('국내')) return '국내';
  if (s.name.contains('해외')) return '해외';
  return null;
}

/// 설비군 하나의 "공통(기본) + 고객사별 전용" 양식에 속한 검사 항목을 모두
/// 모아 "공통/고유 중복 제거"까지 적용한 최종 목록을 만든다.
///
/// [요청 반영: 공통/고유 항목 자동 판별] 제목+내용(contentFingerprint)이
/// 공통(기본) 양식의 항목과 완전히 같으면 고객사 전용 양식 쪽의 사본은
/// 중복으로 보여주지 않는다. _GroupItemsPanelState.build()와 좌측 사이드바
/// 항목 수 배지가 이 함수 하나를 공유해 "항목을 두 번 세는" 버그가 다시
/// 생기지 않도록 한다(중복 로직 없음).
///
/// [버그 수정: 고객사 전용 문서 순서 뒤섞임] 특정 고객사(customerFilter)의
/// 전용 문서를 볼 때, 과거에는 "공통 항목을 전부 몰아서 먼저 보여주고,
/// 그 고객사만의 전용/변형 항목을 뒤에 따로 붙이는" 2단계 정렬을 썼다.
/// 그 결과 원본 문서에서는 6번째(예: "1.6 Cable")인 항목이 화면에서는
/// "공통 68개 항목 다음"인 69번째로 밀려 보이는 등, 실제 검수 문서의
/// 항목 순서와 전혀 다른 뒤죽박죽 순서가 되어 버렸다. 이제 고객사 전용
/// 문서가 실제로 존재하면, 그 문서 자신의 원래 순서(order)를 그대로
/// 따른다 — 공통 항목과 전용/변형 항목이 원본 문서에 있는 그대로 자연스럽게
/// 섞여서 표시된다("전체 병합 보기"처럼 customerFilter가 없을 때는 여러
/// 고객사 문서를 한 화면에 합쳐야 하므로 기존의 공통→전용 순서를 유지).
List<_MergedItem> mergedItemsForGroup(
  DataService data,
  String groupId, {
  String? customerFilter,
}) {
  final allSets = data.templateSetsForGroup(groupId);

  final commonSet = allSets.firstWhere(
    (s) => s.customerId == null,
    orElse: () => InspectionTemplateSet(
      id: '',
      groupId: groupId,
      name: '',
      items: const [],
    ),
  );
  final commonByFingerprint = {
    for (final it in commonSet.items) it.contentFingerprint: it,
  };

  if (customerFilter != null) {
    final targetSet = allSets.firstWhere(
      (s) => s.customerId == customerFilter,
      orElse: () => InspectionTemplateSet(
        id: '',
        groupId: groupId,
        name: '',
        items: const [],
      ),
    );
    final merged = <_MergedItem>[];
    if (targetSet.id.isEmpty) {
      // 이 고객사는 전용 문서 없이 공통 문서만 그대로 쓴다 → 공통 순서 그대로.
      final items = [...commonSet.items]
        ..sort((a, b) => a.order.compareTo(b.order));
      for (final it in items) {
        merged.add(_MergedItem(it, commonSet));
      }
      return merged;
    }
    // 전용 문서가 실제로 존재 → 그 문서 자신의 순서를 그대로 따른다.
    final targetItems = [...targetSet.items]
      ..sort((a, b) => a.order.compareTo(b.order));
    for (final it in targetItems) {
      final commonMatch = commonByFingerprint[it.contentFingerprint];
      if (commonMatch != null) {
        // 공통 항목과 내용이 완전히 동일 → 공통 원본으로 표시(수정 시
        // 공통 항목이 함께 갱신되는 기존 흐름 유지), 위치는 이 문서에서의
        // 순서를 그대로 따른다.
        merged.add(_MergedItem(commonMatch, commonSet));
      } else {
        merged.add(_MergedItem(it, targetSet));
      }
    }
    return merged;
  }

  // customerFilter가 없는 "전체 병합 보기"(여러 고객사 문서를 한 화면에
  // 모두 합쳐야 하는 경우) — 순서 기준이 하나로 정해질 수 없으므로 기존처럼
  // 공통 항목을 먼저, 그 다음 각 전용 세트를 이어붙인다.
  final commonFingerprints = commonByFingerprint.keys.toSet();
  final merged = <_MergedItem>[];
  for (final s in allSets) {
    final isCommonSet = s.customerId == null;
    for (final it in s.items) {
      if (!isCommonSet && commonFingerprints.contains(it.contentFingerprint)) {
        continue; // 공통 항목과 내용이 완전히 동일한 사본 → 중복 표시 안 함
      }
      merged.add(_MergedItem(it, s));
    }
  }
  merged.sort((a, b) {
    final ac = a.set.customerId == null ? 0 : 1;
    final bc = b.set.customerId == null ? 0 : 1;
    if (ac != bc) return ac.compareTo(bc);
    return a.item.order.compareTo(b.item.order);
  });
  return merged;
}

/// [요청 반영] "적용 양식 수는 말 그대로 양식 수지 항목 수가 아니다" —
/// 항목 하나가 실제로 몇 개의 "양식(문서)"에 적용되는지를 정확히 센다.
/// 절대 "전체 항목 개수"를 재사용하지 않는다(과거 제안 이미지의 실수 재발 방지).
///  - 설비군을 가로지르는 ATM/VAC 공통 Pool 항목이면 기존
///    DataService.commonPoolItemUsageCount(실제 그 id가 들어있는 양식 수)를 그대로 쓴다.
///  - 이 설비군 안의 공통(기본) 항목이면, 이 설비군을 쓰는 고객사 수만큼의
///    양식(문서)에 적용된다(고객사마다 자기 문서 1개, 전용 사본이 있든 공통을
///    그대로 쓰든 결국 "그 고객사의 양식 1개"로 센다).
///  - 특정 고객사 전용(고유) 항목이면 그 고객사 양식 1개에만 적용된다.
int appliedFormCount(DataService data, _MergedItem m) {
  final commonPool = data.commonPoolItemByTemplateItemId(m.item.id);
  if (commonPool != null) {
    return data.commonPoolItemUsageCount(commonPool);
  }
  if (m.set.customerId == null) {
    final customerCount = data.customersForGroup(m.set.groupId).length;
    return customerCount == 0 ? 1 : customerCount;
  }
  return 1;
}

class GroupListScreen extends StatefulWidget {
  const GroupListScreen({super.key});

  @override
  State<GroupListScreen> createState() => _GroupListScreenState();
}

// [요청 반영] "설비군 목록이 허전하다"는 지적에 따라, 서버 "Inspection
// Check Sheet" 폴더 체계(01_MP, 02_MPn, ... 13_RTP600)와 동일한 순서로
// 설비군 목록을 정렬하고 번호를 매긴다(kCanonicalGroupCodeOrder,
// lib/utils/group_order.dart 재사용, 중복 정의 없음). 기존의 "LPRR을
// 맨 앞으로" 로직은 표준 순서 정렬로 대체되었다.

class _GroupListScreenState extends State<GroupListScreen> {
  String? _selectedGroupId;

  @override
  Widget build(BuildContext context) {
    final data = context.watch<DataService>();

    // 좌측 설비군 목록은 항상 전체(고객사와 무관)를 보여준다. 서버 폴더
    // 번호 체계(01_MP~13_RTP600)와 동일한 순서로 정렬해 번호를 매긴다.
    final visibleGroups = sortGroupsCanonical(data.groups);

    if (visibleGroups.isNotEmpty) {
      if (_selectedGroupId == null ||
          !visibleGroups.any((g) => g.id == _selectedGroupId)) {
        _selectedGroupId = visibleGroups.first.id;
      }
    }
    final selectedGroup = _selectedGroupId == null
        ? null
        : data.groupById(_selectedGroupId!);

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= kWideScreenBreakpoint;

        if (data.groups.isEmpty) {
          final empty = Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('등록된 설비군이 없습니다.'),
                const SizedBox(height: 12),
                ElevatedButton.icon(
                  onPressed: () => _addGroup(context, data),
                  icon: const Icon(Icons.add),
                  label: const Text('설비군 추가'),
                ),
              ],
            ),
          );
          if (isWide) {
            return DesktopScaffold(
              selected: AppSection.templates,
              title: '검수 양식 관리',
              body: empty,
            );
          }
          return Scaffold(
            appBar: AppBar(
              title: const Text('검수 양식 관리'),
              actions: [
                IconButton(
                  icon: const Icon(Icons.add),
                  onPressed: () => _addGroup(context, data),
                ),
              ],
            ),
            body: SafeArea(child: empty),
          );
        }

        if (isWide) {
          return DesktopScaffold(
            selected: AppSection.templates,
            title: '검수 양식 관리',
            body: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 230,
                  child: _groupSidebar(context, data, visibleGroups),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: selectedGroup == null
                      ? const Center(child: Text('설비군을 선택하세요.'))
                      : _GroupItemsPanel(
                          key: ValueKey(selectedGroup.id),
                          group: selectedGroup,
                        ),
                ),
                if (selectedGroup != null) ...[
                  const SizedBox(width: 16),
                  SizedBox(
                    width: 260,
                    child: _statsPanel(context, data, selectedGroup),
                  ),
                ],
              ],
            ),
          );
        }

        // 좁은 화면: 설비군 리스트 → 탭하면 해당 설비군의 고객사 탭 +
        // 항목 관리 패널이 있는 전체화면으로 이동한다.
        return Scaffold(
          appBar: AppBar(
            title: const Text('검수 양식 관리'),
            actions: [
              IconButton(
                icon: const Icon(Icons.add),
                onPressed: () => _addGroup(context, data),
              ),
            ],
          ),
          body: SafeArea(
            child: ListView.separated(
              padding: const EdgeInsets.all(12),
              itemCount: visibleGroups.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (context, i) => _groupCard(
                context,
                data,
                visibleGroups[i],
                orderLabel: groupOrderLabelForCode(visibleGroups[i].code),
                onTap: () {
                  setState(() {
                    _selectedGroupId = visibleGroups[i].id;
                  });
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) =>
                          _GroupItemsMobileScreen(group: visibleGroups[i]),
                    ),
                  );
                },
              ),
            ),
          ),
        );
      },
    );
  }

  // ---------------- 좌측 설비군 사이드바 (데스크탑) ----------------
  //
  // [요청 반영: 사이드바 트리 구조] "ATM_MP, ATM_MPn, VAC_LR 이렇게 하지
  // 말고 다른 방식으로" 지적에 따라, 평면 나열 대신 ATM 계열/VAC 계열
  // 섹션으로 묶고 그 아래 설비군을 들여쓰기해 보여준다(kCommonPoolGroupCodes
  // 재사용, 중복 정의 없음). 어느 Pool에도 속하지 않는 설비군(RPA2, RTH2 등)
  // 은 "기타 설비군" 섹션에 모은다.
  Widget _groupSidebar(
    BuildContext context,
    DataService data,
    List<EquipGroup> groups,
  ) {
    final atmCodes = kCommonPoolGroupCodes[CommonPoolId.atm] ?? const [];
    final vacCodes = kCommonPoolGroupCodes[CommonPoolId.vac] ?? const [];
    final atmGroups = groups.where((g) => atmCodes.contains(g.code)).toList();
    final vacGroups = groups.where((g) => vacCodes.contains(g.code)).toList();
    final otherGroups = groups
        .where((g) => !atmCodes.contains(g.code) && !vacCodes.contains(g.code))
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
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 8, 10),
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    '설비군',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                  ),
                ),
                IconButton(
                  tooltip: '설비군 추가',
                  icon: const Icon(Icons.add_circle_outline, size: 19),
                  color: AppColors.primary,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  onPressed: () => _addGroup(context, data),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          const SizedBox(height: 6),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(vertical: 2),
              children: [
                if (atmGroups.isNotEmpty)
                  _sidebarSection(context, data, 'ATM 계열', atmGroups),
                if (vacGroups.isNotEmpty)
                  _sidebarSection(context, data, 'VAC 계열', vacGroups),
                if (otherGroups.isNotEmpty)
                  _sidebarSection(context, data, '기타 설비군', otherGroups),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// 사이드바의 섹션 하나("ATM 계열" 등) + 그 아래 들여쓰기된 설비군 목록.
  Widget _sidebarSection(
    BuildContext context,
    DataService data,
    String sectionLabel,
    List<EquipGroup> sectionGroups,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 4),
          child: Text(
            sectionLabel,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.3,
              color: Colors.grey.shade500,
            ),
          ),
        ),
        for (final g in sectionGroups) _sidebarGroupTile(context, data, g),
      ],
    );
  }

  // [요청 반영] 사이드바 배지 숫자는 "양식(문서) 개수"가 아니라 "그 설비군에
  // 실제로 등록된 검사 항목 개수"(공통/고유 중복 제거 적용 후)를 보여준다.
  // mergedItemsForGroup()을 그대로 재사용해 항목 패널의 숫자와 항상 일치한다.
  Widget _sidebarGroupTile(
    BuildContext context,
    DataService data,
    EquipGroup g,
  ) {
    final selected = g.id == _selectedGroupId;
    final itemCount = mergedItemsForGroup(data, g.id).length;
    return InkWell(
      onTap: () => setState(() => _selectedGroupId = g.id),
      child: Container(
        color: selected ? AppColors.selectedBg : null,
        padding: const EdgeInsets.fromLTRB(26, 9, 14, 9),
        child: Row(
          children: [
            // 트리 들여쓰기 느낌을 주는 연결선 느낌의 작은 점.
            Icon(
              Icons.circle,
              size: 5,
              color: selected ? AppColors.primary : Colors.grey.shade400,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                g.name,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  color: selected ? AppColors.primary : Colors.black87,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
              decoration: BoxDecoration(
                color: Colors.grey.shade200,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text('$itemCount', style: const TextStyle(fontSize: 10.5)),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------- 우측 통계 패널 (제안 디자인 반영) ----------------
  //
  // [요청 반영] 제안 이미지의 "연결된 양식(적용 범위)" 우측 패널 배치를
  // 가져오되, 숫자는 전부 mergedItemsForGroup()/실제 데이터 기준으로 다시
  // 계산한다. "적용 양식 수 142개"처럼 항목 수를 양식 수인 척 보여주던
  // 이미지 속 실수를 반복하지 않도록, 여기 숫자는:
  //   - 적용 고객사 수 = 이 설비군을 실제로 쓰는 고객사 수
  //   - 적용 양식(전체) = 이 설비군에 실제로 존재하는 InspectionTemplateSet
  //     개수(공통 양식 1개 + 고객사별 전용 양식 개수) — 항목 개수가 아님.
  Widget _statsPanel(BuildContext context, DataService data, EquipGroup group) {
    final sets = data.templateSetsForGroup(group.id);
    final customers = data.customersForGroup(group.id);
    final merged = mergedItemsForGroup(data, group.id);
    final commonCount = merged.where((m) => m.set.customerId == null).length;
    final specificCount = merged.length - commonCount;
    final recentRevisions = <_RevisionWithSet>[
      for (final s in sets)
        for (final r in s.revisionHistory) _RevisionWithSet(s, r),
    ]..sort((a, b) => b.entry.date.compareTo(a.entry.date));

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _statsCard(
            title: '연결된 양식 (적용 범위)',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _statRow('적용 양식(전체)', '${sets.length}개'),
                _statRow('적용 고객사', '${customers.length}개'),
                _statRow('공통 항목', '$commonCount개'),
                _statRow('설비별 고유 항목', '$specificCount개'),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _statsCard(
            title: '고객사별 적용 현황',
            child: customers.isEmpty
                ? Text(
                    '등록된 고객사 전용 양식이 없습니다.',
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                  )
                : Column(
                    children: [
                      for (final c in customers)
                        _customerStatRow(data, group, c),
                    ],
                  ),
          ),
          const SizedBox(height: 12),
          _statsCard(
            title: '제·개정 이력 (최근)',
            trailing: TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const RevisionHistoryScreen(),
                ),
              ),
              style: TextButton.styleFrom(
                padding: EdgeInsets.zero,
                minimumSize: const Size(0, 0),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: const Text('전체 보기', style: TextStyle(fontSize: 11.5)),
            ),
            child: recentRevisions.isEmpty
                ? Text(
                    '등록된 개정 이력이 없습니다.',
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                  )
                : Column(
                    children: [
                      for (final rv in recentRevisions.take(3))
                        _revisionRow(rv),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _statsCard({
    required String title,
    required Widget child,
    Widget? trailing,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                  ),
                ),
              ),
              if (trailing != null) trailing,
            ],
          ),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }

  Widget _statRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(fontSize: 12.5, color: Colors.grey.shade600),
            ),
          ),
          Text(
            value,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
  }

  // 고객사 한 명의 적용 현황 한 줄 — 그 고객사가 실제로 보는 항목 수
  // (공통 항목 + 그 고객사만의 고유 항목)를 함께 보여준다.
  Widget _customerStatRow(DataService data, EquipGroup group, Customer c) {
    final merged = mergedItemsForGroup(data, group.id, customerFilter: c.id);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: Text(
              _customerLabel(c),
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: AppColors.ok.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              '${merged.length}개',
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: AppColors.ok,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _revisionRow(_RevisionWithSet rv) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              rv.entry.revNo,
              style: const TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w800,
                color: AppColors.primary,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  rv.entry.content,
                  style: const TextStyle(fontSize: 12),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  '${rv.set.customerId == null ? '공통' : rv.set.name} · ${rv.entry.date}',
                  style: TextStyle(fontSize: 10.5, color: Colors.grey.shade500),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _groupCard(
    BuildContext context,
    DataService data,
    EquipGroup g, {
    required String orderLabel,
    required VoidCallback onTap,
  }) {
    final tplCount = data.templateSetsForGroup(g.id).length;
    return Card(
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: AppColors.primary.withValues(alpha: 0.1),
          child: Text(
            orderLabel,
            style: const TextStyle(
              color: AppColors.primary,
              fontWeight: FontWeight.w800,
              fontSize: 12,
            ),
          ),
        ),
        title: Text(
          g.name,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Text(
          tplCount == 0 ? '등록된 양식 없음' : '등록된 양식 $tplCount개 (공통/고객사별)',
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
  }

  Future<void> _addGroup(BuildContext context, DataService data) async {
    final nameCtrl = TextEditingController();
    final codeCtrl = TextEditingController();
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('설비군 추가'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(
                labelText: '설비군 이름 (예: Load Lock Robot)',
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: codeCtrl,
              decoration: const InputDecoration(labelText: '코드 (예: LR)'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('취소'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('추가'),
          ),
        ],
      ),
    );
    if (result == true && nameCtrl.text.trim().isNotEmpty) {
      const uuid = Uuid();
      final id = 'grp_${uuid.v4().substring(0, 8)}';
      final group = EquipGroup(
        id: id,
        name: nameCtrl.text.trim(),
        code: codeCtrl.text.trim(),
      );
      final emptySet = InspectionTemplateSet(
        id: 'tpl_$id',
        groupId: id,
        name: '${group.name} 검수 양식',
        items: [],
      );
      await data.addEquipGroup(group, emptySet);
      setState(() => _selectedGroupId = id);
    }
  }
}

/// 모바일(좁은 화면) 전용: 설비군 하나를 선택했을 때, 그 설비군의 고객사
/// 탭(설비군 기준으로 필터링된 고객사 목록)과 항목 관리 패널을 보여주는
/// 전체 화면. 데스크탑에서는 GroupListScreen이 사이드바 옆에 같은 내용을
/// 직접 배치하므로 이 래퍼가 필요 없다.
class _GroupItemsMobileScreen extends StatefulWidget {
  final EquipGroup group;
  const _GroupItemsMobileScreen({required this.group});

  @override
  State<_GroupItemsMobileScreen> createState() =>
      _GroupItemsMobileScreenState();
}

class _GroupItemsMobileScreenState extends State<_GroupItemsMobileScreen> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('${widget.group.name} 검수 항목')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: _GroupItemsPanel(group: widget.group),
        ),
      ),
    );
  }
}

/// 설비군 하나의 "공통(기본) + 고객사별 전용" 양식에 속한 검사 항목을 모두
/// 모아 하나의 목록으로 보여주고, 항목 단위로 추가/수정/삭제할 수 있는 패널.
///
/// [요청 반영: 탭 구조 재설계] 과거에는 상단에 "고객사별"(전체/CXMT/...) 탭,
/// 하단에 "전체/공통/설비별"이라는 추상적인 탭 두 줄로 나뉘어 있었다.
/// "설비별"이라는 표현이 "설비군별로 다르다"는 뜻으로 오해되기 쉽고, 두
/// 단계 탭이 중복돼 지저분하다는 지적에 따라, 상단 고객사 탭은 없애고
/// 하단 탭 하나만 남기되 그 탭을 "이 설비군에 실제로 등록된 검수 양식
/// 이름"(예: LPRR, LPRR_CXMT) 기준으로 구성한다. 각 탭은 실존하는
/// InspectionTemplateSet 한 건(또는 전체 병합 보기)에 대응한다.
class _GroupItemsPanel extends StatefulWidget {
  final EquipGroup group;
  const _GroupItemsPanel({super.key, required this.group});

  @override
  State<_GroupItemsPanel> createState() => _GroupItemsPanelState();
}

class _GroupItemsPanelState extends State<_GroupItemsPanel> {
  // [요청 반영: "전체" 탭 제거] 탭은 항상 이 설비군에 실제로 존재하는
  // InspectionTemplateSet.id(예: 'tpl_rpna_kr') 중 하나를 가리킨다.
  // build()에서 처음 한 번, 혹은 설비군이 바뀌어 더 이상 유효하지 않게
  // 되면 공통(기본) 문서(없으면 첫 번째 문서)로 자동 보정한다.
  String? _tab;
  // [디자인 반영] 제안 이미지의 "H/W · 외관검사 · 공정" 대분류 필터 탭.
  // null이면 전체 카테고리.
  ItemCategory? _categoryFilter;
  String _search = '';
  // [요청 반영: 양식 다운로드 버튼] 다운로드 진행 중인 양식 id(중복 클릭 방지/로딩 표시).
  String? _downloadingSetId;

  /// [요청 반영] "공통"이라는 말이 "어느 고객사 기준인지"를 가려 혼동을
  /// 준다는 지적에 따라, 공통(기본) 문서가 실제로는 특정 고객사(대부분
  /// SEC) 양식을 그대로 쓰고 있을 때 그 고객사 코드를 함께 보여준다.
  ///  - 이 설비군에 전용 오버라이드 문서를 가진 다른 고객사가 1개 이상
  ///    있을 때만 적용(그래야 "공통"이 실제로 '오버라이드 없는 나머지가
  ///    공유'한다는 의미가 생김). 고객사가 SEC 하나뿐인 설비군(MPn 등)은
  ///    굳이 표기할 필요가 없어 기존 "공통" 그대로 둔다.
  ///  - 공통 문서 이름(InspectionTemplateSet.name)에 이미 고객사 코드가
  ///    적혀 있으면(예: "MP (...) SEC 검수 양식") 그 코드를, 없으면(LPO/
  ///    MPn처럼 이름에 고객사가 없는 경우) 그 설비군을 쓰는 고객사 중
  ///    SEC가 있으면 SEC를 기준으로 가정한다(실제 운영상 SEC가 1차
  ///    기준이고 나머지가 뒤에 합류하는 구조).
  String? _commonDocCustomerCode(DataService data, InspectionTemplateSet s) {
    if (s.customerId != null) return null;
    final hasOtherOverride = data
        .templateSetsForGroup(s.groupId)
        .any((t) => t.customerId != null);
    if (!hasOtherOverride) return null;
    for (final code in data.customers.map((c) => c.code)) {
      if (code.isNotEmpty && s.name.contains(code)) return code;
    }
    final usingSec = data
        .customersForGroup(s.groupId)
        .any((c) => c.code == 'SEC');
    return usingSec ? 'SEC' : null;
  }

  /// [요청 반영: 탭 라벨을 "RPNA 공통"/"RPNA(국내)"/"RPNA(해외)"/"LPRR(CXMT)"
  /// 식으로] "전체" 탭을 없애고, 남은 탭들이 "이 양식이 정확히 무엇인지"
  /// 바로 알 수 있는 이름을 갖도록 한다.
  ///  - 공통(기본) 문서(customerId == null): "{설비군코드} 공통"
  ///    (단, 원본 PDF 파일명에 "국내"가 들어있는 양식은 공통 문서 자체가
  ///    국내향이므로 "{설비군코드}(국내)"로 표기 — RPNA가 그 예). 공통
  ///    문서가 실질적으로 특정 고객사 기준이면 "{설비군코드}({고객사})
  ///    공통"으로 그 고객사를 함께 밝힌다.
  ///  - 고객사 전용 문서: 원본 PDF 파일명에 있던 구분어(국내/해외)가 있으면
  ///    그 단어를, 없으면 고객사 코드를 괄호 안에 적어 "{설비군코드}(구분)".
  String _tabLabelForSet(DataService data, InspectionTemplateSet s) {
    final groupCode = widget.group.code.trim().isNotEmpty
        ? widget.group.code.trim()
        : widget.group.name;
    final qualifier = _tabQualifierFromSetName(s);
    if (s.customerId == null) {
      if (qualifier != null) return '$groupCode($qualifier)';
      final commonCustomer = _commonDocCustomerCode(data, s);
      return commonCustomer == null
          ? '$groupCode 공통'
          : '$groupCode($commonCustomer) 공통';
    }
    if (qualifier != null) return '$groupCode($qualifier)';
    final customer = data.customerById(s.customerId!);
    final custCode = customer?.code.trim();
    final suffix = (custCode == null || custCode.isEmpty)
        ? (customer?.name ?? s.customerId!)
        : custCode;
    return '$groupCode($suffix)';
  }

  /// 특정 양식(문서) 탭 하나를 선택했을 때 보여줄 항목 목록.
  ///  - 공통(기본) 문서(customerId == null): 그 문서 자신의 항목만.
  ///  - 고객사 전용 문서: 공통 항목(중복 제거) + 그 고객사 전용 항목
  ///    (mergedItemsForGroup의 customerFilter 경로를 그대로 재사용 —
  ///    이게 바로 그 고객사가 실제로 받는 문서 내용과 동일하다).
  List<_MergedItem> _itemsForSet(DataService data, InspectionTemplateSet s) {
    if (s.customerId == null) {
      final items = [...s.items]..sort((a, b) => a.order.compareTo(b.order));
      return items.map((it) => _MergedItem(it, s)).toList();
    }
    return mergedItemsForGroup(
      data,
      widget.group.id,
      customerFilter: s.customerId,
    );
  }

  /// 공통(기본) 문서를 먼저, 그 다음 고객사 전용 문서를 표준 고객사
  /// 순서(kCanonicalCustomerCodeOrder)대로 정렬한다.
  List<InspectionTemplateSet> _orderedSets(
    DataService data,
    List<InspectionTemplateSet> sets,
  ) {
    final ordered = [...sets];
    ordered.sort((a, b) {
      final ac = a.customerId == null ? 0 : 1;
      final bc = b.customerId == null ? 0 : 1;
      if (ac != bc) return ac.compareTo(bc);
      final ca = a.customerId == null
          ? ''
          : (data.customerById(a.customerId!)?.code ?? '');
      final cb = b.customerId == null
          ? ''
          : (data.customerById(b.customerId!)?.code ?? '');
      final ra = kCanonicalCustomerCodeOrder.indexOf(ca);
      final rb = kCanonicalCustomerCodeOrder.indexOf(cb);
      return (ra == -1 ? 1000 : ra).compareTo(rb == -1 ? 1000 : rb);
    });
    return ordered;
  }

  @override
  Widget build(BuildContext context) {
    final data = context.watch<DataService>();
    final sets = data.templateSetsForGroup(widget.group.id);
    final orderedSets = _orderedSets(data, sets);

    // [요청 반영: "전체" 탭 제거] 선택된 탭이 없거나(최초 진입) 설비군을
    // 바꿔 더 이상 유효하지 않으면, 공통(기본) 문서를 기본 선택으로
    // 되돌린다(공통 문서가 없으면 정렬된 목록의 첫 번째 문서).
    if (_tab == null || !sets.any((s) => s.id == _tab)) {
      final fallback = orderedSets.isEmpty ? null : orderedSets.first;
      _tab = fallback?.id;
    }

    // [요청 반영: 공통/고유 항목 자동 판별 — 중복 로직 없음] 그룹 전체
    // 통계(헤더 카드)는 항상 top-level mergedItemsForGroup() 하나로 계산해,
    // 좌측 사이드바 항목 수 배지와 반드시 동일한 숫자를 쓰도록 한다.
    final merged = mergedItemsForGroup(data, widget.group.id);
    final commonCount = merged.where((m) => m.set.customerId == null).length;
    final specificCount = merged.length - commonCount;

    InspectionTemplateSet? selectedSet;
    if (_tab != null) {
      final matches = sets.where((s) => s.id == _tab);
      selectedSet = matches.isEmpty ? null : matches.first;
    }

    var baseForTab = selectedSet == null
        ? merged
        : _itemsForSet(data, selectedSet);
    if (_search.trim().isNotEmpty) {
      final q = _search.trim().toLowerCase();
      baseForTab = baseForTab
          .where((m) => m.item.title.toLowerCase().contains(q))
          .toList();
    }
    // [참고 이미지 반영] 카테고리 필터 칩 옆에 "그 카테고리에 몇 개 항목이
    // 있는지" 숫자를 보여준다. 검색어는 반영하되(검색 결과 기준 집계),
    // 카테고리 자기 자신의 필터는 적용하지 않은 baseForTab을 기준으로 센다.
    final categoryCounts = <ItemCategory, int>{};
    for (final m in baseForTab) {
      final c = itemCategoryForTemplateId(m.item.id);
      categoryCounts[c] = (categoryCounts[c] ?? 0) + 1;
    }

    var filtered = baseForTab;
    if (_categoryFilter != null) {
      filtered = filtered
          .where((m) => itemCategoryForTemplateId(m.item.id) == _categoryFilter)
          .toList();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _headerCard(
          context,
          data,
          sets,
          commonCount,
          specificCount,
          selectedSet,
        ),
        const SizedBox(height: 10),
        _toolbar(
          context,
          data,
          sets,
          orderedSets,
          baseForTab.length,
          categoryCounts,
        ),
        const SizedBox(height: 8),
        Expanded(
          child: filtered.isEmpty
              ? Center(
                  child: Text(
                    merged.isEmpty ? '등록된 검사 항목이 없습니다.' : '조건에 맞는 항목이 없습니다.',
                    style: TextStyle(color: Colors.grey.shade600),
                  ),
                )
              : Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppColors.cardBorder),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _tableHeaderRow(),
                      const Divider(height: 1),
                      Expanded(
                        child: ListView.separated(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          itemCount: filtered.length,
                          separatorBuilder: (_, __) =>
                              Divider(height: 1, color: Colors.grey.shade200),
                          itemBuilder: (context, i) =>
                              _itemRow(context, data, filtered[i], i + 1),
                        ),
                      ),
                    ],
                  ),
                ),
        ),
      ],
    );
  }

  /// [양식(빈 체크시트) 다운로드] 실제 검사 없이 현재 항목 구성 그대로
  /// "입력값이 비어있는" PDF/Word 파일을 내려받는다(template_edit_screen.dart의
  /// 동일 패턴 재사용). 양식 탭을 고르면 그 문서를 바로 다운로드할 수 있게 한다.
  Future<void> _downloadBlankTemplate(
    BuildContext context,
    DataService data,
    InspectionTemplateSet set, {
    required bool pdf,
  }) async {
    final group = data.groupById(set.groupId);
    final customer = set.customerId == null
        ? null
        : data.customerById(set.customerId!);
    setState(() => _downloadingSetId = set.id);
    try {
      final blankSession = data.buildBlankSession(
        templateSet: set,
        groupName: group?.name ?? set.name,
        customerName: customer?.name ?? '',
      );
      if (pdf) {
        await DocumentExportService.exportAndShareBlankTemplatePdf(
          blankSession,
          revisionLabel: set.latestRevisionLabel,
        );
      } else {
        await DocumentExportService.exportAndShareBlankTemplateWord(
          blankSession,
          revisionLabel: set.latestRevisionLabel,
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('양식 다운로드 실패: $e')));
      }
    } finally {
      if (mounted) setState(() => _downloadingSetId = null);
    }
  }

  void _showDownloadSheet(
    BuildContext context,
    DataService data,
    InspectionTemplateSet set,
  ) {
    if (set.items.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('등록된 검사 항목이 없어 양식을 만들 수 없습니다.')),
      );
      return;
    }
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${set.name} 다운로드',
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 15,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '입력값이 비어있는 양식지(${set.items.length}개 항목)를 내려받습니다.',
                style: TextStyle(fontSize: 12.5, color: Colors.grey.shade600),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    _downloadBlankTemplate(context, data, set, pdf: true);
                  },
                  icon: const Icon(Icons.picture_as_pdf),
                  label: const Text('PDF로 다운로드'),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    _downloadBlankTemplate(context, data, set, pdf: false);
                  },
                  icon: const Icon(Icons.description),
                  label: const Text('Word로 다운로드'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _headerCard(
    BuildContext context,
    DataService data,
    List<InspectionTemplateSet> sets,
    int commonCount,
    int specificCount,
    InspectionTemplateSet? selectedSet,
  ) {
    final owners = sets.where((s) => s.customerId != null).toList();
    final titleText = selectedSet == null
        ? '${widget.group.name} 공통 양식 (기본 템플릿)'
        : selectedSet.name;
    // [정확성] 고객사 전용 문서는 "공통 항목 + 그 고객사 전용 항목"이
    // 병합되어 화면에 보이므로, 그 실제 병합 개수(_itemsForSet)를 써야
    // selectedSet.items.length(오버라이드 전용분만)보다 정확하다.
    final subtitleText = selectedSet == null
        ? '공통 항목 $commonCount개 · 고객사 전용 $specificCount개 · 총 ${commonCount + specificCount}개'
        : '총 ${_itemsForSet(data, selectedSet).length}개 항목 · ${selectedSet.customerId == null ? '공통(기본) 문서' : '고객사 전용 문서'}';
    // [요청 반영] 참고 이미지처럼 제목 바로 아래에 현재 선택된 양식의
    // 최신 리비전 번호 + 개정 일자를 "Rev. E12 · 2026.06.01" 형태로 덧붙인다.
    // 선택된 양식이 없거나(전체 보기) 개정 이력이 아직 없으면 생략한다.
    // [버그 수정] revNo 자체에 이미 "Rev. E12" 접두어가 포함되어 있어,
    // 여기서 "Rev. "를 한 번 더 붙이면 "Rev. Rev. E12"로 중복 표시되는
    // 문제가 있었다. revNo를 그대로 쓴다.
    final revisionLabel = selectedSet?.latestRevision;
    final revisionText = revisionLabel == null
        ? null
        : '${revisionLabel.revNo} · ${revisionLabel.date}';
    // [요청 반영] "사용 고객사"를 "01 SEC" 같은 짧은 배지로 함께 보여준다.
    // 이 설비군에 실제로 설비 호기가 있거나 전용 양식을 가진 고객사만 표시.
    final usingCustomers = data.customersForGroup(widget.group.id);
    final downloading =
        selectedSet != null && _downloadingSetId == selectedSet.id;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(
                  Icons.description,
                  color: AppColors.primary,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      titleText,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          subtitleText,
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey.shade600,
                          ),
                        ),
                        if (revisionText != null) ...[
                          Text(
                            '|',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey.shade400,
                            ),
                          ),
                          Text(
                            revisionText,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: Colors.grey.shade700,
                            ),
                          ),
                        ],
                        if (usingCustomers.isNotEmpty) ...[
                          Text(
                            '|',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey.shade400,
                            ),
                          ),
                          Text(
                            '사용 고객사',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey.shade600,
                            ),
                          ),
                          for (final c in usingCustomers)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 1,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.grey.shade100,
                                borderRadius: BorderRadius.circular(4),
                                border: Border.all(
                                  color: Colors.grey.shade300,
                                ),
                              ),
                              child: Text(
                                _customerLabel(c),
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.grey.shade700,
                                ),
                              ),
                            ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              // [요청 반영] "그 구분(탭)을 선택할 때 중간에 제목 우측에 양식
              // 다운로드 버튼" — "전체"(병합 보기)가 아니라 실제 양식(문서)
              // 탭을 선택했을 때만 그 문서를 바로 내려받을 수 있게 한다.
              if (selectedSet != null) ...[
                const SizedBox(width: 10),
                OutlinedButton.icon(
                  onPressed: downloading
                      ? null
                      : () => _showDownloadSheet(context, data, selectedSet),
                  icon: downloading
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.download, size: 16),
                  label: const Text('양식 다운로드'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.primary,
                    side: BorderSide(
                      color: AppColors.primary.withValues(alpha: 0.4),
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 10),
          Text(
            '이 양식을 쓰는 범위',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: Colors.grey.shade500,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _folderChip(
                label: '공통(기본) · 모든 고객사',
                filled: true,
                color: AppColors.primary,
              ),
              for (final c in data.customers)
                if (owners.any((s) => s.customerId == c.id))
                  _folderChip(
                    label: '${_customerLabel(c)} 전용',
                    filled: true,
                    color: AppColors.accentDark,
                  ),
              _addOverrideDropdown(context, data, owners),
            ],
          ),
        ],
      ),
    );
  }

  Widget _folderChip({
    required String label,
    required bool filled,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: filled ? color.withValues(alpha: 0.12) : Colors.transparent,
        border: Border.all(
          color: filled ? color.withValues(alpha: 0.4) : Colors.grey.shade300,
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          color: filled ? color : Colors.grey.shade600,
        ),
      ),
    );
  }

  /// [요청 반영] 전용 양식이 없는 고객사들을 체크박스/칩으로 여러 개
  /// 늘어놓던 방식(지저분함) 대신, 드롭다운 하나로 "어느 고객사 전용
  /// 양식을 새로 만들지" 고르게 한다.
  Widget _addOverrideDropdown(
    BuildContext context,
    DataService data,
    List<InspectionTemplateSet> owners,
  ) {
    final candidates = data.customers
        .where((c) => !owners.any((s) => s.customerId == c.id))
        .toList();
    if (candidates.isEmpty) return const SizedBox.shrink();
    return Container(
      height: 30,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        border: Border.all(color: Colors.grey.shade300),
        borderRadius: BorderRadius.circular(20),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<Customer>(
          isDense: true,
          icon: const Icon(Icons.add, size: 14, color: Colors.grey),
          hint: const Text(
            '고객사 전용 양식 추가',
            style: TextStyle(fontSize: 11.5, color: Colors.grey),
          ),
          items: candidates
              .map(
                (c) => DropdownMenuItem(
                  value: c,
                  child: Text(
                    _customerLabel(c),
                    style: const TextStyle(fontSize: 12.5),
                  ),
                ),
              )
              .toList(),
          onChanged: (c) {
            if (c != null) _createOverride(context, data, c);
          },
        ),
      ),
    );
  }

  Widget _toolbar(
    BuildContext context,
    DataService data,
    List<InspectionTemplateSet> sets,
    List<InspectionTemplateSet> orderedSets,
    int totalCount,
    Map<ItemCategory, int> categoryCounts,
  ) {
    // [요청 반영: 탭 디자인 통일] 문서 선택 탭(공통/SKH 전용 등)이 진한
    // 색으로 꽉 채워진 버튼이라 바로 아래 카테고리 필터 칩(테두리만 있는
    // 연한 스타일)과 디자인이 서로 달라 보였다. 둘 다 같은 outline-pill
    // 스타일(선택 시 연한 배경 + 테두리 + 진한 글자)로 통일한다.
    Widget tab(String label, String value, int count) {
      final selected = _tab == value;
      return Padding(
        padding: const EdgeInsets.only(right: 6),
        child: InkWell(
          onTap: () => setState(() => _tab = value),
          borderRadius: BorderRadius.circular(16),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
            decoration: BoxDecoration(
              color: selected
                  ? AppColors.primary.withValues(alpha: 0.1)
                  : Colors.transparent,
              border: Border.all(
                color: selected ? AppColors.primary : Colors.grey.shade300,
              ),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Text(
              '$label $count',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: selected ? AppColors.primary : Colors.grey.shade600,
              ),
            ),
          ),
        ),
      );
    }

    // [참고 이미지 반영] "전체 18 / 외관검사 9 / H/W 4 / S/W 3 / Process 2"처럼
    // 카테고리 라벨 옆에 해당 카테고리의 실제 항목 개수를 보여준다. 탭/검색
    // 필터는 반영하되(baseForTab 기준) 카테고리 자기 자신의 필터는 적용하지
    // 않은 categoryCounts를 그대로 쓴다(중복 계산 없음).
    Widget categoryChip(String label, ItemCategory? value) {
      final selected = _categoryFilter == value;
      final count = value == null ? totalCount : (categoryCounts[value] ?? 0);
      return Padding(
        padding: const EdgeInsets.only(right: 6),
        child: InkWell(
          onTap: () => setState(() => _categoryFilter = value),
          borderRadius: BorderRadius.circular(16),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
            decoration: BoxDecoration(
              color: selected
                  ? AppColors.primary.withValues(alpha: 0.1)
                  : Colors.transparent,
              border: Border.all(
                color: selected ? AppColors.primary : Colors.grey.shade300,
              ),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Text(
              '$label $count',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: selected ? AppColors.primary : Colors.grey.shade600,
              ),
            ),
          ),
        ),
      );
    }

    // [여백 정리 반영] 탭 바 / 검색+추가 버튼 / 카테고리 필터를 세 줄로
    // 늘어놓던 기존 레이아웃은 줄 사이 간격(10px×2)이 쌓여 전체적으로
    // 헐렁해 보였다. 탭 바와 검색+추가 버튼을 한 줄(Row)에 합치고, 남은
    // 줄 사이 간격도 줄여 더 조밀하게 정리한다.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final s in orderedSets)
                      tab(
                        _tabLabelForSet(data, s),
                        s.id,
                        _itemsForSet(data, s).length,
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 10),
            SizedBox(
              width: 200,
              height: 36,
              child: TextField(
                onChanged: (v) => setState(() => _search = v),
                decoration: InputDecoration(
                  isDense: true,
                  hintText: '항목명 검색',
                  prefixIcon: const Icon(Icons.search, size: 18),
                  contentPadding: const EdgeInsets.symmetric(vertical: 4),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(color: Colors.grey.shade300),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            ElevatedButton.icon(
              onPressed: () => _addItem(context, data, sets),
              icon: const Icon(Icons.add, size: 16),
              label: const Text('항목 추가'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            categoryChip('전체', null),
            categoryChip(
              itemCategoryLabel(ItemCategory.appearance),
              ItemCategory.appearance,
            ),
            categoryChip(itemCategoryLabel(ItemCategory.hw), ItemCategory.hw),
            categoryChip(itemCategoryLabel(ItemCategory.sw), ItemCategory.sw),
            categoryChip(
              itemCategoryLabel(ItemCategory.process),
              ItemCategory.process,
            ),
          ],
        ),
      ],
    );
  }

  // [디자인 반영: 제안 이미지의 테이블 헤더] "No. / 카테고리 / 검수
  // 항목명 / 적용 양식 수 / 상태(적용범위)" 컬럼 제목을 목록 맨 위에 고정
  // 표시한다. _itemRow와 동일한 좌우 폭 배분을 맞춰야 컬럼이 깔끔히
  // 정렬되므로, 두 위젯이 같은 레이아웃 상수를 공유한다(_itemRow 참고).
  Widget _tableHeaderRow() {
    Widget cell(String text, {TextAlign align = TextAlign.left}) => Text(
      text,
      textAlign: align,
      style: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w800,
        color: Colors.grey.shade500,
      ),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          const SizedBox(width: 26, child: Text('No.')),
          const SizedBox(width: 72, child: Text('구분')),
          const SizedBox(width: 10),
          Expanded(child: cell('검수 항목명')),
          const SizedBox(width: 10),
          SizedBox(width: 72, child: cell('적용 양식 수', align: TextAlign.center)),
          const SizedBox(width: 10),
          SizedBox(width: 110, child: cell('적용범위', align: TextAlign.center)),
          const SizedBox(width: 4),
          // [정렬 수정] 이전에는 고정폭(118)만 비워뒀는데, 실제 버튼 3개의
          // 렌더링 폭이 그 값과 정확히 일치하지 않아 "적용 양식 수"/
          // "적용범위" 컬럼이 헤더와 어긋나 보이는 문제가 있었다. _itemRow와
          // 완전히 동일한 위젯을 투명(보이지 않지만 공간은 차지)하게 배치해
          // 폭을 픽셀 단위로 정확히 일치시킨다.
          Visibility(
            visible: false,
            maintainSize: true,
            maintainAnimation: true,
            maintainState: true,
            child: _rowActionButtons(
              onPreview: () {},
              onDelete: () {},
              onEdit: () {},
            ),
          ),
        ],
      ),
    );
  }

  /// 행 맨 끝의 미리보기/삭제/수정 버튼 묶음. 실제 행(_itemRow)과 헤더의
  /// 투명 플레이스홀더(_tableHeaderRow)가 똑같은 위젯 트리를 공유해야
  /// 폭이 정확히 일치하므로 하나의 함수로 통일한다(중복 코드 방지).
  Widget _rowActionButtons({
    required VoidCallback onPreview,
    required VoidCallback onDelete,
    required VoidCallback onEdit,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: '미리보기 (Word/PDF 형태)',
          icon: const Icon(Icons.visibility_outlined, size: 18),
          color: Colors.grey.shade500,
          onPressed: onPreview,
        ),
        IconButton(
          tooltip: '삭제',
          icon: const Icon(Icons.delete_outline, size: 18, color: Colors.grey),
          onPressed: onDelete,
        ),
        OutlinedButton.icon(
          onPressed: onEdit,
          icon: const Icon(Icons.edit_outlined, size: 15),
          label: const Text('수정'),
          style: OutlinedButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            minimumSize: const Size(0, 32),
            textStyle: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
            ),
            side: BorderSide(color: Colors.grey.shade300),
          ),
        ),
      ],
    );
  }

  // [요청 반영: 행 레이아웃 재구성] "항목명 앞에는 H/W·외관검사·공정 같은
  // 구분(대분류) 태그, 항목명 뒤에는 어디까지 적용되는지 보여주는 적용범위
  // 배지, 행 맨 끝에는 수정 버튼"이라는 지침에 맞춰 순서를 바꾼다. 기존의
  // "공통/설비별"(고객사 범위) + "ATM/VAC 공통"(설비군 횡단 범위) 배지 두
  // 개를 "적용범위" 한 자리로 통합해 보여준다: 설비군 Pool에 걸쳐 공유되는
  // 항목이면 "ATM 전체 적용"/"ATM·VAC 일부" 식으로, 아니면 기존처럼
  // "전체 공통"(공통 양식) 또는 "OOO 전용"(고객사 전용)으로 표시한다.
  //
  // [디자인 반영] 제안 이미지의 "항목명 아래 설명 한 줄"을 살려, item.description
  // 이 있으면 제목 바로 아래 작은 회색 글씨로 보여준다. 또한 "적용 양식 수"
  // 컬럼을 추가하되, 값은 반드시 appliedFormCount()(실제 양식 개수)로 계산해
  // "항목 개수를 양식 개수인 것처럼 보여주던" 제안 이미지의 실수를 피한다.
  Widget _itemRow(
    BuildContext context,
    DataService data,
    _MergedItem m,
    int no,
  ) {
    final isCommon = m.set.customerId == null;
    final customerName = isCommon
        ? null
        : data.customerById(m.set.customerId!)?.name ?? m.set.customerId;
    final category = itemCategoryForTemplateId(m.item.id);
    // [요청 반영: 공통/고유 항목 통합 관리] 별도 "공통 양식 (ATM/VAC)" 화면
    // 없이, 이 화면 하나에서 ATM/VAC 여러 설비군에 걸쳐 공유되는 항목인지
    // 바로 알 수 있도록 적용범위 배지에 반영한다.
    final commonPool = data.commonPoolItemByTemplateItemId(m.item.id);
    final formCount = appliedFormCount(data, m);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          SizedBox(
            width: 26,
            child: Text(
              '$no',
              style: TextStyle(fontSize: 12, color: Colors.grey.shade500),
            ),
          ),
          // 1) 맨 앞: 구분(대분류) 태그 — H/W · 외관검사 · S/W · Process
          SizedBox(
            width: 72,
            child: Align(
              alignment: Alignment.centerLeft,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: itemCategoryColor(category).withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  itemCategoryLabel(category),
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: itemCategoryColor(category),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          // 2) 항목명 + (있으면) 설명 한 줄
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  m.item.title,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
                if (m.item.description.trim().isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      m.item.description,
                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.grey.shade500,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          // 3) 적용 양식 수 — 항목 개수가 아니라 "진짜 양식(문서) 개수".
          SizedBox(
            width: 72,
            child: Text(
              '$formCount개',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
            ),
          ),
          const SizedBox(width: 10),
          // 4) 적용범위 배지 — 몇 개 설비군/어느 고객사까지 적용되는지
          // 한눈에. ATM/VAC Pool 공유 항목이면 hub 아이콘 + "ATM 전체 적용"
          // 식으로, 아니면 기존처럼 "전체 공통"/고객사명.
          SizedBox(
            width: 110,
            child: Align(
              alignment: Alignment.center,
              child: _scopeBadge(data, m, isCommon, customerName, commonPool),
            ),
          ),
          const SizedBox(width: 4),
          // 5) 맨 끝: 수정(대표) 버튼 + 미리보기/삭제는 보조 아이콘으로.
          // [요청 반영] 미리보기는 입력 폼이 아니라 실제 Word/PDF 출력
          // 레이아웃 그대로 보여준다. 전체 화면 전환 대신 작은 팝업 창으로
          // 빠르게 띄운다(showItemDocumentPreviewDialog). 헤더의 투명
          // 플레이스홀더와 폭을 정확히 맞추기 위해 _rowActionButtons를
          // 공유한다.
          _rowActionButtons(
            onPreview: () => showItemDocumentPreviewDialog(
              context,
              item: m.item,
              groupName: m.set.name,
            ),
            onDelete: () => _deleteItem(context, data, m),
            onEdit: () => _editItem(context, data, m),
          ),
        ],
      ),
    );
  }

  /// 적용범위 배지 — "전체"라는 모호한 단어가 설비군 범위(이 설비군 안에서
  /// 공통) 배지와 Pool 범위(여러 설비군에 걸쳐 공통) 배지에 똑같이 쓰여
  /// 혼동을 준다는 지적에 따라, 범위가 서로 다르다는 걸 라벨에서 바로
  /// 구분할 수 있게 한다:
  ///  - 이 설비군(예: LPRR) 안에서만 공통인 항목 → "{설비군코드} 공통"
  ///    (예: "LPRR 공통", "RPNA 공통") — ATM/VAC Pool과 무관.
  ///  - ATM/VAC 공통 Pool에 연결되어 여러 설비군(LR·LPRR·RPNA 등)에 걸쳐
  ///    공유되는 항목 → "{ATM|VAC} 설비군 공통" (Pool에 연결된 설비군
  ///    전부에 적용되면 이 라벨, 일부만 연결돼 있으면 "일부 적용").
  Widget _scopeBadge(
    DataService data,
    _MergedItem m,
    bool isCommon,
    String? customerName,
    CommonInspectionItem? commonPool,
  ) {
    if (commonPool != null) {
      final linkedGroups = data.groupsForCommonPool(commonPool.poolId);
      final allLinked =
          linkedGroups.length <= 1 ||
          linkedGroups.every((g) => commonPool.linkedGroupIds.contains(g.id));
      // [참고 이미지 반영] "ATM 설비군 공통"처럼 길게 풀어 쓰던 라벨을
      // "ATM·설비군"으로 더 짧고 깔끔하게 표시한다(일부만 연결된 경우는
      // 여전히 "일부 적용"으로 구분).
      final label = allLinked
          ? '${commonPoolShortName(commonPool.poolId)}·설비군'
          : '${commonPoolShortLabel(commonPool.poolId)} 일부 적용';
      return Tooltip(
        message:
            '${commonPoolLabel(commonPool.poolId)} · ${groupsForCommonPool(data, commonPool.poolId)} 설비군 공유',
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: AppColors.primary.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: AppColors.primary.withValues(alpha: 0.3)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // [요청 반영] 적용범위 배지 앞의 마크(아이콘) 제거 — 텍스트만
              // 표시한다.
              Text(
                label,
                style: const TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
        ),
      );
    }
    final groupCode = widget.group.code.trim().isNotEmpty
        ? widget.group.code.trim()
        : widget.group.name;
    // [요청 반영] "공통"이 실제로는 특정 고객사(대부분 SEC) 기준 양식일
    // 때, 테이블 배지에서도 "MP(SEC) 공통"처럼 그 고객사를 함께 밝힌다.
    final commonCustomer = isCommon
        ? _commonDocCustomerCode(data, m.set)
        : null;
    final label = isCommon
        ? (commonCustomer == null
              ? '$groupCode 공통'
              : '$groupCode($commonCustomer) 공통')
        : '${customerName ?? '-'} 전용';
    final color = isCommon ? AppColors.ok : AppColors.accentDark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w800,
          color: color,
        ),
        overflow: TextOverflow.ellipsis,
      ),
    );
  }

  Future<void> _createOverride(
    BuildContext context,
    DataService data,
    Customer c,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('고객사 전용 양식 생성'),
        content: Text(
          '"${c.name}" 전용 양식을 새로 만들까요?\n만든 뒤 "항목 추가"에서 이 고객사 범위로 항목을 추가할 수 있습니다.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('취소'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('생성'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await data.saveTemplateSet(
        InspectionTemplateSet(
          id: 'tpl_${widget.group.id}_${c.id}',
          groupId: widget.group.id,
          customerId: c.id,
          name: '${widget.group.name} (${c.name}) 검수 양식',
          items: [],
        ),
      );
    }
  }

  Future<void> _addItem(
    BuildContext context,
    DataService data,
    List<InspectionTemplateSet> sets,
  ) async {
    InspectionTemplateSet? target = await _pickScope(context, sets);
    if (target == null || !context.mounted) return;

    const uuid = Uuid();
    final newItem = InspectionItemTemplate(
      id: 'item_${uuid.v4().substring(0, 8)}',
      order:
          (target.items.isEmpty
              ? 0
              : target.items
                    .map((e) => e.order)
                    .reduce((a, b) => a > b ? a : b)) +
          1,
      title: '새 검사 항목',
      shortTitle: '새 항목',
      type: InspectionItemType.simpleOkNg,
    );
    final result = await Navigator.of(context).push<InspectionItemTemplate>(
      MaterialPageRoute(
        builder: (_) => ItemEditScreen(item: newItem, isNew: true),
      ),
    );
    if (result != null) {
      // [버그 수정: 개정 이력 미기록] copyWith 없이 생성자로 재구성하면
      // revisionHistory가 유실되므로, 개정 이력을 자동 기록하는
      // saveTemplateSetWithRevision()을 사용한다.
      await data.saveTemplateSetWithRevision(
        target.copyWith(items: [...target.items, result]),
        content: '"${result.title}" 항목 추가',
      );
    }
  }

  /// "공통(기본)" 또는 이미 생성된 고객사 전용 양식 중 어디에 항목을
  /// 추가할지 고르는 다이얼로그.
  Future<InspectionTemplateSet?> _pickScope(
    BuildContext context,
    List<InspectionTemplateSet> sets,
  ) async {
    if (sets.length == 1) return sets.first;
    return showDialog<InspectionTemplateSet>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('어느 범위에 추가할까요?'),
        children: [
          for (final s in sets)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, s),
              child: Text(s.customerId == null ? '공통(기본) - 전체 적용' : s.name),
            ),
        ],
      ),
    );
  }

  /// [요청 반영: 공통/고유 항목 통합 관리] 항목을 수정한 뒤, 그 항목이
  /// ATM/VAC 공통 Pool에 속해 있으면(=다른 설비군들과 공유 중) "전체에
  /// 반영할지" 먼저 확인한다. 승인하면 saveCommonPoolItem으로 연결된 모든
  /// 설비군 양식에 횡전개하고, 거부(이 설비군만 저장)하거나애초에 공통
  /// 항목이 아니면 지금까지처럼 이 양식(set)에만 저장한다.
  Future<void> _editItem(
    BuildContext context,
    DataService data,
    _MergedItem m,
  ) async {
    final result = await Navigator.of(context).push<InspectionItemTemplate>(
      MaterialPageRoute(
        builder: (_) => ItemEditScreen(item: m.item, isNew: false),
      ),
    );
    if (result == null) return;

    final commonPool = data.commonPoolItemByTemplateItemId(m.item.id);
    if (commonPool != null && context.mounted) {
      final linkedGroupNames = groupsForCommonPool(data, commonPool.poolId);
      final linkedCount = commonPool.linkedGroupIds.isEmpty
          ? data.groupsForCommonPool(commonPool.poolId).length
          : commonPool.linkedGroupIds.length;
      final choice = await showDialog<_CommonEditChoice>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('공통 항목 수정'),
          content: Text(
            '이 항목은 ${commonPoolLabel(commonPool.poolId)} 계열 $linkedCount개 '
            '설비군($linkedGroupNames)이 공유 중입니다.\n전체 설비군에 반영하시겠습니까?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, _CommonEditChoice.thisOnly),
              child: const Text('이 설비군만 저장'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, _CommonEditChoice.all),
              child: const Text('전체 반영'),
            ),
          ],
        ),
      );
      if (choice == null) return;
      if (choice == _CommonEditChoice.all) {
        await data.saveCommonPoolItem(
          commonPool.copyWith(item: result),
          revisionContent: '${result.title} 항목 내용 수정',
        );
        return;
      }
      // "이 설비군만 저장" → 아래 일반 저장 경로로 계속 진행.
    }

    final items = [...m.set.items];
    final idx = items.indexWhere((e) => e.id == m.item.id);
    if (idx >= 0) items[idx] = result;
    // [버그 수정: 개정 이력 미기록] 아래 동일.
    await data.saveTemplateSetWithRevision(
      m.set.copyWith(items: items),
      content: '"${result.title}" 항목 내용 수정',
    );
  }

  Future<void> _deleteItem(
    BuildContext context,
    DataService data,
    _MergedItem m,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('항목 삭제'),
        content: Text('"${m.item.title}" 항목을 삭제하시겠습니까?'),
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
    if (confirmed == true) {
      final items = [...m.set.items]..removeWhere((e) => e.id == m.item.id);
      // [버그 수정: 개정 이력 미기록] 아래 동일.
      await data.saveTemplateSetWithRevision(
        m.set.copyWith(items: items),
        content: '"${m.item.title}" 항목 삭제',
      );
    }
  }
}

class _MergedItem {
  final InspectionItemTemplate item;
  final InspectionTemplateSet set;
  _MergedItem(this.item, this.set);
}

/// 우측 통계 패널의 "제·개정 이력 (최근)" 카드에서, 개정 이력 한 줄이 어느
/// 양식(공통/고객사별)에서 온 것인지 함께 표시하기 위한 묶음.
class _RevisionWithSet {
  final InspectionTemplateSet set;
  final RevisionEntry entry;
  _RevisionWithSet(this.set, this.entry);
}

/// 공통 Pool 항목 수정 시 "이 설비군만 저장" vs "전체 반영" 선택지.
enum _CommonEditChoice { thisOnly, all }
