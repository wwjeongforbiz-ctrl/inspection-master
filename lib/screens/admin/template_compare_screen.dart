import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/equip.dart';
import '../../models/inspection_item_template.dart';
import '../../services/data_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/responsive_layout.dart';
import 'item_edit_screen.dart';

/// 요청(가독성 개선): 같은 설비군 안에 공통/고객사별 양식이 여러 개 있을 때,
/// 항목 "번호"가 달라도 실제 검사 내용(항목명·입력 구조)이 같은 항목이 많다
/// (예: RTS 전용 LR 양식의 "2.5 Gas Flow Test"와 CXMT LPRR 양식의
/// "2.5 Gas Flow Test"는 번호는 같은데 내용이 사실 다른 경우도 있고, 반대로
/// 번호가 전혀 다른 "2.38 TM Robot Parameter Check"/"TM Robot Parameter
/// Check" 같은 항목은 번호만 다르고 내용이 완전히 같을 수도 있다).
///
/// 이 화면은 같은 설비군의 두 양식(예: 공통 vs 고객사 전용, 또는 고객사 A vs
/// 고객사 B)을 나란히 놓고, 항목 제목에서 번호를 뗀 "핵심 이름"이 일치하는
/// 항목끼리 짝지어 "동일 / 일부 다름 / 이 양식에만 있음" 3가지 상태로
/// 배지를 붙여 한눈에 차이를 파악할 수 있게 한다. 번호(순번)가 다르다는
/// 이유만으로 다른 항목으로 취급하지 않는다(사용자 요청 반영).
class TemplateCompareScreen extends StatefulWidget {
  final EquipGroup group;
  const TemplateCompareScreen({super.key, required this.group});

  @override
  State<TemplateCompareScreen> createState() => _TemplateCompareScreenState();
}

class _TemplateCompareScreenState extends State<TemplateCompareScreen> {
  // 좌/우 드롭다운에서 선택된 "폴더" 식별자. null이면 공통(기본) 양식.
  String? _leftCustomerId;
  String? _rightCustomerId;
  bool _onlyDifferences = false;

