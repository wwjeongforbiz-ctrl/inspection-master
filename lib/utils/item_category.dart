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

/// 카테고리 색상 — 네이비 프리미엄 팔레트와 어울리도록 저채도 톤으로 조정.
/// (노란/주황 계열은 배제하고 틸/네이비/플럼/슬레이트로 통일)
Color itemCategoryColor(ItemCategory c) {
  switch (c) {
    case ItemCategory.appearance:
      return const Color(0xFF2F6F63); // deep teal (외관검사)
    case ItemCategory.hw:
      return const Color(0xFF3E5C82); // steel navy blue (H/W)
    case ItemCategory.sw:
      return const Color(0xFF6E5088); // muted plum (S/W)
    case ItemCategory.process:
      return const Color(0xFF52657E); // slate blue-grey (Process)
  }
}

/// 원본 문서(CXMT LPRR Inspection Check Sheet)의 PART 구분 표기.
/// 원본은 정식 로마 숫자(IV, V, VI)가 아니라 "I"를 이어 붙이는 독특한 표기법을
/// 사용한다 (PART I, PART II, PART III, PART IIII, PART IIIII, PART IIIIII).
/// Summary 표의 "구분" 컬럼 및 본문 PART 섹션 헤더에 동일하게 사용한다.
String? partLabelForTemplateId(String id) {
  if (id.startsWith('rtp_1_') || id.startsWith('lr_1_')) {
    return 'PART I'; // 외관 검사
  }
  if (id.startsWith('rtp_2_') || id.startsWith('lr_2_')) return 'PART II'; // H/W
  if (id.startsWith('rtp_3_') || id.startsWith('lr_3_')) return 'PART III'; // S/W
  if (id.startsWith('rtp_4_') || id.startsWith('lr_4_')) {
    return 'PART IIII'; // PROCESS TEST
  }
  if (id.startsWith('rtp_5_') || id.startsWith('lr_5_')) {
    return 'PART IIIII'; // WIRE CONNECTION CHECK
  }
  if (id.startsWith('rtp_6_') || id.startsWith('lr_6_')) {
    return 'PART IIIIII'; // ELEC SETTING / JUMPER CONNECTOR CHECK
  }
  return null; // 원본 문서 기반이 아닌 간이 데모 템플릿(mp_*, common_* 등)
}

/// 문서(PDF/Word) 본문에 삽입되는 PART 구분 섹션 헤더의 전체 문구.
/// 원본 문서 표기를 그대로 사용한다.
String? partSectionTitleForTemplateId(String id) {
  if (id.startsWith('rtp_1_') || id.startsWith('lr_1_')) {
    return 'PART I  외관 검사';
  }
  if (id.startsWith('rtp_2_') || id.startsWith('lr_2_')) return 'PART II  H/W';
  if (id.startsWith('rtp_3_') || id.startsWith('lr_3_')) return 'PART III  S/W';
  if (id.startsWith('rtp_4_') || id.startsWith('lr_4_')) {
    return 'PART IIII  PROCESS TEST';
  }
  if (id.startsWith('rtp_5_') || id.startsWith('lr_5_')) {
    return 'PART IIIII  WIRE CONNECTION CHECK';
  }
  if (id.startsWith('rtp_6_') || id.startsWith('lr_6_')) {
    return 'PART IIIIII  ELEC SETTING / JUMPER CONNECTOR CHECK';
  }
  return null;
}

/// 체크리스트 화면 섹션 헤더용 그룹 구분 키.
/// 원본 문서 기반(rtp_*) 항목은 PART 단위(6개 그룹)로, 그 외 간이 데모
/// 템플릿(lr_*, mp_*, common_* 등)은 기존 4-카테고리(외관/H·W/S·W/Process)로
/// 그룹핑한다. (요청 c: 원본 문서의 PART 명칭을 체크리스트 화면에도 반영)
String sectionGroupKeyForTemplateId(String id) {
  return partLabelForTemplateId(id) ?? itemCategoryLabel(itemCategoryForTemplateId(id));
}

/// 섹션 헤더에 표시할 주 제목 (예: "PART I", 데모 템플릿은 "외관검사" 등)
String sectionTitleForTemplateId(String id) {
  return partLabelForTemplateId(id) ?? itemCategoryLabel(itemCategoryForTemplateId(id));
}

/// PART 레이블을 제외한 설명 부분만 반환한다.
/// 체크리스트 화면의 섹션 헤더에서 "PART I" 아래 부제목으로 사용된다.
/// (원본이 아닌 간이 데모 템플릿은 null 반환 → 기존 4-카테고리 라벨로 대체됨)
String? partDescriptionForTemplateId(String id) {
  if (id.startsWith('rtp_1_') || id.startsWith('lr_1_')) return '외관 검사';
  if (id.startsWith('rtp_2_') || id.startsWith('lr_2_')) return 'H/W';
  if (id.startsWith('rtp_3_') || id.startsWith('lr_3_')) return 'S/W';
  if (id.startsWith('rtp_4_') || id.startsWith('lr_4_')) return 'PROCESS TEST';
  if (id.startsWith('rtp_5_') || id.startsWith('lr_5_')) {
    return 'WIRE CONNECTION CHECK';
  }
  if (id.startsWith('rtp_6_') || id.startsWith('lr_6_')) {
    return 'ELEC SETTING / JUMPER CONNECTOR CHECK';
  }
  return null;
}

/// 항목 templateId(id) 접두어를 기준으로 대분류를 추론한다.
/// 실제 문서 기반(rtp_*) 항목: PART I~IIIIII 구분을 그대로 반영.
/// 간이 데모 템플릿(lr_*, mp_*, common_*)은 항목 성격에 따라 근사 매핑.
ItemCategory itemCategoryForTemplateId(String id) {
  // ----- 실제 문서 기반 RTP/LR 템플릿 (PART I~IIIIII 구조 동일) -----
  if (id.startsWith('rtp_1_') || id.startsWith('lr_1_')) {
    return ItemCategory.appearance; // PART I 외관검사
  }
  if (id.startsWith('rtp_2_') || id.startsWith('lr_2_')) {
    return ItemCategory.hw; // PART II H/W
  }
  if (id.startsWith('rtp_3_') || id.startsWith('lr_3_')) {
    return ItemCategory.sw; // PART III S/W
  }
  if (id.startsWith('rtp_4_') || id.startsWith('lr_4_')) {
    return ItemCategory.process; // PART IIII Process Test
  }
  if (id.startsWith('rtp_5_') ||
      id.startsWith('rtp_6_') ||
      id.startsWith('lr_5_') ||
      id.startsWith('lr_6_')) {
    return ItemCategory.hw; // Wire Connection / Elec Setting -> 전기계 H/W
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
