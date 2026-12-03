import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../../models/common_inspection_item.dart';
import '../../models/customer.dart';
import '../../models/equip.dart';
import '../../models/inspection_item_template.dart';
import '../../services/data_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/common_pool.dart';
import '../../utils/customer_order.dart';
import '../../utils/group_order.dart';
import '../../utils/item_category.dart';
import '../../widgets/app_shell.dart';
import '../../widgets/responsive_layout.dart';
import 'item_edit_screen.dart';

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
  return data
      .groupsForCommonPool(poolId)
      .map((g) => g.name)
      .join('·');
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
  // 선택된 설비군 내에서 보고 싶은 고객사(null = 전체). 설비군을 바꾸면
  // 초기화된다(요청 반영: "설비군을 선택하는 것에 따라 고객사를 선택").
  String? _customerFilter;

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
        _customerFilter = null;
      }
    }
    final selectedGroup = _selectedGroupId == null
        ? null
        : data.groupById(_selectedGroupId!);
    // 선택된 설비군을 실제로 사용하는 고객사 목록 (상단 탭에 표시).
    final groupCustomers = selectedGroup == null
        ? const <Customer>[]
        : data.customersForGroup(selectedGroup.id);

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
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: _customerTabsForGroup(groupCustomers),
                            ),
                            Expanded(
                              child: _GroupItemsPanel(
                                key: ValueKey(
                                  '${selectedGroup.id}|${_customerFilter ?? 'all'}',
                                ),
                                group: selectedGroup,
                                customerFilter: _customerFilter,
                              ),
                            ),
                          ],
                        ),
                ),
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
                    _customerFilter = null;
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

  // ---------------- 상단 고객사 탭 (선택된 설비군 기준) ----------------
  // [요청 반영] "고객사 선택에 따라 설비군 선택" → "설비군 선택에 따라
  // 고객사 선택"으로 흐름을 뒤집는다: 좌측에서 설비군을 먼저 고르면, 이
  // 설비군을 실제로 쓰는 고객사들만 상단 탭에 나타난다.
  Widget _customerTabsForGroup(List<Customer> groupCustomers) {
    Widget tab(String label, bool selected, VoidCallback onTap) {
      return InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          margin: const EdgeInsets.only(right: 6),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          decoration: BoxDecoration(
            color: selected
                ? AppColors.primary
                : AppColors.primary.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: selected ? Colors.white : AppColors.primary,
            ),
          ),
        ),
      );
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          tab(
            '전체',
            _customerFilter == null,
            () => setState(() => _customerFilter = null),
          ),
          for (final c in groupCustomers)
            tab(
              c.name,
              _customerFilter == c.id,
              () => setState(() => _customerFilter = c.id),
            ),
        ],
      ),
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

  Widget _sidebarGroupTile(BuildContext context, DataService data, EquipGroup g) {
    final selected = g.id == _selectedGroupId;
    final tplCount = data.templateSetsForGroup(g.id).length;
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
              child: Text(
                '$tplCount',
                style: const TextStyle(fontSize: 10.5),
              ),
            ),
          ],
        ),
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
        title: Text(g.name, style: const TextStyle(fontWeight: FontWeight.w700)),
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
  String? _customerFilter;

  @override
  Widget build(BuildContext context) {
    final data = context.watch<DataService>();
    final groupCustomers = data.customersForGroup(widget.group.id);
    return Scaffold(
      appBar: AppBar(title: Text('${widget.group.name} 검수 항목')),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
              child: _tabsRow(groupCustomers),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                child: _GroupItemsPanel(
                  key: ValueKey(_customerFilter ?? 'all'),
                  group: widget.group,
                  customerFilter: _customerFilter,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tabsRow(List<Customer> groupCustomers) {
    Widget tab(String label, bool selected, VoidCallback onTap) {
      return InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          margin: const EdgeInsets.only(right: 6),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          decoration: BoxDecoration(
            color: selected
                ? AppColors.primary
                : AppColors.primary.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: selected ? Colors.white : AppColors.primary,
            ),
          ),
        ),
      );
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          tab(
            '전체',
            _customerFilter == null,
            () => setState(() => _customerFilter = null),
          ),
          for (final c in groupCustomers)
            tab(
              c.name,
              _customerFilter == c.id,
              () => setState(() => _customerFilter = c.id),
            ),
        ],
      ),
    );
  }
}

