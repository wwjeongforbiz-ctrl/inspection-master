import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/inspection_result.dart';
import '../services/data_service.dart';
import '../theme/app_theme.dart';
import '../utils/item_category.dart';
import 'item_detail_screen.dart';
import 'complete_screen.dart';

/// 태블릿 가로/넓은 화면 판단 기준폭. 이 값 이상이면 목록+상세를 한 화면에
/// 나란히 보여주는 master-detail 분할 레이아웃을 사용한다.
const double kTabletBreakpoint = 780;

class ChecklistScreen extends StatefulWidget {
  final String sessionId;
  const ChecklistScreen({super.key, required this.sessionId});

  @override
  State<ChecklistScreen> createState() => _ChecklistScreenState();
}

/// 목록 렌더링용 엔트리: 카테고리 구분 헤더 또는 실제 항목 인덱스
class _ListEntry {
  final ItemCategory? category; // null이면 헤더가 아니라 항목
  final int? itemIndex;
  const _ListEntry.header(this.category) : itemIndex = null;
  const _ListEntry.item(this.itemIndex) : category = null;
}

class _ChecklistScreenState extends State<ChecklistScreen> {
  int? _selectedIndex;

  /// 항목 목록을 순서(order) 그대로 두되, 대분류가 바뀌는 지점에 구분 헤더를 삽입한다.
  List<_ListEntry> _groupedEntries(InspectionSession session) {
    final entries = <_ListEntry>[];
    ItemCategory? lastCategory;
    for (var i = 0; i < session.items.length; i++) {
      final cat = itemCategoryForTemplateId(session.items[i].templateId);
      if (cat != lastCategory) {
        entries.add(_ListEntry.header(cat));
        lastCategory = cat;
      }
      entries.add(_ListEntry.item(i));
    }
    return entries;
  }

