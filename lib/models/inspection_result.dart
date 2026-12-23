import '../utils/item_category.dart';

enum JudgeResult { none, ok, ng, na }

String judgeToStr(JudgeResult r) => r.toString().split('.').last;
JudgeResult judgeFromStr(String s) => JudgeResult.values.firstWhere(
  (e) => judgeToStr(e) == s,
  orElse: () => JudgeResult.none,
);

/// 사진 슬롯 결과 (라벨 + base64 인코딩된 이미지 데이터)
class PhotoSlotResult {
  String label;
  String? base64Data; // null이면 미촬영

  PhotoSlotResult({required this.label, this.base64Data});

  Map<String, dynamic> toJson() => {'label': label, 'base64Data': base64Data};

  factory PhotoSlotResult.fromJson(Map<dynamic, dynamic> j) => PhotoSlotResult(
    label: j['label'] as String,
    base64Data: j['base64Data'] as String?,
  );
}

/// 체크리스트 테이블의 행 결과
class ChecklistRowResult {
  String name;
  String location;
  JudgeResult result;

  ChecklistRowResult({
    required this.name,
    this.location = '',
    this.result = JudgeResult.none,
  });

  Map<String, dynamic> toJson() => {
    'name': name,
    'location': location,
    'result': judgeToStr(result),
  };

  factory ChecklistRowResult.fromJson(Map<dynamic, dynamic> j) =>
      ChecklistRowResult(
        name: j['name'] as String,
        location: j['location'] as String? ?? '',
        result: judgeFromStr(j['result'] as String? ?? 'none'),
      );
}

/// dataTable 한 셀의 결과값. cellKind에 따라 사용하는 필드가 다름.
/// okNg: judge 사용 / number: numberValue 사용 / text: textValue 사용
class TableCellResult {
  JudgeResult judge;
  double? numberValue;
  String numberRawText; // 숫자 원본 표기 (예: "2.57e-3"), 비어있으면 numberValue 기본 표시 사용
  String textValue;
  // makerPnSn 행일 때 text 셀 대신 사용하는 3필드
  String makerValue;
  String pnValue;
  String snValue;

  TableCellResult({
    this.judge = JudgeResult.none,
    this.numberValue,
    this.numberRawText = '',
    this.textValue = '',
    this.makerValue = '',
    this.pnValue = '',
    this.snValue = '',
  });

  bool get isFilled =>
      judge != JudgeResult.none ||
      numberValue != null ||
      textValue.isNotEmpty ||
      makerValue.isNotEmpty ||
      pnValue.isNotEmpty ||
      snValue.isNotEmpty;

  /// 숫자 셀의 화면 표시용 문자열. 사용자가 "2.57e-3" 처럼 입력한 원본 표기가
  /// 있으면 그대로 보존해서 보여주고, 없으면 소수 표기(2자리)로 표시한다.
  String get numberDisplay {
    if (numberValue == null) return '-';
    if (numberRawText.isNotEmpty) return numberRawText;
    return numberValue!.toStringAsFixed(2);
  }

  Map<String, dynamic> toJson() => {
    'judge': judgeToStr(judge),
    'numberValue': numberValue,
    'numberRawText': numberRawText,
    'textValue': textValue,
    'makerValue': makerValue,
    'pnValue': pnValue,
    'snValue': snValue,
  };

  factory TableCellResult.fromJson(Map<dynamic, dynamic> j) => TableCellResult(
    judge: judgeFromStr(j['judge'] as String? ?? 'none'),
    numberValue: (j['numberValue'] as num?)?.toDouble(),
    numberRawText: j['numberRawText'] as String? ?? '',
    textValue: j['textValue'] as String? ?? '',
    makerValue: j['makerValue'] as String? ?? '',
    pnValue: j['pnValue'] as String? ?? '',
    snValue: j['snValue'] as String? ?? '',
  );
}