/// 설비군 하나의 "공통(기본) + 고객사별 전용" 양식에 속한 검사 항목을 모두
/// 모아 하나의 목록으로 보여주고, 항목 단위로 추가/수정/삭제할 수 있는 패널.
/// [customerFilter]가 null이면 전체(공통+모든 고객사), 특정 고객사 id면
/// "공통 + 그 고객사 전용" 항목만 보여준다(요청 반영: 설비군 선택 → 고객사
/// 선택 흐름이므로, 상위에서 이미 설비군 기준으로 필터링된 고객사만 넘어온다).
class _GroupItemsPanel extends StatefulWidget {
  final EquipGroup group;
  final String? customerFilter;
  const _GroupItemsPanel({super.key, required this.group, this.customerFilter});

  @override
  State<_GroupItemsPanel> createState() => _GroupItemsPanelState();
}

class _GroupItemsPanelState extends State<_GroupItemsPanel> {
  String _tab = 'all'; // all / common / specific
  String _search = '';

  @override
  Widget build(BuildContext context) {
    final data = context.watch<DataService>();
    final allSets = data.templateSetsForGroup(widget.group.id);
    final sets = widget.customerFilter == null
        ? allSets
        : allSets
            .where(
              (s) => s.customerId == null || s.customerId == widget.customerFilter,
            )
            .toList();

    // [요청 반영: 공통/고유 항목 자동 판별] "제목과 내용이 완전히 동일한
    // 것만 공통 항목으로 가져가고, 조금이라도 다르면 고객사/설비군 고유
    // 항목으로 한다" — 고객사 전용 양식(customerId != null)에 들어있는
    // 항목이 공통(기본) 양식의 어느 항목과 내용(contentFingerprint)까지
    // 완전히 같으면 "공통 항목을 그대로 복사해 온 사본"으로 보고 중복
    // 표시하지 않는다(= 목록/개수에서 제외). 하나라도 다르면 그 고객사만의
    // 고유 항목으로 그대로 보여준다.
    final commonSet = allSets.firstWhere(
      (s) => s.customerId == null,
      orElse: () => InspectionTemplateSet(
        id: '',
        groupId: widget.group.id,
        name: '',
        items: const [],
      ),
    );
    final commonFingerprints = commonSet.items
        .map((it) => it.contentFingerprint)
        .toSet();

    final merged = <_MergedItem>[];
    for (final s in sets) {
      final isCommonSet = s.customerId == null;
      for (final it in s.items) {
        if (!isCommonSet && commonFingerprints.contains(it.contentFingerprint)) {
          // 공통 양식 항목과 완전히 동일한 내용 → 고객사 전용 양식 안의
          // 사본일 뿐이므로 목록에 중복으로 보여주지 않는다.
          continue;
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

    final commonCount = merged.where((m) => m.set.customerId == null).length;
    final specificCount = merged.length - commonCount;

    var filtered = merged;
    if (_tab == 'common') {
      filtered = filtered.where((m) => m.set.customerId == null).toList();
    } else if (_tab == 'specific') {
      filtered = filtered.where((m) => m.set.customerId != null).toList();
    }
    if (_search.trim().isNotEmpty) {
      final q = _search.trim().toLowerCase();
      filtered = filtered
          .where((m) => m.item.title.toLowerCase().contains(q))
          .toList();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _headerCard(context, data, sets, commonCount, specificCount),
        const SizedBox(height: 12),
        _toolbar(context, data, sets, merged.length, commonCount, specificCount),
        const SizedBox(height: 10),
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
                  child: ListView.separated(
                    padding: const EdgeInsets.all(4),
                    itemCount: filtered.length,
                    separatorBuilder: (_, __) =>
                        Divider(height: 1, color: Colors.grey.shade200),
                    itemBuilder: (context, i) =>
                        _itemRow(context, data, filtered[i], i + 1),
                  ),
                ),
        ),
      ],
    );
  }

  Widget _headerCard(
    BuildContext context,
    DataService data,
    List<InspectionTemplateSet> sets,
    int commonCount,
    int specificCount,
  ) {
    final owners = sets.where((s) => s.customerId != null).toList();
    return Container(
      padding: const EdgeInsets.all(16),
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
                      '${widget.group.name} 공통 양식 (기본 템플릿)',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '공통 항목 $commonCount개 · 고객사 전용 $specificCount개 · 총 ${commonCount + specificCount}개',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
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
    int total,
    int common,
    int specific,
  ) {
    Widget tab(String label, String value, int count) {
      final selected = _tab == value;
      return InkWell(
        onTap: () => setState(() => _tab = value),
        borderRadius: BorderRadius.circular(8),
        child: Container(
          margin: const EdgeInsets.only(right: 6),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: selected ? AppColors.primary : Colors.grey.shade100,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            '$label ($count)',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: selected ? Colors.white : Colors.black87,
            ),
          ),
        ),
      );
    }