  @override
  Widget build(BuildContext context) {
    final data = context.watch<DataService>();
    final folders = _folders(data);

    // 초기 선택값: 왼쪽은 공통(기본), 오른쪽은 첫 번째 고객사 전용 폴더
    // (있으면) 그렇지 않으면 공통 그대로.
    if (!_initialized) {
      _initialized = true;
      _leftCustomerId = null;
      final firstOwned = folders.firstWhere(
        (f) => f.customerId != null && f.ownTemplate != null,
        orElse: () => folders.first,
      );
      _rightCustomerId = firstOwned.customerId;
    }

    final left = _resolve(data, folders, _leftCustomerId);
    final right = _resolve(data, folders, _rightCustomerId);
    final rows = _buildComparisonRows(left.items, right.items);
    final visibleRows = _onlyDifferences
        ? rows.where((r) => r.status != _MatchStatus.identicalName).toList()
        : rows;

    final sameCount = rows.where((r) => r.status == _MatchStatus.identicalName).length;
    final diffCount = rows.where((r) => r.status == _MatchStatus.different).length;
    final leftOnlyCount = rows.where((r) => r.status == _MatchStatus.leftOnly).length;
    final rightOnlyCount = rows.where((r) => r.status == _MatchStatus.rightOnly).length;

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= kWideScreenBreakpoint;
        final body = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildPickerBar(context, folders, isWide),
            const SizedBox(height: 10),
            _buildSummaryBar(
              sameCount: sameCount,
              diffCount: diffCount,
              leftOnlyCount: leftOnlyCount,
              rightOnlyCount: rightOnlyCount,
              leftLabel: left.label,
              rightLabel: right.label,
            ),
            const SizedBox(height: 10),
            Expanded(
              child: visibleRows.isEmpty
                  ? const Center(child: Text('비교할 항목이 없습니다.'))
                  : ListView.separated(
                      itemCount: visibleRows.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 6),
                      itemBuilder: (context, i) => _ComparisonRowTile(
                        row: visibleRows[i],
                        leftLabel: left.label,
                        rightLabel: right.label,
                        onTapLeft: visibleRows[i].leftItem == null
                            ? null
                            : () => _openItem(context, visibleRows[i].leftItem!),
                        onTapRight: visibleRows[i].rightItem == null
                            ? null
                            : () => _openItem(context, visibleRows[i].rightItem!),
                      ),
                    ),
            ),
          ],
        );

        if (isWide) {
          return Scaffold(
            appBar: AppBar(
              title: Text('${widget.group.name} 양식 비교'),
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
            ),
            body: SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1200),
                    child: body,
                  ),
                ),
              ),
            ),
          );
        }
        return Scaffold(
          appBar: AppBar(title: Text('${widget.group.name} 양식 비교')),
          body: SafeArea(child: Padding(padding: const EdgeInsets.all(12), child: body)),
        );
      },
    );
  }

  bool _initialized = false;

  void _openItem(BuildContext context, InspectionItemTemplate item) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ItemEditScreen(item: item, isNew: false, readOnly: true),
      ),
    );
  }

  Widget _buildPickerBar(
    BuildContext context,
    List<_Folder> folders,
    bool isWide,
  ) {
    final dropdowns = Row(
      children: [
        Expanded(
          child: _folderDropdown(
            label: '왼쪽(기준)',
            value: _leftCustomerId,
            folders: folders,
            onChanged: (v) => setState(() => _leftCustomerId = v),
            color: AppColors.primary,
          ),
        ),
        const SizedBox(width: 10),
        Icon(Icons.compare_arrows, color: Colors.grey.shade500),
        const SizedBox(width: 10),
        Expanded(
          child: _folderDropdown(
            label: '오른쪽(비교대상)',
            value: _rightCustomerId,
            folders: folders,
            onChanged: (v) => setState(() => _rightCustomerId = v),
            color: AppColors.accentDark,
          ),
        ),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        dropdowns,
        const SizedBox(height: 8),
        Row(
          children: [
            Switch(
              value: _onlyDifferences,
              onChanged: (v) => setState(() => _onlyDifferences = v),
              activeThumbColor: AppColors.primary,
            ),
            const SizedBox(width: 4),
            const Text('다른 점만 보기', style: TextStyle(fontSize: 13)),
            const Spacer(),
            Text(
              '※ 항목 번호(1.1, 2.5 등)가 달라도 이름이 같으면 "동일 항목"으로 매칭합니다.',
              style: TextStyle(fontSize: 11.5, color: Colors.grey.shade600),
            ),
          ],
        ),
      ],
    );
  }

  Widget _folderDropdown({
    required String label,
    required String? value,
    required List<_Folder> folders,
    required ValueChanged<String?> onChanged,
    required Color color,
  }) {
    // DropdownButton의 value는 폴더 식별자(customerId, null=공통)인데
    // null 값도 선택지로 가능해야 하므로 특수 sentinel 문자열을 사용한다.
    const commonSentinel = '__common__';
    final currentSentinel = value ?? commonSentinel;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        border: Border.all(color: color.withValues(alpha: 0.4)),
        borderRadius: BorderRadius.circular(10),
        color: color.withValues(alpha: 0.05),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          isExpanded: true,
          value: currentSentinel,
          icon: Icon(Icons.arrow_drop_down, color: color),
          items: folders
              .map(
                (f) => DropdownMenuItem(
                  value: f.customerId ?? commonSentinel,
                  child: Text(
                    '$label: ${f.label}',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: color,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              )
              .toList(),
          onChanged: (v) =>
              onChanged(v == commonSentinel ? null : v),
        ),
      ),
    );
  }

  Widget _buildSummaryBar({
    required int sameCount,
    required int diffCount,
    required int leftOnlyCount,
    required int rightOnlyCount,
    required String leftLabel,
    required String rightLabel,
  }) {
    Widget chip(String text, Color color, IconData icon) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 4),
          Text(
            text,
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: color),
          ),
        ],
      ),
    );
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        chip('동일 항목 $sameCount개', AppColors.ok, Icons.check_circle),
        chip('내용 다름 $diffCount개', const Color(0xFFB36A1D), Icons.compare),
        chip('"$leftLabel"에만 $leftOnlyCount개', AppColors.primary, Icons.arrow_back),
        chip('"$rightLabel"에만 $rightOnlyCount개', AppColors.accentDark, Icons.arrow_forward),
      ],
    );
  }

  // ---------------- 데이터 준비 ----------------

  List<_Folder> _folders(DataService data) {
    final folders = <_Folder>[
      _Folder(
        customerId: null,
        label: '공통(기본)',
        ownTemplate: data.templateSetForGroup(widget.group.id),
      ),
    ];
    for (final c in data.customers) {
      final tpl = data.templateSetFor(widget.group.id, c.id);
      final owns = tpl != null && tpl.customerId == c.id;
      folders.add(
        _Folder(
          customerId: c.id,
          label: c.name,
          ownTemplate: owns ? tpl : null,
        ),
      );
    }
    return folders;
  }

  _ResolvedSide _resolve(
    DataService data,
    List<_Folder> folders,
    String? customerId,
  ) {
    final folder = folders.firstWhere(
      (f) => f.customerId == customerId,
      orElse: () => folders.first,
    );
    final tpl = data.templateSetFor(widget.group.id, customerId);
    final items = [...(tpl?.items ?? const <InspectionItemTemplate>[])]
      ..sort((a, b) => a.order.compareTo(b.order));
    return _ResolvedSide(label: folder.label, items: items);
  }

  /// 번호(순번/소숫점 머리말)를 제거하고 공백/대소문자를 정규화한 "핵심 이름"
  /// 기준으로 좌우 항목을 짝짓는다. 예: "2.38 TM Robot Parameter Check" ↔
  /// "TM Robot Parameter Check" 는 번호가 있고 없고의 차이만 있어도 동일한
  /// 항목으로 인식된다.
  List<_ComparisonRow> _buildComparisonRows(
    List<InspectionItemTemplate> left,
    List<InspectionItemTemplate> right,
  ) {
    final rightByKey = <String, InspectionItemTemplate>{};
    final rightUsed = <String>{};
    for (final r in right) {
      rightByKey[_normalize(r.title)] = r;
    }

    final rows = <_ComparisonRow>[];
    for (final l in left) {
      final key = _normalize(l.title);
      final match = rightByKey[key];
      if (match != null) {
        rightUsed.add(key);
        final same = _contentEquals(l, match);
        rows.add(
          _ComparisonRow(
            key: key,
            leftItem: l,
            rightItem: match,
            status: same ? _MatchStatus.identicalName : _MatchStatus.different,
          ),
        );
      } else {
        rows.add(
          _ComparisonRow(
            key: key,
            leftItem: l,
            rightItem: null,
            status: _MatchStatus.leftOnly,
          ),
        );
      }
    }
    for (final r in right) {
      final key = _normalize(r.title);
      if (!rightUsed.contains(key)) {
        rows.add(
          _ComparisonRow(
            key: key,
            leftItem: null,
            rightItem: r,
            status: _MatchStatus.rightOnly,
          ),
        );
      }
    }
    // 원본 순서(왼쪽 기준 order, 왼쪽에 없으면 오른쪽 order)로 정렬
    rows.sort((a, b) {
      final ao = a.leftItem?.order ?? (a.rightItem?.order ?? 0) + 10000;
      final bo = b.leftItem?.order ?? (b.rightItem?.order ?? 0) + 10000;
      return ao.compareTo(bo);
    });
    return rows;
  }

  String _normalize(String title) {
    // 앞머리 "1.1 ", "2.38 ", "PART III " 등 번호/구분자 제거
    var s = title.trim();
    s = s.replaceFirst(RegExp(r'^(PART\s+[IVX0-9]+\s*)', caseSensitive: false), '');
    s = s.replaceFirst(RegExp(r'^[0-9]+(\.[0-9]+)*\s*'), '');
    // 괄호 안 부가설명(OK/NG, Unit 등)은 매칭에서 무시
    s = s.replaceAll(RegExp(r'\([^)]*\)'), '');
    s = s.replaceAll(RegExp(r'[-–_/,.]'), ' ');
    s = s.replaceAll(RegExp(r'\s+'), ' ').trim().toLowerCase();
    return s;
  }

  bool _contentEquals(InspectionItemTemplate a, InspectionItemTemplate b) {
    if (a.type != b.type) return false;
    if (a.tableColumns.length != b.tableColumns.length) return false;
    if (a.tableRows.length != b.tableRows.length) return false;
    for (var i = 0; i < a.tableRows.length; i++) {
      final ra = a.tableRows[i];
      final rb = b.tableRows[i];
      if (ra.label != rb.label ||
          ra.specText != rb.specText ||
          ra.cellKind != rb.cellKind ||
          ra.specMin != rb.specMin ||
          ra.specMax != rb.specMax ||
          ra.unit != rb.unit) {
        return false;
      }
    }
    return true;
  }
}

