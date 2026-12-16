import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../models/inspection_result.dart';
import '../services/data_service.dart';
import '../theme/app_theme.dart';
import '../utils/inspector_record.dart';
import '../utils/item_category.dart';
import '../widgets/inspector_row.dart';
import 'item_detail_screen.dart';

/// [서명/Summary 메뉴 요청 반영] 체크리스트 사이드바에서 "PART I 외관검사"
/// 보다 앞에 노출되는 "Summary" 메뉴 화면. PDF/Word의 검수 결과 요약 표와
/// 동일한 열 구조(구분/Check Point/판정/검수일·최종검수일/검수자·최종검수자)
/// 를 인앱에서 보여주되, 검수자/검수일은 여기서 직접 수정할 수 있다.
///
/// [양방향 동기화] 이 화면과 개별 검수 항목 화면(ItemDetailScreen)은 같은
/// InspectionSession/InspectionItemResult 객체 참조를 공유하고, 둘 다
/// utils/inspector_record.dart의 동일한 함수로만 recordedBy/recordedAt/
/// lastEditedBy/lastEditedAt을 변경한 뒤 data.updateSession()을 호출한다.
/// DataService는 ChangeNotifier이므로 어느 쪽에서 수정하든 Provider가 양쪽
/// 화면을 모두 다시 그려, 별도의 동기화 로직 없이 "Summary에서 수정 →
/// 개별 항목 반영", "개별 항목에서 수정 → Summary 반영"이 자동으로 성립한다.
class SummaryScreen extends StatelessWidget {
  final String sessionId;
  /// true면 태블릿 분할 화면에 삽입되는 형태로 렌더링(Scaffold 없이 본문만)
  final bool embedded;
  const SummaryScreen({
    super.key,
    required this.sessionId,
    this.embedded = false,
  });

  @override
  Widget build(BuildContext context) {
    final data = context.watch<DataService>();
    final session = data.sessionById(sessionId);
    if (session == null) {
      return const Scaffold(body: Center(child: Text('검사 세션을 찾을 수 없습니다.')));
    }
    final body = _buildBody(context, data, session);
    if (embedded) {
      return Container(color: AppColors.bg, child: body);
    }
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        title: const Text('검수 결과 요약 (Summary)'),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
      ),
      body: SafeArea(top: false, child: body),
    );
  }

  Widget _buildBody(
    BuildContext context,
    DataService data,
    InspectionSession session,
  ) {
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Text(
          '전체 ${session.totalCount}개 항목 · 완료 ${session.doneCount} · OK ${session.okCount} · NG ${session.ngCount}',
          style: TextStyle(
            fontSize: 12.5,
            color: Colors.grey.shade700,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 10),
        Card(
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              _headerRow(),
              const Divider(height: 1),
              for (var i = 0; i < session.items.length; i++) ...[
                _itemRow(context, data, session, i),
                if (i != session.items.length - 1) const Divider(height: 1),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _headerRow() {
    return Container(
      color: AppColors.primary,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: const Row(
        children: [
          Expanded(
            flex: 3,
            child: Text(
              '구분 / Check Point',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
                fontSize: 12.5,
              ),
            ),
          ),
          Expanded(
            flex: 1,
            child: Text(
              '판정',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
                fontSize: 12.5,
              ),
            ),
          ),
          Expanded(
            flex: 3,
            child: Text(
              '검수자 / 검수일',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
                fontSize: 12.5,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _itemRow(
    BuildContext context,
    DataService data,
    InspectionSession session,
    int index,
  ) {
    final item = session.items[index];
    final partLabel = partLabelForTemplateId(item.templateId);
    final category = itemCategoryLabel(itemCategoryForTemplateId(item.templateId));
    final resultText = !item.completed ? '미완료' : (item.hasNg ? 'NG' : 'OK');
    final resultColor = !item.completed
        ? Colors.grey.shade500
        : (item.hasNg ? AppColors.ng : AppColors.ok);
    final options = inspectorOptionsForSession(session);
    final selected = initialSelectedInspector(session, item, options);

    return InkWell(
      onTap: () {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) =>
                ItemDetailScreen(sessionId: session.id, itemIndex: index),
          ),
        );
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 3,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    partLabel ?? category,
                    style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    item.title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13.5,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              flex: 1,
              child: Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  resultText,
                  style: TextStyle(
                    color: resultColor,
                    fontWeight: FontWeight.w800,
                    fontSize: 12.5,
                  ),
                ),
              ),
            ),
            Expanded(
              flex: 3,
              child: !item.completed
                  ? Text(
                      '-',
                      style: TextStyle(fontSize: 12.5, color: Colors.grey.shade500),
                    )
                  : InspectorRow(
                      item: item,
                      options: options,
                      selectedInspector: selected,
                      onInspectorChanged: (name) {
                        recordInspectorName(item, name);
                        data.updateSession(session);
                      },
                      onPickDate: (isFinal) async {
                        final current =
                            (isFinal ? item.lastEditedAt : item.recordedAt) ??
                                DateTime.now();
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: current,
                          firstDate: DateTime(2020),
                          lastDate: DateTime(2100),
                        );
                        if (picked == null) return;
                        setInspectorDate(
                          item,
                          isFinal: isFinal,
                          date: picked,
                          fallbackName: selected,
                        );
                        data.updateSession(session);
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 날짜 포맷(필요 시 재사용).
final DateFormat kSummaryDateFmt = DateFormat('yyyy-MM-dd');
