/// 표지(커버 페이지)/바닥글/합격 문구에 쓰이는 "KORONA™ RTP-12xx" 모델명과
/// 공정 라벨(RTS/ISSG)을 설비군 이름(InspectionSession.groupName 또는
/// EquipGroup.name)으로부터 일관되게 결정한다.
///
/// [요청 반영] 기존에는 PDF(document_export_service.dart), Word(docx_builder.dart),
/// 홈 화면 표지 미리보기(home_screen.dart) 세 곳에서 "KORONA™ RTP-12LR" +
/// "(ISSG 공정용)"을 서로 다른 설비군에도 고정 문자열로 하드코딩하고 있었다.
/// 실제로는 LR 계열(LR/LR2/LR3) 설비는 RTS 공정용 RTP-12LR이고, LPRR 설비는
/// ISSG 공정용 RTP-12LPRR이므로, 세 파일 모두 이 헬퍼 하나로 설비군에 맞는
/// 제목/공정 라벨을 동적으로 결정하도록 통일한다(중복 로직 제거).
class EquipCoverLabel {
  /// 예: 'RTP-12LR' 또는 'RTP-12LPRR'
  final String model;

  /// 예: 'KORONA™ RTP-12LR'
  final String fullTitle;

  /// 예: 'RTS' 또는 'ISSG'
  final String process;

  const EquipCoverLabel({
    required this.model,
    required this.fullTitle,
    required this.process,
  });
}

/// [groupNameOrCode]에 'LPRR'이 포함되어 있으면 LPRR(ISSG 공정용) 설비로,
/// 그 외(LR/LR2/LR3 및 알 수 없는 값 포함, 기존 하드코딩 기본값과 동일)는
/// LR(RTS 공정용) 설비로 판단한다.
EquipCoverLabel resolveEquipCoverLabel(String? groupNameOrCode) {
  final isLprr = (groupNameOrCode ?? '').toUpperCase().contains('LPRR');
  final model = isLprr ? 'RTP-12LPRR' : 'RTP-12LR';
  final process = isLprr ? 'ISSG' : 'RTS';
  return EquipCoverLabel(
    model: model,
    fullTitle: 'KORONA\u2122 $model',
    process: process,
  );
}
