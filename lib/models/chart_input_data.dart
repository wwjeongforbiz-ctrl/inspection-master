/// 그래프(라인차트) 입력 데이터. 사용자가 사진(원본 그래프)을 보고 각 지점의
/// 실측값을 숫자로 입력하면, 이 데이터를 바탕으로 원본과 유사한 스타일의
/// 그래프 이미지를 앱이 직접 "그려서" PNG로 만들어낸다(사진을 그대로 첨부하는
/// 것이 아니라, 값으로부터 재생성된 벡터 스타일 이미지).
///
/// RTO Profile처럼 X축(Position mm)에 대해 여러 계열(Reference/PM1/PM2/PM3)의
/// Thickness(Å) 값과, 위/아래 허용 오차(Spec) 밴드를 함께 표시하는 그래프에
/// 사용된다. 다른 항목에도 재사용할 수 있도록 필드 이름은 범용적으로 유지한다.
///
/// [요청 반영] 화면 미리보기(RtoProfileChart, CustomPainter)와 Word/PDF
/// 출력용 PNG 생성(ChartImageGenerator)이 항상 동일한 엑셀 스타일로 그려지게
/// 하기 위해, 이 모델 클래스는 두 렌더러가 공통으로 참조하는 독립 파일로
/// 분리했다(순환 참조 방지, 중복 정의 없음).
class ChartInputData {
  String title;
  String xLabel;
  String yLabel;
  List<double> xValues; // 예: -147, -140.9, ... 147 (실제 측정 포인트 위치)
  Map<String, List<double?>> series; // 계열명 -> 값 목록 (xValues와 동일 길이)
  List<double?>? tolUpper; // 상한 허용선 (xValues와 동일 길이, null이면 미표시)
  List<double?>? tolLower; // 하한 허용선
  // 요청(제목 자유 입력): 제목 중 고객사/공정명/호기명(맨 앞 3단어)은 검수
  // 세션 정보로부터 자동으로 만들어지지만(rto_chart_title.dart), 뒤에 붙는
  // "Pyro1~5번"/"Measured" 같은 부분은 설비/현장마다 달라서 검수자가 직접
  // 입력해야 한다. 재수정 시에도 그대로 불러올 수 있도록 별도 필드로 저장한다.
  String titleSuffix1; // 예: "Pyro1~5번"
  String titleSuffix2; // 예: "Measured"
  // 요청(레퍼런스/허용오차 직접 입력): 상한/하한선은 보통 "레퍼런스 ± 고정폭"
  // 형태로 결정되므로, 그 폭(허용오차)을 숫자 하나로 입력받아 저장해둔다.
  // 재수정 시 입력창에 그대로 복원하기 위한 용도이며, 실제 상한/하한 값은
  // 여전히 tolUpper/tolLower에 저장된다(그래프 생성 로직은 변경 없음).
  double? toleranceMargin; // 예: 3.0 (Reference ± 3.0)

  ChartInputData({
    required this.title,
    this.xLabel = 'X-axis (mm)',
    this.yLabel = 'Thickness (Å)',
    required this.xValues,
    required this.series,
    this.tolUpper,
    this.tolLower,
    this.titleSuffix1 = '',
    this.titleSuffix2 = '',
    this.toleranceMargin,
  });

  Map<String, dynamic> toJson() => {
    'title': title,
    'xLabel': xLabel,
    'yLabel': yLabel,
    'xValues': xValues,
    'series': series.map((k, v) => MapEntry(k, v)),
    'tolUpper': tolUpper,
    'tolLower': tolLower,
    'titleSuffix1': titleSuffix1,
    'titleSuffix2': titleSuffix2,
    'toleranceMargin': toleranceMargin,
  };

  factory ChartInputData.fromJson(Map<dynamic, dynamic> j) => ChartInputData(
    title: j['title'] as String? ?? '',
    xLabel: j['xLabel'] as String? ?? 'X-axis (mm)',
    yLabel: j['yLabel'] as String? ?? 'Thickness (Å)',
    xValues: (j['xValues'] as List).map((e) => (e as num).toDouble()).toList(),
    series: (j['series'] as Map).map(
      (k, v) => MapEntry(
        k as String,
        (v as List).map((e) => (e as num?)?.toDouble()).toList(),
      ),
    ),
    tolUpper: (j['tolUpper'] as List?)
        ?.map((e) => (e as num?)?.toDouble())
        .toList(),
    tolLower: (j['tolLower'] as List?)
        ?.map((e) => (e as num?)?.toDouble())
        .toList(),
    titleSuffix1: j['titleSuffix1'] as String? ?? '',
    titleSuffix2: j['titleSuffix2'] as String? ?? '',
    toleranceMargin: (j['toleranceMargin'] as num?)?.toDouble(),
  );

  ChartInputData clone() => ChartInputData(
    title: title,
    xLabel: xLabel,
    yLabel: yLabel,
    xValues: List<double>.from(xValues),
    series: series.map((k, v) => MapEntry(k, List<double?>.from(v))),
    tolUpper: tolUpper == null ? null : List<double?>.from(tolUpper!),
    tolLower: tolLower == null ? null : List<double?>.from(tolLower!),
    titleSuffix1: titleSuffix1,
    titleSuffix2: titleSuffix2,
    toleranceMargin: toleranceMargin,
  );
}