class _Folder {
  final String? customerId;
  final String label;
  final InspectionTemplateSet? ownTemplate;
  _Folder({required this.customerId, required this.label, this.ownTemplate});
}

class _ResolvedSide {
  final String label;
  final List<InspectionItemTemplate> items;
  _ResolvedSide({required this.label, required this.items});
}

enum _MatchStatus { identicalName, different, leftOnly, rightOnly }

class _ComparisonRow {
  final String key;
  final InspectionItemTemplate? leftItem;
  final InspectionItemTemplate? rightItem;
  final _MatchStatus status;
  _ComparisonRow({
    required this.key,
    required this.leftItem,
    required this.rightItem,
    required this.status,
  });
}

class _ComparisonRowTile extends StatelessWidget {
  final _ComparisonRow row;
  final String leftLabel;
  final String rightLabel;
  final VoidCallback? onTapLeft;
  final VoidCallback? onTapRight;

  const _ComparisonRowTile({
    required this.row,
    required this.leftLabel,
    required this.rightLabel,
    required this.onTapLeft,
    required this.onTapRight,
  });

  @override
  Widget build(BuildContext context) {
    final (badgeColor, badgeText, badgeIcon) = switch (row.status) {
      _MatchStatus.identicalName => (AppColors.ok, '동일', Icons.check_circle),
      _MatchStatus.different => (const Color(0xFFB36A1D), '내용 다름', Icons.compare),
      _MatchStatus.leftOnly => (AppColors.primary, '$leftLabel 전용', Icons.arrow_back),
      _MatchStatus.rightOnly => (AppColors.accentDark, '$rightLabel 전용', Icons.arrow_forward),
    };

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.cardBorder),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            margin: const EdgeInsets.only(top: 2, right: 8),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: badgeColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(badgeIcon, size: 12, color: badgeColor),
                const SizedBox(width: 3),
                Text(
                  badgeText,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    color: badgeColor,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _sideCell(
                    item: row.leftItem,
                    onTap: onTapLeft,
                    emptyHint: '(없음)',
                  ),
                ),
                Container(
                  width: 1,
                  height: 34,
                  color: AppColors.cardBorder,
                  margin: const EdgeInsets.symmetric(horizontal: 8),
                ),
                Expanded(
                  child: _sideCell(
                    item: row.rightItem,
                    onTap: onTapRight,
                    emptyHint: '(없음)',
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _sideCell({
    required InspectionItemTemplate? item,
    required VoidCallback? onTap,
    required String emptyHint,
  }) {
    if (item == null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Text(
          emptyHint,
          style: TextStyle(fontSize: 12.5, color: Colors.grey.shade400, fontStyle: FontStyle.italic),
        ),
      );
    }
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
        child: Row(
          children: [
            Expanded(
              child: Text(
                item.title,
                style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                overflow: TextOverflow.ellipsis,
                maxLines: 2,
              ),
            ),
            if (onTap != null)
              Icon(Icons.chevron_right, size: 16, color: Colors.grey.shade400),
          ],
        ),
      ),
    );
  }
}
