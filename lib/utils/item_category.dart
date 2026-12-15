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

/// [버그 수정: 카테고리/PART 오분류] 실제 등록된 양식들의 항목 id는
/// "(설비코드 접두어)_(PART 번호)_(세부id)" 구조를 공통으로 따른다
/// (예: rtp_2_10_apc_sn, lr_3_1_sw, lprr_1_1_sticker, rpna_kr_4_1_hot_cycle,
/// rpna_os_5_wire_connection_check_1, mp_6_elec_..., mp_skh_2_11_o2_analyzer).
/// 과거 코드는 'rtp_'/'lr_' 접두어만 인식했기 때문에, LPRR/RPNA(국내·해외)/
/// MP/MP_SKH 양식 항목은 전부 PART 판별에 실패해(null) 카테고리 필터
/// (외관검사/H·W/S·W/Process)를 눌러도 반영되지 않고, 체크리스트 화면
/// 섹션 헤더와 PDF/Word "구분" 컬럼도 부정확하게 표시되는 문제가 있었다.
/// 접두어 목록을 전부 등록하고, 접두어를 제거한 나머지 문자열 맨 앞의
/// 숫자(PART 번호)를 뽑아내는 방식으로 일반화해 모든 양식에 동일하게
/// 정확한 PART/카테고리가 매겨지도록 수정한다.
///
/// 주의: 'mp_skh_'가 'mp_' 접두어를 포함하므로, 더 구체적인(긴) 접두어를
/// 먼저 검사해야 한다(순서 중요).
const List<String> _kKnownEquipIdPrefixes = [
  'rpna_kr_',
  'rpna_os_',
  'mp_skh_',
  'lprr_',
  'rtp_',
  'lr_',
  'mp_',
];

/// id에서 설비 접두어를 제거한 뒤 맨 앞의 PART 번호(1~6)를 추출한다.
/// 알 수 없는 접두어거나 숫자로 시작하지 않으면 null.
int? _partNumberForTemplateId(String id) {
  for (final prefix in _kKnownEquipIdPrefixes) {
    if (id.startsWith(prefix)) {
      final rest = id.substring(prefix.length);
      final m = RegExp(r'^(\d+)_').firstMatch(rest);
      if (m == null) return null;
      return int.tryParse(m.group(1)!);
    }
  }
  return null;
}

/// 원본 문서(CXMT LPRR Inspection Check Sheet)의 PART 구분 표기.
/// 원본은 정식 로마 숫자(IV, V, VI)가 아니라 "I"를 이어 붙이는 독특한 표기법을
/// 사용한다 (PART I, PART II, PART III, PART IIII, PART IIIII, PART IIIIII).
/// Summary 표의 "구분" 컬럼 및 본문 PART 섹션 헤더에 동일하게 사용한다.
String? partLabelForTemplateId(String id) {
  switch (_partNumberForTemplateId(id)) {
    case 1:
      return 'PART I'; // 외관 검사
    case 2:
      return 'PART II'; // H/W
    case 3:
      return 'PART III'; // S/W
    case 4:
      return 'PART IIII'; // PROCESS TEST
    case 5:
      return 'PART IIIII'; // WIRE CONNECTION CHECK
    case 6:
      return 'PART IIIIII'; // ELEC SETTING / JUMPER CONNECTOR CHECK
    default:
      return null; // 원본 문서 기반이 아닌 간이 데모 템플릿(common_* 등)
  }
}

/// 문서(PDF/Word) 본문에 삽입되는 PART 구분 섹션 헤더의 전체 문구.
/// 원본 문서 표기를 그대로 사용한다.
String? partSectionTitleForTemplateId(String id) {
  switch (_partNumberForTemplateId(id)) {
    case 1:
      return 'PART I  외관 검사';
    case 2:
      return 'PART II  H/W';
    case 3:
      return 'PART III  S/W';
    case 4:
      return 'PART IIII  PROCESS TEST';
    case 5:
      return 'PART IIIII  WIRE CONNECTION CHECK';
    case 6:
      return 'PART IIIIII  ELEC SETTING / JUMPER CONNECTOR CHECK';
    default:
      return null;
  }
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
  switch (_partNumberForTemplateId(id)) {
    case 1:
      return '외관 검사';
    case 2:
      return 'H/W';
    case 3:
      return 'S/W';
    case 4:
      return 'PROCESS TEST';
    case 5:
      return 'WIRE CONNECTION CHECK';
    case 6:
      return 'ELEC SETTING / JUMPER CONNECTOR CHECK';
    default:
      return null;
  }
}