    return Row(
      children: [
        tab('전체', 'all', total),
        tab('공통', 'common', common),
        tab('설비별', 'specific', specific),
        const Spacer(),
        SizedBox(
          width: 220,
          height: 38,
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
        const SizedBox(width: 10),
        ElevatedButton.icon(
          onPressed: () => _addItem(context, data, sets),
          icon: const Icon(Icons.add, size: 16),
          label: const Text('항목 추가'),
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

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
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
          Container(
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
          const SizedBox(width: 10),
          // 2) 항목명
          Expanded(
            child: Text(
              m.item.title,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 10),
          // 3) 항목명 뒤: 적용범위 배지 — 몇 개 설비군/어느 고객사까지
          // 적용되는지 한눈에. ATM/VAC Pool 공유 항목이면 hub 아이콘 +
          // "ATM 전체 적용" 식으로, 아니면 기존처럼 "전체 공통"/고객사명.
          _scopeBadge(data, m, isCommon, customerName, commonPool),
          const SizedBox(width: 4),
          // 4) 맨 끝: 수정(대표) 버튼 + 미리보기/삭제는 보조 아이콘으로.
          IconButton(
            tooltip: '미리보기',
            icon: const Icon(Icons.visibility_outlined, size: 18),
            color: Colors.grey.shade500,
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) =>
                    ItemEditScreen(item: m.item, isNew: false, readOnly: true),
              ),
            ),
          ),
          IconButton(
            tooltip: '삭제',
            icon: const Icon(Icons.delete_outline, size: 18, color: Colors.grey),
            onPressed: () => _deleteItem(context, data, m),
          ),
          OutlinedButton.icon(
            onPressed: () => _editItem(context, data, m),
            icon: const Icon(Icons.edit_outlined, size: 15),
            label: const Text('수정'),
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              minimumSize: const Size(0, 32),
              textStyle: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
              side: BorderSide(color: Colors.grey.shade300),
            ),
          ),
        ],
      ),
    );
  }

  /// 적용범위 배지 — ATM/VAC 공통 Pool 공유 항목이면 "ATM 전체 적용" 식으로
  /// hub 아이콘과 함께, 아니면 기존처럼 "전체 공통"(공통 양식 항목) 또는
  /// "OOO 전용"(고객사 전용 항목)으로 보여준다.
  Widget _scopeBadge(
    DataService data,
    _MergedItem m,
    bool isCommon,
    String? customerName,
    CommonInspectionItem? commonPool,
  ) {
    if (commonPool != null) {
      final linkedGroups = data.groupsForCommonPool(commonPool.poolId);
      final allLinked = linkedGroups.length <= 1 ||
          linkedGroups.every((g) => commonPool.linkedGroupIds.contains(g.id));
      final label = allLinked
          ? '${commonPoolShortLabel(commonPool.poolId)} 전체 적용'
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
              const Icon(Icons.hub, size: 11, color: AppColors.primary),
              const SizedBox(width: 3),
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
    final label = isCommon ? '전체 공통' : '${customerName ?? '-'} 전용';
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
              : target.items.map((e) => e.order).reduce((a, b) => a > b ? a : b)) +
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
      await data.saveTemplateSet(
        InspectionTemplateSet(
          id: target.id,
          groupId: target.groupId,
          customerId: target.customerId,
          name: target.name,
          items: [...target.items, result],
        ),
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
              onPressed: () =>
                  Navigator.pop(ctx, _CommonEditChoice.thisOnly),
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
    await data.saveTemplateSet(
      InspectionTemplateSet(
        id: m.set.id,
        groupId: m.set.groupId,
        customerId: m.set.customerId,
        name: m.set.name,
        items: items,
      ),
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
      await data.saveTemplateSet(
        InspectionTemplateSet(
          id: m.set.id,
          groupId: m.set.groupId,
          customerId: m.set.customerId,
          name: m.set.name,
          items: items,
        ),
      );
    }
  }
}

class _MergedItem {
  final InspectionItemTemplate item;
  final InspectionTemplateSet set;
  _MergedItem(this.item, this.set);
}

/// 공통 Pool 항목 수정 시 "이 설비군만 저장" vs "전체 반영" 선택지.
enum _CommonEditChoice { thisOnly, all }
