import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/common_inspection_item.dart';
import '../../models/inspection_item_template.dart';
import '../../services/data_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/item_category.dart';
import '../../widgets/app_shell.dart';
import 'item_document_preview_screen.dart';
import 'item_edit_screen.dart';

/// ATM/VAC 공통 Pool 전용 화면.
///
/// [요청 반영] "ATM 공통(48개)/VAC 공통(17개)을 따로 확인할 수 있는 카테고리가
/// 화면에 안 보인다"는 지적에 따라, 각 설비군 화면에 흩어져 배지로만 보이던
/// 공통 Pool 항목을 ATM/VAC 탭 하나에 모아 한눈에 보여준다. 여기서 항목을
/// 수정하면 DataService.saveCommonPoolItem()이 연결된 모든 설비군 양식에
/// 즉시 전파한다(기존 "양식 관리" 화면의 전체 반영 로직과 완전히 동일).
class CommonPoolScreen extends StatefulWidget {
  const CommonPoolScreen({super.key});

  @override
  State<CommonPoolScreen> createState() => _CommonPoolScreenState();
}

class _CommonPoolScreenState extends State<CommonPoolScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final data = context.watch<DataService>();
    final atmItems = data.commonPoolItemsForPool(CommonPoolId.atm);
    final vacItems = data.commonPoolItemsForPool(CommonPoolId.vac);

    final tabBar = Material(
      color: Colors.transparent,
      child: TabBar(
        controller: _tabController,
        isScrollable: true,
        labelColor: AppColors.primary,
        unselectedLabelColor: Colors.grey.shade500,
        indicatorColor: AppColors.accent,
        indicatorWeight: 3,
        labelStyle: const TextStyle(
          fontWeight: FontWeight.w700,
          fontSize: 13.5,
        ),
        tabs: [
          Tab(text: 'ATM 공통 (${atmItems.length})'),
          Tab(text: 'VAC 공통 (${vacItems.length})'),
        ],
      ),
    );

    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: AppColors.cardBorder),
          ),
          child: tabBar,
        ),
        const SizedBox(height: 14),
        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: [
              _PoolList(poolId: CommonPoolId.atm, items: atmItems),
              _PoolList(poolId: CommonPoolId.vac, items: vacItems),
            ],
          ),
        ),
      ],
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 860;
        if (isWide) {
          return DesktopScaffold(
            selected: AppSection.commonPool,
            title: '공통 양식 (ATM/VAC)',
            // [요청 반영] 좌측 네이비 메뉴와 본문이 바로 붙어 보기 답답
            // 하다는 지적에 따라, 다른 관리 화면과 동일하게 좌측에도
            // 28px 여백을 둔다.
            body: Padding(
              padding: const EdgeInsets.fromLTRB(28, 0, 28, 20),
              child: body,
            ),
          );
        }
        return Scaffold(
          backgroundColor: AppColors.bg,
          appBar: AppBar(title: const Text('공통 양식 (ATM/VAC)')),
          body: SafeArea(
            child: Padding(padding: const EdgeInsets.all(14), child: body),
          ),
        );
      },
    );
  }
}

/// 공통 Pool 한 계열(ATM 또는 VAC)의 항목 리스트.
class _PoolList extends StatelessWidget {
  final CommonPoolId poolId;
  final List<CommonInspectionItem> items;

  const _PoolList({required this.poolId, required this.items});

  @override
  Widget build(BuildContext context) {
    final data = context.watch<DataService>();
    final linkedGroups = data.groupsForCommonPool(poolId);
    final linkedGroupNames = linkedGroups.map((g) => g.name).join(' · ');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: AppColors.accentSoft,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            children: [
              const Icon(Icons.hub, size: 16, color: AppColors.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '여기서 수정하면 $linkedGroupNames ${linkedGroups.length}개 설비군의 '
                  '모든 양식(고객사 버전 포함)에 즉시 동일하게 반영됩니다.',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: items.isEmpty
              ? const Center(child: Text('등록된 공통 항목이 없습니다.'))
              : Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppColors.cardBorder),
                  ),
                  child: ListView.separated(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    itemCount: items.length,
                    separatorBuilder: (_, __) =>
                        Divider(height: 1, color: Colors.grey.shade200),
                    itemBuilder: (context, i) =>
                        _PoolItemRow(item: items[i], index: i + 1),
                  ),
                ),
        ),
      ],
    );
  }
}

class _PoolItemRow extends StatelessWidget {
  final CommonInspectionItem item;
  final int index;

  const _PoolItemRow({required this.item, required this.index});

  @override
  Widget build(BuildContext context) {
    final data = context.watch<DataService>();
    final category = itemCategoryForTemplateId(item.item.id);
    final usageCount = data.commonPoolItemUsageCount(item);
    final totalForms = item.setItemIds.length;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          SizedBox(
            width: 28,
            child: Text(
              '$index',
              style: TextStyle(fontSize: 12, color: Colors.grey.shade500),
            ),
          ),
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
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  item.item.title,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
                if (item.item.description.trim().isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      item.item.description,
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
          SizedBox(
            width: 92,
            child: Tooltip(
              message: item.setItemIds.keys.join(', '),
              child: Text(
                '$usageCount/$totalForms개 양식',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
              ),
            ),
          ),
          const SizedBox(width: 4),
          IconButton(
            tooltip: '미리보기 (Word/PDF 형태)',
            icon: const Icon(Icons.visibility_outlined, size: 18),
            color: Colors.grey.shade500,
            onPressed: () =>
                showItemDocumentPreviewDialog(context, item: item.item),
          ),
          OutlinedButton.icon(
            onPressed: () => _edit(context, data, item),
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
      ),
    );
  }

  /// 공통 Pool 항목 수정 — 항상 전체 반영(이 화면은 "공통 Pool 전용"이므로
  /// "이 설비군만 저장" 선택지는 양식 관리 화면 쪽에서만 제공한다).
  Future<void> _edit(
    BuildContext context,
    DataService data,
    CommonInspectionItem common,
  ) async {
    final result = await Navigator.of(context).push<InspectionItemTemplate>(
      MaterialPageRoute(
        builder: (_) => ItemEditScreen(item: common.item, isNew: false),
      ),
    );
    if (result == null) return;
    await data.saveCommonPoolItem(
      common.copyWith(item: result),
      revisionContent: '${result.title} 항목 내용 수정 (공통 Pool)',
    );
  }
}
