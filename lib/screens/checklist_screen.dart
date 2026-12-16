import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/inspection_result.dart';
import '../services/data_service.dart';
import '../services/document_export_service.dart';
import '../theme/app_theme.dart';
import '../utils/item_category.dart';
import 'item_detail_screen.dart';
import 'complete_screen.dart';
import 'signature_screen.dart';
import 'summary_screen.dart';

/// 태블릿 가로/넓은 화면 판단 기준폭. 이 값 이상이면 목록+상세를 한 화면에
/// 나란히 보여주는 master-detail 분할 레이아웃을 사용한다.
const double kTabletBreakpoint = 780;

/// [서명/Summary 메뉴 요청 반영] 태블릿 분할 화면(_wideLayout)에서 현재
/// 선택된 항목이 일반 검수 항목이 아니라 "서명"/"Summary" 메뉴임을 나타내는
/// 음수 sentinel 값. 실제 항목 인덱스(0 이상)와 절대 겹치지 않는다.
const int kSignatureEntryIndex = -1;
const int kSummaryEntryIndex = -2;

class ChecklistScreen extends StatefulWidget {
  final String sessionId;
  // [수정] 완료된 이력을 "검수 화면 보기"로 들어올 때는 다음 미완료 항목이
  // 없어(전부 완료) 항상 마지막 항목이 선택되어 버리는 문제가 있었다.
  // true로 전달하면 완료 여부와 무관하게 첫 번째 항목부터 보여준다.
  final bool startFromFirst;
  const ChecklistScreen({
    super.key,
    required this.sessionId,
    this.startFromFirst = false,
  });

  @override
  State<ChecklistScreen> createState() => _ChecklistScreenState();
}

/// 목록 렌더링용 엔트리: 섹션 구분 헤더 / 실제 항목 인덱스 / 서명·Summary
/// 가상 메뉴 항목. [headerTemplateId]는 헤더가 대표하는 첫 항목의
/// templateId로, 이를 통해 PART 라벨/부제목/색상을 결정한다 (원본 문서
/// 기반 항목은 PART I~VI, 그 외 간이 데모 템플릿은 기존 4-카테고리로 표시).
/// [isSignature]/[isSummary]가 true면 session.items와 무관한 고정 메뉴
/// (서명/Summary)이며, "PART I 외관검사" 등 실제 검수 항목 목록보다 항상
/// 앞에 표시된다(요청 반영).
class _ListEntry {
  final String? headerTemplateId; // null이면 헤더가 아니라 항목
  final int? itemIndex;
  final bool isSignature;
  final bool isSummary;
  const _ListEntry.header(this.headerTemplateId)
    : itemIndex = null,
      isSignature = false,
      isSummary = false;
  const _ListEntry.item(this.itemIndex)
    : headerTemplateId = null,
      isSignature = false,
      isSummary = false;
  const _ListEntry.signature()
    : headerTemplateId = null,
      itemIndex = null,
      isSignature = true,
      isSummary = false;
  const _ListEntry.summary()
    : headerTemplateId = null,
      itemIndex = null,
      isSignature = false,
      isSummary = true;
}

class _ChecklistScreenState extends State<ChecklistScreen> {
  int? _selectedIndex;
  bool _exportingPdf = false;
  bool _exportingWord = false;

