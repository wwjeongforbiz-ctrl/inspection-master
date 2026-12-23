enum InspectionItemType {
  simpleOkNg, // 단순 OK/NG + 사진 (예: 외관검사)
  checklistTable, // 항목별 위치/결과 테이블 (예: Mark, Cover, Door, Label)
  measurement, // 탭(PM1/PM2/PM3) 별 포인트 측정값 입력 + Spec 판정 (예: Heater Block, Clamp Ring)
  photoLog, // 사진 슬롯 기록 (예: 정비 사진)
  dataTable, // PM1/PM2/PM3 등 다중 컬럼 표 (OK/NG, 숫자 Spec, S/N 대조 등 범용)
}

/// dataTable 항목의 셀 입력 방식
enum CellKind {
  okNg, // OK / NG 2단 토글
  number, // 숫자 입력 + Spec 상하한 판정
  text, // 자유 텍스트 (S/N, 모델명 등 대조 확인용)
  choice, // 정해진 옵션 중 하나 선택 (예: I / Fork, Original / Point Contact)
}

String cellKindToStr(CellKind k) => k.toString().split('.').last;
CellKind cellKindFromStr(String s) => CellKind.values.firstWhere(
  (e) => cellKindToStr(e) == s,
  orElse: () => CellKind.okNg,
);

/// dataTable 한 행의 템플릿 (예: "EFEM" 행, Spec "정 위치")
class TableRowTemplate {
  final String label; // Check Point 명
  final String specText; // Spec 표시 텍스트 (예: "정 위치", "15.8±0.05mm")
  final CellKind cellKind;
  final double? specMin; // number 셀일 때 하한
  final double? specMax; // number 셀일 때 상한
  final String unit; // number 셀 단위
  final bool merged; // true면 PM1/PM2/PM3 등 컬럼 구분 없이 셀 1개로 병합 표시
  final bool makerPnSn; // true면 text 셀을 Maker/P·N/S·N 3필드 입력 + 일괄적용 UI로 표시
  final String? prefillText; // text 셀의 초기값(참조용 고정값, 예: Maker/Model 표시행)
  final String? makerLabel; // 행 전용 참고정보 "Maker" 열 표시값 (설정 시 헤더에 Maker 열 추가)
  final String? modelLabel; // 행 전용 참고정보 "Model" 열 표시값 (설정 시 헤더에 Model 열 추가)
  final String? groupKey; // 일괄적용 그룹 키 (동일 키를 가진 행들끼리 Maker/P·N 일괄 적용 가능)
  final int? pmIndex; // 0=PM1, 1=PM2, 2=PM3 등 (일괄적용 시 자기 자신 제외 판단용)
  final List<double?>? cellSpecMin; // 컬럼별 개별 하한 (미지정 시 specMin 사용)
  final List<double?>? cellSpecMax; // 컬럼별 개별 상한 (미지정 시 specMax 사용)
  final List<String> photoSlotLabels; // 행 전용 사진 슬롯 라벨 (예: PM1 Pre/Post)
  final List<String> referenceImageUrls; // 항상 표시되는 고정 참고 사진 (관리자 수정 가능)
  // referenceImageUrls와 같은 순서로 1:1 대응되는 사진별 개별 캡션
  // (예: "Half", "Bar"). 한 행에 사진이 여러 장일 때 사진마다 무엇을
  // 나타내는지 구별해야 하는 경우(2.25 Signal Tower의 Half/Bar Type
  // 사진)에 사용. 개수가 부족하거나 미지정(빈값)이면 해당 사진은
  // 캡션 없이 표시된다.
  final List<String> referenceImageLabels;
  final List<String>
  choiceOptions; // cellKind가 choice일 때 선택 가능한 옵션 목록 (예: ['I', 'Fork'])
  // 이 행의 참고 사진(referenceImageUrls) 바로 아래에 표시되는 개별 설명
  // 문구. 예전에는 여러 행의 참고 사진에 대한 설명이 item.footnote 하나로
  // 통합되어 표 하단에 뭉쳐서 표시되었는데, 사용자가 "어떤 설명이 어떤
  // 사진에 대한 것인지" 헷갈린다고 지적(2.13 Pyrometer Setting Check의
  // Cavity Factor Table / Gain Options 사진)하여, 각 사진에 대한 설명을
  // 해당 사진 바로 아래에 표시할 수 있도록 행 전용 필드로 분리했다.
  final String imageNote;
  // true면 이 행에 "그래프 데이터 입력" 기능이 표시된다(예: RTO Profile).
  // 사용자가 원본 그래프(사진)를 보고 X축 포인트별 실측값을 입력하면, 앱이
  // 동일한 스타일의 그래프를 직접 그려서 이미지로 만들어 referenceImageUrls에
  // 저장한다(원본 사진을 그대로 첨부하는 대신, 값으로부터 재생성된 이미지).
  final bool graphInput;
  // true면 PDF/Word 출력 시 referenceImageUrls의 이미지(1개)를 작은 격자
  // 대신 페이지 좌우 폭을 꽉 채우는 큰 이미지로 표시한다. graphInput과
  // 달리 "그래프 값 입력" 버튼은 표시하지 않는다(예: Mux Board Power
  // Control Boards Information처럼 항상 표시되는 고정 참고 사진).
  final bool fullWidthImage;
  // true면 이 행은 실제 검사 항목이 아니라 참고 사진만 보여주기 위한 행이다
  // (예: "사진 참조", "Stator Align", "Power Control Boards Information").
  // cellKind의 기본값(okNg)을 그대로 두면 불필요한 OK/NG 판정 버튼이 함께
  // 표시되고, 판정을 해야만 항목이 "완료" 처리되는 문제가 있었다(사용자
  // 스크린샷으로 지적됨: "이 란은 갑자기 왜 만든거야 지워줘"). 이 플래그가
  // true인 행은 화면에서 OK/NG 셀을 아예 그리지 않고, 완료 조건(isComplete)
  // 및 NG 판정(hasNg)에서도 제외하며, PDF/Word 출력 시에도 데이터 셀을
  // 비워둔다(사진만 별도 블록으로 표시).
  final bool displayOnly;
  // 요청(2.17 Reflection Check): 원본 문서에는 Check Point/Pyro. No 외에
  // "Spec"(예: "Emissivity 0.681 Wafer: 9000±200")이 별도 열로 존재하는데,
  // specColumnHeader/specText 슬롯이 이미 "Pyro. No" 표시에 쓰이고 있어
  // Spec 열이 통째로 빠져 있었다. 이 필드가 비어있지 않은 행이 하나라도
  // 있으면 테이블에 "Spec"이라는 이름의 추가 열을 하나 더 그려서(기존 Spec
  // 슬롯과 별개) 항상 표시만 하는 참고 텍스트를 보여준다(판정에는 관여하지
  // 않음).
  final String extraSpecText;
  // 요청(2.17 Reflection Check): true면 숫자 셀의 OK/NG(초록/빨강) 자동 판정
  // 색상을 끄고, 입력값을 있는 그대로(중립 색)만 표시한다(스펙 In/Out 판정
  // 없이 그냥 기입만 하도록).
  final bool noOutOfSpecColoring;
  // 요청(2.18 Lamp Check Watt/수량/Lot): Watt/Generation/수량처럼 PM1~3이
  // 대부분 같은 값인 행은, 첫 번째 열 값을 입력한 뒤 버튼 한 번으로 나머지
  // 열에 동일하게 복사할 수 있게 한다(merged처럼 값 자체를 공유하지 않고,
  // 각 열은 독립적으로 수정 가능하되 초기 입력만 보조).
  final bool bulkFillRow;
  // 요청(2.18 Lamp Check Lot Number/개수 확인): Lot Number처럼 입력할
  // 내용이 길어 팝업(AlertDialog)으로 입력하면 불편한 text 셀은, 팝업 대신
  // 표 셀 안에 바로 여러 줄 입력 가능한 TextField를 배치해 그 자리에서
  // 바로 입력할 수 있게 한다.
  final bool inlineTextEdit;
  // 요청(4.4 Process Profile Check, CXMT LPRR): graphInput 행 중 "목표
  // 두께(Å)가 고정 상수인 공정 Profile"(예: 113Å/64Å/50Å/35Å/24.5Å)은
  // RTO Profile(4.2)처럼 굴곡진 Reference 곡선이 아니라, 목표값 ± 허용오차의
  // 평평한(flat) 상하한만 있으면 된다. 이 필드가 null이 아니면 그래프 입력
  // 패널이 "타겟값 기반" 단순 모드로 동작한다(null이면 기존 RTO Profile
  // 방식 그대로 동작, 하위 호환).
  final double? graphTargetValue;
  // graphTargetValue 모드에서 그래프 입력 패널에 기본으로 채워지는 허용오차
  // 폭(예: 113Å Flat RTO Tuning은 ±0.5Å). null이면 입력란이 비어있는 채로
  // 시작하여, 검사자가 값을 넣기 전까지는 상하한선을 그리지 않는다(요청:
  // "나머지 4개는 상하한 표시하지 말고 데이터만... 상하한 적으면 그래프도
  // 보이게, 사용 안 하면 안 보이게").
  final double? graphDefaultTolerance;
  // graphTargetValue 모드에서 사용하는 고정 그래프 제목(예: "PM1,2,3_113Å
  // Flat RTO", "64Å Target"). RTO Profile(4.2)의 제목처럼 세션(고객사/
  // 공정명/호기명)에 따라 동적으로 바뀌지 않고 항상 이 문구를 기본으로
  // 쓰되, 검사자가 직접 수정할 수 있다.
  final String graphTitle;
  // 요청(ELEC SETTING / JUMPER CONNECTOR CHECK "-2Q1 UPS MCCB"): 원본
  // 문서는 PM1에만 결과값이 존재하고 PM2/PM3는 아예 측정 대상이 아닌
  // 행이 있다(설비 구조상 UPS MCCB가 PM1에만 장착). 이 필드에 포함된
  // 열 인덱스(0=PM1, 1=PM2, 2=PM3...)는 OK/NG 버튼 대신 항상 회색
  // "N/A"로 고정 표시되고 탭해도 바뀌지 않으며, 완료/NG 판정에서도
  // 제외한다(해당 열이 애초에 존재하지 않는 셀이므로).
  final List<int> disabledCellIndexes;
  // 요청(2.18/2.20 Reflection Check "0.225" 열): 원본 문서에 판정 기준이
  // 없는 열은 숫자 입력란 대신 항상 초록색 "OK"로 고정 표시하고(탭 불가),
  // 완료/NG 판정에서는 항상 '정상'으로 취급한다.
  final List<int> fixedOkCellIndexes;


