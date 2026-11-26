/// 표지(커버 페이지)/바닥글/합격 문구에 쓰이는 "KORONA™ RTP-12xx" 모델명과
/// 공정 라벨(RTS/ISSG/RPNA/MEB RTA 등)을 설비군 코드(InspectionSession.groupName
/// 또는 EquipGroup.name, seed_data.dart에서 둘 다 EquipGroup.code와 동일한 값)로부터
/// 일관되게 결정한다.
///
/// [요청 반영, v1] 기존에는 PDF(document_export_service.dart), Word(docx_builder.dart),
/// 홈 화면 표지 미리보기(home_screen.dart) 세 곳에서 "KORONA™ RTP-12LR" +
/// "(ISSG 공정용)"을 서로 다른 설비군에도 고정 문자열로 하드코딩하고 있었다.
///
/// [요청 반영, v2] 설비군이 LR/LPRR 외에 RPNA, LR2, MP, MPn, LPO 등으로 늘어나며
/// "나머지 설비군은 모두 LR(RTS 공정용)로 뜨는" 문제가 발견되었다. 사용자가 확정한
/// 매핑표에 따라 설비군 코드별 공정명을 전부 명시하고, 공정명이 없는 설비군
/// (MP/MPn/LPO 등)은 표지 제목 아래 괄호란 자체를 비워 표시하지 않도록 한다.
/// kGroupProcessLabels 맵 하나만 고치면 PDF/Word/미리보기 3곳에 동시 반영된다
/// (중복 로직 제거, 단일 소스 유지).
class EquipCoverLabel {
  /// 예: 'RTP-12LR' 또는 'RTP-12LPRR'
  final String model;

  /// 예: 'KORONA™ RTP-12LR'
  final String fullTitle;

  /// 예: 'RTS', 'ISSG', 'RPNA', 'MEB RTA'. 해당 설비군에 지정된 공정명이
  /// 없으면 null(표지의 "(OOO 공정용)" 괄호 줄 자체를 표시하지 않는다).
  final String? process;

  const EquipCoverLabel({
    required this.model,
    required this.fullTitle,
    this.process,
  });

  /// process가 있을 때만 "(RTS 공정용)" 형태의 문자열을 반환하고,
  /// 없으면 빈 문자열을 반환한다(PDF/Word/미리보기 공통 사용).
  String get processLabelText =>
      process == null || process!.isEmpty ? '' : '($process 공정용)';
}

/// 설비군 코드 → 표지 공정명 매핑.
///
/// [요청 반영] 사용자가 확정한 표:
///  1. LR   : RTS 공정용
///  2. LPRR : ISSG 공정용
///  3. RPNA : RPNA 공정용
///  4. LR2  : MEB RTA 공정용
///  5. MP   : (공정명 없음)
///  6. MPn  : (공정명 없음)
///  7. LPO  : (공정명 없음)
/// 이 표에 없는 설비군(LR3/RPA2/RTH2/RTP600 등 향후 추가분 포함)도 MP/MPn/LPO와
/// 동일하게 공정명 없이 표시한다(이 맵에 없으면 null 처리).
const Map<String, String> kGroupProcessLabels = {
  'LR': 'RTS',
  'LPRR': 'ISSG',
  'RPNA': 'RPNA',
  'LR2': 'MEB RTA',
};

/// [요청 반영, Rev. 관리 A안] PDF/Word/미리보기 바닥글의 Rev. 표기를 양식의
/// 개정 이력(InspectionTemplateSet.latestRevisionLabel)과 자동 연동한다.
/// 개정 이력이 아직 등록되지 않은 설비군(MP/MPn/LPO 등)은 이 기본값을 그대로
/// 사용해, 기존 하드코딩 문구와 동일한 화면을 유지한다(이력 추가 시 자동으로
/// 해당 설비군 고유의 최신 Rev.로 바뀐다).
const String kDefaultRevisionLabel = 'Rev. B01 (2022.10)';

/// [groupNameOrCode](설비군 코드 또는 이름, seed_data.dart 기준 둘은 항상 동일한
/// 값)에 해당하는 표지 제목/공정 라벨을 결정한다. 값이 없거나 알 수 없는
/// 설비군이면 모델명은 "RTP-12{code}" 그대로 쓰되 공정명은 비워둔다.
EquipCoverLabel resolveEquipCoverLabel(String? groupNameOrCode) {
  final code = (groupNameOrCode ?? '').trim();
  final model = code.isEmpty ? 'RTP-12' : 'RTP-12$code';
  // 공정명 매핑은 설비군 코드 대소문자 차이에 영향받지 않도록 대문자로
  // 비교하되, kGroupProcessLabels의 키는 실제 표시에 쓰이는 원래 표기
  // 그대로이므로 매칭된 키의 값을 그대로 반환한다.
  final upper = code.toUpperCase();
  final matchedKey = kGroupProcessLabels.keys.firstWhere(
    (k) => k.toUpperCase() == upper,
    orElse: () => '',
  );
  final process = matchedKey.isEmpty ? null : kGroupProcessLabels[matchedKey];
  return EquipCoverLabel(
    model: model,
    fullTitle: 'KORONA\u2122 $model',
    process: process,
  );
}