  Future<void> _exportPdf(InspectionSession session, DataService data) async {
    setState(() => _exportingPdf = true);
    try {
      await DocumentExportService.exportAndSharePdf(
        session,
        equipModel: data.unitById(session.equipUnitId)?.customerModel,
        // [요청 반영, Rev. 관리 A안] 세션이 사용한 양식의 최신 개정 이력을
        // 바닥글 Rev. 표기에 반영한다(없으면 기본값으로 자동 폴백).
        revisionLabel: data
            .templateSetById(session.templateSetId)
            ?.latestRevisionLabel,
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('PDF 출력 실패: $e')));
      }
    } finally {
      if (mounted) setState(() => _exportingPdf = false);
    }
  }

  Future<void> _exportWord(InspectionSession session, DataService data) async {
    setState(() => _exportingWord = true);
    try {
      await DocumentExportService.exportAndShareWord(
        session,
        equipModel: data.unitById(session.equipUnitId)?.customerModel,
        revisionLabel: data
            .templateSetById(session.templateSetId)
            ?.latestRevisionLabel,
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Word 출력 실패: $e')));
      }
    } finally {
      if (mounted) setState(() => _exportingWord = false);
    }
  }

  void _showExportSheet(InspectionSession session, DataService data) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '중간 검수 결과 출력',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '현재까지 완료된 항목(${session.doneCount}/${session.totalCount})을 기준으로 PDF/Word 문서를 생성합니다.',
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
                    onPressed: _exportingPdf
                        ? null
                        : () {
                            Navigator.of(ctx).pop();
                            _exportPdf(session, data);
                          },
                    icon: _exportingPdf
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.picture_as_pdf),
                    label: Text(_exportingPdf ? 'PDF 생성 중...' : 'PDF 출력'),
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: _exportingWord
                        ? null
                        : () {
                            Navigator.of(ctx).pop();
                            _exportWord(session, data);
                          },
                    icon: _exportingWord
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.description),
                    label: Text(_exportingWord ? 'Word 생성 중...' : 'Word 출력'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// 항목 목록을 순서(order) 그대로 두되, 섹션(PART 또는 카테고리)이 바뀌는
  /// 지점에 구분 헤더를 삽입한다. (요청 c: 원본 문서 기반 항목은 PART 단위로
  /// 그룹핑하여 원본 문서의 목차 구조와 일치시킨다)
  List<_ListEntry> _groupedEntries(InspectionSession session) {
    // [요청 반영] "PART I 외관검사"보다 앞에 서명/Summary 메뉴를 고정으로
    // 보여준다.
    final entries = <_ListEntry>[
      const _ListEntry.signature(),
      const _ListEntry.summary(),
    ];
    String? lastGroupKey;
    for (var i = 0; i < session.items.length; i++) {
      final templateId = session.items[i].templateId;
      final groupKey = sectionGroupKeyForTemplateId(templateId);
      if (groupKey != lastGroupKey) {
        entries.add(_ListEntry.header(templateId));
        lastGroupKey = groupKey;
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

    // 현재 진행중(다음에 수행할) 항목의 인덱스. 단, [startFromFirst]가 true면
    // (완료된 이력을 "검수 화면 보기"로 열 때) 모든 항목이 이미 완료되어 있어
    // indexWhere가 -1(=마지막 항목)을 반환하므로, 항상 첫 항목(0)부터 보여준다.
    int activeIndex;
    if (widget.startFromFirst) {
      activeIndex = 0;
    } else {
      activeIndex = session.items.indexWhere((e) => !e.completed);
      if (activeIndex == -1) activeIndex = session.items.length - 1;
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= kTabletBreakpoint;
        return Scaffold(
          backgroundColor: AppColors.bg,
          appBar: _navyAppBar(context, session, data),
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
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
            itemCount: entries.length,
            itemBuilder: (context, i) {
              final entry = entries[i];
              if (entry.isSignature) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 9),
                  child: _menuTile(
                    icon: Icons.edit_document,
                    label: '서명',
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) =>
                              SignatureScreen(sessionId: session.id),
                        ),
                      );
                    },
                  ),
                );
              }
              if (entry.isSummary) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 9),
                  child: _menuTile(
                    icon: Icons.fact_check_outlined,
                    label: 'Summary',
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => SummaryScreen(sessionId: session.id),
                        ),
                      );
                    },
                  ),
                );
              }
              if (entry.headerTemplateId != null) {
                return _categoryHeader(
                  entry.headerTemplateId!,
                  topPad: i == 0 ? 0 : 16,
                );
              }
              final index = entry.itemIndex!;
              final item = session.items[index];
              final isActive = index == activeIndex && !item.completed;
              return Padding(
                padding: const EdgeInsets.only(bottom: 9),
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

  /// 섹션 구분 헤더. [templateId]가 가리키는 항목이 원본 문서 기반(rtp_*)이면
  /// "PART I" 등 원본 PART 라벨을 주 타이틀로, 카테고리 설명을 부제목으로
  /// 함께 표시한다 (요청 c). 간이 데모 템플릿은 기존처럼 4-카테고리 라벨만
  /// 표시한다. [dark]가 true면 태블릿 다크 사이드바 배경에 맞춰 색상을
  /// 밝게 보정해 대비를 확보한다.
  Widget _categoryHeader(
    String templateId, {
    double topPad = 14,
    bool dark = false,
  }) {
    final category = itemCategoryForTemplateId(templateId);
    final baseColor = itemCategoryColor(category);
    final color = dark ? Color.lerp(baseColor, Colors.white, 0.42)! : baseColor;
    final partLabel = partLabelForTemplateId(templateId);
    final partDesc = partDescriptionForTemplateId(templateId);
    final title = partLabel ?? itemCategoryLabel(category);
    return Padding(
      padding: EdgeInsets.fromLTRB(2, topPad, 2, 9),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 7),
          Text(
            title,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w800,
              fontSize: 12.5,
              letterSpacing: 0.6,
            ),
          ),
          if (partLabel != null && partDesc != null) ...[
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                partDesc,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: dark
                      ? AppColors.darkTextSecondary
                      : color.withValues(alpha: 0.75),
                  fontWeight: FontWeight.w600,
                  fontSize: 11,
                  letterSpacing: 0.2,
                ),
              ),
            ),
          ],
          const SizedBox(width: 8),
          Expanded(
            child: Divider(
              color: dark
                  ? AppColors.darkBorder
                  : color.withValues(alpha: 0.28),
              height: 1,
            ),
          ),
        ],
      ),
    );
  }

  /// [서명/Summary 메뉴 요청 반영] "PART I 외관검사"보다 앞에 보이는 고정
  /// 메뉴(서명/Summary) 타일. 번호 배지/OK·NG 상태 표시가 있는 일반
  /// 검수 항목 타일(_itemTile)과 달리, 완료 여부 개념이 없는 메뉴이므로
  /// 아이콘 + 라벨만 간결하게 보여준다. [dark]가 true면 태블릿 다크
  /// 사이드바 배경에 맞춘 색상을 사용한다.
  Widget _menuTile({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    bool selected = false,
    bool dark = false,
  }) {
    final Color tileBg;
    final Color borderColor;
    if (selected) {
      tileBg = dark
          ? AppColors.accent.withValues(alpha: 0.14)
          : AppColors.primary.withValues(alpha: 0.08);
      borderColor = dark ? AppColors.accent : AppColors.primary;
    } else {
      tileBg = dark ? Colors.transparent : Colors.white;
      borderColor = dark ? AppColors.darkBorder : AppColors.cardBorder;
    }
    final fgColor = dark ? AppColors.accent : AppColors.primary;
    return Material(
      color: tileBg,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: borderColor, width: selected ? 1.6 : 1),
          ),
          child: Row(
            children: [
              Icon(icon, size: 20, color: fgColor),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                    color: dark ? Colors.white : Colors.black87,
                  ),
                ),
              ),
              Icon(
                Icons.chevron_right,
                color: dark ? AppColors.darkTextSecondary : Colors.grey,
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ---- 넓은 화면(태블릿 가로): 좌측 다크 패널 목록 + 우측 상세 분할 뷰 ----
  // 태블릿 버전은 모바일과 시각적으로 구분되는 프리미엄 다크 사이드바를 사용한다.
  Widget _wideLayout(
    BuildContext context,
    InspectionSession session,
    DataService data,
    int activeIndex,
  ) {
    // [서명/Summary 메뉴 요청 반영] _selectedIndex가 kSignatureEntryIndex/
    // kSummaryEntryIndex(음수 sentinel)이면 서명/Summary 화면을 그대로
    // 선택 유지하고, 그 외(null 또는 일반 항목 인덱스)에는 기존처럼 실제
    // 항목 범위로 clamp한다.
    final rawSelected = _selectedIndex ?? activeIndex;
    final selected =
        (rawSelected == kSignatureEntryIndex ||
            rawSelected == kSummaryEntryIndex)
        ? rawSelected
        : rawSelected.clamp(0, session.items.length - 1);
    final entries = _groupedEntries(session);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          width: 352,
          child: Container(
            decoration: const BoxDecoration(
              color: AppColors.darkSurface,
              border: Border(
                right: BorderSide(color: AppColors.accentDark, width: 1.4),
              ),
            ),
            child: Column(
              children: [
                _progressHeader(session, dark: true),
                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(12, 12, 12, 14),
                    itemCount: entries.length,
                    itemBuilder: (context, i) {
                      final entry = entries[i];
                      if (entry.isSignature) {
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 9),
                          child: _menuTile(
                            icon: Icons.edit_document,
                            label: '서명',
                            dark: true,
                            selected: selected == kSignatureEntryIndex,
                            onTap: () => setState(
                              () => _selectedIndex = kSignatureEntryIndex,
                            ),
                          ),
                        );
                      }
                      if (entry.isSummary) {
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 9),
                          child: _menuTile(
                            icon: Icons.fact_check_outlined,
                            label: 'Summary',
                            dark: true,
                            selected: selected == kSummaryEntryIndex,
                            onTap: () => setState(
                              () => _selectedIndex = kSummaryEntryIndex,
                            ),
                          ),
                        );
                      }
                      if (entry.headerTemplateId != null) {
                        return _categoryHeader(
                          entry.headerTemplateId!,
                          topPad: i == 0 ? 0 : 16,
                          dark: true,
                        );
                      }
                      final index = entry.itemIndex!;
                      final item = session.items[index];
                      final isActive = index == activeIndex && !item.completed;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 9),
                        child: _itemTile(
                          context,
                          session,
                          item,
                          index,
                          isActive,
                          selected: index == selected,
                          dark: true,
                          onTap: () => setState(() => _selectedIndex = index),
                        ),
                      );
                    },
                  ),
                ),
                _bottomBar(context, session, data, dark: true),
              ],
            ),
          ),
        ),
        Expanded(child: _wideDetailPanel(session, selected)),
      ],
    );
  }

  /// 태블릿 분할 화면 우측 패널. 선택된 엔트리가 서명/Summary 메뉴면 해당
  /// 화면을, 일반 항목이면 기존처럼 ItemDetailScreen을 embedded로 보여준다.
  Widget _wideDetailPanel(InspectionSession session, int selected) {
    if (selected == kSignatureEntryIndex) {
      return SignatureScreen(
        key: const ValueKey('detail_signature'),
        sessionId: session.id,
        embedded: true,
      );
    }
    if (selected == kSummaryEntryIndex) {
      return SummaryScreen(
        key: const ValueKey('detail_summary'),
        sessionId: session.id,
        embedded: true,
      );
    }
    return ItemDetailScreen(
      key: ValueKey('detail_$selected'),
      sessionId: session.id,
      itemIndex: selected,
      embedded: true,
      onIndexChanged: (i) => setState(() => _selectedIndex = i),
    );
  }

  PreferredSizeWidget _navyAppBar(
    BuildContext context,
    InspectionSession session,
    DataService data,
  ) {
    return PreferredSize(
      preferredSize: const Size.fromHeight(60),
      child: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [AppColors.primary, AppColors.primaryLight],
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
          ),
          border: Border(
            bottom: BorderSide(color: AppColors.accentDark, width: 2),
          ),
        ),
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
                      letterSpacing: 0.2,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                IconButton(
                  tooltip: '중간 검수 결과 출력 (PDF / Word)',
                  icon: const Icon(Icons.ios_share, color: Colors.white),
                  onPressed: () => _showExportSheet(session, data),
                ),
                Container(
                  margin: const EdgeInsets.only(right: 12),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.accent.withValues(alpha: 0.22),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: AppColors.accent.withValues(alpha: 0.55),
                    ),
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

  /// 진행률 헤더. [dark]가 true면 태블릿 다크 사이드바용 스타일(골드 진행바)을 사용한다.
  Widget _progressHeader(InspectionSession session, {bool dark = false}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      decoration: BoxDecoration(
        color: dark ? AppColors.darkSurfaceAlt : Colors.white,
        border: Border(
          bottom: BorderSide(
            color: dark ? AppColors.darkBorder : AppColors.cardBorder,
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '전체 진행률 ${session.doneCount}/${session.totalCount} (${(session.progress * 100).round()}%)',
            style: TextStyle(
              fontSize: 13,
              color: dark ? Colors.white : Colors.black87,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.2,
            ),
          ),
          const SizedBox(height: 9),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: session.progress,
              minHeight: 8,
              backgroundColor: dark
                  ? AppColors.darkBorder
                  : Colors.grey.shade200,
              color: dark ? AppColors.accent : AppColors.ok,
            ),
          ),
        ],
      ),
    );
  }

  /// 항목 타일. [dark]가 true면 태블릿 다크 사이드바 배경에 맞춘 색상 조합을 사용한다.
  Widget _itemTile(
    BuildContext context,
    InspectionSession session,
    InspectionItemResult item,
    int index,
    bool isActive, {
    bool selected = false,
    bool dark = false,
    required VoidCallback onTap,
  }) {
    final activeTextColor = dark ? AppColors.accent : AppColors.primary;
    Widget statusWidget;
    if (item.completed && !item.hasNg) {
      statusWidget = const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.check_circle, color: AppColors.ok, size: 17),
          SizedBox(width: 4),
          Text(
            'OK',
            style: TextStyle(
              color: AppColors.ok,
              fontWeight: FontWeight.w800,
              fontSize: 12.5,
            ),
          ),
        ],
      );
    } else if (item.completed && item.hasNg) {
      statusWidget = const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.error, color: AppColors.ng, size: 17),
          SizedBox(width: 4),
          Text(
            'NG',
            style: TextStyle(
              color: AppColors.ng,
              fontWeight: FontWeight.w800,
              fontSize: 12.5,
            ),
          ),
        ],
      );
    } else if (isActive) {
      statusWidget = Text(
        '진행중',
        style: TextStyle(
          color: activeTextColor,
          fontWeight: FontWeight.w700,
          fontSize: 12.5,
        ),
      );
    } else if (item.hasAnyInput) {
      // 다음 버튼이 비활성화되어 넘어가지 못했더라도, 이미 입력을 시작한
      // 항목은 "대기"가 아니라 "진행중"으로 표시한다.
      statusWidget = Text(
        '진행중',
        style: TextStyle(
          color: dark
              ? AppColors.accent.withValues(alpha: 0.85)
              : AppColors.primary.withValues(alpha: 0.75),
          fontWeight: FontWeight.w700,
          fontSize: 12.5,
        ),
      );
    } else {
      statusWidget = Text(
        '대기',
        style: TextStyle(
          color: dark ? AppColors.darkTextSecondary : Colors.grey.shade500,
          fontWeight: FontWeight.w600,
          fontSize: 12.5,
        ),
      );
    }

    final isInProgress = isActive || (!item.completed && item.hasAnyInput);
    final badgeColor = item.completed
        ? (item.hasNg ? AppColors.ng : AppColors.ok)
        : (isActive
              ? activeTextColor
              : (item.hasAnyInput ? activeTextColor : AppColors.pending));
    final badgeTextColor = (!item.completed && !isInProgress)
        ? AppColors.pendingText
        : Colors.white;

    final Color tileBg;
    final Color borderColor;
    final double borderWidth;
    if (selected) {
      tileBg = dark
          ? AppColors.accent.withValues(alpha: 0.14)
          : AppColors.primary.withValues(alpha: 0.08);
      borderColor = dark ? AppColors.accent : AppColors.primary;
      borderWidth = 1.6;
    } else if (isActive) {
      tileBg = dark ? AppColors.darkSurfaceAlt : AppColors.selectedBg;
      borderColor = dark
          ? AppColors.accent.withValues(alpha: 0.45)
          : AppColors.primary.withValues(alpha: 0.4);
      borderWidth = 1;
    } else {
      tileBg = dark ? Colors.transparent : Colors.white;
      borderColor = dark ? AppColors.darkBorder : AppColors.cardBorder;
      borderWidth = 1;
    }

    return Material(
      color: tileBg,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: borderColor, width: borderWidth),
            boxShadow: (!dark && (isActive || selected))
                ? [
                    BoxShadow(
                      color: AppColors.primary.withValues(alpha: 0.08),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                  ]
                : null,
          ),
          child: Row(
            children: [
              Container(
                width: 30,
                height: 30,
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
                    fontSize: 12.5,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  item.shortTitle,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                    color: isActive
                        ? activeTextColor
                        : (dark ? Colors.white : Colors.black87),
                  ),
                ),
              ),
              statusWidget,
              const SizedBox(width: 4),
              Icon(
                Icons.chevron_right,
                color: dark ? AppColors.darkTextSecondary : Colors.grey,
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 하단 액션 바. [dark]가 true면 태블릿 다크 사이드바 배경(버튼은 골드 포인트)으로 렌더링.
  Widget _bottomBar(
    BuildContext context,
    InspectionSession session,
    DataService data, {
    bool dark = false,
  }) {
    final allDone =
        session.doneCount == session.totalCount && session.totalCount > 0;
    // [수정] 검사 이력에서 "상세 보기"로 들어온 이미 완료된 세션은, 여기서
    // 다시 "검사 완료"를 눌러 completedAt(완료 일시)이 현재 시각으로
    // 덮어써지면 안 된다. 완료된 세션은 "완료 정보 보기" 버튼으로 바꿔
    // 기존 완료일시를 그대로 둔 채 요약/서명 화면만 보여준다.
    final alreadyCompleted = session.isCompleted;
    final actionColor = dark ? AppColors.accentDark : AppColors.primary;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
      decoration: BoxDecoration(
        color: dark ? AppColors.darkSurface : Colors.white,
        border: dark
            ? const Border(top: BorderSide(color: AppColors.darkBorder))
            : null,
        boxShadow: dark
            ? null
            : [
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
                  side: BorderSide(
                    color: dark ? AppColors.darkBorder : Colors.grey.shade400,
                  ),
                  foregroundColor: dark
                      ? AppColors.darkTextSecondary
                      : Colors.grey.shade700,
                ),
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.history, size: 18),
                label: const Text('이전 기록 보기'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: alreadyCompleted
                  ? OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: actionColor),
                        foregroundColor: actionColor,
                      ),
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) =>
                                CompleteScreen(sessionId: session.id),
                          ),
                        );
                      },
                      icon: const Icon(Icons.task_alt, size: 18),
                      label: const Text('완료 정보 / 서명 보기'),
                    )
                  : allDone
                  ? ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: actionColor,
                        foregroundColor: Colors.white,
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
                        backgroundColor: actionColor,
                        foregroundColor: Colors.white,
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