  TableRowTemplate({
    required this.label,
    this.specText = '',
    this.cellKind = CellKind.okNg,
    this.specMin,
    this.specMax,
    this.unit = '',
    this.merged = false,
    this.makerPnSn = false,
    this.prefillText,
    this.makerLabel,
    this.modelLabel,
    this.groupKey,
    this.pmIndex,
    this.cellSpecMin,
    this.cellSpecMax,
    this.photoSlotLabels = const [],
    this.referenceImageUrls = const [],
    this.referenceImageLabels = const [],
    this.choiceOptions = const [],
    this.imageNote = '',
    this.graphInput = false,
    this.fullWidthImage = false,
    this.displayOnly = false,
    this.extraSpecText = '',
    this.noOutOfSpecColoring = false,
    this.bulkFillRow = false,
    this.inlineTextEdit = false,
    this.graphTargetValue,
    this.graphDefaultTolerance,
    this.graphTitle = '',
    this.disabledCellIndexes = const [],
    this.fixedOkCellIndexes = const [],
  });

  /// [요청 반영] 설비군 내 고객사 오버라이드 양식(예: MP SEC → MP SKH)을
  /// "차이나는 필드만" 간결하게 작성하기 위한 헬퍼. 지정하지 않은 필드는
  /// 원본 행의 값을 그대로 유지한다.
  TableRowTemplate copyWith({
    String? label,
    String? specText,
    CellKind? cellKind,
    double? specMin,
    double? specMax,
    String? unit,
    bool? merged,
    bool? makerPnSn,
    String? prefillText,
    String? makerLabel,
    String? modelLabel,
    String? groupKey,
    int? pmIndex,
    List<double?>? cellSpecMin,
    List<double?>? cellSpecMax,
    List<String>? photoSlotLabels,
    List<String>? referenceImageUrls,
    List<String>? referenceImageLabels,
    List<String>? choiceOptions,
    String? imageNote,
    bool? graphInput,
    bool? fullWidthImage,
    bool? displayOnly,
    String? extraSpecText,
    bool? noOutOfSpecColoring,
    bool? bulkFillRow,
    bool? inlineTextEdit,
    double? graphTargetValue,
    double? graphDefaultTolerance,
    String? graphTitle,
    List<int>? disabledCellIndexes,
    List<int>? fixedOkCellIndexes,
  }) => TableRowTemplate(
    label: label ?? this.label,
    specText: specText ?? this.specText,
    cellKind: cellKind ?? this.cellKind,
    specMin: specMin ?? this.specMin,
    specMax: specMax ?? this.specMax,
    unit: unit ?? this.unit,
    merged: merged ?? this.merged,
    makerPnSn: makerPnSn ?? this.makerPnSn,
    prefillText: prefillText ?? this.prefillText,
    makerLabel: makerLabel ?? this.makerLabel,
    modelLabel: modelLabel ?? this.modelLabel,
    groupKey: groupKey ?? this.groupKey,
    pmIndex: pmIndex ?? this.pmIndex,
    cellSpecMin: cellSpecMin ?? this.cellSpecMin,
    cellSpecMax: cellSpecMax ?? this.cellSpecMax,
    photoSlotLabels: photoSlotLabels ?? this.photoSlotLabels,
    referenceImageUrls: referenceImageUrls ?? this.referenceImageUrls,
    referenceImageLabels: referenceImageLabels ?? this.referenceImageLabels,
    choiceOptions: choiceOptions ?? this.choiceOptions,
    imageNote: imageNote ?? this.imageNote,
    graphInput: graphInput ?? this.graphInput,
    fullWidthImage: fullWidthImage ?? this.fullWidthImage,
    displayOnly: displayOnly ?? this.displayOnly,
    extraSpecText: extraSpecText ?? this.extraSpecText,
    noOutOfSpecColoring: noOutOfSpecColoring ?? this.noOutOfSpecColoring,
    bulkFillRow: bulkFillRow ?? this.bulkFillRow,
    inlineTextEdit: inlineTextEdit ?? this.inlineTextEdit,
    graphTargetValue: graphTargetValue ?? this.graphTargetValue,
    graphDefaultTolerance: graphDefaultTolerance ?? this.graphDefaultTolerance,
    graphTitle: graphTitle ?? this.graphTitle,
    disabledCellIndexes: disabledCellIndexes ?? this.disabledCellIndexes,
    fixedOkCellIndexes: fixedOkCellIndexes ?? this.fixedOkCellIndexes,
  );