/// 항목 templateId(id)를 기준으로 대분류를 추론한다.
/// [버그 수정] 모든 설비군 양식(rtp_/lr_/lprr_/rpna_kr_/rpna_os_/mp_/mp_skh_)이
/// 공통으로 따르는 PART 번호 구조(_partNumberForTemplateId)를 그대로
/// 재사용해, 설비군에 관계없이 동일한 PART 번호가 항상 동일한 카테고리로
/// 매핑되도록 한다(과거에는 rtp_*/lr_* 두 접두어만 인식해, LPRR/RPNA/MP
/// 계열 항목 대부분이 기본값(H/W) 하나로 잘못 뭉뚱그려졌다).
ItemCategory itemCategoryForTemplateId(String id) {
  switch (_partNumberForTemplateId(id)) {
    case 1:
      return ItemCategory.appearance; // PART I 외관검사
    case 2:
      return ItemCategory.hw; // PART II H/W
    case 3:
      return ItemCategory.sw; // PART III S/W
    case 4:
      return ItemCategory.process; // PART IIII Process Test
    case 5:
    case 6:
      return ItemCategory.hw; // Wire Connection / Elec Setting -> 전기계 H/W
  }

  // ----- PART 구조를 따르지 않는 간이/공통 템플릿 -----
  if (id.startsWith('common_')) return ItemCategory.appearance;

  // 알 수 없는 경우 기본값
  return ItemCategory.hw;
}

/// [담당자 자동매핑] 원본 PDF 분석 결과(Summary/서명 페이지 Inspector 실명
/// 패턴), PART1/2/4(외관검사·H/W·Process)는 제조 담당자가, PART3(S/W)는
/// SW 담당자가, PART5/6(배선·전기 설정)은 전장 담당자가 전담하여 작성한다.
/// 이 함수는 항목 templateId를 기준으로 어떤 역할의 담당자가 이 항목의
/// 기본 작성자가 되어야 하는지를 반환한다(세션의 inspectorName/engineerSw/
/// engineerElectric 중 어느 필드를 쓸지 결정하는 키 역할).
enum InspectorRole { manufacture, sw, electric }

InspectorRole inspectorRoleForTemplateId(String id) {
  switch (_partNumberForTemplateId(id)) {
    case 3:
      return InspectorRole.sw;
    case 5:
    case 6:
      return InspectorRole.electric;
    default:
      return InspectorRole.manufacture;
  }
}

/// 항목 templateId의 담당 역할에 맞는 기본 담당자 이름을 고른다.
/// SW/전장 담당자 이름이 비어있으면(아직 입력 안 함) 제조 담당자로 폴백한다.
String inspectorNameForTemplateId(
  String templateId, {
  required String manufactureName,
  required String swName,
  required String electricName,
}) {
  switch (inspectorRoleForTemplateId(templateId)) {
    case InspectorRole.sw:
      return swName.isNotEmpty ? swName : manufactureName;
    case InspectorRole.electric:
      return electricName.isNotEmpty ? electricName : manufactureName;
    case InspectorRole.manufacture:
      return manufactureName;
  }
}

/// [검수자/검수일 표시, 슬래시 병기 방식] Summary 표/Word "검수자/최종
/// 검수자" 열에 표시할 텍스트를 만든다. 검수자와 최종 검수자가 같으면
/// (수정 없음) 이름 하나만, 다르면 "검수자/최종검수자" 형태로 둘 다
/// 표시한다. recordedBy/lastEditedBy가 아직 비어있는(과거 세션/구버전
/// 데이터) 경우 fallbackName(역할 기반 기본 담당자)으로 대체한다.
String inspectorNameCellText({
  required bool completed,
  required String recordedBy,
  required String lastEditedBy,
  required String fallbackName,
}) {
  if (!completed) return '-';
  final recorded = recordedBy.isNotEmpty ? recordedBy : fallbackName;
  if (recorded.isEmpty) return '-';
  final last = lastEditedBy.isNotEmpty ? lastEditedBy : recorded;
  if (last.isEmpty || last == recorded) return recorded;
  return '$recorded/$last';
}

/// Summary 표/Word "검수일/최종 검수일" 열에 표시할 텍스트를 만든다.
/// 검수일과 최종 검수일이 같으면 하루만, 다르면 "검수일/최종검수일"
/// 형태로 둘 다 표시한다. 날짜 문자열은 호출 측에서 원하는 포맷(예:
/// yyyy-MM-dd)으로 변환해 전달한다.
String inspectorDateCellText({
  required bool completed,
  required String recordedDateText,
  required String lastEditedDateText,
}) {
  if (!completed) return '-';
  if (recordedDateText.isEmpty) return '-';
  if (lastEditedDateText.isEmpty || lastEditedDateText == recordedDateText) {
    return recordedDateText;
  }
  return '$recordedDateText/$lastEditedDateText';
}
