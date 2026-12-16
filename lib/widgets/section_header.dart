import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../utils/item_category.dart';

/// 섹션 구분 헤더 (공용 위젯). 체크리스트 화면(checklist_screen.dart)과
/// Summary 화면(summary_screen.dart) 양쪽에서 동일한 스타일로 "PART I
/// 외관검사" 등 구분 헤더를 보여주기 위해 분리했다.
/// [templateId]가 가리키는 항목이 원본 문서 기반(rtp_* 등)이면 "PART I" 등
/// 원본 PART 라벨을 주 타이틀로, 카테고리 설명을 부제목으로 함께 표시한다.
/// [dark]가 true면 태블릿 다크 사이드바 배경에 맞춰 색상을 밝게 보정한다.
Widget sectionCategoryHeader(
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
            color: dark ? AppColors.darkBorder : color.withValues(alpha: 0.28),
            height: 1,
          ),
        ),
      ],
    ),
  );
}