  /// [요청 반영: VAC 설비군 간 "PM 챔버 개수 차이"만 예외 처리] LR은
  /// PM1/PM2/PM3(3개 챔버), RPNA는 PM1/PM2(2개 챔버)처럼 설비군마다 PM
  /// 개수 자체가 달라, cellSpecMin/cellSpecMax 배열 길이가 PM 개수만큼
  /// 다른 경우가 있다. 이 함수는 그 "뒤쪽 PM 컬럼 유무" 차이만 무시하고
  /// (짧은 쪽 길이만큼만 prefix 비교), label/specText/cellKind 등 그 외
  /// 모든 필드는 단 하나라도 다르면 false를 반환해 "내용이 다른 행"으로
  /// 정확히 구분한다(요청: "행 수가 다르거나 내용이 다르면 다르다고 판단").
  bool equalsIgnoringTrailingPmColumns(TableRowTemplate other) {
    if (label != other.label) return false;
    if (specText != other.specText) return false;
    if (cellKind != other.cellKind) return false;
    if (specMin != other.specMin) return false;
    if (specMax != other.specMax) return false;
    if (unit != other.unit) return false;
    if (merged != other.merged) return false;
    if (makerPnSn != other.makerPnSn) return false;
    if (prefillText != other.prefillText) return false;
    if (makerLabel != other.makerLabel) return false;
    if (modelLabel != other.modelLabel) return false;
    if (groupKey != other.groupKey) return false;
    if (pmIndex != other.pmIndex) return false;
    if (photoSlotLabels.toString() != other.photoSlotLabels.toString()) {
      return false;
    }
    if (referenceImageUrls.toString() != other.referenceImageUrls.toString()) {
      return false;
    }
    if (referenceImageLabels.toString() !=
        other.referenceImageLabels.toString()) {
      return false;
    }
    if (choiceOptions.toString() != other.choiceOptions.toString()) {
      return false;
    }
    if (imageNote != other.imageNote) return false;
    if (graphInput != other.graphInput) return false;
    if (fullWidthImage != other.fullWidthImage) return false;
    if (displayOnly != other.displayOnly) return false;
    if (extraSpecText != other.extraSpecText) return false;
    if (noOutOfSpecColoring != other.noOutOfSpecColoring) return false;
    if (bulkFillRow != other.bulkFillRow) return false;
    if (inlineTextEdit != other.inlineTextEdit) return false;
    if (graphTargetValue != other.graphTargetValue) return false;
    if (graphDefaultTolerance != other.graphDefaultTolerance) return false;
    if (graphTitle != other.graphTitle) return false;
    if (disabledCellIndexes.toString() != other.disabledCellIndexes.toString()) {
      return false;
    }
    if (fixedOkCellIndexes.toString() != other.fixedOkCellIndexes.toString()) {
      return false;
    }

    // cellSpecMin/cellSpecMax만 PM 개수 차이로 길이가 다를 수 있으므로
    // 짧은 쪽 길이만큼(prefix)만 비교한다. 그 구간 안에서 값이 다르면
    // PM 개수와 무관한 진짜 내용 차이이므로 false.
    if (!_pmPrefixEqualsNumList(cellSpecMin, other.cellSpecMin)) return false;
    if (!_pmPrefixEqualsNumList(cellSpecMax, other.cellSpecMax)) return false;

    return true;
  }