/// dataTable 한 행의 결과 (여러 컬럼의 셀을 가짐)
class TableRowResult {
  String label;
  String specText;
  String cellKindStr;
  double? specMin;
  double? specMax;
  String unit;
  bool merged; // true면 셀 1개로 병합 표시 (cells.length == 1)
  bool makerPnSn; // true면 text 셀이 Maker/P·N/S·N 3필드 입력 UI로 표시
  String? makerLabel; // 참고정보 Maker 열 표시값
  String? modelLabel; // 참고정보 Model 열 표시값
  String? groupKey; // 일괄적용 그룹 키
  int? pmIndex; // 0=PM1, 1=PM2, 2=PM3...
  List<double?>? cellSpecMin; // 컬럼별 개별 하한 (0%/50%/100% 등 컬럼마다 다른 스펙)
  List<double?>? cellSpecMax; // 컬럼별 개별 상한
  List<TableCellResult> cells; // tableColumns 순서와 동일 (merged면 길이 1)
  // 행 단위 NG 상세 (한 화면에 여러 NG 행이 있을 수 있으므로 행별로 사유를 보관)
  List<String> ngCauses;
  String ngDetail;
  List<String> ngPhotos;
  // NG 개선 완료일 (고객 보고용 문서 맨 뒤 "NG 이력 요약" 표에 표시).
  // null이면 "미개선"으로 간주한다.
  DateTime? ngResolvedDate;
  // 행 전용 사진 슬롯 (예: He Leak Check의 PM별 Pre/Post 사진)
  List<PhotoSlotResult> photoSlots;
  List<String> photoSlotLabels; // 템플릿에서 복사된 슬롯 라벨 목록
  List<String> referenceImageUrls; // 항상 표시되는 고정 참고 사진 (템플릿에서 복사)
  List<String> referenceImageLabels; // 사진별 개별 캡션 (예: "Half", "Bar", 템플릿에서 복사)
  List<String> choiceOptions; // cellKindStr이 choice일 때 선택 가능한 옵션 목록
  String imageNote; // 참고 사진 바로 아래에 표시되는 행 전용 설명 문구 (템플릿에서 복사)
  bool graphInput; // true면 "그래프 데이터 입력" 기능 표시 (예: RTO Profile)
  bool fullWidthImage; // true면 referenceImageUrls(1개)를 페이지 좌우 폭 꽉 채워 표시 (버튼 없음)
  // true면 실제 검사 항목이 아니라 참고 사진 전용 행 (OK/NG 판정 버튼 없음,
  // 완료/NG 체크 대상에서 제외). 템플릿에서 복사됨.
  bool displayOnly;
  String?
  chartDataJson; // graphInput 행에 입력된 숫자 데이터(재수정용, ChartInputData.toJson())
  // 요청(2.17 Reflection Check): Check Point/Pyro.No 열과 별개로 원본 문서의
  // "Spec"(예: "Emissivity 0.681 Wafer: 9000±200") 텍스트를 항상 표시만
  // 하는 추가 열에 보여주기 위한 필드. 비어있으면 Spec 추가 열 자체를 그리지 않는다.
  String extraSpecText;
  // 요청(2.17 Reflection Check): true면 숫자 셀의 OK/NG(초록/빨강) 자동 판정
  // 색상을 끄고, 입력값을 있는 그대로(중립 색)만 표시한다.
  bool noOutOfSpecColoring;
  // 요청(2.18 Lamp Check): PM1~3 값이 대부분 동일한 행에 "일괄 적용" 버튼을
  // 표시해서 첫 번째로 입력한 값을 나머지 컬럼에 복사할 수 있게 한다.
  bool bulkFillRow;
  // 요청(2.18 Lamp Check Lot Number/개수 확인): 팝업 대신 표 셀 안에서 바로
  // 여러 줄 입력이 가능한 text 셀로 렌더링한다.
  bool inlineTextEdit;
  // 요청(4.4 Process Profile Check): null이 아니면 이 graphInput 행은
  // "타겟값 ± 허용오차" 평평한 상하한 방식(템플릿의 graphTargetValue 참조).
  double? graphTargetValue;
  double? graphDefaultTolerance;
  String graphTitle;
  // 요청(ELEC SETTING / JUMPER CONNECTOR CHECK "-2Q1 UPS MCCB"): 해당
  // 인덱스(0=PM1, 1=PM2, 2=PM3...)의 열은 원본 문서상 측정 대상이 아니어
  // 항상 회색 "N/A"로 고정 표시되고 탭해도 바뀌지 않으며, 완료/NG
  // 판정에서도 제외된다(템플릿에서 복사됨).
  List<int> disabledCellIndexes;
  // 요청(2.18/2.20 Reflection Check "0.225" 열): 해당 열은 원본 문서상 판정
  // 기준이 없어 숫자 입력 대신 항상 초록색 "OK"로 고정 표시되고 탭해도
  // 바뀌지 않으며, 완료/NG 판정에서 항상 '정상(OK)'으로 취급된다
  // (템플릿에서 복사됨).
  List<int> fixedOkCellIndexes;