  @override
  Widget build(BuildContext context) {
    final data = context.watch<DataService>();
    final session = data.sessionById(widget.sessionId);

    if (session == null) {
      return const Scaffold(body: Center(child: Text('검사 세션을 찾을 수 없습니다.')));
    }

    // 현재 진행중(다음에 수행할) 항목의 인덱스
    int activeIndex = session.items.indexWhere((e) => !e.completed);
    if (activeIndex == -1) activeIndex = session.items.length - 1;

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= kTabletBreakpoint;
        return Scaffold(
          backgroundColor: AppColors.bg,
          appBar: _navyAppBar(context, session),
          body: SafeArea(
            top: false,
            child: isWide
                ? _wideLayout(context, session, data, activeIndex)
                : _narrowLayout(context, session, data, activeIndex),
          ),
        );
      },
    );
  }

  // ---- 좁은 화면(모바일): 목록만 표시, 탭하면 상세 화면으로 push ----
  Widget _narrowLayout(
    BuildContext context,
    InspectionSession session,
    DataService data,
    int activeIndex,
  ) {
    final entries = _groupedEntries(session);
    return Column(
      children: [
        _progressHeader(session),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
            itemCount: entries.length,
            itemBuilder: (context, i) {
              final entry = entries[i];
              if (entry.category != null) {
                return _categoryHeader(
                  entry.category!,
                  topPad: i == 0 ? 0 : 14,
                );
              }
              final index = entry.itemIndex!;
              final item = session.items[index];
              final isActive = index == activeIndex && !item.completed;
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _itemTile(
                  context,
                  session,
                  item,
                  index,
                  isActive,
                  selected: false,
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => ItemDetailScreen(
                          sessionId: session.id,
                          itemIndex: index,
                        ),
                      ),
                    );
                  },
                ),
              );
            },
          ),
        ),
        _bottomBar(context, session, data),
      ],
    );
  }

  Widget _categoryHeader(ItemCategory category, {double topPad = 14}) {
    final color = itemCategoryColor(category);
    return Padding(
      padding: EdgeInsets.fromLTRB(2, topPad, 2, 8),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(
            itemCategoryLabel(category),
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w800,
              fontSize: 13,
              letterSpacing: 0.3,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Divider(color: color.withValues(alpha: 0.3), height: 1),
          ),
        ],
      ),
    );
  }

  // ---- 넓은 화면(태블릿 가로): 좌측 목록 + 우측 상세 분할 뷰 ----
  Widget _wideLayout(
    BuildContext context,
    InspectionSession session,
    DataService data,
    int activeIndex,
  ) {
    final selected = (_selectedIndex ?? activeIndex).clamp(
      0,
      session.items.length - 1,
    );
    final entries = _groupedEntries(session);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          width: 340,
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border(
                right: BorderSide(color: AppColors.cardBorder, width: 1),
              ),
            ),
            child: Column(
              children: [
                _progressHeader(session),
                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(10, 10, 10, 14),
                    itemCount: entries.length,
                    itemBuilder: (context, i) {
                      final entry = entries[i];
                      if (entry.category != null) {
                        return _categoryHeader(
                          entry.category!,
                          topPad: i == 0 ? 0 : 14,
                        );
                      }
                      final index = entry.itemIndex!;
                      final item = session.items[index];
                      final isActive = index == activeIndex && !item.completed;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: _itemTile(
                          context,
                          session,
                          item,
                          index,
                          isActive,
                          selected: index == selected,
                          onTap: () => setState(() => _selectedIndex = index),
                        ),
                      );
                    },
                  ),
                ),
                _bottomBar(context, session, data),
              ],
            ),
          ),
        ),
        Expanded(
          child: ItemDetailScreen(
            key: ValueKey('detail_$selected'),
            sessionId: session.id,
            itemIndex: selected,
            embedded: true,
            onIndexChanged: (i) => setState(() => _selectedIndex = i),
          ),
        ),
      ],
    );
  }

  PreferredSizeWidget _navyAppBar(
    BuildContext context,
    InspectionSession session,
  ) {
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
                    '${session.groupName} 검수 (${session.partLabel})',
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
                    '설비 : ${session.equipSerial}',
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

  Widget _progressHeader(InspectionSession session) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      color: Colors.white,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '전체 진행률 ${session.doneCount}/${session.totalCount} (${(session.progress * 100).round()}%)',
            style: const TextStyle(
              fontSize: 13,
              color: Colors.black87,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: session.progress,
              minHeight: 8,
              backgroundColor: Colors.grey.shade200,
              color: AppColors.ok,
            ),
          ),
        ],
      ),
    );
  }

  Widget _itemTile(
    BuildContext context,
    InspectionSession session,
    InspectionItemResult item,
    int index,
    bool isActive, {
    bool selected = false,
    required VoidCallback onTap,
  }) {
    Widget statusWidget;
    if (item.completed && !item.hasNg) {
      statusWidget = const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.check_circle, color: AppColors.ok, size: 18),
          SizedBox(width: 4),
          Text(
            'OK',
            style: TextStyle(
              color: AppColors.ok,
              fontWeight: FontWeight.w800,
              fontSize: 13,
            ),
          ),
        ],
      );
    } else if (item.completed && item.hasNg) {
      statusWidget = const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.error, color: AppColors.ng, size: 18),
          SizedBox(width: 4),
          Text(
            'NG',
            style: TextStyle(
              color: AppColors.ng,
              fontWeight: FontWeight.w800,
              fontSize: 13,
            ),
          ),
        ],
      );
    } else if (isActive) {
      statusWidget = const Text(
        '진행중',
        style: TextStyle(
          color: AppColors.primary,
          fontWeight: FontWeight.w700,
          fontSize: 13,
        ),
      );
    } else {
      statusWidget = Text(
        '대기',
        style: TextStyle(
          color: Colors.grey.shade500,
          fontWeight: FontWeight.w600,
          fontSize: 13,
        ),
      );
    }

    final badgeColor = item.completed
        ? (item.hasNg ? AppColors.ng : AppColors.ok)
        : (isActive ? AppColors.primary : AppColors.pending);
    final badgeTextColor = (!item.completed && !isActive)
        ? AppColors.pendingText
        : Colors.white;

    return Material(
      color: selected
          ? AppColors.primary.withValues(alpha: 0.08)
          : (isActive ? AppColors.selectedBg : Colors.white),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected
                  ? AppColors.primary
                  : (isActive
                        ? AppColors.primary.withValues(alpha: 0.4)
                        : AppColors.cardBorder),
              width: selected ? 1.6 : 1,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 32,
                height: 32,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: badgeColor,
                  shape: BoxShape.circle,
                ),
                child: Text(
                  '${index + 1}',
                  style: TextStyle(
                    color: badgeTextColor,
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  item.shortTitle,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14.5,
                    color: isActive ? AppColors.primary : Colors.black87,
                  ),
                ),
              ),
              statusWidget,
              const SizedBox(width: 4),
              const Icon(Icons.chevron_right, color: Colors.grey, size: 20),
            ],
          ),
        ),
      ),
    );
  }

  Widget _bottomBar(
    BuildContext context,
    InspectionSession session,
    DataService data,
  ) {
    final allDone =
        session.doneCount == session.totalCount && session.totalCount > 0;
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
            Expanded(
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  side: BorderSide(color: Colors.grey.shade400),
                  foregroundColor: Colors.grey.shade700,
                ),
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.history, size: 18),
                label: const Text('이전 기록 보기'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: allDone
                  ? ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                      ),
                      onPressed: () async {
                        session.completedAt = DateTime.now();
                        await data.updateSession(session);
                        if (context.mounted) {
                          Navigator.of(context).pushReplacement(
                            MaterialPageRoute(
                              builder: (_) =>
                                  CompleteScreen(sessionId: session.id),
                            ),
                          );
                        }
                      },
                      icon: const Icon(Icons.done_all),
                      label: const Text('검사 완료'),
                    )
                  : ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                      ),
                      onPressed: () async {
                        await data.updateSession(session);
                        if (context.mounted) Navigator.of(context).pop();
                      },
                      icon: const Icon(Icons.save_outlined),
                      label: const Text('임시 저장'),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
