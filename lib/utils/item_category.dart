import 'package:flutter/material.dart';

/// 검사 항목의 대분류 (외관검사 / H·W / S·W / Process)
enum ItemCategory { appearance, hw, sw, process }

String itemCategoryLabel(ItemCategory c) {
  switch (c) {
    case ItemCategory.appearance:
      return '외관검사';
    case ItemCategory.hw:
      return 'H/W';
    case ItemCategory.sw:
      return 'S/W';
    case ItemCategory.process:
      return 'Process';
  }
}

Color itemCategoryColor(ItemCategory c) {
  switch (c) {
    case ItemCategory.appearance:
      return const Color(0xFF0EA5A5); // teal (외관검사)
    case ItemCategory.hw:
      return const Color(0xFF2F5FE0); // blue (H/W)
    case ItemCategory.sw:
      return const Color(0xFF7C4DBF); // purple (S/W)
    case ItemCategory.process:
      return const Color(0xFFD97706); // amber/brown (Process)
  }
}

/// 항목 templateId(id) 접두어를 기준으로 대분류를 추론한다.
/// 실제 문서 기반(rtp_*) 항목: PART I~IIIIII 구분을 그대로 반영.
/// 간이 데모 템플릿(lr_*, mp_*, common_*)은 항목 성격에 따라 근사 매핑.
ItemCategory itemCategoryForTemplateId(String id) {
  // ----- 실제 문서 기반 RTP 템플릿 -----
  if (id.startsWith('rtp_1_')) return ItemCategory.appearance; // PART I 외관검사
  if (id.startsWith('rtp_2_')) return ItemCategory.hw; // PART II H/W
  if (id.startsWith('rtp_3_')) return ItemCategory.sw; // PART III S/W
  if (id.startsWith('rtp_4_'))
    return ItemCategory.process; // PART IIII Process Test
  if (id.startsWith('rtp_5_') || id.startsWith('rtp_6_')) {
    return ItemCategory.hw; // Wire Connection / Elec Setting -> 전기계 H/W
  }

  // ----- 간이 데모 템플릿 (Load Lock Robot) -----
  if (id.startsWith('lr_1_') ||
      id.startsWith('lr_2_') ||
      id.startsWith('lr_3_') ||
      id.startsWith('lr_4_') ||
      id.startsWith('lr_5_') ||
      id.startsWith('lr_6_') ||
      id.startsWith('lr_9_')) {
    return ItemCategory.appearance;
  }
  if (id.startsWith('lr_7_') || id.startsWith('lr_8_')) {
    return ItemCategory.hw;
  }

  // ----- 간이 데모 템플릿 (Mask Process) -----
  if (id.startsWith('mp_1_') || id.startsWith('mp_4_')) {
    return ItemCategory.appearance;
  }
  if (id.startsWith('mp_2_') || id.startsWith('mp_3_')) {
    return ItemCategory.hw;
  }

  // ----- 공통 항목 -----
  if (id.startsWith('common_')) return ItemCategory.appearance;

  // 알 수 없는 경우 기본값
  return ItemCategory.hw;
}
