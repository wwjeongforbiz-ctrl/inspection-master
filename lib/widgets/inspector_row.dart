import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/inspection_result.dart';
import '../theme/app_theme.dart';

/// [검수자/검수일 표시 + 수정 이력 추적, 공용 위젯]
/// 개별 검수 항목 화면(item_detail_screen.dart)과 Summary 화면
/// (summary_screen.dart) 양쪽에서 동일한 UI/동작으로 검수자 선택과 검수일
/// 수정을 할 수 있게 한다. 두 화면이 같은 InspectionItemResult 참조를 쓰고
/// 저장(data.updateSession)만 호출하므로 한쪽에서 바꾸면 다른 쪽에도 즉시
/// 반영된다.
class InspectorRow extends StatelessWidget {
  final InspectionItemResult item;
  final List<String> options;
  final String selectedInspector;
  final ValueChanged<String> onInspectorChanged;
  final ValueChanged<bool> onPickDate; // isFinal

  const InspectorRow({
    super.key,
    required this.item,
    required this.options,
    required this.selectedInspector,
    required this.onInspectorChanged,
    required this.onPickDate,
  });

  @override
  Widget build(BuildContext context) {
    final dateFmt = DateFormat('yyyy-MM-dd');
    final hasFinal =
        item.lastEditedBy.isNotEmpty && item.lastEditedBy != item.recordedBy;

    Widget dateChip(DateTime? date, VoidCallback onEdit) {
      return InkWell(
        onTap: onEdit,
        borderRadius: BorderRadius.circular(4),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 2),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                date != null ? dateFmt.format(date) : '미입력',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(width: 2),
              Icon(Icons.edit_calendar, size: 13, color: Colors.grey.shade500),
            ],
          ),
        ),
      );
    }

    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 10,
      runSpacing: 4,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.person_outline, size: 14, color: Colors.grey),
            const SizedBox(width: 4),
            Text(
              '검수자',
              style: TextStyle(fontSize: 11.5, color: Colors.grey.shade600),
            ),
            const SizedBox(width: 6),
            if (options.length > 1)
              DropdownButton<String>(
                value: options.contains(selectedInspector)
                    ? selectedInspector
                    : null,
                hint: const Text('선택', style: TextStyle(fontSize: 12.5)),
                isDense: true,
                underline: const SizedBox.shrink(),
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primary,
                ),
                items: options
                    .map((n) => DropdownMenuItem(value: n, child: Text(n)))
                    .toList(),
                onChanged: (v) {
                  if (v != null) onInspectorChanged(v);
                },
              )
            else
              Text(
                selectedInspector.isNotEmpty ? selectedInspector : '-',
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primary,
                ),
              ),
            const SizedBox(width: 10),
            Text(
              '검수일',
              style: TextStyle(fontSize: 11.5, color: Colors.grey.shade600),
            ),
            const SizedBox(width: 2),
            dateChip(item.recordedAt, () => onPickDate(false)),
          ],
        ),
        if (hasFinal)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '최종 검수자',
                style: TextStyle(fontSize: 11.5, color: Colors.grey.shade600),
              ),
              const SizedBox(width: 6),
              Text(
                item.lastEditedBy,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(width: 10),
              Text(
                '최종 검수일',
                style: TextStyle(fontSize: 11.5, color: Colors.grey.shade600),
              ),
              const SizedBox(width: 2),
              dateChip(item.lastEditedAt, () => onPickDate(true)),
            ],
          ),
      ],
    );
  }
}
