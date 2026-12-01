import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../../models/common_inspection_item.dart';
import '../../models/equip.dart';
import '../../models/inspection_item_template.dart';
import '../../services/data_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/common_pool.dart';
import '../../widgets/app_shell.dart';
import '../../widgets/responsive_layout.dart';
import 'item_edit_screen.dart';

/// ATM/VAC 공통 검수 항목 Pool 관리 화면.
///
/// [요청 반영] "검수 양식 관리 맨 위에 공통 양식 메뉴를 따로 빼서 항목명을
/// 만들고 ATM 공통 양식, VAC 공통 양식으로 메뉴를 뺀 다음 해당 공통 양식은
/// 아래 메뉴에 있는 설비군 양식에 연결되어 들어가는 걸로" — 사용자 확정 설계.
/// 여기서 공통 항목을 등록/수정하면 DataService.saveCommonPoolItem이 연결된
/// 모든 설비군 양식(공통 양식 + 고객사별 전용 양식 전부)에 즉시 복사-전파하고
/// 개정 이력도 함께 기록한다(외부 클라우드 동기화 없이 로컬에서 즉시 반영).
class CommonPoolScreen extends StatefulWidget {
  const CommonPoolScreen({super.key});

  @override
  State<CommonPoolScreen> createState() => _CommonPoolScreenState();
}

class _CommonPoolScreenState extends State<CommonPoolScreen> {
  CommonPoolId _pool = CommonPoolId.atm;
  String _search = '';

  @override
  Widget build(BuildContext context) {
    final data = context.watch<DataService>();
    final items = data.commonPoolItemsForPool(_pool);
    final filtered = _search.trim().isEmpty
        ? items
        : items
            .where(
              (c) => c.item.title.toLowerCase().contains(
                _search.trim().toLowerCase(),
              ),
            )
            .toList();
    final linkedGroups = data.groupsForCommonPool(_pool);

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= kWideScreenBreakpoint;
        final body = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _poolTabs(),
            const SizedBox(height: 12),
            _headerCard(context, data, linkedGroups, items.length),
            const SizedBox(height: 12),
            _toolbar(context, data, filtered.length),
            const SizedBox(height: 10),
            Expanded(
              child: filtered.isEmpty
                  ? Center(
                      child: Text(
                        items.isEmpty
                            ? '등록된 ${commonPoolShortLabel(_pool)} 항목이 없습니다.'
                            : '조건에 맞는 항목이 없습니다.',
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

        if (isWide) {
          return DesktopScaffold(
            selected: AppSection.commonPool,
            title: '공통 양식 (ATM/VAC)',
            body: body,
          );
        }
        return Scaffold(
          appBar: AppBar(title: const Text('공통 양식 (ATM/VAC)')),
          body: SafeArea(child: Padding(padding: const EdgeInsets.all(12), child: body)),
        );
      },
    );
  }

  // ---------------- 상단 ATM/VAC Pool 탭 ----------------
  Widget _poolTabs() {
    Widget tab(CommonPoolId p) {
      final selected = _pool == p;
      return InkWell(
        onTap: () => setState(() => _pool = p),
        borderRadius: BorderRadius.circular(8),
        child: Container(
          margin: const EdgeInsets.only(right: 8),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            color: selected ? AppColors.primary : AppColors.primary.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.hub,
                size: 16,
                color: selected ? Colors.white : AppColors.primary,
              ),
              const SizedBox(width: 6),
              Text(
                commonPoolLabel(p),
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: selected ? Colors.white : AppColors.primary,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Row(children: [tab(CommonPoolId.atm), tab(CommonPoolId.vac)]);
  }

  // ---------------- 안내/요약 카드 ----------------
  Widget _headerCard(
    BuildContext context,
    DataService data,
    List<EquipGroup> linkedGroups,
    int itemCount,
  ) {
    final groupNames = linkedGroups.map((g) => g.name).join(' · ');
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
                child: const Icon(Icons.hub, color: AppColors.primary, size: 20),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      commonPoolLabel(_pool),
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '공통 항목 $itemCount개 · 연결 설비군: ${groupNames.isEmpty ? '없음' : groupNames}',
                      style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.accentSoft.withValues(alpha: 0.5),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              '여기서 항목을 수정하면 연결된 설비군의 공통 양식 + 고객사별 전용 양식 전체에 '
              '같은 내용이 즉시 반영되고, 각 양식의 개정 이력에도 자동으로 한 줄씩 기록됩니다.',
              style: TextStyle(fontSize: 12, color: Colors.grey.shade700, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }

  Widget _toolbar(BuildContext context, DataService data, int count) {
    return Row(
      children: [
        Text(
          '총 $count개',
          style: TextStyle(fontSize: 12.5, color: Colors.grey.shade600, fontWeight: FontWeight.w600),
        ),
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
          onPressed: () => _addItem(context, data),
          icon: const Icon(Icons.add, size: 16),
          label: const Text('공통 항목 추가'),
        ),
      ],
    );
  }

  Widget _itemRow(
    BuildContext context,
    DataService data,
    CommonInspectionItem c,
    int no,
  ) {
    final usage = data.commonPoolItemUsageCount(c);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      child: Row(
        children: [
          SizedBox(
            width: 28,
            child: Text('$no', style: TextStyle(fontSize: 12, color: Colors.grey.shade500)),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: AppColors.accentDark.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              commonPoolShortLabel(c.poolId),
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w800,
                color: AppColors.accentDark,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              c.item.title,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          SizedBox(
            width: 110,
            child: Text(
              '적용 양식 $usage개',
              style: TextStyle(fontSize: 11.5, color: Colors.grey.shade600),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          IconButton(
            tooltip: '수정',
            icon: const Icon(Icons.edit, size: 18),
            onPressed: () => _editItem(context, data, c),
          ),
          IconButton(
            tooltip: '연결 설비군 설정',
            icon: const Icon(Icons.account_tree_outlined, size: 18),
            onPressed: () => _editLinkedGroups(context, data, c),
          ),
          IconButton(
            tooltip: '삭제',
            icon: const Icon(Icons.delete_outline, size: 18, color: Colors.grey),
            onPressed: () => _deleteItem(context, data, c),
          ),
        ],
      ),
    );
  }

  Future<void> _addItem(BuildContext context, DataService data) async {
    const uuid = Uuid();
    final defaultGroupIds = data
        .groupsForCommonPool(_pool)
        .map((g) => g.id)
        .toList();
    final newItem = InspectionItemTemplate(
      id: 'common_${_pool.name}_${uuid.v4().substring(0, 8)}',
      order: 1,
      title: '새 공통 검사 항목',
      shortTitle: '새 항목',
      type: InspectionItemType.simpleOkNg,
    );
    final result = await Navigator.of(context).push<InspectionItemTemplate>(
      MaterialPageRoute(builder: (_) => ItemEditScreen(item: newItem, isNew: true)),
    );
    if (result == null || !context.mounted) return;

    final common = CommonInspectionItem(
      id: 'cp_${uuid.v4().substring(0, 8)}',
      poolId: _pool,
      item: result,
      linkedGroupIds: defaultGroupIds,
    );
    await _saveWithRevisionDialog(context, data, common, isNew: true);
  }

  Future<void> _editItem(
    BuildContext context,
    DataService data,
    CommonInspectionItem c,
  ) async {
    final result = await Navigator.of(context).push<InspectionItemTemplate>(
      MaterialPageRoute(builder: (_) => ItemEditScreen(item: c.item, isNew: false)),
    );
    if (result == null || !context.mounted) return;
    await _saveWithRevisionDialog(context, data, c.copyWith(item: result));
  }

  /// 연결된 설비군 범위만 바꾸는 경우(항목 내용은 그대로) — 개정 이력에는
  /// "적용 범위 변경"으로 자동 기록한다.
  Future<void> _editLinkedGroups(
    BuildContext context,
    DataService data,
    CommonInspectionItem c,
  ) async {
    final candidates = data.groupsForCommonPool(c.poolId);
    final selected = {...c.linkedGroupIds};
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setStateDialog) => AlertDialog(
          title: const Text('연결 설비군 설정'),
          content: SizedBox(
            width: 360,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '이 공통 항목을 적용할 설비군을 선택하세요.',
                  style: TextStyle(fontSize: 12.5, color: Colors.grey.shade600),
                ),
                const SizedBox(height: 8),
                for (final g in candidates)
                  CheckboxListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    value: selected.contains(g.id),
                    title: Text(g.name),
                    onChanged: (v) => setStateDialog(() {
                      if (v == true) {
                        selected.add(g.id);
                      } else {
                        selected.remove(g.id);
                      }
                    }),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('취소')),
            TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('저장')),
          ],
        ),
      ),
    );
    if (result != true || !context.mounted) return;
    await data.saveCommonPoolItem(
      c.copyWith(linkedGroupIds: selected.toList()),
      revisionContent: '적용 범위(연결 설비군) 변경',
    );
  }