  static bool _pmPrefixEqualsNumList(List<double?>? a, List<double?>? b) {
    if (a == null && b == null) return true;
    if (a == null || b == null) return false;
    final n = a.length < b.length ? a.length : b.length;
    for (var i = 0; i < n; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  Map<String, dynamic> toJson() => {
    'label': label,
    'specText': specText,
    'cellKind': cellKindToStr(cellKind),
    'specMin': specMin,
    'specMax': specMax,
    'unit': unit,
    'merged': merged,
    'makerPnSn': makerPnSn,
    'prefillText': prefillText,
    'makerLabel': makerLabel,
    'modelLabel': modelLabel,
    'groupKey': groupKey,
    'pmIndex': pmIndex,
    'cellSpecMin': cellSpecMin,
    'cellSpecMax': cellSpecMax,
    'photoSlotLabels': photoSlotLabels,
    'referenceImageUrls': referenceImageUrls,
    'referenceImageLabels': referenceImageLabels,
    'choiceOptions': choiceOptions,
    'imageNote': imageNote,
    'graphInput': graphInput,
    'fullWidthImage': fullWidthImage,
    'displayOnly': displayOnly,
    'extraSpecText': extraSpecText,
    'noOutOfSpecColoring': noOutOfSpecColoring,
    'bulkFillRow': bulkFillRow,
    'inlineTextEdit': inlineTextEdit,
    'graphTargetValue': graphTargetValue,
    'graphDefaultTolerance': graphDefaultTolerance,
    'graphTitle': graphTitle,
    'disabledCellIndexes': disabledCellIndexes,
    'fixedOkCellIndexes': fixedOkCellIndexes,
  };

  factory TableRowTemplate.fromJson(
    Map<dynamic, dynamic> j,
  ) => TableRowTemplate(
    label: j['label'] as String,
    specText: j['specText'] as String? ?? '',
    cellKind: cellKindFromStr(j['cellKind'] as String? ?? 'okNg'),
    specMin: (j['specMin'] as num?)?.toDouble(),
    specMax: (j['specMax'] as num?)?.toDouble(),
    unit: j['unit'] as String? ?? '',
    merged: j['merged'] as bool? ?? false,
    makerPnSn: j['makerPnSn'] as bool? ?? false,
    prefillText: j['prefillText'] as String?,
    makerLabel: j['makerLabel'] as String?,
    modelLabel: j['modelLabel'] as String?,
    groupKey: j['groupKey'] as String?,
    pmIndex: (j['pmIndex'] as num?)?.toInt(),
    cellSpecMin: (j['cellSpecMin'] as List?)
        ?.map((e) => (e as num?)?.toDouble())
        .toList(),
    cellSpecMax: (j['cellSpecMax'] as List?)
        ?.map((e) => (e as num?)?.toDouble())
        .toList(),
    photoSlotLabels:
        (j['photoSlotLabels'] as List?)?.map((e) => e.toString()).toList() ??
        const [],
    referenceImageUrls:
        (j['referenceImageUrls'] as List?)?.map((e) => e.toString()).toList() ??
        const [],
    referenceImageLabels:
        (j['referenceImageLabels'] as List?)
            ?.map((e) => e.toString())
            .toList() ??
        const [],
    choiceOptions:
        (j['choiceOptions'] as List?)?.map((e) => e.toString()).toList() ??
        const [],
    imageNote: j['imageNote'] as String? ?? '',
    graphInput: j['graphInput'] as bool? ?? false,
    fullWidthImage: j['fullWidthImage'] as bool? ?? false,
    displayOnly: j['displayOnly'] as bool? ?? false,
    extraSpecText: j['extraSpecText'] as String? ?? '',
    noOutOfSpecColoring: j['noOutOfSpecColoring'] as bool? ?? false,
    bulkFillRow: j['bulkFillRow'] as bool? ?? false,
    inlineTextEdit: j['inlineTextEdit'] as bool? ?? false,
    graphTargetValue: (j['graphTargetValue'] as num?)?.toDouble(),
    graphDefaultTolerance: (j['graphDefaultTolerance'] as num?)?.toDouble(),
    graphTitle: j['graphTitle'] as String? ?? '',
    disabledCellIndexes:
        (j['disabledCellIndexes'] as List?)
            ?.map((e) => (e as num).toInt())
            .toList() ??
        const [],
    fixedOkCellIndexes:
        (j['fixedOkCellIndexes'] as List?)
            ?.map((e) => (e as num).toInt())
            .toList() ??
        const [],
  );
}

String itemTypeToStr(InspectionItemType t) => t.toString().split('.').last;

InspectionItemType itemTypeFromStr(String s) =>
    InspectionItemType.values.firstWhere(
      (e) => itemTypeToStr(e) == s,
      orElse: () => InspectionItemType.simpleOkNg,
    );

/// 체크리스트 테이블의 행 템플릿 (예: Chamber Module / Main Module ...)
class ChecklistRowTemplate {
  final String name; // Check Item 명
  final String location; // 위치 (참고 텍스트, 예: "정면, 후면")

  ChecklistRowTemplate({required this.name, this.location = ''});

  Map<String, dynamic> toJson() => {'name': name, 'location': location};

  factory ChecklistRowTemplate.fromJson(Map<dynamic, dynamic> j) =>
      ChecklistRowTemplate(
        name: j['name'] as String,
        location: j['location'] as String? ?? '',
      );
}

/// 측정 탭 템플릿 (예: PM1 / PM2 / PM3)
class MeasurementTabTemplate {
  final String tabName; // PM1, PM2, PM3
  final int pointCount; // 측정 포인트 개수 (①~⑧ 등)
  final double specMin;
  final double specMax;
  final String unit; // mm, rpm 등
  final String specLabel; // 화면 표시용 (예: "Spec : 15.8mm(0/-0.05)")
  final String?
  referenceImageUrl; // 항상 표시되는 고정 참고 사진 (원본 CMM 측정결과지 등, 관리자 수정 가능)

  MeasurementTabTemplate({
    required this.tabName,
    required this.pointCount,
    required this.specMin,
    required this.specMax,
    this.unit = 'mm',
    this.specLabel = '',
    this.referenceImageUrl,
  });

  Map<String, dynamic> toJson() => {
    'tabName': tabName,
    'pointCount': pointCount,
    'specMin': specMin,
    'specMax': specMax,
    'unit': unit,
    'specLabel': specLabel,
    'referenceImageUrl': referenceImageUrl,
  };

  factory MeasurementTabTemplate.fromJson(Map<dynamic, dynamic> j) =>
      MeasurementTabTemplate(
        tabName: j['tabName'] as String,
        pointCount: (j['pointCount'] as num).toInt(),
        specMin: (j['specMin'] as num).toDouble(),
        specMax: (j['specMax'] as num).toDouble(),
        unit: j['unit'] as String? ?? 'mm',
        specLabel: j['specLabel'] as String? ?? '',
        referenceImageUrl: j['referenceImageUrl'] as String?,
      );
}

/// 검사 항목 템플릿 (설비군별 검사 시트를 구성하는 단위)
class InspectionItemTemplate {
  final String id;
  final int order; // 표시 순서
  final String title; // 예: "1.1 Slider 외관 확인 (OK / NG)"
  final String shortTitle; // 목록에 표시할 짧은 이름 (예: "장비 외관")
  final InspectionItemType type;
  final String description; // 검사 방법 설명
  final List<String> ngReasons; // 단순 OK/NG용 NG 사유 목록
  final List<ChecklistRowTemplate> checklistRows; // checklistTable용
  final List<MeasurementTabTemplate> measurementTabs; // measurement용
  final List<String> photoSlotLabels; // photoLog / simpleOkNg 참고 사진 라벨
  final List<String> referenceImageUrls; // 참고(모범) 사진 URL
  // referenceImageUrls와 1:1 대응되는 사진별 개별 캡션(예: "EFEM Front").
  // 원본 문서에서 표(Check Point) 하단에 "사진 참조)" 텍스트와 함께
  // 배치된 참고 사진들(표의 행이 아님)을 항목(섹션) 레벨에서 그대로
  // 재현하기 위한 필드. 행(TableRowTemplate)별 referenceImageUrls와 달리
  // 특정 Check Point 행에 속하지 않고 항목 전체 하단에 한 번만 표시된다.
  final List<String> itemReferenceImageLabels;
  final List<String> tableColumns; // dataTable용 컬럼명 (예: [PM1, PM2, PM3])
  final List<TableRowTemplate> tableRows; // dataTable용 행 정의
  final String specColumnHeader; // dataTable "Spec" 열 제목 커스터마이징 (예: "Pyro. No")
  final bool
  hideSpecColumn; // true면 Spec 열 자체를 표시하지 않음 (원본에 Spec 열이 없는 표: MFC/APC S/N Check)
  final String
  checkPointColumnHeader; // dataTable 첫 열(Check Point) 제목 커스터마이징 (예: "MFC")
  final String footnote; // dataTable 표 하단에 표시되는 참고 문구 (예: "RTS전용 설비: 615W...")
  // dataTable 열 폭 배율 (기본 1.0 = 기존과 동일한 폭 유지). 화면(고정 width)/
  // DOCX(pct)/PDF(flex) 3곳 모두 각자의 기본 폭 상수에 이 배율을 곱해서
  // 적용하므로, 항목별로 열 폭 비율을 다르게 지정할 수 있다(예: 2.14
  // Pyrometer S/N Check에서 Check Point/Pyro No 열은 좁히고 Serial/
  // Host&Firmware Ver. 열은 넓히는 용도).
  final double labelColumnScale; // Check Point(첫 열) 폭 배율
  final double specColumnScale; // Spec 열 폭 배율
  final double dataColumnScale; // PM1/PM2/PM3 등 데이터 열 폭 배율 (열마다 공통 적용)
  // 표 하단 참고 사진(referenceImageUrls)의 기본 최대 크기(maxHeight/
  // maxWidth)에 곱하는 배율(기본 1.0 = 기존과 동일). ELEC SETTING/JUMPER
  // CONNECTOR CHECK처럼 사진이 다른 항목보다 다소 커 보인다는 피드백이 있는
  // 항목만 1.0 미만으로 지정해 더 작게 표시할 수 있다.
  final double referenceImageScale;
  // 요청(가스 종류는 설비군/고객사 사양서에 따라 달라질 수 있어, 양식을 매번
  // 코드로 고쳐야 하는 상황을 막기 위함): true면 이 항목(Gas Flow Test,
  // Regulator Leak Check 등 가스 종류가 행으로 나열되는 dataTable 항목)은
  // 검수 실행 화면에서 현장 검수자가 직접 가스 행을 추가/삭제하고 가스명·
  // Spec 문구를 수정할 수 있다. 기본값(false)인 다른 모든 항목은 기존과
  // 동일하게 양식에 정의된 행 구성이 고정된다.
  final bool gasRowEditable;

  InspectionItemTemplate({
    required this.id,
    required this.order,
    required this.title,
    required this.shortTitle,
    required this.type,
    this.description = '',
    this.ngReasons = const [],
    this.checklistRows = const [],
    this.measurementTabs = const [],
    this.photoSlotLabels = const [],
    this.referenceImageUrls = const [],
    this.itemReferenceImageLabels = const [],
    this.tableColumns = const [],
    this.tableRows = const [],
    this.specColumnHeader = 'Spec',
    this.hideSpecColumn = false,
    this.checkPointColumnHeader = 'Check Point',
    this.footnote = '',
    this.labelColumnScale = 1.0,
    this.specColumnScale = 1.0,
    this.dataColumnScale = 1.0,
    this.referenceImageScale = 1.0,
    this.gasRowEditable = false,
  });

  /// [요청 반영] 설비군 내 고객사 오버라이드 양식(예: MP SEC → MP SKH)을
  /// "차이나는 필드만" 간결하게 작성하기 위한 헬퍼. 지정하지 않은 필드는
  /// 원본 항목의 값을 그대로 유지한다. id/order/title 등은 보통 함께
  /// 바꿔야 하므로 모두 named 파라미터로 노출한다.
  InspectionItemTemplate copyWith({
    String? id,
    int? order,
    String? title,
    String? shortTitle,
    InspectionItemType? type,
    String? description,
    List<String>? ngReasons,
    List<ChecklistRowTemplate>? checklistRows,
    List<MeasurementTabTemplate>? measurementTabs,
    List<String>? photoSlotLabels,
    List<String>? referenceImageUrls,
    List<String>? itemReferenceImageLabels,
    List<String>? tableColumns,
    List<TableRowTemplate>? tableRows,
    String? specColumnHeader,
    bool? hideSpecColumn,
    String? checkPointColumnHeader,
    String? footnote,
    double? labelColumnScale,
    double? specColumnScale,
    double? dataColumnScale,
    double? referenceImageScale,
    bool? gasRowEditable,
  }) => InspectionItemTemplate(
    id: id ?? this.id,
    order: order ?? this.order,
    title: title ?? this.title,
    shortTitle: shortTitle ?? this.shortTitle,
    type: type ?? this.type,
    description: description ?? this.description,
    ngReasons: ngReasons ?? this.ngReasons,
    checklistRows: checklistRows ?? this.checklistRows,
    measurementTabs: measurementTabs ?? this.measurementTabs,
    photoSlotLabels: photoSlotLabels ?? this.photoSlotLabels,
    referenceImageUrls: referenceImageUrls ?? this.referenceImageUrls,
    itemReferenceImageLabels:
        itemReferenceImageLabels ?? this.itemReferenceImageLabels,
    tableColumns: tableColumns ?? this.tableColumns,
    tableRows: tableRows ?? this.tableRows,
    specColumnHeader: specColumnHeader ?? this.specColumnHeader,
    hideSpecColumn: hideSpecColumn ?? this.hideSpecColumn,
    checkPointColumnHeader:
        checkPointColumnHeader ?? this.checkPointColumnHeader,
    footnote: footnote ?? this.footnote,
    labelColumnScale: labelColumnScale ?? this.labelColumnScale,
    specColumnScale: specColumnScale ?? this.specColumnScale,
    dataColumnScale: dataColumnScale ?? this.dataColumnScale,
    referenceImageScale: referenceImageScale ?? this.referenceImageScale,
    gasRowEditable: gasRowEditable ?? this.gasRowEditable,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'order': order,
    'title': title,
    'shortTitle': shortTitle,
    'type': itemTypeToStr(type),
    'description': description,
    'ngReasons': ngReasons,
    'checklistRows': checklistRows.map((e) => e.toJson()).toList(),
    'measurementTabs': measurementTabs.map((e) => e.toJson()).toList(),
    'photoSlotLabels': photoSlotLabels,
    'referenceImageUrls': referenceImageUrls,
    'itemReferenceImageLabels': itemReferenceImageLabels,
    'tableColumns': tableColumns,
    'tableRows': tableRows.map((e) => e.toJson()).toList(),
    'specColumnHeader': specColumnHeader,
    'hideSpecColumn': hideSpecColumn,
    'checkPointColumnHeader': checkPointColumnHeader,
    'footnote': footnote,
    'labelColumnScale': labelColumnScale,
    'specColumnScale': specColumnScale,
    'dataColumnScale': dataColumnScale,
    'referenceImageScale': referenceImageScale,
    'gasRowEditable': gasRowEditable,
  };

  /// [요청 반영: 공통/고유 항목 자동 판별] "제목과 내용이 완전히 동일한
  /// 것만 공통 항목으로 보고, 조금이라도 다르면 고객사/설비군 고유 항목으로
  /// 본다"는 기준에 맞춰, id/order(문서마다 당연히 다른 식별자)를 제외한
  /// 실제 검사 내용(제목/설명/표/사진 라벨 등)만으로 두 항목이 같은지
  /// 비교하기 위한 지문 문자열. 두 InspectionItemTemplate의 contentFingerprint
  /// 가 같으면 "완전히 동일한 공통 항목", 다르면 "그 설비군/고객사만의
  /// 고유 항목"으로 취급한다(group_list_screen.dart에서 사용).
  ///
  /// [버그 수정] 같은 항목이라도 다른 고객사용 양식에서는 앞뒤 항목 추가/삭제
  /// 때문에 번호(예: "2.8" vs "2.9", "2.19" vs "2.18")만 밀리는 경우가 많다.
  /// 제목 전체를 그대로 비교하면 이런 항목까지 "고유 항목"으로 잘못 분류되어
  /// 버튼/통계상 항목 수가 실제보다 크게 부풀려진다(예: MP 76개가 127개로 표시).
  /// 따라서 제목 앞의 번호 접두사("1.2 ", "2.19 "처럼 숫자.숫자... 형태)는
  /// 지문 비교에서 제외하고, 번호를 뺀 제목 본문 + 나머지 실제 검사 내용
  /// (설명/표/Spec/사진 라벨 등)으로만 동일 여부를 판단한다.
  String get contentFingerprint {
    final j = toJson();
    final copy = Map<String, dynamic>.from(j)
      ..remove('id')
      ..remove('order')
      ..['title'] = _stripLeadingItemNumber(title);
    return copy.toString();
  }

  static String _stripLeadingItemNumber(String title) =>
      title.replaceFirst(RegExp(r'^[0-9]+(\.[0-9]+)*\s*'), '').trim();

  /// [요청 반영: VAC 설비군 간 공통 항목 후보 판별 — "PM 개수 차이만"은
  /// 예외] LR(PM1/PM2/PM3 3챔버)과 RPNA(PM1/PM2 2챔버)처럼 설비군마다
  /// 보유한 PM(공정 챔버) 개수 자체가 다른 경우, Check Point/Spec/설명/
  /// 사진 등 실제 검사 내용은 완전히 같은데도 표의 PM 열 개수(tableColumns)
  /// 와 그에 대응하는 cellSpecMin/Max 배열 길이만 달라 [contentFingerprint]
  /// 로는 "다른 항목"으로 잘못 분류되는 사례가 다수 있었다(예: K-Maglev
  /// Check, APC Serial Number Check, Lamp Check 등).
  ///
  /// 이 함수는 "뒤쪽 PM 컬럼 유무" 차이 하나만 눈감아주고, 그 밖의 모든
  /// 요소는 요청대로 엄격하게 비교한다:
  /// - 표 행(tableRows) **개수**가 다르면 무조건 다른 항목으로 판단한다
  ///   (PM 개수 차이는 "컬럼" 수의 차이이지 "행" 수의 차이가 아니므로,
  ///   행 개수 차이는 전부 실질적인 설비 구조 차이로 간주).
  /// - 남아있는 각 행도 [TableRowTemplate.equalsIgnoringTrailingPmColumns]
  ///   로 비교해 label/specText/cellKind 등은 완전히 같아야 하고,
  ///   cellSpecMin/Max는 "짧은 쪽 길이만큼"만 같으면 된다(그 구간에서조차
  ///   다르면 역시 다른 항목으로 판단).
  /// - description/ngReasons/checklistRows/measurementTabs/
  ///   referenceImageUrls/footnote 등 PM 개수와 무관한 모든 필드는 완전히
  ///   동일해야 한다. tableColumns만 예외로 비교하지 않는다(PM1/PM2 vs
  ///   PM1/PM2/PM3 차이 자체가 이 함수의 유일한 허용 예외이기 때문).
  bool contentEqualsIgnoringPmCount(InspectionItemTemplate other) {
    if (_stripLeadingItemNumber(title) != _stripLeadingItemNumber(other.title)) {
      return false;
    }
    if (type != other.type) return false;
    if (description != other.description) return false;
    if (ngReasons.toString() != other.ngReasons.toString()) return false;
    if (checklistRows.map((e) => e.toJson()).toString() !=
        other.checklistRows.map((e) => e.toJson()).toString()) {
      return false;
    }
    if (measurementTabs.map((e) => e.toJson()).toString() !=
        other.measurementTabs.map((e) => e.toJson()).toString()) {
      return false;
    }
    if (photoSlotLabels.toString() != other.photoSlotLabels.toString()) {
      return false;
    }
    if (referenceImageUrls.toString() != other.referenceImageUrls.toString()) {
      return false;
    }
    if (itemReferenceImageLabels.toString() !=
        other.itemReferenceImageLabels.toString()) {
      return false;
    }
    if (specColumnHeader != other.specColumnHeader) return false;
    if (hideSpecColumn != other.hideSpecColumn) return false;
    if (checkPointColumnHeader != other.checkPointColumnHeader) return false;
    if (footnote != other.footnote) return false;
    if (labelColumnScale != other.labelColumnScale) return false;
    if (specColumnScale != other.specColumnScale) return false;
    if (dataColumnScale != other.dataColumnScale) return false;
    if (referenceImageScale != other.referenceImageScale) return false;
    if (gasRowEditable != other.gasRowEditable) return false;

    // 요청: "표 안에서 행 수가 더 많거나 적은 것 등등 내용 차이가 날 경우는
    // 다르다고 판단" — 행 개수 자체가 다르면 더 볼 것도 없이 다른 항목.
    if (tableRows.length != other.tableRows.length) return false;
    for (var i = 0; i < tableRows.length; i++) {
      if (!tableRows[i].equalsIgnoringTrailingPmColumns(other.tableRows[i])) {
        return false;
      }
    }
    return true;
  }

  factory InspectionItemTemplate.fromJson(
    Map<dynamic, dynamic> j,
  ) => InspectionItemTemplate(
    id: j['id'] as String,
    order: (j['order'] as num).toInt(),
    title: j['title'] as String,
    shortTitle: j['shortTitle'] as String? ?? j['title'] as String,
    type: itemTypeFromStr(j['type'] as String),
    description: j['description'] as String? ?? '',
    ngReasons:
        (j['ngReasons'] as List?)?.map((e) => e.toString()).toList() ?? [],
    checklistRows:
        (j['checklistRows'] as List?)
            ?.map(
              (e) => ChecklistRowTemplate.fromJson(
                Map<dynamic, dynamic>.from(e as Map),
              ),
            )
            .toList() ??
        [],
    measurementTabs:
        (j['measurementTabs'] as List?)
            ?.map(
              (e) => MeasurementTabTemplate.fromJson(
                Map<dynamic, dynamic>.from(e as Map),
              ),
            )
            .toList() ??
        [],
    photoSlotLabels:
        (j['photoSlotLabels'] as List?)?.map((e) => e.toString()).toList() ??
        [],
    referenceImageUrls:
        (j['referenceImageUrls'] as List?)?.map((e) => e.toString()).toList() ??
        [],
    itemReferenceImageLabels:
        (j['itemReferenceImageLabels'] as List?)
            ?.map((e) => e.toString())
            .toList() ??
        [],
    tableColumns:
        (j['tableColumns'] as List?)?.map((e) => e.toString()).toList() ?? [],
    tableRows:
        (j['tableRows'] as List?)
            ?.map(
              (e) => TableRowTemplate.fromJson(
                Map<dynamic, dynamic>.from(e as Map),
              ),
            )
            .toList() ??
        [],
    specColumnHeader: j['specColumnHeader'] as String? ?? 'Spec',
    hideSpecColumn: j['hideSpecColumn'] as bool? ?? false,
    checkPointColumnHeader:
        j['checkPointColumnHeader'] as String? ?? 'Check Point',
    footnote: j['footnote'] as String? ?? '',
    labelColumnScale: (j['labelColumnScale'] as num?)?.toDouble() ?? 1.0,
    specColumnScale: (j['specColumnScale'] as num?)?.toDouble() ?? 1.0,
    dataColumnScale: (j['dataColumnScale'] as num?)?.toDouble() ?? 1.0,
    referenceImageScale: (j['referenceImageScale'] as num?)?.toDouble() ?? 1.0,
    gasRowEditable: j['gasRowEditable'] as bool? ?? false,
  );
}

/// 검수 양식(InspectionTemplateSet)의 개정 이력 한 줄.
///
/// [요청 반영] 서버에서 실제로 쓰던 "INSPECTION CHECK SHEET" 문서의
/// History 표(페일 Rev No. / 개정 내용 / 개정 일자 / 담당자 4개 컬럼)를
/// 앱에도 그대로 들여와, 양식이 수정될 때마다 "무엇을, 언제, 누가" 바꿨는지
/// 조회할 수 있게 한다.
class RevisionEntry {
  final String revNo; // 예: "Rev. E00"
  final String content; // 개정 내용
  final String date; // 개정 일자, 예: "2024.03.26" (자유 텍스트로 보관)
  final String author; // 담당자

  RevisionEntry({
    required this.revNo,
    required this.content,
    required this.date,
    required this.author,
  });

  Map<String, dynamic> toJson() => {
    'revNo': revNo,
    'content': content,
    'date': date,
    'author': author,
  };

  factory RevisionEntry.fromJson(Map<dynamic, dynamic> j) => RevisionEntry(
    revNo: j['revNo'] as String? ?? '',
    content: j['content'] as String? ?? '',
    date: j['date'] as String? ?? '',
    author: j['author'] as String? ?? '',
  );
}

/// 설비군(+고객사)에 매핑된 검사 양식(체크시트) 세트.
///
/// 실무에서는 "설비군" 폴더 안에 "고객사"별 하위 폴더로 양식을 관리한다.
/// 즉 양식의 실제 키는 (groupId, customerId) 조합이며, customerId가 null/빈 값이면
/// 해당 설비군의 "공통/기본" 양식(고객사별 하위 폴더가 없을 때 사용하는 기본값)이다.
/// 사이트(라인)는 양식 내용에는 영향을 주지 않고 설비 호기 조직화 용도로만 쓰인다.
class InspectionTemplateSet {
  final String id;
  final String groupId; // EquipGroup.id
  final String? customerId; // null이면 해당 설비군의 공통/기본 양식
  final String name; // 양식 이름 예: "Load Lock Robot 검수 양식"
  final List<InspectionItemTemplate> items;
  // 개정 이력(최신 항목이 리스트 뒤에 오도록 저장). 과거 데이터(이 필드가
  // 없던 버전)는 빈 리스트로 역호환 처리된다.
  final List<RevisionEntry> revisionHistory;
  // [요청 반영: RPNA 국내/해외는 고객사가 아니라 사이트로 구분] 같은 고객사
  // (예: SKH)라도 특정 사이트(Site.code, 예: Wuxi의 'C2'/'C2F')에서만 이
  // 전용 양식이 적용되어야 하는 경우에 사용. null이면 종전처럼 고객사
  // 전체에 적용되는 전용 양식이다. DataService.templateSetFor()가 siteId를
  // 함께 받으면 이 목록으로 사이트를 먼저 가려내고, 일치하지 않으면 공통
  // (customerId==null) 양식으로 폴백한다.
  final List<String>? siteCodes;

  InspectionTemplateSet({
    required this.id,
    required this.groupId,
    this.customerId,
    required this.name,
    required this.items,
    this.revisionHistory = const [],
    this.siteCodes,
  });

  /// [요청 반영: ATM/VAC 공통 항목 Pool 자동 전파] 공통 항목을 연결된 양식에
  /// 반영(upsert)하거나 개정 이력 한 줄을 추가할 때, items/revisionHistory
  /// 외 나머지 필드는 그대로 유지한 채 간결하게 새 인스턴스를 만들기 위한 헬퍼.
  InspectionTemplateSet copyWith({
    String? id,
    String? groupId,
    String? customerId,
    String? name,
    List<InspectionItemTemplate>? items,
    List<RevisionEntry>? revisionHistory,
    List<String>? siteCodes,
  }) => InspectionTemplateSet(
    id: id ?? this.id,
    groupId: groupId ?? this.groupId,
    customerId: customerId ?? this.customerId,
    name: name ?? this.name,
    items: items ?? this.items,
    revisionHistory: revisionHistory ?? this.revisionHistory,
    siteCodes: siteCodes ?? this.siteCodes,
  );

  /// [요청 반영] PDF/Word 바닥글의 "Rev. B01 (2022.10)" 고정 문구를, 이
  /// 양식의 개정 이력(revisionHistory) 중 가장 최신 항목(리스트의 마지막
  /// 요소, revision_history_screen.dart와 동일하게 "추가된 순서 = 과거→
  /// 최신" 가정)의 Rev No.+개정 일자로 자동 대체하기 위한 헬퍼.
  /// 이력이 비어 있는 설비군(개정 이력 데이터가 아직 없는 MP/MPn/LPO 등)은
  /// null을 반환하며, 호출 측(equip_cover_label.dart)에서 fallback 기본값
  /// ("Rev. B01 (2022.10)")을 사용한다.
  RevisionEntry? get latestRevision =>
      revisionHistory.isEmpty ? null : revisionHistory.last;

  /// "Rev. E12 (2026.06.04)" 형태의 바닥글 표시용 문자열. latestRevision이
  /// 없으면 null(호출 측에서 fallback 처리).
  String? get latestRevisionLabel {
    final r = latestRevision;
    if (r == null) return null;
    return '${r.revNo} (${r.date})';
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'groupId': groupId,
    'customerId': customerId,
    'name': name,
    'items': items.map((e) => e.toJson()).toList(),
    'revisionHistory': revisionHistory.map((e) => e.toJson()).toList(),
    'siteCodes': siteCodes,
  };

  factory InspectionTemplateSet.fromJson(
    Map<dynamic, dynamic> j,
  ) => InspectionTemplateSet(
    id: j['id'] as String,
    groupId: j['groupId'] as String,
    customerId: j['customerId'] as String?,
    name: j['name'] as String,
    items: (j['items'] as List)
        .map(
          (e) => InspectionItemTemplate.fromJson(
            Map<dynamic, dynamic>.from(e as Map),
          ),
        )
        .toList(),
    revisionHistory:
        (j['revisionHistory'] as List?)
            ?.map((e) => RevisionEntry.fromJson(Map<dynamic, dynamic>.from(e)))
            .toList() ??
        const [],
    siteCodes: (j['siteCodes'] as List?)?.map((e) => e as String).toList(),
  );
}