  TableRowResult({
    required this.label,
    this.specText = '',
    this.cellKindStr = 'okNg',
    this.specMin,
    this.specMax,
    this.unit = '',
    this.merged = false,
    this.makerPnSn = false,
    this.makerLabel,
    this.modelLabel,
    this.groupKey,
    this.pmIndex,
    this.cellSpecMin,
    this.cellSpecMax,
    required this.cells,
    this.ngCauses = const [],
    this.ngDetail = '',
    this.ngPhotos = const [],
    this.ngResolvedDate,
    this.photoSlots = const [],
    this.photoSlotLabels = const [],
    this.referenceImageUrls = const [],
    this.referenceImageLabels = const [],
    this.choiceOptions = const [],
    this.imageNote = '',
    this.graphInput = false,
    this.fullWidthImage = false,
    this.displayOnly = false,
    this.chartDataJson,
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

  double? _minFor(int ci) => specMinFor(ci);
  double? _maxFor(int ci) => specMaxFor(ci);

  /// 컬럼(ci)별 개별 하한. cellSpecMin에 값이 없으면 행 전체 specMin으로 폴백.
  double? specMinFor(int ci) =>
      (cellSpecMin != null &&
          ci < cellSpecMin!.length &&
          cellSpecMin![ci] != null)
      ? cellSpecMin![ci]
      : specMin;

  /// 컬럼(ci)별 개별 상한. cellSpecMax에 값이 없으면 행 전체 specMax로 폴백.
  double? specMaxFor(int ci) =>
      (cellSpecMax != null &&
          ci < cellSpecMax!.length &&
          cellSpecMax![ci] != null)
      ? cellSpecMax![ci]
      : specMax;

  bool get isComplete =>
      displayOnly ||
      cells.asMap().entries.every(
        (e) =>
            disabledCellIndexes.contains(e.key) ||
            fixedOkCellIndexes.contains(e.key) ||
            e.value.isFilled,
      );

  bool get hasNg {
    if (displayOnly) return false;
    if (cellKindStr == 'okNg') {
      return cells.asMap().entries.any(
        (e) =>
            !disabledCellIndexes.contains(e.key) &&
            e.value.judge == JudgeResult.ng,
      );
    }
    if (cellKindStr == 'number') {
      for (var ci = 0; ci < cells.length; ci++) {
        if (fixedOkCellIndexes.contains(ci)) continue;
        final c = cells[ci];
        if (c.numberValue == null) continue;
        final min = _minFor(ci);
        final max = _maxFor(ci);
        if ((min != null && c.numberValue! < min) ||
            (max != null && c.numberValue! > max)) {
          return true;
        }
      }
      return false;
    }
    return false;
  }

  Map<String, dynamic> toJson() => {
    'label': label,
    'specText': specText,
    'cellKindStr': cellKindStr,
    'specMin': specMin,
    'specMax': specMax,
    'unit': unit,
    'merged': merged,
    'makerPnSn': makerPnSn,
    'makerLabel': makerLabel,
    'modelLabel': modelLabel,
    'groupKey': groupKey,
    'pmIndex': pmIndex,
    'cellSpecMin': cellSpecMin,
    'cellSpecMax': cellSpecMax,
    'cells': cells.map((e) => e.toJson()).toList(),
    'ngCauses': ngCauses,
    'ngDetail': ngDetail,
    'ngPhotos': ngPhotos,
    'ngResolvedDate': ngResolvedDate?.toIso8601String(),
    'photoSlots': photoSlots.map((e) => e.toJson()).toList(),
    'photoSlotLabels': photoSlotLabels,
    'referenceImageUrls': referenceImageUrls,
    'referenceImageLabels': referenceImageLabels,
    'choiceOptions': choiceOptions,
    'imageNote': imageNote,
    'graphInput': graphInput,
    'fullWidthImage': fullWidthImage,
    'displayOnly': displayOnly,
    'chartDataJson': chartDataJson,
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

  factory TableRowResult.fromJson(Map<dynamic, dynamic> j) => TableRowResult(
    label: j['label'] as String,
    specText: j['specText'] as String? ?? '',
    cellKindStr: j['cellKindStr'] as String? ?? 'okNg',
    specMin: (j['specMin'] as num?)?.toDouble(),
    specMax: (j['specMax'] as num?)?.toDouble(),
    unit: j['unit'] as String? ?? '',
    merged: j['merged'] as bool? ?? false,
    makerPnSn: j['makerPnSn'] as bool? ?? false,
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
    cells:
        (j['cells'] as List?)
            ?.map(
              (e) => TableCellResult.fromJson(
                Map<dynamic, dynamic>.from(e as Map),
              ),
            )
            .toList() ??
        [],
    ngCauses: (j['ngCauses'] as List?)?.map((e) => e.toString()).toList() ?? [],
    ngDetail: j['ngDetail'] as String? ?? '',
    ngPhotos: (j['ngPhotos'] as List?)?.map((e) => e.toString()).toList() ?? [],
    ngResolvedDate: j['ngResolvedDate'] == null
        ? null
        : DateTime.tryParse(j['ngResolvedDate'] as String),
    photoSlots:
        (j['photoSlots'] as List?)
            ?.map(
              (e) => PhotoSlotResult.fromJson(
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
    referenceImageLabels:
        (j['referenceImageLabels'] as List?)
            ?.map((e) => e.toString())
            .toList() ??
        [],
    imageNote: j['imageNote'] as String? ?? '',
    graphInput: j['graphInput'] as bool? ?? false,
    fullWidthImage: j['fullWidthImage'] as bool? ?? false,
    displayOnly: j['displayOnly'] as bool? ?? false,
    chartDataJson: j['chartDataJson'] as String?,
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
        [],
    fixedOkCellIndexes:
        (j['fixedOkCellIndexes'] as List?)
            ?.map((e) => (e as num).toInt())
            .toList() ??
        [],
  );
}

/// 측정 탭 하나의 결과 (포인트별 측정값)
class MeasurementTabResult {
  String tabName;
  List<double?> values; // 포인트별 측정값 (index 0 = 포인트1)
  double specMin;
  double specMax;
  String unit;
  String specLabel;
  String? screenshotBase64; // 측정 결과 스크린샷 (OCR 자동 인식용)
  String? referenceImageUrl; // 항상 표시되는 고정 참고 사진 (템플릿에서 복사, 관리자 수정 가능)

  MeasurementTabResult({
    required this.tabName,
    required this.values,
    required this.specMin,
    required this.specMax,
    this.unit = 'mm',
    this.specLabel = '',
    this.screenshotBase64,
    this.referenceImageUrl,
  });

  bool get isPass {
    final filled = values.where((v) => v != null).cast<double>();
    if (filled.isEmpty) return false;
    return filled.every((v) => v >= specMin && v <= specMax);
  }

  bool get isComplete => values.every((v) => v != null);

  double? get average {
    final filled = values.where((v) => v != null).cast<double>();
    if (filled.isEmpty) return null;
    return filled.reduce((a, b) => a + b) / filled.length;
  }

  Map<String, dynamic> toJson() => {
    'tabName': tabName,
    'values': values,
    'specMin': specMin,
    'specMax': specMax,
    'unit': unit,
    'specLabel': specLabel,
    'screenshotBase64': screenshotBase64,
    'referenceImageUrl': referenceImageUrl,
  };

  factory MeasurementTabResult.fromJson(Map<dynamic, dynamic> j) =>
      MeasurementTabResult(
        tabName: j['tabName'] as String,
        values: (j['values'] as List)
            .map((e) => e == null ? null : (e as num).toDouble())
            .toList(),
        specMin: (j['specMin'] as num).toDouble(),
        specMax: (j['specMax'] as num).toDouble(),
        unit: j['unit'] as String? ?? 'mm',
        specLabel: j['specLabel'] as String? ?? '',
        screenshotBase64: j['screenshotBase64'] as String?,
        referenceImageUrl: j['referenceImageUrl'] as String?,
      );
}

/// 검사 항목 하나에 대한 결과 (세션 내)
class InspectionItemResult {
  final String templateId;
  // 주의(재발 수정, Round5): title/shortTitle/description은 세션 생성 시
  // 템플릿에서 스냅샷으로 복사되는데, 과거에는 final이라 이후 seed_data.dart
  // 에서 템플릿 문구(예: Clamp Ring 제목)를 고쳐도 이미 만들어진 기존 세션
  // (예: 데모 세션)에는 반영되지 않는 문제가 있었다. DataService의
  // _resyncItemTextFromTemplates()가 로드 시점에 최신 템플릿 문구로 다시
  // 채워 넣을 수 있도록 final을 제거했다.
  String title;
  String shortTitle;
  final String typeStr; // InspectionItemType 문자열 그대로 저장
  String description;
  final List<String> ngReasonOptions; // 템플릿에서 가져온 NG 사유 선택지
  JudgeResult overallResult; // simpleOkNg 에 사용
  List<String> ngCauses; // 다중 선택 사유 (체크박스)
  String ngDetail; // 상세 사유 / 조치 내용
  List<String> ngPhotos; // NG 근거 사진 (복수, base64)
  // NG 개선 완료일 (고객 보고용 문서 맨 뒤 "NG 이력 요약" 표에 표시).
  // null이면 "미개선"으로 간주한다.
  DateTime? ngResolvedDate;
  List<PhotoSlotResult> photoSlots; // 라벨별 사진 슬롯
  List<ChecklistRowResult> checklistRows;
  List<MeasurementTabResult> measurementTabs;
  List<String> tableColumns; // dataTable 컬럼명 (예: PM1/PM2/PM3)
  List<TableRowResult> tableRows; // dataTable 결과
  // 항목(섹션) 전체 하단에 표시되는 고정 참고 사진. 원본 문서에서 표
  // 아래 "사진 참조)" 텍스트와 함께 배치된 사진들(특정 Check Point 행에
  // 속하지 않음)을 재현한다. 세션 생성 시 템플릿에서 스냅샷으로 복사됨.
  List<String> referenceImageUrls;
  List<String> itemReferenceImageLabels;
  String specColumnHeader; // dataTable "Spec" 열 제목 커스터마이징 (예: "Pyro. No")
  bool hideSpecColumn; // true면 Spec 열 자체를 표시하지 않음
  String checkPointColumnHeader; // dataTable 첫 열(Check Point) 제목 커스터마이징
  String footnote; // dataTable 표 하단에 표시되는 참고 문구
  // dataTable 열 폭 배율 (템플릿의 동명 필드와 동일한 의미, 세션 생성 시
  // 스냅샷으로 복사됨). 기본 1.0 = 기존과 동일한 폭.
  double labelColumnScale;
  double specColumnScale;
  double dataColumnScale;
  // 표 하단 참고 사진의 기본 최대 크기 배율 (템플릿의 동명 필드와 동일한
  // 의미, 세션 생성 시 스냅샷으로 복사됨). 기본 1.0 = 기존과 동일한 크기.
  double referenceImageScale;
  // 템플릿의 동명 필드와 동일한 의미(세션 생성 시 스냅샷으로 복사됨).
  // true면 이 항목(Gas Flow Test, Regulator Leak Check 등)은 검수 실행
  // 화면에서 가스 행을 추가/삭제하고 가스명·Spec을 수정할 수 있다.
  bool gasRowEditable;
  bool completed;
  // [수정 이력 추적, 최초/최종 2단계만 기록 — 간단한 방식] 이 항목을 맨
  // 처음 완료 처리한 검수자 이름과 시각. 비어있으면("") 아직 아무도
  // 완료한 적 없음(최초 작성 전)을 의미한다. 한 번 기록되면 이후
  // completed=false로 되돌아가도(임시저장 등) 값은 보존한다.
  String recordedBy;
  DateTime? recordedAt;
  // 가장 최근에 이 항목을 저장한 검수자 이름과 시각. 최초 작성자와 같으면
  // (수정 없음) Summary/PDF에서는 recordedBy 하나만 표시하고, 다르면
  // "최초→최종" 형태로 둘 다 표시해 다른 사람이 고쳤음을 알 수 있게 한다.
  String lastEditedBy;
  DateTime? lastEditedAt;

  InspectionItemResult({
    required this.templateId,
    required this.title,
    required this.shortTitle,
    required this.typeStr,
    this.description = '',
    this.ngReasonOptions = const [],
    this.overallResult = JudgeResult.none,
    this.ngCauses = const [],
    this.ngDetail = '',
    this.ngPhotos = const [],
    this.ngResolvedDate,
    this.photoSlots = const [],
    this.checklistRows = const [],
    this.measurementTabs = const [],
    this.tableColumns = const [],
    this.tableRows = const [],
    this.referenceImageUrls = const [],
    this.itemReferenceImageLabels = const [],
    this.specColumnHeader = 'Spec',
    this.hideSpecColumn = false,
    this.checkPointColumnHeader = 'Check Point',
    this.footnote = '',
    this.labelColumnScale = 1.0,
    this.specColumnScale = 1.0,
    this.dataColumnScale = 1.0,
    this.referenceImageScale = 1.0,
    this.gasRowEditable = false,
    this.completed = false,
    this.recordedBy = '',
    this.recordedAt,
    this.lastEditedBy = '',
    this.lastEditedAt,
  });

  Map<String, dynamic> toJson() => {
    'templateId': templateId,
    'title': title,
    'shortTitle': shortTitle,
    'typeStr': typeStr,
    'description': description,
    'ngReasonOptions': ngReasonOptions,
    'overallResult': judgeToStr(overallResult),
    'ngCauses': ngCauses,
    'ngDetail': ngDetail,
    'ngPhotos': ngPhotos,
    'ngResolvedDate': ngResolvedDate?.toIso8601String(),
    'photoSlots': photoSlots.map((e) => e.toJson()).toList(),
    'checklistRows': checklistRows.map((e) => e.toJson()).toList(),
    'measurementTabs': measurementTabs.map((e) => e.toJson()).toList(),
    'tableColumns': tableColumns,
    'tableRows': tableRows.map((e) => e.toJson()).toList(),
    'referenceImageUrls': referenceImageUrls,
    'itemReferenceImageLabels': itemReferenceImageLabels,
    'specColumnHeader': specColumnHeader,
    'hideSpecColumn': hideSpecColumn,
    'checkPointColumnHeader': checkPointColumnHeader,
    'footnote': footnote,
    'labelColumnScale': labelColumnScale,
    'specColumnScale': specColumnScale,
    'dataColumnScale': dataColumnScale,
    'referenceImageScale': referenceImageScale,
    'gasRowEditable': gasRowEditable,
    'completed': completed,
    'recordedBy': recordedBy,
    'recordedAt': recordedAt?.toIso8601String(),
    'lastEditedBy': lastEditedBy,
    'lastEditedAt': lastEditedAt?.toIso8601String(),
  };

  factory InspectionItemResult.fromJson(
    Map<dynamic, dynamic> j,
  ) => InspectionItemResult(
    templateId: j['templateId'] as String,
    title: j['title'] as String,
    shortTitle: j['shortTitle'] as String? ?? j['title'] as String,
    typeStr: j['typeStr'] as String,
    description: j['description'] as String? ?? '',
    ngReasonOptions:
        (j['ngReasonOptions'] as List?)?.map((e) => e.toString()).toList() ??
        [],
    overallResult: judgeFromStr(j['overallResult'] as String? ?? 'none'),
    ngCauses: (j['ngCauses'] as List?)?.map((e) => e.toString()).toList() ?? [],
    ngDetail: j['ngDetail'] as String? ?? '',
    ngPhotos: (j['ngPhotos'] as List?)?.map((e) => e.toString()).toList() ?? [],
    ngResolvedDate: j['ngResolvedDate'] == null
        ? null
        : DateTime.tryParse(j['ngResolvedDate'] as String),
    photoSlots:
        (j['photoSlots'] as List?)
            ?.map(
              (e) => PhotoSlotResult.fromJson(
                Map<dynamic, dynamic>.from(e as Map),
              ),
            )
            .toList() ??
        [],
    checklistRows:
        (j['checklistRows'] as List?)
            ?.map(
              (e) => ChecklistRowResult.fromJson(
                Map<dynamic, dynamic>.from(e as Map),
              ),
            )
            .toList() ??
        [],
    measurementTabs:
        (j['measurementTabs'] as List?)
            ?.map(
              (e) => MeasurementTabResult.fromJson(
                Map<dynamic, dynamic>.from(e as Map),
              ),
            )
            .toList() ??
        [],
    tableColumns:
        (j['tableColumns'] as List?)?.map((e) => e.toString()).toList() ?? [],
    tableRows:
        (j['tableRows'] as List?)
            ?.map(
              (e) =>
                  TableRowResult.fromJson(Map<dynamic, dynamic>.from(e as Map)),
            )
            .toList() ??
        [],
    referenceImageUrls:
        (j['referenceImageUrls'] as List?)?.map((e) => e.toString()).toList() ??
        [],
    itemReferenceImageLabels:
        (j['itemReferenceImageLabels'] as List?)
            ?.map((e) => e.toString())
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
    completed: j['completed'] as bool? ?? false,
    recordedBy: j['recordedBy'] as String? ?? '',
    recordedAt: j['recordedAt'] == null
        ? null
        : DateTime.tryParse(j['recordedAt'] as String),
    lastEditedBy: j['lastEditedBy'] as String? ?? '',
    lastEditedAt: j['lastEditedAt'] == null
        ? null
        : DateTime.tryParse(j['lastEditedAt'] as String),
  );

  /// 이 항목이 하나라도 NG를 포함하는지
  bool get hasNg {
    if (overallResult == JudgeResult.ng) return true;
    if (checklistRows.any((r) => r.result == JudgeResult.ng)) return true;
    if (measurementTabs.any((m) => m.isComplete && !m.isPass)) return true;
    if (tableRows.any((r) => r.hasNg)) return true;
    return false;
  }

  /// 아직 완료(completed)되지는 않았지만, 하나라도 입력을 시작한 상태인지.
  /// 목록 화면에서 "대기" 대신 "진행중"으로 표시할지 판단하는 데 사용한다.
  bool get hasAnyInput {
    switch (typeStr) {
      case 'simpleOkNg':
        return overallResult != JudgeResult.none ||
            ngCauses.isNotEmpty ||
            ngDetail.isNotEmpty ||
            ngPhotos.isNotEmpty;
      case 'checklistTable':
        return checklistRows.any((r) => r.result != JudgeResult.none);
      case 'measurement':
        return measurementTabs.any(
          (m) =>
              m.values.any((v) => v != null) ||
              (m.screenshotBase64 != null && m.screenshotBase64!.isNotEmpty),
        );
      case 'dataTable':
        return tableRows.any((r) => r.cells.any((c) => c.isFilled));
      default:
        // 그 외 타입(예: 사진 슬롯만 있는 항목)은 사진 슬롯 입력 여부로 판단
        return photoSlots.any((p) => p.base64Data != null) ||
            ngCauses.isNotEmpty ||
            ngDetail.isNotEmpty;
    }
  }
}

/// 검사 세션 (하나의 설비 검수 건)
class InspectionSession {
  final String id;
  final String customerId;
  final String customerName;
  final String siteId; // 고객사 하위 사이트(라인) id (양식 내용에는 영향 없음, 조직화/이력 조회용)
  final String siteName;
  final String groupId;
  final String groupName;
  final String equipUnitId;
  final String equipSerial;
  final String templateSetId;
  final String inspectorName;
  final DateTime startedAt;
  DateTime? completedAt;
  List<InspectionItemResult> items;
  String partLabel; // 예: "검사 항목 (PART 1)"

  // 요청 #3: 원본 문서(orig_page-62.png) 마지막 페이지 "Acceptance of the
  // Test" 서명란에 대응하는 필드. 6명의 서명자를 각각 별도 필드로 관리해
  // 완료 화면에서 입력받고, PDF/Word 마지막 페이지에 그대로 반영한다.
  String engineerManufacture;
  String engineerElectric;
  String engineerSw;
  String engineerProcess;
  String manufactureConfirmer;
  String fsConfirmer;

  // [서명지 Date 수정 요청 반영] 기존에는 "Acceptance of the Test"
  // 문서의 Date 칸이 항상 completedAt(또는 startedAt)을 그대로 표시해
  // 직접 수정할 수 없었다. 이 필드를 사용자가 서명 화면에서 직접
  // 선택/수정할 수 있게 하고, 값이 없을 때만 기존처럼 completedAt/
  // startedAt으로 자동 대체한다(기존 세션과의 하위 호환 유지).
  DateTime? acceptanceDate;

  InspectionSession({
    required this.id,
    required this.customerId,
    required this.customerName,
    this.siteId = '',
    this.siteName = '',
    required this.groupId,
    required this.groupName,
    required this.equipUnitId,
    required this.equipSerial,
    required this.templateSetId,
    required this.inspectorName,
    required this.startedAt,
    this.completedAt,
    required this.items,
    this.partLabel = '검사 항목',
    this.engineerManufacture = '',
    this.engineerElectric = '',
    this.engineerSw = '',
    this.engineerProcess = '',
    this.manufactureConfirmer = '',
    this.fsConfirmer = '',
    this.acceptanceDate,
  });

  int get totalCount => items.length;
  int get doneCount => items.where((e) => e.completed).length;
  int get okCount => items.where((e) => e.completed && !e.hasNg).length;
  int get ngCount => items.where((e) => e.completed && e.hasNg).length;
  bool get isCompleted => completedAt != null;
  double get progress => totalCount == 0 ? 0 : doneCount / totalCount;

  /// "Acceptance of the Test" 문서(PDF/Word/서명 화면 미리보기)에 표시할
  /// Date. 사용자가 서명 화면에서 직접 지정했으면 그 값을, 아니면 기존
  /// 동작대로 완료일(또는 시작일)을 사용한다.
  DateTime get acceptanceDisplayDate =>
      acceptanceDate ?? completedAt ?? startedAt;

  /// [요청 반영] "Acceptance of the Test" 서명 페이지에서 Engineer
  /// (Manufacture)/Engineer(Process) 두 칸은 검사 시작 화면(홈 화면)에서
  /// 입력한 제조 담당자(inspectorName) 이름이 자동으로 채워진다(별도 입력
  /// 없이도 바로 보임). 전장/S·W 두 칸은 홈 화면에서 입력하지 않았으면
  /// 제조명으로 대체하지 않고 그대로 빈 칸으로 둬, 서명 페이지에서 수기로
  /// 입력할 수 있게 한다. 서명 화면에서 직접 값을 수정하면 그 값이
  /// 우선한다.
  String get engineerManufactureDisplay =>
      engineerManufacture.trim().isNotEmpty
      ? engineerManufacture
      : inspectorName;
  String get engineerProcessDisplay =>
      engineerProcess.trim().isNotEmpty ? engineerProcess : inspectorName;

  /// [담당자 자동매핑] 항목의 PART(구분)에 따라 제조/SW/전장 담당자 중
  /// 알맞은 이름을 반환한다. 표지 Test Engineer, Summary 표 Inspector 열,
  /// 항목 작성자 기본값에 공통으로 사용된다.
  String inspectorNameForItem(InspectionItemResult item) =>
      inspectorNameForTemplateId(
        item.templateId,
        manufactureName: inspectorName,
        swName: engineerSw,
        electricName: engineerElectric,
      );

  Map<String, dynamic> toJson() => {
    'id': id,
    'customerId': customerId,
    'customerName': customerName,
    'siteId': siteId,
    'siteName': siteName,
    'groupId': groupId,
    'groupName': groupName,
    'equipUnitId': equipUnitId,
    'equipSerial': equipSerial,
    'templateSetId': templateSetId,
    'inspectorName': inspectorName,
    'startedAt': startedAt.toIso8601String(),
    'completedAt': completedAt?.toIso8601String(),
    'items': items.map((e) => e.toJson()).toList(),
    'partLabel': partLabel,
    'engineerManufacture': engineerManufacture,
    'engineerElectric': engineerElectric,
    'engineerSw': engineerSw,
    'engineerProcess': engineerProcess,
    'manufactureConfirmer': manufactureConfirmer,
    'fsConfirmer': fsConfirmer,
    'acceptanceDate': acceptanceDate?.toIso8601String(),
  };

  factory InspectionSession.fromJson(Map<dynamic, dynamic> j) =>
      InspectionSession(
        id: j['id'] as String,
        customerId: j['customerId'] as String,
        customerName: j['customerName'] as String,
        siteId: j['siteId'] as String? ?? '',
        siteName: j['siteName'] as String? ?? '',
        groupId: j['groupId'] as String,
        groupName: j['groupName'] as String,
        equipUnitId: j['equipUnitId'] as String,
        equipSerial: j['equipSerial'] as String,
        templateSetId: j['templateSetId'] as String,
        inspectorName: j['inspectorName'] as String? ?? '',
        startedAt: DateTime.parse(j['startedAt'] as String),
        completedAt: j['completedAt'] == null
            ? null
            : DateTime.parse(j['completedAt'] as String),
        items: (j['items'] as List)
            .map(
              (e) => InspectionItemResult.fromJson(
                Map<dynamic, dynamic>.from(e as Map),
              ),
            )
            .toList(),
        partLabel: j['partLabel'] as String? ?? '검사 항목',
        engineerManufacture: j['engineerManufacture'] as String? ?? '',
        engineerElectric: j['engineerElectric'] as String? ?? '',
        engineerSw: j['engineerSw'] as String? ?? '',
        engineerProcess: j['engineerProcess'] as String? ?? '',
        manufactureConfirmer: j['manufactureConfirmer'] as String? ?? '',
        fsConfirmer: j['fsConfirmer'] as String? ?? '',
        acceptanceDate: j['acceptanceDate'] == null
            ? null
            : DateTime.parse(j['acceptanceDate'] as String),
      );
}