  /// 항목 저장 직전, 변경 내용(개정 사유)을 입력받아 saveCommonPoolItem을
  /// 호출한다. 신규 등록 시에는 연결 설비군도 함께 확인/조정할 수 있다.
  Future<void> _saveWithRevisionDialog(
    BuildContext context,
    DataService data,
    CommonInspectionItem common, {
    bool isNew = false,
  }) async {
    final candidates = data.groupsForCommonPool(common.poolId);
    final selected = {...common.linkedGroupIds};
    final contentCtrl = TextEditingController(
      text: isNew ? '공통 항목 "${common.item.title}" 신규 등록' : '공통 항목 "${common.item.title}" 수정',
    );

    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setStateDialog) => AlertDialog(
          title: Text(isNew ? '공통 항목 등록 및 반영' : '공통 항목 저장 및 전체 반영'),
          content: SizedBox(
            width: 380,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('적용 대상 설비군', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
                const SizedBox(height: 4),
                for (final g in candidates)
                  CheckboxListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    value: selected.contains(g.id),
                    title: Text(g.name),
                    onChanged: (v) => setStateDialog(() {
                      if (v == true) {
                        selected.add(g.id);
                      } else {
                        selected.remove(g.id);
                      }
                    }),
                  ),
                const SizedBox(height: 10),
                const Text('변경 내용', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
                const SizedBox(height: 4),
                TextField(
                  controller: contentCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    isDense: true,
                    hintText: '예: 검사 기준 문구 수정',
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('취소')),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(isNew ? '등록하고 전체 반영' : '저장하고 전체 반영'),
            ),
          ],
        ),
      ),
    );
    if (result != true) return;

    await data.saveCommonPoolItem(
      common.copyWith(linkedGroupIds: selected.toList()),
      revisionContent: contentCtrl.text.trim().isEmpty
          ? (isNew ? '공통 항목 신규 등록' : '공통 항목 수정')
          : contentCtrl.text.trim(),
    );

    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${selected.length}개 설비군 양식에 반영했습니다.')),
      );
    }
  }

  Future<void> _deleteItem(
    BuildContext context,
    DataService data,
    CommonInspectionItem c,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('공통 항목 삭제'),
        content: Text(
          '"${c.item.title}" 공통 항목을 삭제하시겠습니까?\n연결된 모든 설비군 양식에서도 함께 제거됩니다.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('취소')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('삭제', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await data.deleteCommonPoolItem(c.id);
    }
  }
}
