import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show Clipboard;
import 'package:provider/provider.dart';

import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;

import '../models/inspection_item_template.dart';
import '../models/inspection_result.dart';
import '../services/data_service.dart';
import '../services/ocr_service.dart';
import '../theme/app_theme.dart';
import '../widgets/photo_slot_widget.dart';
import '../widgets/measurement_diagram.dart';
import '../widgets/handwriting_pad.dart';
import '../widgets/reference_image_thumb.dart';
import '../widgets/rto_profile_chart.dart';
import '../services/digital_ink_service.dart';
import '../services/chart_image_generator.dart';
import '../data/rto_profile_data.dart';
import '../utils/spec_red_text.dart';
import '../utils/rto_chart_title.dart'
    show
        rtoProfileTitlePrefix,
        buildRtoProfileTitle,
        emptyRtoProfileChart,
        emptyFlatTargetChart;
import '../utils/inspector_record.dart';
import '../widgets/inspector_row.dart';

// 요청(모든 수기 입력 팝업 제거): RTO Profile 그래프 값 입력 다이얼로그에서
// 쓰이던 지역 변수(컨트롤러/리스트/에러 메시지)들을 팝업이 닫혀도(=애초에
// 팝업 없이) 상태가 유지되도록 행(row)별 캐시 객체로 승격한 것.
class _RtoEditState {
  final ChartInputData chart;
  final String titlePrefix;
  final String? unitLocation;
  final TextEditingController suffix1Ctrl;
  final TextEditingController suffix2Ctrl;
  final TextEditingController pasteCtrl;
  final TextEditingController refPasteCtrl;
  final TextEditingController toleranceCtrl;
  String? errorMsg;
  String? refErrorMsg;
  List<String> refValues;
  List<String> pm1;
  List<String> pm2;
  List<String> pm3;
  bool saving = false;

  _RtoEditState({
    required this.chart,
    required this.titlePrefix,
    required this.unitLocation,
  }) : suffix1Ctrl = TextEditingController(text: chart.titleSuffix1),
       suffix2Ctrl = TextEditingController(text: chart.titleSuffix2),
       pasteCtrl = TextEditingController(),
       refPasteCtrl = TextEditingController(),
       toleranceCtrl = TextEditingController(
         text: (chart.toleranceMargin ?? 3.0).toString(),
       ),
       refValues = (chart.series['Reference'] ?? [])
           .map((v) => v?.toString() ?? '')
           .toList(),
       pm1 = (chart.series['PM1'] ?? []).map((v) => v?.toString() ?? '').toList(),
       pm2 = (chart.series['PM2'] ?? []).map((v) => v?.toString() ?? '').toList(),
       pm3 = (chart.series['PM3'] ?? []).map((v) => v?.toString() ?? '').toList();

  void dispose() {
    suffix1Ctrl.dispose();
    suffix2Ctrl.dispose();
    pasteCtrl.dispose();
    refPasteCtrl.dispose();
    toleranceCtrl.dispose();
  }
}

// 요청(4.4 Process Profile Check): graphTargetValue가 있는 행(113Å/64Å/50Å/
// 35Å/24.5Å)은 RTO Profile(4.2)의 굴곡진 Reference 곡선/동적 제목 로직이
// 필요 없고, "목표값 기준 평평한 상하한 + 데이터만" 단순 모드로 동작한다.
// 상하한은 graphDefaultTolerance가 있을 때만(또는 검사자가 직접 입력하면)
// 그려지고, 비워두면 숨겨진다(요청: "상하한 적으면 그래프도 보이게, 사용
// 안 하면 안 보이게").
class _FlatEditState {
  final ChartInputData chart;
  final TextEditingController titleCtrl;
  final TextEditingController pasteCtrl;
  final TextEditingController toleranceCtrl;
  String? errorMsg;
  List<String> pm1;
  List<String> pm2;
  List<String> pm3;
  bool saving = false;

  _FlatEditState({required this.chart})
    : titleCtrl = TextEditingController(text: chart.title),
      pasteCtrl = TextEditingController(),
      toleranceCtrl = TextEditingController(
        text: chart.toleranceMargin == null
            ? ''
            : chart.toleranceMargin.toString(),
      ),
      pm1 = (chart.series['PM1'] ?? []).map((v) => v?.toString() ?? '').toList(),
      pm2 = (chart.series['PM2'] ?? []).map((v) => v?.toString() ?? '').toList(),
      pm3 = (chart.series['PM3'] ?? []).map((v) => v?.toString() ?? '').toList();

  void dispose() {
    titleCtrl.dispose();
    pasteCtrl.dispose();
    toleranceCtrl.dispose();
  }
}

class ItemDetailScreen extends StatefulWidget {
  final String sessionId;
  final int itemIndex;

  /// true일 때 태블릿 마스터-디테일 분할 화면에 삽입되는 형태로 렌더링됨
  /// (자체 Scaffold/뒤로가기 버튼 없이 콘텐츠만 반환, 다음/이전 항목 이동 시
  /// Navigator push 대신 [onIndexChanged] 콜백으로 부모 화면에 알림)
  final bool embedded;
  final ValueChanged<int>? onIndexChanged;

  /// 요청(PC 와이드 화면 공백에 "다음 검수 항목" 미리보기 표시): true면
  /// 이 위젯은 다른 ItemDetailScreen 내부에 "다음 항목 미리보기" 패널로
  /// 삽입되는 축소 인스턴스다. Scaffold/하단 버튼 없이 콘텐츠만 읽기 전용
  /// (IgnorePointer)으로 보여주며, 무한 재귀를 막기 위해 자신의 "다음 항목
  /// 미리보기" 패널은 다시 그리지 않는다.
  final bool previewOnly;
  const ItemDetailScreen({
    super.key,
    required this.sessionId,
    required this.itemIndex,
    this.embedded = false,
    this.onIndexChanged,
    this.previewOnly = false,
  });

  @override
  State<ItemDetailScreen> createState() => _ItemDetailScreenState();
}

class _ItemDetailScreenState extends State<ItemDetailScreen> {
  late InspectionItemResult item;
  late DataService data;
  late InspectionSession session;
  int _tabIndex = 0;
  // 요청(2.5 Gas Flow Test / 2.6 MFC S/N Check PM1/PM2/PM3 탭 전환): 다열
  // 가로 배치 대신 PM별로 탭을 눌러 전환하면 표가 가로로 넓어지지 않아
  // "다음 검수 항목" 미리보기 패널과 공간을 다투지 않는다. _tabIndex(측정
  // measurementTabs 전용)와 별도로 관리한다.
  int _pmTabIndex = 0;
  final Map<String, TextEditingController> _measCtrls = {};
  // 요청(모든 수기 입력 팝업 제거): 다이어그램의 포인트를 탭하면 팝업 대신
  // 이미 표에 있는 해당 포인트의 인라인 입력칸으로 포커스를 옮기고
  // 화면을 스크롤해 보여준다(중복 입력 경로 제거).
  final Map<String, FocusNode> _measFocusNodes = {};
  final Map<String, GlobalKey> _measFieldKeys = {};
  final TextEditingController _ngDetailCtrl = TextEditingController();
  // 요청(모든 수기 입력에서 팝업 제거): 숫자 입력(_numberCell)/자유 텍스트
  // 입력(_textCell) 셀도 Maker/P·N/S·N처럼 팝업(AlertDialog) 대신 표 셀
  // 안에 바로 TextField로 입력할 수 있게 컨트롤러를 캐싱한다.
  final Map<TableCellResult, TextEditingController> _numberCtrls = {};
  final Map<TableCellResult, TextEditingController> _textCtrls = {};
  // 요청(펜 수기 입력도 팝업 없이): 연필 아이콘을 누르면 다이얼로그 대신
  // 해당 입력칸 바로 아래에 손글씨 패드를 펼쳐서 보여준다. 어떤 칸의
  // 패드가 펼쳐져 있는지는 고유 문자열 key로 관리한다(예: 'meas_탭명_0',
  // 'maker_<cell해시>' 등).
  final Set<String> _penOpenKeys = {};
  // 요청(RTO Profile 그래프 값 입력 팝업 제거): 행(row)별로 입력 중인 값을
  // 팝업이 닫혀도 잃지 않도록 상태를 보존해야 하므로, 다이얼로그 안에서만
  // 쓰이던 지역 변수들을 행별 캐시 객체로 승격한다.
  final Map<TableRowResult, _RtoEditState> _rtoEditStates = {};
  // 요청(4.4 Process Profile Check): graphTargetValue가 설정된 행은 위
  // _rtoEditStates(RTO Profile 4.2 전용) 대신 이 전용 상태맵을 사용한다.
  final Map<TableRowResult, _FlatEditState> _flatEditStates = {};
  final Set<TableRowResult> _graphEditorOpenRows = {};
  // 요청: "가스 종류 수정"도 팝업 대신 버튼 아래에 바로 펼쳐지는 패널로.
  bool _gasEditorOpen = false;
  // 요청: "붙여넣기로 일괄 입력"도 팝업 대신 버튼 아래에 바로 펼쳐지는
  // 텍스트 입력 영역으로 대체한다.
  bool _bulkPasteOpen = false;
  TextEditingController? _bulkPasteCtrl;

  // [수정 이력 추적] 현재 화면에서 이 항목을 작성/수정하고 있는 담당자.
  // 기본값은 PART(구분)에 따라 자동 매핑된 담당자(inspectorNameForItem)이며,
  // 드롭다운으로 다른 담당자(제조/SW/전장)로 바꿔 선택할 수도 있다.
  late String _selectedInspector;

  /// 세션에 입력된 제조/SW/전장 담당자 중 비어있지 않은 이름만 중복 없이
  /// 나열한 목록(드롭다운 선택지).
  List<String> get _inspectorOptions => inspectorOptionsForSession(session);

  void _initSelectedInspector() {
    _selectedInspector = initialSelectedInspector(
      session,
      item,
      _inspectorOptions,
    );
  }

  /// [수정 이력 추적, 최초/최종 2단계만 기록] 저장 시점마다 호출해 최초
  /// 작성자(recordedBy/recordedAt, 비어있을 때 1회만 기록)와 최종 수정자
  /// (lastEditedBy/lastEditedAt, 매번 갱신)를 기록한다.
  void _recordAuthor() {
    recordInspectorName(item, _selectedInspector);
  }

  /// [검수일/최종 검수일 수동 수정] 저장 시 자동으로 찍히는 날짜(지금
  /// 시각)를 사용자가 직접 원하는 날짜로 고칠 수 있게 한다. isFinal이
  /// false면 검수일(recordedAt), true면 최종 검수일(lastEditedAt)을 연다.
  /// 아직 이름이 기록되지 않은 상태에서 날짜부터 먼저 입력하면, 현재
  /// 선택된 검수자 이름도 함께 채워 넣는다.
  Future<void> _pickRecordDate({required bool isFinal}) async {
    final current =
        (isFinal ? item.lastEditedAt : item.recordedAt) ?? DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    setInspectorDate(
      item,
      isFinal: isFinal,
      date: picked,
      fallbackName: _selectedInspector,
    );
    await data.updateSession(session);
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    data = context.read<DataService>();
    session = data.sessionById(widget.sessionId)!;
    item = session.items[widget.itemIndex];
    _ngDetailCtrl.text = item.ngDetail;
    _initSelectedInspector();
  }

  @override
  void didUpdateWidget(covariant ItemDetailScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 태블릿 분할 화면에서 목록의 다른 항목을 선택하면 itemIndex만 바뀌고
    // 위젯이 재사용되므로, 여기서 최신 세션/항목으로 다시 로드해야 함.
    if (oldWidget.itemIndex != widget.itemIndex ||
        oldWidget.sessionId != widget.sessionId) {
      session = data.sessionById(widget.sessionId)!;
      item = session.items[widget.itemIndex];
      _ngDetailCtrl.text = item.ngDetail;
      _initSelectedInspector();
      _tabIndex = 0;
      _pmTabIndex = 0;
      _cachedLabelColWidth = null;
      for (final c in _measCtrls.values) {
        c.dispose();
      }
      _measCtrls.clear();
      for (final f in _measFocusNodes.values) {
        f.dispose();
      }
      _measFocusNodes.clear();
      _measFieldKeys.clear();
      for (final c in _makerCtrls.values) {
        c.dispose();
      }
      _makerCtrls.clear();
      for (final c in _pnCtrls.values) {
        c.dispose();
      }
      _pnCtrls.clear();
      for (final c in _snCtrls.values) {
        c.dispose();
      }
      _snCtrls.clear();
      for (final c in _rowMakerCtrls.values) {
        c.dispose();
      }
      _rowMakerCtrls.clear();
      for (final c in _rowModelCtrls.values) {
        c.dispose();
      }
      _rowModelCtrls.clear();
      for (final c in _inlineTextCtrls.values) {
        c.dispose();
      }
      _inlineTextCtrls.clear();
      for (final c in _numberCtrls.values) {
        c.dispose();
      }
      _numberCtrls.clear();
      for (final c in _textCtrls.values) {
        c.dispose();
      }
      _textCtrls.clear();
      _penOpenKeys.clear();
      for (final st in _rtoEditStates.values) {
        st.dispose();
      }
      _rtoEditStates.clear();
      for (final st in _flatEditStates.values) {
        st.dispose();
      }
      _flatEditStates.clear();
      _graphEditorOpenRows.clear();
      _gasEditorOpen = false;
      _bulkPasteOpen = false;
    }
  }

  @override
  void dispose() {
    _ngDetailCtrl.dispose();
    for (final c in _measCtrls.values) {
      c.dispose();
    }
    for (final f in _measFocusNodes.values) {
      f.dispose();
    }
    for (final c in _rowNgCtrls.values) {
      c.dispose();
    }
    for (final c in _makerCtrls.values) {
      c.dispose();
    }
    for (final c in _pnCtrls.values) {
      c.dispose();
    }
    for (final c in _snCtrls.values) {
      c.dispose();
    }
    for (final c in _rowMakerCtrls.values) {
      c.dispose();
    }
    for (final c in _rowModelCtrls.values) {
      c.dispose();
    }
    for (final c in _inlineTextCtrls.values) {
      c.dispose();
    }
    for (final c in _numberCtrls.values) {
      c.dispose();
    }
    for (final c in _textCtrls.values) {
      c.dispose();
    }
    _bulkPasteCtrl?.dispose();
    for (final st in _rtoEditStates.values) {
      st.dispose();
    }
    for (final st in _flatEditStates.values) {
      st.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    item.ngDetail = _ngDetailCtrl.text;
    _recordAuthor();
    await data.updateSession(session);
    if (mounted) setState(() {});
  }

  /// 요청(임시저장): 모든 항목을 다 작성하지 않아도 현재까지 입력한 내용을
  /// 저장할 수 있어야 한다. 완료 여부(item.completed)는 건드리지 않고
  /// 현재 화면에 그대로 머무른 채 세션만 저장한다.
  Future<void> _saveDraft() async {
    item.ngDetail = _ngDetailCtrl.text;
    _recordAuthor();
    await data.updateSession(session);
    if (!mounted) return;
    setState(() {});
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('임시저장되었습니다'),
        duration: Duration(seconds: 1),
      ),
    );
  }

  /// 요청(다음 버튼 항상 활성화): 모든 입력을 완료하지 않아도 다음 항목으로
  /// 넘어갈 수 있어야 한다. 완료 조건(_canComplete)을 만족하면
  /// completed=true로 저장하고, 만족하지 않으면 입력된 내용만 저장한 채
  /// completed=false(진행중)로 유지한다. 이동 자체는 항상 허용된다.
  Future<void> _goNext() async {
    item.ngDetail = _ngDetailCtrl.text;
    item.completed = _canComplete;
    _recordAuthor();
    await data.updateSession(session);
    if (!mounted) return;
    if (widget.itemIndex < session.items.length - 1) {
      _goToIndex(widget.itemIndex + 1);
    } else if (widget.embedded) {
      setState(() {});
    } else {
      Navigator.of(context).pop();
    }
  }

  bool get _canComplete {
    final type = itemTypeFromStr(item.typeStr);
    switch (type) {
      case InspectionItemType.simpleOkNg:
        if (item.overallResult == JudgeResult.none) return false;
        if (item.overallResult == JudgeResult.ng && item.ngCauses.isEmpty)
          return false;
        return true;
      case InspectionItemType.checklistTable:
        return item.checklistRows.every((r) => r.result != JudgeResult.none);
      case InspectionItemType.measurement:
        return item.measurementTabs.every((m) => m.isComplete);
      case InspectionItemType.photoLog:
        return true; // 사진은 선택 사항으로 완료 가능
      case InspectionItemType.dataTable:
        return item.tableRows.every((r) => r.isComplete);
    }
  }

  /// 요청(PC 와이드 화면 좌우 공백 활용): 본문 폭이 이 값 이상이면 오른쪽에
  /// "다음 검수 항목" 미리보기 패널을 함께 표시한다. 사진/참고자료를 표
  /// 옆에 억지로 밀어넣는 대신(이전 B안, 되돌림), 본문은 항상 기존 폭으로
  /// 자연스럽게 보여주고 남는 공간에 "다음에 할 일"을 미리 보여줘 작업
  /// 흐름이 끊기지 않게 한다.
  static const double _previewBreakpoint = 900;

  /// 다음 검수 항목이 있는지(미리보기 패널 표시 여부 판단용)
  bool get _hasNextItem => widget.itemIndex < session.items.length - 1;

  @override
  Widget build(BuildContext context) {
    final type = itemTypeFromStr(item.typeStr);

    // previewOnly(다른 항목 안에 삽입된 "다음 항목 미리보기")일 때는 헤더/
    // 하단바 없이 본문 내용만 간결하게 반환한다. 자체적으로 "다음 항목
    // 미리보기"를 또 그리면 무한 재귀가 되므로 여기서 차단한다.
    if (widget.previewOnly) {
      return _buildBody(type);
    }

    // 요청: 상단 제목 줄의 빈 오른쪽 공간에 "다음 검수 항목" 제목을 현재
    // 항목 제목과 동일한 스타일로 함께 표시한다(화면이 넓을 때만). 아래
    // 본문 영역의 좌:우 = 3:2 분할과 시각적으로 맞추기 위해 헤더도 동일한
    // 비율로 나눈다.
    final header = Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: AppColors.cardBorder)),
      ),
      child: _hasNextItem
          ? LayoutBuilder(
              builder: (context, constraints) {
                if (constraints.maxWidth < _previewBreakpoint) {
                  return _currentTitleBlock();
                }
                return IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(flex: 3, child: _currentTitleBlock()),
                      Container(width: 1, color: AppColors.cardBorder),
                      Expanded(flex: 2, child: _nextTitleBlock()),
                    ],
                  ),
                );
              },
            )
          : _currentTitleBlock(),
    );

    final bodyScroll = SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: _buildBody(type),
    );

    // 요청("표 양옆 공백에 다음 검수 항목도 같이 나타나게"): 본문 폭이
    // 넓을 때(PC) 오른쪽 여백에 다음 항목 미리보기 카드를 함께 보여준다.
    // 사진/표를 억지로 늘리지 않고, 본문은 원래 폭 그대로 유지한 채
    // 남는 공간만 활용하므로 기존 레이아웃에 영향이 없다.
    final bodyArea = _hasNextItem
        ? LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth < _previewBreakpoint) {
                return bodyScroll;
              }
              // stretch로 두어 왼쪽 표 영역/구분선/오른쪽 미리보기 패널의
              // 높이를 서로 동일하게 맞춘다(start면 구분선이 내용 높이가
              // 없어 찌그러지고, 오른쪽 패널 시작 위치가 틀어질 수 있음).
              return Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(flex: 3, child: bodyScroll),
                  Container(width: 1, color: AppColors.cardBorder),
                  Expanded(flex: 2, child: _nextItemPreviewPanel()),
                ],
              );
            },
          )
        : bodyScroll;

    final content = Column(
      children: [
        header,
        const Divider(height: 1),
        Expanded(child: bodyArea),
        _bottomBar(),
      ],
    );

    if (widget.embedded) {
      // 태블릿 분할 화면에서는 Scaffold 없이 콘텐츠만 반환 (뒤로가기/헤더는 부모가 담당)
      return Container(color: AppColors.bg, child: content);
    }

    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: _navyAppBar(),
      body: SafeArea(top: false, child: content),
    );
  }

  // 현재 항목 제목/설명 블록 (기존 헤더와 동일한 스타일/여백).
  Widget _currentTitleBlock() {
    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        border: Border(left: BorderSide(color: AppColors.accentDark, width: 3)),
      ),
      padding: const EdgeInsets.fromLTRB(14, 12, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            item.title,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: AppColors.primary,
              letterSpacing: 0.1,
            ),
          ),
          if (item.description.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              item.description,
              style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
            ),
          ],
          const SizedBox(height: 10),
          _inspectorRow(),
        ],
      ),
    );
  }

  // [검수자/검수일 표시 + 수정 이력 추적] 이 항목을 작성/수정하는
  // 검수자를 선택하는 드롭다운과 검수일(수동 수정 가능)을 함께 보여준다.
  // 다른 담당자가 나중에 수정하면 최종 검수자/최종 검수일을 추가로 한
  // 줄 더 보여준다. 담당자가 1명만 입력되어 있으면(또는 아직 선택지가
  // 없으면) 드롭다운 대신 이름만 표시해 불필요한 선택 UI를 줄인다.
  Widget _inspectorRow() {
    return InspectorRow(
      item: item,
      options: _inspectorOptions,
      selectedInspector: _selectedInspector,
      onInspectorChanged: (v) => setState(() => _selectedInspector = v),
      onPickDate: (isFinal) => _pickRecordDate(isFinal: isFinal),
    );
  }

  // 요청(상단 제목 줄의 빈 오른쪽 공간에 "다음 검수 항목" 제목 표시): 현재
  // 항목 제목 블록(_currentTitleBlock)과 동일한 글자 크기/굵기 스타일로
  // 다음 항목의 제목을 보여준다. 위에는 "다음 검수 항목" 라벨을 작게
  // 붙여 어떤 내용인지 구분하고, 탭하면 바로 다음 항목으로 이동한다.
  Widget _nextTitleBlock() {
    final nextIndex = widget.itemIndex + 1;
    final nextItem = session.items[nextIndex];
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => _goToIndex(nextIndex),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.arrow_forward_rounded,
                    size: 13,
                    color: Colors.grey,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    '다음 검수 항목 (${nextIndex + 1}/${session.items.length})',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: Colors.grey.shade600,
                      letterSpacing: 0.2,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                nextItem.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: AppColors.primary,
                  letterSpacing: 0.1,
                ),
              ),
              // 요청: 현재 항목 제목 블록(_currentTitleBlock)처럼 다음
              // 항목에도 설명(description)이 있으면 제목 바로 아래에
              // 동일한 스타일로 표시한다(비어있는 항목은 기존처럼 생략).
              if (nextItem.description.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  nextItem.description,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  // 요청(PC 와이드 화면 공백에 "다음 검수 항목" 미리 보여주기): 현재 항목
  // 오른쪽 여백에 다음 항목을 읽기 전용으로 미리 보여주는 패널. 제목은
  // 위쪽 헤더 줄(_nextTitleBlock)에서 이미 표시하므로, 여기서는 표/입력
  // 내용만 왼쪽 본문과 동일한 여백으로 보여준다. 카드를 누르면 바로 다음
  // 항목으로 이동할 수 있고, 실제 입력(버튼 탭, 텍스트 입력 등)은
  // IgnorePointer로 막아 현재 항목 작업 중 실수로 다음 항목 데이터를
  // 건드리지 않도록 한다.
  Widget _nextItemPreviewPanel() {
    final nextIndex = widget.itemIndex + 1;
    // 주의(노트북 등 화면 높이가 낮은 환경에서 미리보기 하단이 잘려 보이는
    // 문제 수정): 예전에는 IgnorePointer가 SingleChildScrollView 바깥을
    // 감싸고 있어 스크롤 제스처 자체가 막혔다. 모니터처럼 화면이 넉넉해
    // 내용이 패널 높이 안에 다 들어갈 때는 문제가 없었지만, 노트북처럼
    // 세로 공간이 부족해 내용이 넘치는 경우 스크롤을 전혀 할 수 없어
    // 아래쪽 내용이 그대로 잘려 보였다. SingleChildScrollView는
    // IgnorePointer 바깥에 두어 스크롤은 항상 가능하게 하고, 실제 입력
    // (버튼 탭 등)만 안쪽 IgnorePointer로 차단해 읽기 전용을 유지한다.
    return Material(
      color: Colors.white,
      child: InkWell(
        onTap: () => _goToIndex(nextIndex),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: SingleChildScrollView(
            child: IgnorePointer(
              child: ItemDetailScreen(
                key: ValueKey('preview_$nextIndex'),
                sessionId: widget.sessionId,
                itemIndex: nextIndex,
                previewOnly: true,
              ),
            ),
          ),
        ),
      ),
    );
  }

  PreferredSizeWidget _navyAppBar() {
    return PreferredSize(
      preferredSize: const Size.fromHeight(58),
      child: Container(
        color: AppColors.primary,
        child: SafeArea(
          bottom: false,
          child: SizedBox(
            height: 58,
            child: Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.arrow_back, color: Colors.white),
                  onPressed: () => Navigator.of(context).pop(),
                ),
                Expanded(
                  child: Text(
                    item.shortTitle,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Container(
                  margin: const EdgeInsets.only(right: 12),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    '${widget.itemIndex + 1} / ${session.items.length}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBody(InspectionItemType type) {
    switch (type) {
      case InspectionItemType.simpleOkNg:
        return _simpleOkNgBody();
      case InspectionItemType.checklistTable:
        return _checklistBody();
      case InspectionItemType.measurement:
        return _measurementBody();
      case InspectionItemType.photoLog:
        return _photoLogBody();
      case InspectionItemType.dataTable:
        return _dataTableBody();
    }
  }

  // -------------------- Simple OK/NG --------------------
  Widget _simpleOkNgBody() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (item.photoSlots.isNotEmpty) ...[
          const Text('참고 사진 촬영', style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          _photoSlotWrap(item.photoSlots),
          const SizedBox(height: 20),
        ],
        const Text('결과 선택', style: TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(child: _okNgButton(JudgeResult.ok)),
            const SizedBox(width: 12),
            Expanded(child: _okNgButton(JudgeResult.ng)),
            const SizedBox(width: 12),
            Expanded(child: _okNgButton(JudgeResult.na)),
          ],
        ),
        if (item.overallResult == JudgeResult.ng) ...[
          const SizedBox(height: 20),
          _ngPanel(),
        ],
      ],
    );
  }

  Widget _okNgButton(JudgeResult result) {
    final selected = item.overallResult == result;
    final color = switch (result) {
      JudgeResult.ok => AppColors.ok,
      JudgeResult.ng => AppColors.ng,
      JudgeResult.na => AppColors.na,
      JudgeResult.none => AppColors.pending,
    };
    final label = switch (result) {
      JudgeResult.ok => 'OK',
      JudgeResult.ng => 'NG',
      JudgeResult.na => 'N/A',
      JudgeResult.none => '',
    };
    return GestureDetector(
      onTap: () {
        setState(() {
          item.overallResult = result;
          if (result != JudgeResult.ng) {
            item.ngCauses = [];
            _ngDetailCtrl.clear();
            item.ngDetail = '';
          }
        });
        _save();
      },
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          color: selected ? color : Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: color, width: 2),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: selected ? Colors.white : color,
          ),
        ),
      ),
    );
  }

  Widget _ngPanel() {
    // find ng reasons from template? We don't have template access here directly, use generic list stored via item?
    // We stored ngReasons only in template. Provide generic default list plus item-specific via description fallback.
    final reasons = _ngReasonOptions();
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.ng.withValues(alpha: 0.05),
        border: Border.all(color: AppColors.ng.withValues(alpha: 0.3)),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: const [
              Icon(Icons.warning_amber, color: AppColors.ng),
              SizedBox(width: 8),
              Text(
                'NG 선택됨',
                style: TextStyle(
                  color: AppColors.ng,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          const Text(
            'NG 사유 선택 (복수 선택 가능)',
            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
          ),
          const SizedBox(height: 6),
          ...reasons.map(
            (r) => CheckboxListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              value: item.ngCauses.contains(r),
              title: Text(r, style: const TextStyle(fontSize: 14)),
              onChanged: (v) {
                setState(() {
                  if (v == true) {
                    item.ngCauses = [...item.ngCauses, r];
                  } else {
                    item.ngCauses = item.ngCauses.where((e) => e != r).toList();
                  }
                });
                _save();
              },
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            '상세 내용 / 조치사항',
            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: _ngDetailCtrl,
            maxLines: 3,
            decoration: const InputDecoration(hintText: '상세 내용을 입력하세요.'),
            onChanged: (v) => item.ngDetail = v,
            onEditingComplete: _save,
          ),
          const SizedBox(height: 12),
          _ngResolvedDatePicker(
            value: item.ngResolvedDate,
            onChanged: (d) {
              setState(() => item.ngResolvedDate = d);
              _save();
            },
          ),
          const SizedBox(height: 12),
          const Text(
            '사진 첨부 (필수)',
            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
          ),
          const SizedBox(height: 8),
          _ngPhotoListWrap(
            photos: item.ngPhotos,
            onChanged: (updated) {
              item.ngPhotos = updated;
              _save();
            },
          ),
        ],
      ),
    );
  }

  /// NG 개선 완료일 선택 위젯. 고객 보고용 문서 맨 마지막 페이지의
  /// "NG 이력 요약" 표에 표시되는 값을 입력받는다 (요청: 개선하면 개선
  /// 날짜가 나오도록). 미선택 시 null(=미개선)로 취급된다.
  Widget _ngResolvedDatePicker({
    required DateTime? value,
    required ValueChanged<DateTime?> onChanged,
  }) {
    final text = value == null
        ? '미개선 (개선 완료 시 날짜 선택)'
        : '${value.year}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')} 개선 완료';
    return Row(
      children: [
        const Icon(Icons.event_available, size: 16, color: AppColors.ng),
        const SizedBox(width: 6),
        const Text(
          '개선 완료일',
          style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: GestureDetector(
            onTap: () async {
              final picked = await showDatePicker(
                context: context,
                initialDate: value ?? DateTime.now(),
                firstDate: DateTime(2020),
                lastDate: DateTime(2100),
              );
              if (picked != null) onChanged(picked);
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: value == null
                    ? Colors.white
                    : AppColors.ok.withValues(alpha: 0.08),
                border: Border.all(
                  color: value == null ? AppColors.cardBorder : AppColors.ok,
                ),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      text,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: value == null
                            ? AppColors.pendingText
                            : AppColors.ok,
                      ),
                    ),
                  ),
                  if (value != null)
                    GestureDetector(
                      onTap: () => onChanged(null),
                      child: const Icon(
                        Icons.close,
                        size: 16,
                        color: AppColors.pendingText,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  List<String> _ngReasonOptions() {
    return item.ngReasonOptions.isNotEmpty
        ? item.ngReasonOptions
        : const ['외관 손상 / 파손', '이물질 / 오염', '구성품 누락', '기타'];
  }

  // -------------------- Checklist Table --------------------
  Widget _checklistBody() {
    final hasNg = item.checklistRows.any((r) => r.result == JudgeResult.ng);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Check Item 결과',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 10),
        // 요청(임원 보고용 개선): dataTable과 동일하게 네이비 헤더 +
        // 내용 폭 기준 가운데 정렬로 통일한다.
        Center(
          child: Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                _checklistHeaderRow(),
                const Divider(height: 1),
                ...item.checklistRows.asMap().entries.map(
                  (e) => Column(
                    children: [
                      _checklistRow(e.value),
                      if (e.key != item.checklistRows.length - 1)
                        const Divider(height: 1),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        if (item.photoSlots.isNotEmpty) ...[
          const SizedBox(height: 20),
          const Text(
            '사용 흔적(확대 사진)',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          _photoSlotWrap(item.photoSlots),
        ],
        if (hasNg) ...[const SizedBox(height: 20), _ngPanel()],
      ],
    );
  }

  Widget _checklistHeaderRow() {
    // 요청(임원 보고용 개선): dataTable과 동일하게 네이비 배경 + 흰 글씨로
    // 통일하여 공식 문서 표 느낌을 강화한다.
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.primary,
        borderRadius: BorderRadius.vertical(top: Radius.circular(14)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      child: const Row(
        children: [
          Expanded(
            flex: 3,
            child: Text(
              'Check Item',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 13,
                color: Colors.white,
              ),
            ),
          ),
          Expanded(
            flex: 2,
            child: Text(
              '위치',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 13,
                color: Colors.white,
              ),
            ),
          ),
          Expanded(
            flex: 3,
            child: Text(
              '결과',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 13,
                color: Colors.white,
              ),
              textAlign: TextAlign.right,
            ),
          ),
        ],
      ),
    );
  }

  Widget _checklistRow(ChecklistRowResult row) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: Text(row.name, style: const TextStyle(fontSize: 14)),
          ),
          Expanded(
            flex: 2,
            child: Text(
              row.location,
              style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
            ),
          ),
          Expanded(
            flex: 3,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                _miniToggle(
                  'OK',
                  row.result == JudgeResult.ok,
                  AppColors.ok,
                  () {
                    setState(() => row.result = JudgeResult.ok);
                    _save();
                  },
                ),
                const SizedBox(width: 6),
                _miniToggle(
                  'NG',
                  row.result == JudgeResult.ng,
                  AppColors.ng,
                  () {
                    setState(() => row.result = JudgeResult.ng);
                    _save();
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _miniToggle(
    String label,
    bool selected,
    Color color,
    VoidCallback onTap,
  ) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? color : Colors.white,
          border: Border.all(color: color),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? Colors.white : color,
            fontWeight: FontWeight.w700,
            fontSize: 12,
          ),
        ),
      ),
    );
  }

  // 참조 이미지(Heater Block / Clamp Ring 실측 양식)에 표시된 "Exhaust"
  // (①번 부근, 상단) / "Gate"(⑦번 부근, 하단) 위치 라벨을 항목에 맞게 반환.
  // - Heater Block: Exhaust가 ① 바로 위, Gate가 ⑦ 바로 아래
  // - Clamp Ring : Exhaust가 ①~② 사이, Gate가 ⑦~⑧ 사이
  // 요청(검수항목 그림이 참고 이미지와 다름): templateId 체크가 RTP 양식의
  // 'rtp_1_9_clampring'만 확인해서, LR 양식의 'lr_1_9_clampring'(및
  // heaterblock도 동일)에서는 8각형/Exhaust·Gate 라벨이 전혀 적용되지 않고
  // 기본 12각형(원형)으로만 보이던 버그를 수정. LR/RTP 둘 다 인식하도록
  // isHeaterBlock/isClampRing 헬퍼로 통일.
  bool get _isHeaterBlock =>
      item.templateId == 'rtp_1_8_heaterblock' ||
      item.templateId == 'lr_1_8_heaterblock';
  bool get _isClampRing =>
      item.templateId == 'rtp_1_9_clampring' ||
      item.templateId == 'lr_1_9_clampring';

  List<MeasurementReferenceLabel> _diagramReferenceLabels() {
    if (_isHeaterBlock) {
      // Heater Block: ①번이 정확히 Exhaust 위치, ⑦번이 정확히 Gate 위치.
      return const [
        MeasurementReferenceLabel(text: 'Exhaust', position: 0),
        MeasurementReferenceLabel(text: 'Gate', position: 6),
      ];
    }
    if (_isClampRing) {
      // Clamp Ring: Exhaust는 ①~② 사이(8각형 상단 평평한 변의 중앙, 0°),
      // Gate는 ⑦~⑧ 사이(하단 평평한 변의 중앙, 180°)에 위치.
      return const [
        MeasurementReferenceLabel(text: 'Exhaust', angleDeg: 0),
        MeasurementReferenceLabel(text: 'Gate', angleDeg: 180),
      ];
    }
    return const [];
  }

  // Clamp Ring은 ①~② 사이가 Exhaust(정상단)에 오도록 다이어그램 전체를
  // 반 스텝(포인트 12개 기준 30도의 절반 = 15도) 회전시킨다.
  // Heater Block은 ①번이 그대로 정상단(Exhaust)이므로 회전이 필요 없다(0).
  double _diagramRotationOffset() {
    if (_isClampRing) return 0.5;
    return 0;
  }

  // Clamp Ring 실물은 원판(원)이 아니라 8각형(팔각형) 형태이며, 평평한 변마다
  // 2개의 포인트가 짝을 이루어 위치한다 (①②/④⑤/⑦⑧/⑩⑪가 각각 상/우/하/좌
  // 평평한 변에, ③⑥⑨⑫는 대각선 변 중앙에 위치). 포인트 배지 자체는 기존처럼
  // 12개 균등 각도(rotationOffset 0.5) 위치를 그대로 사용하되, 다각형
  // 테두리만 실제 8각형 꼭짓점 각도로 그려서 원본 문서(15p)와 동일한
  // 모양으로 표시한다. Heater Block은 원형(12각형에 가까운 원)이 맞으므로
  // null을 반환해 기존 정n각형 렌더링을 그대로 사용한다.
  List<double>? _diagramPolygonVertexAngles() {
    if (_isClampRing) {
      return const [-22.5, 22.5, 67.5, 112.5, 157.5, 202.5, 247.5, 292.5];
    }
    return null;
  }

  // -------------------- Measurement --------------------
  Widget _measurementBody() {
    final tabs = item.measurementTabs;
    if (tabs.isEmpty) return const Text('측정 항목이 없습니다.');
    final tab = tabs[_tabIndex.clamp(0, tabs.length - 1)];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: tabs.asMap().entries.map((e) {
            final selected = e.key == _tabIndex;
            return Expanded(
              child: GestureDetector(
                onTap: () => setState(() => _tabIndex = e.key),
                child: Container(
                  margin: const EdgeInsets.only(right: 6),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    color: selected ? AppColors.primary : Colors.white,
                    border: Border.all(color: AppColors.primary),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    e.value.tabName,
                    style: TextStyle(
                      color: selected ? Colors.white : AppColors.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 14),
        Text(
          tab.specLabel.isEmpty
              ? 'Spec : ${tab.specMin}~${tab.specMax}${tab.unit}'
              : tab.specLabel,
          style: const TextStyle(
            fontWeight: FontWeight.w700,
            color: AppColors.primary,
          ),
        ),
        const SizedBox(height: 14),
        // 측정 포인트 다이어그램 (12각형 / 8각형 / 다이아몬드 등 정n각형 일반화)
        Center(
          child: MeasurementPointDiagram(
            pointCount: tab.values.length,
            values: tab.values,
            specMin: tab.specMin,
            specMax: tab.specMax,
            centerLabel: tab.tabName,
            referenceLabels: _diagramReferenceLabels(),
            rotationOffset: _diagramRotationOffset(),
            polygonVertexAngles: _diagramPolygonVertexAngles(),
            onTapPoint: (i) {
              // 요청(모든 수기 입력 팝업 제거): 다이어그램 포인트를 탭하면
              // 팝업을 띄우는 대신, 아래 표에 이미 있는 해당 포인트의
              // 인라인 입력칸으로 포커스를 옮기고 화면을 스크롤해 보여준다.
              final key = '${tab.tabName}_$i';
              final focusNode = _measFocusNodes.putIfAbsent(
                key,
                () => FocusNode(),
              );
              final fieldKey = _measFieldKeys.putIfAbsent(
                key,
                () => GlobalKey(),
              );
              final fieldCtx = fieldKey.currentContext;
              if (fieldCtx != null) {
                Scrollable.ensureVisible(
                  fieldCtx,
                  duration: const Duration(milliseconds: 250),
                  alignment: 0.3,
                );
              }
              FocusScope.of(context).requestFocus(focusNode);
            },
          ),
        ),
        const SizedBox(height: 6),
        Center(
          child: Text(
            '측정 포인트를 눌러 값을 입력하세요',
            style: TextStyle(fontSize: 12, color: Colors.grey.shade500),
          ),
        ),
        // 요청(2024-10): Heater Block/Clamp Ring 측정 탭의 참고 사진(측정
        // 포인트 안내 이미지)을 앱 화면에서는 보여주지 않는다(이미 위
        // MeasurementPointDiagram으로 포인트 번호/배치가 표시되므로 중복).
        // Word/PDF 출력물에는 원본 문서 재현을 위해 그대로 유지해야 하므로
        // document_export_service.dart/docx_builder.dart의 참고사진 렌더링
        // 로직은 변경하지 않았다(tab.referenceImageUrl 데이터 자체도 보존).
        const SizedBox(height: 14),
        // 넓은(태블릿) 화면일수록 사진 슬롯이 커지도록 가용 폭에 비례해 크기를
        // 계산한다 (90~200px 범위).
        LayoutBuilder(
          builder: (context, constraints) {
            final photoSize = (constraints.maxWidth * 0.28).clamp(90.0, 200.0);
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                PhotoSlotWidget(
                  label: '${tab.tabName} 측정 결과 사진',
                  base64Data: tab.screenshotBase64,
                  size: photoSize,
                  onChanged: (v) async {
                    setState(() => tab.screenshotBase64 = v);
                    _save();
                    if (v != null) await _tryOcrAutofillMeasurement(tab, v);
                  },
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    OcrService.isSupported
                        ? '사진을 첨부하면 숫자를 읽어 미입력 포인트에 순서대로 자동 입력합니다.'
                        : '사진 첨부 시 자동 숫자 인식은 모바일 앱에서만 지원됩니다 (Web 미리보기 미지원).',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: Colors.grey.shade600,
                    ),
                  ),
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 14),
        // 요청(PPT/엑셀 표 Ctrl+C → Ctrl+V 붙여넣기): PPT 체크시트 표의
        // 측정값 열(또는 "측정 번호/측정값" 2개 열)을 그대로 복사해서 이
        // 버튼으로 붙여넣으면 ①~⑫ 포인트에 순서대로 자동 입력된다. 값을
        // 하나씩 타이핑할 필요가 없어진다.
        OutlinedButton.icon(
          onPressed: () => _pasteMeasurementValues(tab),
          icon: const Icon(Icons.content_paste, size: 18),
          label: const Text('표 붙여넣기 (Ctrl+V)'),
          style: OutlinedButton.styleFrom(
            foregroundColor: AppColors.primary,
            side: const BorderSide(color: AppColors.primary),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'PPT/엑셀 표에서 측정값(또는 측정 번호+측정값) 영역을 복사한 뒤 눌러주세요.',
          style: TextStyle(fontSize: 11.5, color: Colors.grey.shade600),
        ),
        const SizedBox(height: 10),
        Card(
          child: Column(
            children: [
              Container(
                color: AppColors.accentSoft.withValues(alpha: 0.35),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                child: const Row(
                  children: [
                    Expanded(
                      child: Text(
                        '측정 번호',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        '측정값',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              ...List.generate(tab.values.length, (i) {
                final key = '${tab.tabName}_$i';
                _measCtrls.putIfAbsent(
                  key,
                  () => TextEditingController(
                    text: tab.values[i]?.toString() ?? '',
                  ),
                );
                final focusNode = _measFocusNodes.putIfAbsent(
                  key,
                  () => FocusNode(),
                );
                final fieldKey = _measFieldKeys.putIfAbsent(
                  key,
                  () => GlobalKey(),
                );
                final val = tab.values[i];
                final outOfSpec =
                    val != null && (val < tab.specMin || val > tab.specMax);
                return Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 6,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${i + 1}',
                              style: const TextStyle(fontSize: 14),
                            ),
                          ),
                          Expanded(
                            child: TextField(
                              key: fieldKey,
                              controller: _measCtrls[key],
                              focusNode: focusNode,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              style: TextStyle(
                                color: outOfSpec
                                    ? AppColors.ng
                                    : Colors.black87,
                                fontWeight: outOfSpec
                                    ? FontWeight.w700
                                    : FontWeight.w400,
                              ),
                              decoration: InputDecoration(
                                isDense: true,
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 8,
                                ),
                                suffixText: tab.unit,
                                suffixIcon: outOfSpec
                                    ? const Icon(
                                        Icons.error,
                                        color: AppColors.ng,
                                        size: 18,
                                      )
                                    : (val != null
                                          ? const Icon(
                                              Icons.check_circle,
                                              color: AppColors.ok,
                                              size: 18,
                                            )
                                          : null),
                              ),
                              onChanged: (v) {
                                final parsed = double.tryParse(v);
                                tab.values[i] = parsed;
                                setState(() {});
                                _save();
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (i != tab.values.length - 1) const Divider(height: 1),
                  ],
                );
              }),
            ],
          ),
        ),
        const SizedBox(height: 14),
        if (tab.isComplete)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(
              color: tab.isPass
                  ? AppColors.ok.withValues(alpha: 0.1)
                  : AppColors.ng.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: tab.isPass ? AppColors.ok : AppColors.ng,
              ),
            ),
            alignment: Alignment.center,
            child: Text(
              tab.isPass
                  ? '● PASS  (평균 ${tab.average!.toStringAsFixed(3)}${tab.unit})'
                  : '● FAIL  (Spec 이탈 발생)',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                color: tab.isPass ? AppColors.ok : AppColors.ng,
              ),
            ),
          ),
        if (!tab.isComplete &&
            tab.values.any(
              (v) => v != null && (v < tab.specMin || v > tab.specMax),
            ))
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(
              color: AppColors.ng.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.ng.withValues(alpha: 0.4)),
            ),
            alignment: Alignment.center,
            child: const Text(
              '일부 측정값이 Spec을 벗어났습니다.',
              style: TextStyle(
                color: AppColors.ng,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
      ],
    );
  }

  // -------------------- Photo Log --------------------
  Widget _photoLogBody() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('정비 사진 촬영', style: TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 4),
        Text(
          '아래 항목의 정비 상태를 촬영하세요.',
          style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
        ),
        const SizedBox(height: 14),
        _photoSlotWrap(item.photoSlots),
      ],
    );
  }

  // 요청(PPT/엑셀 표 Ctrl+C → Ctrl+V 붙여넣기): 클립보드에 복사된 측정값
  // 표를 파싱해 ①~⑫(n개) 포인트에 순서대로 채워 넣는다. "측정값"만 1열
  // 복사하거나, "측정 번호 + 측정값" 2열을 함께 복사해도(헤더 행이
  // 섞여 있어도) 자동으로 숫자만 추출해 인식한다. 각 줄(행)에서 숫자가
  // 2개 이상 발견되면 마지막 숫자(측정값 열)를 사용한다.
  Future<void> _pasteMeasurementValues(MeasurementTabResult tab) async {
    final clip = await Clipboard.getData('text/plain');
    final text = clip?.text;
    if (text == null || text.trim().isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('클립보드가 비어 있습니다. 먼저 표 내용을 복사(Ctrl+C)해주세요.')),
      );
      return;
    }
    final lines = text
        .split(RegExp(r'\r?\n'))
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();
    final numberPattern = RegExp(r'-?\d+(?:\.\d+)?');
    final parsed = <double>[];
    for (final line in lines) {
      final cells = line
          .split(RegExp(r'\t|,|\s{2,}'))
          .map((c) => c.trim())
          .where((c) => c.isNotEmpty)
          .toList();
      final cellNumbers = <double>[];
      for (final c in cells) {
        final m = numberPattern.firstMatch(c);
        if (m != null) {
          final v = double.tryParse(m.group(0)!);
          if (v != null) cellNumbers.add(v);
        }
      }
      if (cellNumbers.isEmpty) continue; // 헤더 행(측정 번호/측정값 등) 건너뜀
      // "측정 번호 | 측정값" 2열 구성이면 마지막 열(측정값)을 사용.
      parsed.add(cellNumbers.last);
    }
    if (!mounted) return;
    if (parsed.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('붙여넣은 데이터에서 숫자를 찾을 수 없습니다.')),
      );
      return;
    }
    final n = tab.values.length;
    if (parsed.length != n) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '붙여넣은 값 개수(${parsed.length}개)가 측정 포인트 수($n개)와 다릅니다. '
            '①~$n까지 $n개 값만 포함된 표를 복사해서 다시 시도해주세요.',
          ),
        ),
      );
      return;
    }
    setState(() {
      for (var i = 0; i < n; i++) {
        tab.values[i] = parsed[i];
        final key = '${tab.tabName}_$i';
        _measCtrls[key]?.text = parsed[i].toString();
      }
    });
    _save();
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('$n개 측정값을 붙여넣었습니다.')));
  }

  // 측정(measurement) 탭 스크린샷에서 OCR로 숫자를 인식해 미입력 포인트에
  // 순서대로 자동 입력한다 (Clamp Ring 등). Web에서는 조용히 스킵된다.
  Future<void> _tryOcrAutofillMeasurement(
    MeasurementTabResult tab,
    String base64Data,
  ) async {
    if (!OcrService.isSupported) return;
    try {
      final bytes = base64Decode(base64Data);
      final numbers = await OcrService.extractNumbers(bytes);
      if (numbers.isEmpty) return;
      setState(() {
        var ni = 0;
        for (var i = 0; i < tab.values.length && ni < numbers.length; i++) {
          if (tab.values[i] != null) continue;
          tab.values[i] = numbers[ni];
          final key = '${tab.tabName}_$i';
          _measCtrls[key]?.text = numbers[ni].toString();
          ni++;
        }
      });
      _save();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('OCR로 숫자를 인식하여 자동 입력했습니다. 값을 확인해주세요.')),
        );
      }
    } catch (_) {
      // OCR 실패 시 조용히 무시
    }
  }

  // 사진(base64) 첨부 시 OCR로 숫자를 인식해 number 타입 셀에 자동 입력한다.
  // columnIndex는 사진 슬롯 순서(보통 PM1/PM2/PM3 순)와 대응하는 테이블 컬럼 index.
  // Web에서는 OcrService.isSupported가 false이므로 조용히 스킵되고, 안내는
  // 위쪽 Tooltip으로 이미 노출되어 있으므로 여기서는 별도 알림 없이 처리한다.
  Future<void> _tryOcrAutofill(
    String base64Data, {
    required int columnIndex,
  }) async {
    if (!OcrService.isSupported) return;
    try {
      final bytes = base64Decode(base64Data);
      final numbers = await OcrService.extractNumbers(bytes);
      if (numbers.isEmpty) return;
      final numberRows = item.tableRows.where((r) => r.cellKindStr == 'number');
      if (numberRows.isEmpty) return;
      setState(() {
        var ni = 0;
        for (final row in numberRows) {
          if (columnIndex >= row.cells.length) continue;
          if (ni >= numbers.length) break;
          final cell = row.cells[columnIndex];
          if (!cell.isFilled) {
            cell.numberValue = numbers[ni];
            cell.numberRawText = numbers[ni].toString();
          }
          ni++;
        }
      });
      _save();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('OCR로 숫자를 인식하여 자동 입력했습니다. 값을 확인해주세요.')),
        );
      }
    } catch (_) {
      // OCR 실패 시 조용히 무시 (수동 입력으로 대체)
    }
  }

  // -------------------- Data Table (PM1/PM2/PM3 등 다중 컬럼) --------------------
  // NG 사유는 해당 NG 행 바로 아래에 인라인으로 표시된다 (_dataTableRow의
  // _rowNgPanel 참고) — 한 화면에 여러 NG 행이 있어도 각자 독립적으로 표시됨.
  Widget _dataTableBody() {
    final cols = item.tableColumns;
    // 요청(표가 가로로 넓어져 "다음 검수 항목" 미리보기와 공간을 다투지
    // 않도록 PM1/PM2/PM3를 탭으로 전환): 2.5 Gas Flow Test(PM별 0/50/100%
    // 3열씩 묶음)와 2.6 MFC Serial Number Check(PM별 행 그룹)는 이 두 전용
    // 레이아웃으로 렌더링한다. 다른 모든 dataTable 항목은 기존
    // _dataTableSingleColumnCard/_dataTableColumnCard 경로를 그대로
    // 사용하므로 영향이 없다.
    if (item.templateId == 'rtp_2_5_gasflow') {
      return _gasFlowTabbedBody();
    }
    if (item.templateId == 'rtp_2_6_mfc_sn') {
      return _mfcSnTabbedBody();
    }
    // 요청(전면 수정): 표가 세로로 길어 스크롤이 필요한 항목들도
    // PM1/PM2/PM3 탭 전환으로 한 화면에 들어오게 한다(_pmRowsTabbedBody
    // 재사용, 중복 코드 없음).
    if (item.templateId == 'rtp_2_14_pyro_sn') {
      return _pmRowsTabbedBody(
        pmLabels: const ['PM1', 'PM2', 'PM3'],
        helpText: '위에서 PM을 선택한 뒤 Pyro. No별 Serial / Host&Firmware Ver.을 입력하세요.',
      );
    }
    if (item.templateId == 'rtp_2_16_response_cal') {
      return _pmRowsTabbedBody(
        pmLabels: const ['PM1', 'PM2', 'PM3'],
        helpText: '위에서 PM을 선택한 뒤 Pyro No.1~5 Emissivity 측정값을 입력하세요.',
      );
    }
    if (item.templateId == 'rtp_2_17_reflection') {
      return _pmRowsTabbedBody(
        pmLabels: const ['PM1', 'PM2', 'PM3'],
        helpText: '위에서 PM을 선택한 뒤 Pyro No.1~5 Reflection 값을 입력하세요.',
      );
    }
    // 요청("그냥 원본처럼 표 하나로 다 보이게 수정해줘"): Teaching Data -
    // Brooks Robot (TM)은 행이 10개뿐으로 원본 문서처럼 표 하나에 전부
    // 표시해도 스크롤 부담이 크지 않으므로, PM1/PM2/PM3 탭 분리를 제거하고
    // 기본 단일 표 렌더링(아래 return Column)으로 되돌린다.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Check Result 입력',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 4),
        Text(
          '항목을 눌러 ${cols.join(" / ")} 값을 입력하세요.',
          style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
        ),
        const SizedBox(height: 10),
        _bulkApplyBar(),
        _gasRowEditBar(),
        LayoutBuilder(
          builder: (context, constraints) {
            // 주의: 아래 SingleChildScrollView(가로)는 자식에게 '무한 폭' 제약을
            // 전달한다. 이 안에 TextField(InputDecorator)처럼 명시적 폭이
            // 필요한 위젯이 들어가면 "constraints.maxWidth < double.infinity"
            // 어서션이 터지면서 화면 전체가 비어버리는 크래시가 발생한다
            // (NG 사유 입력창에서 실제로 재현된 버그). 따라서 NG 사유 패널은
            // 테이블(가로 스크롤) 영역 밖, 폭이 확정된(bounded) 세로 영역에
            // 별도로 렌더링한다.
            final ngRows = item.tableRows.where((r) => r.hasNg).toList();
            // 요청(스크롤 최소화): 검수 항목 행이 많아(예: ELEC SETTING/JUMPER
            // CONNECTOR CHECK, WIRE CONNECTION CHECK) 표가 세로로 아주 길어져
            // 스크롤 부담이 큰 경우, 1열로 쭉 나열하는 대신 화면 폭에 여유가
            // 있으면 2~3열로 가로 배치해 전체 스크롤 길이를 줄인다. 특정
            // 항목에 한정하지 않고 "행(그룹) 수가 많은 모든 dataTable 항목"에
            // 일반화해 적용한다. 행이 적은 대부분의 항목은 기존과 동일하게
            // 1열로 표시되어 시각적 변화가 없다.
            final groups = _dataTableRowGroups();
            final Widget tableContent;
            if (groups.length < _multiColumnGroupThreshold) {
              tableContent = _dataTableSingleColumnCard(cols);
            } else {
              const gap = 16.0;
              final colContentWidth = _dataTableContentWidth;
              final maxFit =
                  (((constraints.maxWidth + gap) / (colContentWidth + gap))
                          .floor())
                      .clamp(1, 3);
              final target = groups.length >= 24 ? 3 : 2;
              final columnCount = math.min(target, maxFit);
              final columns = _splitGroupsIntoColumns(groups, columnCount);
              tableContent = Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var i = 0; i < columns.length; i++) ...[
                    if (i != 0) const SizedBox(width: gap),
                    _dataTableColumnCard(columns[i], cols),
                  ],
                ],
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minWidth: constraints.maxWidth),
                    // 요청(임원 보고용 개선): 표 내용 폭(Check Point/Spec/
                    // PM1~3 등 고정 열 합계)이 화면보다 좁을 때, 예전에는
                    // 바깥 ConstrainedBox가 Card를 화면 전체 폭으로 강제
                    // 늘리고 그 안의 Column(기본 가운데 정렬)이 좁은 표를
                    // 중앙으로 밀어넣으면서 좌우에 큰 공백이 생겼다. Center로
                    // 감싸 "표 내용만큼의 폭으로 가운데 정렬"되게 하여 과도한
                    // 여백 없이 공식 문서/보고서 느낌으로 정돈한다. 표 내용이
                    // 화면보다 넓으면(열이 많은 항목) 이 Center는 아무 영향
                    //없이 기존처럼 가로 스크롤이 그대로 동작한다.
                    child: Center(child: tableContent),
                  ),
                ),
                ..._referenceImageBlocks(),
                ..._itemReferenceImageBlock(),
                for (final row in ngRows)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: _rowNgPanel(row),
                  ),
                if (item.footnote.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Text(
                      item.footnote,
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
        if (item.photoSlots.isNotEmpty) ...[
          const SizedBox(height: 20),
          Row(
            children: [
              const Text(
                '사진 참조 (측정 결과 스크린샷)',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(width: 6),
              if (!OcrService.isSupported)
                Tooltip(
                  message:
                      'OCR 자동 인식은 모바일 앱(Android/iOS)에서만 지원됩니다.\n'
                      'Web 미리보기에서는 수동으로 입력해주세요.',
                  child: Icon(
                    Icons.info_outline,
                    size: 16,
                    color: Colors.grey.shade500,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            _itemPhotoGrid == null
                ? '사진을 첨부하면 사진 속 숫자를 읽어 해당 PM 컬럼에 자동으로 입력합니다.'
                : '각 PM별 Pre(작업 전)·Post(작업 후) 사진을 첨부하세요.',
            style: TextStyle(fontSize: 11.5, color: Colors.grey.shade600),
          ),
          const SizedBox(height: 10),
          if (_itemPhotoGrid != null)
            _buildPhotoSlotTable(_itemPhotoGrid!)
          else
            // 요청(임원 보고용 개선): 사진 슬롯이 여러 개(예: Sticker 항목
            // 7개)일 때 기존 최대 220px은 다소 느슨해 보였다. 180px로
            // 낮춰 더 조밀하고 정돈된 밀도로 보이게 한다.
            _photoSlotWrap(
              item.photoSlots,
              maxTileSize: 180,
              onPhotoChanged: (slot, v) async {
                final i = item.photoSlots.indexOf(slot);
                slot.base64Data = v;
                setState(() {});
                _save();
                if (v != null && i >= 0) {
                  await _tryOcrAutofill(v, columnIndex: i);
                }
              },
            ),
        ],
      ],
    );
  }

  bool get _hasMakerModelCols =>
      item.tableRows.any((r) => r.makerLabel != null || r.modelLabel != null);

  // 요청(2.17 Reflection Check): 원본 문서의 Spec 텍스트를 보여주는 추가
  // 열. extraSpecText가 설정된 행이 하나라도 있으면 표 전체에 "Spec"
  // 열을 추가로 그린다(기존 specColumnHeader 슬롯과는 별개).
  bool get _hasExtraSpecCol =>
      item.tableRows.any((r) => r.extraSpecText.isNotEmpty);
  double get _extraSpecColWidth => 170;

  // dataTable 각 열의 기본 폭에 항목별 배율(labelColumnScale 등, 기본 1.0)을
  // 곱해서 실제 사용할 폭을 계산한다. 배율이 1.0인 기존 항목은 시각적으로
  // 변화가 없고, 2.14 Pyrometer S/N Check처럼 배율을 다르게 지정한 항목만
  // Check Point/Spec 열을 좁히거나 데이터 열을 넓힐 수 있다.
  //
  // 요청("가로로 표 길이를 늘려줘"): Check Point 라벨이 길어 한 줄에 다
  // 들어가지 못하고 "..."으로 잘려 보이는 문제가 여러 항목에서 발견됨.
  // 라벨을 2줄로 접거나 폰트를 줄이는 대신, 해당 항목에서 실제 사용되는
  // 라벨 중 가장 긴 텍스트를 TextPainter로 측정해 기본 폭(130*scale)보다
  // 넓게 필요할 때만 자동으로 넓혀준다. 짧은 라벨만 쓰는 대다수 항목은
  // 측정 결과가 기본값보다 작으므로 기존과 동일한 폭으로 그대로 유지된다.
  double? _cachedLabelColWidth;
  double get _labelColWidth {
    final base = 130 * item.labelColumnScale;
    if (_cachedLabelColWidth != null) return _cachedLabelColWidth!;
    var maxTextWidth = 0.0;
    for (final row in item.tableRows) {
      if (row.label.isEmpty) continue;
      final tp = TextPainter(
        text: TextSpan(
          text: row.label,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
        textDirection: ui.TextDirection.ltr,
        maxLines: 1,
      )..layout();
      if (tp.width > maxTextWidth) maxTextWidth = tp.width;
    }
    // 측정값 + 좌우 여백(12) 이 기본 폭보다 크면 그만큼 넓히고, 과도하게
    // 넓어지지 않도록 기본 폭의 2.3배를 상한으로 둔다.
    // 버그 수정(제보: "Teaching Data 라벨이 ...으로 잘린다"): Teaching Data
    // - Brooks Robot (TM)의 "PM1(Position3) A arm" 등 라벨은 292px이
    // 필요한데 기존 상한(130*2.2=286px)에 6px 모자라 말줄임(...)
    // 처리되었다. 상한을 2.3배(299px)로 살짝 늘려 해결(ELEC SETTING 등
    // 훨씬 긴 라벨은 여전히 기존과 동일하게 말줄임 유지, 영향 없음).
    final needed = maxTextWidth + 12;
    _cachedLabelColWidth = needed > base ? math.min(needed, base * 2.3) : base;
    return _cachedLabelColWidth!;
  }

  double get _specColWidth => 90 * item.specColumnScale;
  // 요청(mTorr/min 등 긴 단위 값이 캡슐 안에서 겹쳐 보임): 숫자 셀
  // (_numberCell)이 단위 길이에 비례해 자신의 폭을 넓히는 것과 동일한
  // 기준으로 열 슬롯 폭도 함께 넓혀야, 넓어진 캡슐이 옆 PM 열을 침범하지
  // 않고 깔끔하게 가운데 정렬된다. 단위가 짧은 대다수 항목은 변화 없음.
  double get _dataColWidth {
    final longestUnit = item.tableRows.fold<int>(
      0,
      (m, r) => r.unit.length > m ? r.unit.length : m,
    );
    final base = longestUnit > 3 ? 96.0 + (longestUnit - 3) * 6.5 : 96.0;
    return base * item.dataColumnScale;
  }

  // 요청(스크롤 최소화): dataTable의 행(체크포인트) 그룹 수가 이 값 이상이면
  // 표가 1열로는 지나치게 길어진다고 판단해 2~3열 가로 배치로 전환한다.
  // ELEC SETTING/JUMPER(30그룹), MFC S/N(29그룹), WIRE CONNECTION
  // CHECK(431그룹) 등은 전환 대상이고, 대부분의 짧은 표(15그룹 이하)는
  // 기존처럼 1열로 유지되어 시각적 변화가 없다.
  static const int _multiColumnGroupThreshold = 16;

  // 같은 label이 연속되는 행들(예: Pyrometer S/N Check의 PM 그룹)을 하나의
  // 단위로 묶는다. 다열 배치 시 이 단위가 열 경계에서 쪼개지지 않도록 하기
  // 위함이며, 1열 표시일 때의 "showLabel 반복 생략" 로직과도 동일한 기준이다.
  List<List<TableRowResult>> _dataTableRowGroups() {
    final rows = item.tableRows;
    final groups = <List<TableRowResult>>[];
    for (final row in rows) {
      if (groups.isNotEmpty && groups.last.first.label == row.label) {
        groups.last.add(row);
      } else {
        groups.add([row]);
      }
    }
    return groups;
  }

  // 다열 배치 시 열 1개가 차지할 대략적인 폭(Check Point/Spec/Maker·Model/
  // 데이터 열 합계 + 좌우 패딩). 실제 Card 렌더링은 이 값에 맞춰 강제
  // 리사이즈되지 않고 기존처럼 내용물 기준으로 자연스럽게 크기가 잡히며,
  // 이 값은 오직 "화면 폭에 몇 열이 들어갈지" 판단하는 용도로만 사용한다.
  double get _dataTableContentWidth {
    var w = _labelColWidth;
    if (!item.hideSpecColumn) w += _specColWidth;
    if (_hasExtraSpecCol) w += _extraSpecColWidth;
    if (_hasMakerModelCols) w += 70 + 110;
    w += _dataColWidth * item.tableColumns.length;
    return w + 28; // _dataTableRow의 좌우 padding(14*2)
  }

  // 그룹들을 행 개수 기준으로 열 사이에 최대한 균등하게 분배한다(그룹 자체는
  // 절대 쪼개지 않음). 예: Pyrometer S/N Check처럼 여러 행이 한 그룹으로
  // 묶인 경우에도 그 그룹 전체가 하나의 열에 온전히 들어간다.
  List<List<List<TableRowResult>>> _splitGroupsIntoColumns(
    List<List<TableRowResult>> groups,
    int columnCount,
  ) {
    if (columnCount <= 1) return [groups];
    final totalRows = groups.fold<int>(0, (s, g) => s + g.length);
    final target = totalRows / columnCount;
    final columns = <List<List<TableRowResult>>>[];
    var current = <List<TableRowResult>>[];
    var currentRows = 0;
    for (final g in groups) {
      if (columns.length < columnCount - 1 &&
          current.isNotEmpty &&
          currentRows >= target) {
        columns.add(current);
        current = [];
        currentRows = 0;
      }
      current.add(g);
      currentRows += g.length;
    }
    if (current.isNotEmpty) columns.add(current);
    return columns;
  }

  // 기존(1열) 표 카드. 행 개수가 적어 다열 배치가 불필요한 대다수 항목은
  // 이 메서드로 렌더링되어 기존과 시각적으로 완전히 동일하다.
  Widget _dataTableSingleColumnCard(List<String> cols) {
    final rows = item.tableRows;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          _dataTableHeaderRow(cols),
          const Divider(height: 1),
          ...rows.asMap().entries.map((e) {
            final showLabel =
                e.key == 0 || rows[e.key - 1].label != e.value.label;
            return Column(
              children: [
                _dataTableRow(e.value, cols, showLabel: showLabel),
                if (e.key != rows.length - 1) const Divider(height: 1),
              ],
            );
          }),
        ],
      ),
    );
  }

  // 다열 배치의 열 1개에 해당하는 표 카드. 헤더(Check Point/Spec/PM1~3 등)를
  // 각 열마다 반복 표시해 어느 열만 보더라도 의미를 바로 알 수 있게 한다.
  Widget _dataTableColumnCard(
    List<List<TableRowResult>> groups,
    List<String> cols,
  ) {
    final flatRows = <TableRowResult>[];
    final showLabelFlags = <bool>[];
    for (final g in groups) {
      for (var i = 0; i < g.length; i++) {
        flatRows.add(g[i]);
        showLabelFlags.add(i == 0);
      }
    }
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _dataTableHeaderRow(cols),
          const Divider(height: 1),
          for (var i = 0; i < flatRows.length; i++) ...[
            _dataTableRow(flatRows[i], cols, showLabel: showLabelFlags[i]),
            if (i != flatRows.length - 1) const Divider(height: 1),
          ],
        ],
      ),
    );
  }

  // 요청(PM1/PM2/PM3 탭 전환으로 표가 가로로 넓어지지 않게): 탭 1개를
  // 그리는 공통 위젯. 선택된 탭은 네이비 배경+흰 글씨, 나머지는 테두리만
  // 있는 흰 버튼으로 표시해 측정(measurementTabs) 탭과 동일한 톤을 쓴다.
  // 요청("PM1,2,3 탭 버튼 크기가 작다, 좀 넓혀달라"): 기존에는 탭 바가
  // 내용물 크기만큼만 차지하는 좁은 Row라서 아래 표(카드) 폭보다 훨씬
  // 좁게 보였다. width에 표 콘텐츠 폭(_dataTableContentWidth)을 전달하면
  // SizedBox로 그 폭을 꽉 채우도록 하고, 각 버튼 높이도 44로 키워 누르기
  // 쉽고 시각적으로도 표 폭에 맞춰 넓어 보이게 한다. width를 넘기지 않는
  // 기존 호출부는 그대로 내용물 크기(변화 없음)로 동작한다.
  Widget _pmTabBar(List<String> labels, {double? width}) {
    final row = Row(
      children: [
        for (var i = 0; i < labels.length; i++)
          Expanded(
            child: GestureDetector(
              onTap: () => setState(() => _pmTabIndex = i),
              child: Container(
                margin: EdgeInsets.only(right: i == labels.length - 1 ? 0 : 8),
                padding: const EdgeInsets.symmetric(vertical: 13),
                decoration: BoxDecoration(
                  color: i == _pmTabIndex ? AppColors.primary : Colors.white,
                  border: Border.all(color: AppColors.primary),
                  borderRadius: BorderRadius.circular(10),
                ),
                alignment: Alignment.center,
                child: Text(
                  labels[i],
                  style: TextStyle(
                    color: i == _pmTabIndex ? Colors.white : AppColors.primary,
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
    if (width == null) return row;
    return SizedBox(width: width, child: row);
  }

  // 요청(2.5 Gas Flow Test): PM1/PM2/PM3 x 0/50/100% = 9개 데이터 열을
  // 한 화면에 가로로 다 펼치면 PM3 열이 "다음 검수 항목" 미리보기 패널에
  // 가려 잘려 보이던 문제가 있었다. 탭으로 PM을 전환해 한 번에 3개 열
  // (해당 PM의 0/50/100%)만 보여주면 표 폭이 좁아져 미리보기와 공존할 수
  // 있다. 탭을 눌러도 다른 PM의 입력값은 그대로 유지된다(렌더링 범위만
  // colIndices로 제한할 뿐 데이터는 공유).
  Widget _gasFlowTabbedBody() {
    final cols = item.tableColumns;
    final rows = item.tableRows;
    final ngRows = rows.where((r) => r.hasNg).toList();
    final pmLabels = ['PM1', 'PM2', 'PM3'];
    final tab = _pmTabIndex.clamp(0, pmLabels.length - 1);
    final colIndices = [tab * 3, tab * 3 + 1, tab * 3 + 2];
    final pmCols = colIndices.map((i) => cols[i]).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Check Result 입력',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 4),
        Text(
          '위에서 PM을 선택한 뒤 0% / 50% / 100% 유량 값을 입력하세요. '
          '(Set값 대비 ±1%, 0%는 0±0.5 허용)',
          style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
        ),
        const SizedBox(height: 10),
        _gasRowEditBar(),
        _pmTabBar(pmLabels),
        const SizedBox(height: 12),
        Card(
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              _dataTableHeaderRow(pmCols),
              const Divider(height: 1),
              for (var i = 0; i < rows.length; i++) ...[
                _dataTableRow(
                  rows[i],
                  cols,
                  showLabel: i == 0 || rows[i - 1].label != rows[i].label,
                  colIndices: colIndices,
                ),
                if (i != rows.length - 1) const Divider(height: 1),
              ],
            ],
          ),
        ),
        ..._referenceImageBlocks(),
        ..._itemReferenceImageBlock(),
        for (final row in ngRows)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: _rowNgPanel(row),
          ),
        if (item.footnote.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(
              item.footnote,
              style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
            ),
          ),
      ],
    );
  }

  // 요청(2.6 MFC Serial Number Check): 세로로 너무 길어지는 단일 표 대신
  // 공통(L/L, TM) 행은 항상 보여주고, PM1/PM2/PM3(CH#A/B/C) 행 그룹은
  // 탭으로 전환해서 보여준다. 탭 전환은 표시 범위만 바꿀 뿐 입력값은
  // 그대로 유지되며, Maker/P·N/S·N 입력은 _makerPnSnCell(인라인
  // TextField)을 그대로 재사용해 다른 항목과 입력 방식이 동일하다.
  Widget _mfcSnTabbedBody() {
    final cols = item.tableColumns;
    final commonRows = item.tableRows.where((r) => r.pmIndex == null).toList();
    final ngRows = item.tableRows.where((r) => r.hasNg).toList();
    final pmLabels = ['PM1 (CH#A)', 'PM2 (CH#B)', 'PM3 (CH#C)'];
    final tab = _pmTabIndex.clamp(0, pmLabels.length - 1);
    final pmRows = item.tableRows.where((r) => r.pmIndex == tab).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Check Result 입력',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 4),
        Text(
          '위에서 PM을 선택한 뒤 각 MFC의 Maker / P·N / S·N을 그 자리에서 입력하세요. '
          '복사 아이콘(⧉)을 누르면 같은 가스 종류의 다른 PM에도 Maker/P·N이 일괄 적용됩니다.',
          style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
        ),
        const SizedBox(height: 10),
        // 요청("내용이 다 좌측으로 치우쳐 있어 중앙 정렬해줘"): 탭 전용
        // 표(Card)는 폭 제약 없는 Column(start 정렬) 안에 바로 들어가 화면이
        // 넓을 때 왼쪽에 붙어 보였다. 단일 표(_dataTableSingleColumnCard)와
        // 동일하게 LayoutBuilder + Center로 감싸 표 내용 폭만큼만 가운데
        // 정렬되게 한다.
        LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: ConstrainedBox(
                constraints: BoxConstraints(minWidth: constraints.maxWidth),
                child: Center(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (commonRows.isNotEmpty) ...[
                        Card(
                          clipBehavior: Clip.antiAlias,
                          child: Column(
                            children: [
                              _dataTableHeaderRow(cols),
                              const Divider(height: 1),
                              for (
                                var i = 0;
                                i < commonRows.length;
                                i++
                              ) ...[
                                _dataTableRow(
                                  commonRows[i],
                                  cols,
                                  showLabel: true,
                                ),
                                if (i != commonRows.length - 1)
                                  const Divider(height: 1),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],
                      _pmTabBar(pmLabels, width: _dataTableContentWidth),
                      const SizedBox(height: 12),
                      Card(
                        clipBehavior: Clip.antiAlias,
                        child: Column(
                          children: [
                            _dataTableHeaderRow(cols),
                            const Divider(height: 1),
                            for (var i = 0; i < pmRows.length; i++) ...[
                              _dataTableRow(
                                pmRows[i],
                                cols,
                                showLabel:
                                    i == 0 ||
                                    pmRows[i - 1].label != pmRows[i].label,
                              ),
                              if (i != pmRows.length - 1)
                                const Divider(height: 1),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
        ..._referenceImageBlocks(),
        ..._itemReferenceImageBlock(),
        for (final row in ngRows)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: _rowNgPanel(row),
          ),
        if (item.footnote.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(
              item.footnote,
              style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
            ),
          ),
      ],
    );
  }

  // 요청(전면 수정: 표가 세로로 길어 스크롤이 필요한 항목들에 PM1/PM2/PM3
  // 탭 전환 적용): _mfcSnTabbedBody()와 동일한 구조를 범용화한 함수.
  // pmIndex가 null인 행(예: 2.24 TM의 LLA/LLB)은 공통 행으로 항상 표시,
  // pmIndex가 있는 행만 탭으로 묶는다. 2.14/2.16/2.17/2.24(TM) 등 여러
  // 항목에서 재사용하여 중복 코드 없이 적용한다.
  Widget _pmRowsTabbedBody({
    required List<String> pmLabels,
    required String helpText,
  }) {
    final cols = item.tableColumns;
    final commonRows = item.tableRows.where((r) => r.pmIndex == null).toList();
    final ngRows = item.tableRows.where((r) => r.hasNg).toList();
    final tab = _pmTabIndex.clamp(0, pmLabels.length - 1);
    final pmRows = item.tableRows.where((r) => r.pmIndex == tab).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Check Result 입력',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 4),
        Text(
          helpText,
          style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
        ),
        const SizedBox(height: 10),
        // 요청("내용이 다 좌측으로 치우쳐 있어 중앙 정렬해줘"): 탭 전용
        // 표(Card)는 폭 제약 없는 Column(start 정렬) 안에 바로 들어가 화면이
        // 넓을 때 왼쪽에 붙어 보였다. 단일 표(_dataTableSingleColumnCard)와
        // 동일하게 LayoutBuilder + Center로 감싸 표 내용 폭만큼만 가운데
        // 정렬되게 한다.
        LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: ConstrainedBox(
                constraints: BoxConstraints(minWidth: constraints.maxWidth),
                child: Center(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (commonRows.isNotEmpty) ...[
                        Card(
                          clipBehavior: Clip.antiAlias,
                          child: Column(
                            children: [
                              _dataTableHeaderRow(cols),
                              const Divider(height: 1),
                              for (
                                var i = 0;
                                i < commonRows.length;
                                i++
                              ) ...[
                                _dataTableRow(
                                  commonRows[i],
                                  cols,
                                  showLabel: true,
                                ),
                                if (i != commonRows.length - 1)
                                  const Divider(height: 1),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],
                      _pmTabBar(pmLabels, width: _dataTableContentWidth),
                      const SizedBox(height: 12),
                      Card(
                        clipBehavior: Clip.antiAlias,
                        child: Column(
                          children: [
                            _dataTableHeaderRow(cols),
                            const Divider(height: 1),
                            for (var i = 0; i < pmRows.length; i++) ...[
                              _dataTableRow(
                                pmRows[i],
                                cols,
                                showLabel:
                                    i == 0 ||
                                    pmRows[i - 1].label != pmRows[i].label,
                              ),
                              if (i != pmRows.length - 1)
                                const Divider(height: 1),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
        ..._referenceImageBlocks(),
        ..._itemReferenceImageBlock(),
        for (final row in ngRows)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: _rowNgPanel(row),
          ),
        if (item.footnote.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(
              item.footnote,
              style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
            ),
          ),
      ],
    );
  }

  Widget _dataTableHeaderRow(List<String> cols) {
    final showMakerModel = _hasMakerModelCols;
    // 요청(임원 보고용 개선): 헤더를 연한 하늘색 대신 브랜드 네이비 배경 +
    // 흰 글씨로 바꿔 공식 문서/보고서 표 느낌을 강화한다.
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.primary,
        borderRadius: BorderRadius.vertical(top: Radius.circular(14)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      child: Row(
        children: [
          SizedBox(
            width: _labelColWidth,
            child: Text(
              item.checkPointColumnHeader,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 13,
                color: Colors.white,
              ),
            ),
          ),
          if (!item.hideSpecColumn)
            SizedBox(
              width: _specColWidth,
              child: Text(
                item.specColumnHeader,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                  color: Colors.white,
                ),
              ),
            ),
          if (_hasExtraSpecCol)
            SizedBox(
              width: _extraSpecColWidth,
              child: const Text(
                'Spec',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                  color: Colors.white,
                ),
              ),
            ),
          if (showMakerModel) ...[
            const SizedBox(
              width: 70,
              child: Text(
                'Maker',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                  color: Colors.white,
                ),
              ),
            ),
            const SizedBox(
              width: 110,
              child: Text(
                'Model',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                  color: Colors.white,
                ),
              ),
            ),
          ],
          ...cols.map(
            (c) => SizedBox(
              width: _dataColWidth,
              child: Text(
                c,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 요청 #15: specText에 `{{...}}` 마커로 감싼 부분만 빨간색으로 강조 표시.
  /// 마커가 없는 일반 SPEC 텍스트는 기존과 동일하게 회색 단색으로 표시된다.
  Widget _specTextRichText(String specText) {
    final segments = parseSpecRedSegments(specText);
    return Text.rich(
      TextSpan(
        children: segments
            .map(
              (s) => TextSpan(
                text: s.text,
                style: TextStyle(
                  fontSize: 11.5,
                  color: s.red ? Colors.red : Colors.grey.shade600,
                  fontWeight: s.red ? FontWeight.w700 : FontWeight.normal,
                ),
              ),
            )
            .toList(),
      ),
    );
  }

  Widget _dataTableRow(
    TableRowResult row,
    List<String> cols, {
    bool showLabel = true,
    // 요청(PM1/PM2/PM3 탭 전환): 전체 데이터 열 중 일부(예: PM1의 0/50/100%
    // 3개 열)만 선택해서 보여주고 싶을 때 사용. null이면 기존처럼 모든
    // 열을 표시한다(다른 모든 dataTable 항목은 영향 없음).
    List<int>? colIndices,
  }) {
    final indices = colIndices ?? List.generate(cols.length, (i) => i);
    final showMakerModel = _hasMakerModelCols;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              SizedBox(
                width: _labelColWidth,
                child: Text(
                  showLabel ? row.label : '',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (!item.hideSpecColumn)
                SizedBox(
                  width: _specColWidth,
                  child: _specTextRichText(row.specText),
                ),
              if (_hasExtraSpecCol)
                SizedBox(
                  width: _extraSpecColWidth,
                  child: Text(
                    row.extraSpecText,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: Colors.grey.shade600,
                    ),
                  ),
                ),
              if (showMakerModel) ...[
                SizedBox(width: 70, child: _rowMakerModelField(row, isMaker: true)),
                SizedBox(width: 110, child: _rowMakerModelField(row, isMaker: false)),
              ],
              if (row.displayOnly)
                SizedBox(width: _dataColWidth * indices.length)
              else if (row.makerPnSn)
                SizedBox(
                  width: _dataColWidth * indices.length,
                  child: _makerPnSnCell(row, indices.length),
                )
              else if (row.merged)
                SizedBox(
                  width: _dataColWidth * indices.length,
                  // EFEM/TM처럼 PM1/PM2/PM3 구분 없이 공통 1개 버튼인 행은
                  // 기존 68x40 고정 크기로는 눈에 잘 안 띄어 작아 보인다는
                  // 피드백에 따라, 병합된 데이터 열 전체 폭(PM1~PM3 영역)을
                  // 꽉 채우는 가로로 긴 버튼으로 표시한다.
                  // 단, 일반 PM1/PM2/PM3 버튼은 각자 _dataColWidth(96px) 슬롯
                  // 안에서 68px 버튼이 가운데 정렬되어 좌우에 (96-68)/2=14px
                  // 여백이 생긴다. merged 버튼을 슬롯 전체 폭(288px)으로 꽉
                  // 채우면 그 좌우 테두리가 개별 버튼(PM1 시작선/PM3 끝선)보다
                  // 바깥으로 삐져나와 보이므로, 동일한 좌우 여백을 적용해
                  // 첫 번째(PM1) 시작선·세 번째(PM3) 끝선과 정확히 일치시킨다.
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: math.max(0, (_dataColWidth - 68) / 2),
                    ),
                    child: _dataCellWidget(row, 0, fullWidth: true),
                  ),
                )
              else
                ...indices.map((ci) {
                  return SizedBox(
                    width: _dataColWidth,
                    child: Center(child: _dataCellWidget(row, ci)),
                  );
                }),
            ],
          ),
        ),
      ],
    );
    // 주의: 참고 사진(그래프 등)과 그래프 입력 버튼은 이 표(가로 스크롤 영역)
    // 안에 넣지 않는다. 표는 가로로 스크롤되므로 그 안에 큰 이미지를 넣으면
    // 화면 폭을 꽉 채우지 못하고 표와 함께 옆으로 밀려나 버린다. 대신
    // _dataTableBody()에서 표 바깥(폭이 화면에 고정된 세로 영역)에
    // 별도로 렌더링하여 좌우로 꽉 차게 크게 보여준다 (NG 사유 패널과 동일한 패턴).
  }

  // item.photoSlots가 "PM1 Pre/Post, PM2 Pre/Post, PM3 Pre/Post" 패턴(He Leak
  // Check 등)이면 Pre/Post x PM1~3 표로, 아니면 null(기존 GridView 방식 사용).
  List<List<PhotoSlotResult>>? get _itemPhotoGrid =>
      _photoSlotGrid(item.photoSlots);

  // photoSlots가 "PM1 Pre, PM1 Post, PM2 Pre, PM2 Post, PM3 Pre, PM3 Post"
  // 형태(6개, PMx + Pre/Post)인 경우 [행][열] 2차원 배열로 재구성한다.
  // 매칭되지 않으면 null을 반환한다.
  List<List<PhotoSlotResult>>? _photoSlotGrid(List<PhotoSlotResult> slots) {
    if (slots.length != 6) return null;
    final rowLabels = <String>[];
    final grid = <List<PhotoSlotResult>>[];
    for (var i = 0; i < slots.length; i += 2) {
      final preSlot = slots[i];
      final postSlot = slots[i + 1];
      final preParts = preSlot.label.trim().split(RegExp(r'\s+'));
      final postParts = postSlot.label.trim().split(RegExp(r'\s+'));
      if (preParts.length != 2 || postParts.length != 2) return null;
      if (preParts[0] != postParts[0]) return null;
      if (preParts[1] != 'Pre' || postParts[1] != 'Post') return null;
      rowLabels.add(preParts[0]);
      grid.add([preSlot, postSlot]);
    }
    return grid;
  }

  // "Pre"/"Post" 열 제목, "PM1/PM2/PM3" 행 제목을 가진 사진 첨부용 표
  // 주의: 이 표는 상위 데이터 테이블의 가로 SingleChildScrollView 안에 위치하여
  // 가로 폭이 무한(unbounded)으로 전달되므로, FlexColumnWidth는 사용할 수 없고
  // 반드시 FixedColumnWidth로 모든 열 폭을 고정해야 한다(그렇지 않으면
  // "RenderTable object was given an infinite size" 오류/빈 화면이 발생함).
  //
  // 이 표는 상위 데이터 테이블의 가로 스크롤 영역 밖(bounded width)에
  // 위치하므로, LayoutBuilder로 실제 사용 가능한 폭을 읽어 사진 크기를
  // 비례적으로 계산한다(태블릿처럼 화면이 넓으면 사진도 더 크게 표시되어
  // 좌우에 불필요한 여백이 남지 않는다). 휴대폰 폭에서는 기존 고정값과
  // 거의 동일하게 유지되도록 하한(clamp)을 두고, 과도하게 커지지 않도록
  // 상한도 둔다.
  Widget _buildPhotoSlotTable(List<List<PhotoSlotResult>> grid) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final maxWidth = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : 360.0;
        // 사진 2열 + 라벨 1열 + 테두리/여백 여유(약 16px)를 고려해 사진 열
        // 폭을 계산한다. 기존 고정값(라벨 56 / 사진열 124 / 사진 100)을
        // 하한으로 두고 화면이 넓을수록 커지되 상한을 둔다.
        final photoColWidth = ((maxWidth - 16) / 2.45).clamp(124.0, 210.0);
        final rowLabelWidth = (photoColWidth * 0.45).clamp(56.0, 90.0);
        final photoSize = (photoColWidth - 24).clamp(100.0, 186.0);
        Widget cellBox(Widget child) => Container(
          alignment: Alignment.center,
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            border: Border.all(color: AppColors.cardBorder),
            color: Colors.white,
          ),
          child: child,
        );
        Widget headerText(String text) => cellBox(
          Text(
            text,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: AppColors.primary,
            ),
          ),
        );
        return Table(
          border: TableBorder.all(color: AppColors.cardBorder),
          columnWidths: {
            0: FixedColumnWidth(rowLabelWidth),
            1: FixedColumnWidth(photoColWidth),
            2: FixedColumnWidth(photoColWidth),
          },
          children: [
            TableRow(
              decoration: BoxDecoration(color: Colors.grey.shade100),
              children: [
                cellBox(const SizedBox.shrink()),
                headerText('Pre'),
                headerText('Post'),
              ],
            ),
            for (var r = 0; r < grid.length; r++)
              TableRow(
                children: [
                  headerText(_photoRowLabel(grid[r][0].label)),
                  for (var c = 0; c < 2; c++)
                    cellBox(
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: PhotoSlotWidget(
                          label: '',
                          base64Data: grid[r][c].base64Data,
                          size: photoSize,
                          onChanged: (v) {
                            grid[r][c].base64Data = v;
                            setState(() {});
                            _save();
                          },
                        ),
                      ),
                    ),
                ],
              ),
          ],
        );
      },
    );
  }

  String _photoRowLabel(String slotLabel) {
    final parts = slotLabel.trim().split(RegExp(r'\s+'));
    return parts.isNotEmpty ? parts[0] : slotLabel;
  }

  // 항상 표시되는 고정 참고 사진 (예: Lift Pin Type, Pyrometer Setting 참고 이미지,
  // 관리자 화면에서 수정 가능). URL이 'assets/'로 시작하면 로컬 번들 asset,
  // 그 외에는 네트워크 이미지로 렌더링한다.
  // 행별 참고 사진(그래프 등)을 화면 좌우로 꽉 차게 크게 표시한다. 태블릿처럼
  // 화면이 넓을 때는 그만큼 더 크게 보여 세부 내용을 읽기 쉽게 한다.
  //
  // 참고 사진이 1장뿐인 행이 연속되면 각 행을 세로로 하나씩 쌓았을 때 사진
  // 원본이 작아 화면 좌우에 큰 여백이 남는 문제가 있었다. 이를 방지하기 위해
  // "단일 이미지 + 일반(그래프/전체폭 아님) 행"이 연속되면 2개씩 짝지어 한
  // 줄에 가로로 나란히 배치한다(홀수 개면 마지막 1개는 단독으로 표시).
  // 그래프 입력 버튼이 있는 행(graphInput)이나 fullWidthImage 행, 또는 한
  // 행에 이미지가 여러 장인 행은 페어링 대상에서 제외하고 기존처럼 단독으로
  // 세로 배치한다.
  // 항목(섹션) 전체 하단에 표시되는 고정 참고 사진. 원본 문서에서는 표
  // (Check Point)와 무관하게 표 아래에 "사진 참조)" 텍스트 헤딩과 사진
  // 그리드가 별도로 배치되어 있다(예: 1.1 Sticker 부착 확인). 과거에는
  // 이를 표현하기 위해 "사진 참조"라는 이름의 더미 행(판정 없음)을 표에
  // 끼워 넣었으나, 사용자 지적대로 표에는 실제 Check Point 행만 있어야
  // 하므로 행과 무관한 item.referenceImageUrls로 전환해 여기서 표
  // 바로 아래에 원본과 동일한 형태로 표시한다.
  // 요청("참조사진 기본 삽입+ 수정필요하면 사진 위에서 Ctrl+V 붙여넣어서
  // 수정 업로드 가능하게 해줘"): 항목 전체 참고 사진(item.referenceImageUrls)
  // 중 하나를 웹에서 마우스를 올리고 Ctrl+V로 붙여넣은 새 이미지로 교체하고
  // 즉시 저장한다.
  void _replaceItemReferenceImage(int index, String dataUrl) {
    if (index < 0 || index >= item.referenceImageUrls.length) return;
    setState(() {
      item.referenceImageUrls[index] = dataUrl;
    });
    _save();
  }

  // 표의 특정 행(TableRowResult)에 달린 참고 사진을 Ctrl+V로 교체하고 저장한다.
  void _replaceRowReferenceImage(TableRowResult row, int index, String dataUrl) {
    if (index < 0 || index >= row.referenceImageUrls.length) return;
    setState(() {
      row.referenceImageUrls[index] = dataUrl;
    });
    _save();
  }

  List<Widget> _itemReferenceImageBlock() {
    if (item.referenceImageUrls.isEmpty) return [];
    const spacing = 10.0;
    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '사진 참조) (원본 문서, 눌러서 확대)',
              style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
            ),
            const SizedBox(height: 8),
            LayoutBuilder(
              builder: (context, constraints) {
                final width = constraints.maxWidth;
                int columns;
                if (width >= 760) {
                  columns = 4;
                } else if (width >= 520) {
                  columns = 3;
                } else {
                  columns = 2;
                }
                final tileWidth = (width - spacing * (columns - 1)) / columns;
                return Wrap(
                  spacing: spacing,
                  runSpacing: spacing,
                  children: [
                    for (var i = 0; i < item.referenceImageUrls.length; i++)
                      SizedBox(
                        width: tileWidth,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (i < item.itemReferenceImageLabels.length &&
                                item.itemReferenceImageLabels[i].isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 4),
                                child: Text(
                                  '<${item.itemReferenceImageLabels[i]}>',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.grey.shade700,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            referenceImageFull(
                              item.referenceImageUrls[i],
                              maxHeight: 150 * item.referenceImageScale,
                              maxWidth: tileWidth,
                              onReplace: (dataUrl) =>
                                  _replaceItemReferenceImage(i, dataUrl),
                            ),
                          ],
                        ),
                      ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    ];
  }

  List<Widget> _referenceImageBlocks() {
    final rows = item.tableRows
        .where(
          (r) =>
              r.referenceImageUrls.isNotEmpty ||
              r.graphInput ||
              r.fullWidthImage,
        )
        .toList();
    final blocks = <Widget>[];
    var i = 0;
    while (i < rows.length) {
      final row = rows[i];
      final isPairable =
          row.referenceImageUrls.length == 1 &&
          !row.graphInput &&
          !row.fullWidthImage;
      if (!isPairable) {
        blocks.add(
          Padding(
            padding: const EdgeInsets.only(top: 14),
            child: _rowReferenceImages(row),
          ),
        );
        i++;
        continue;
      }
      // [수정] 요청("사진 3개가 가로로 배치되면 안될까? 원본처럼"): 원본
      // 문서(Inspection Check Sheet)는 Orifice 섹션처럼 참고 사진이 2장이든
      // 3장이든 한 행에 전부 나란히 배치한다. 기존에는 2개씩만 묶고 남는
      // 1장은 아래 줄에 단독으로 떨어뜨려 비대칭으로 보였다. 이제 연속된
      // "사진 1장짜리" 행을 모두 하나의 그룹으로 모아 한 줄에 가로 배치한다.
      final group = <TableRowResult>[row];
      var j = i + 1;
      while (j < rows.length) {
        final cand = rows[j];
        final candPairable =
            cand.referenceImageUrls.length == 1 &&
            !cand.graphInput &&
            !cand.fullWidthImage;
        if (!candPairable) break;
        group.add(cand);
        j++;
      }
      if (group.length > 1) {
        blocks.add(
          Padding(
            padding: const EdgeInsets.only(top: 14),
            child: _rowReferenceImageGroup(group),
          ),
        );
        i = j;
      } else {
        blocks.add(
          Padding(
            padding: const EdgeInsets.only(top: 14),
            child: _rowReferenceImages(row),
          ),
        );
        i++;
      }
    }
    return blocks;
  }

  Widget _rowReferenceImages(TableRowResult row) {
    // 요청("사진크기는 좀 줄여줘 스크롤 최대한 안해도 되도록"): 한 행에
    // 사진이 여러 장(예: Sticker 7장, I-Mark 15장, Cable 4장)인 경우 기존
    // 처럼 세로로 하나씩 쌓으면 스크롤이 매우 길어진다. 화면 폭에 맞춰
    // 여러 장을 한 줄에 나란히 배치하는 Wrap 격자로 바꿔 스크롤 길이를
    // 최소화한다. 사진이 1장뿐인 행은 기존처럼 단독 표시하되 기본 크기를
    // 조금 더 줄인다.
    final multiImage = row.referenceImageUrls.length > 1 && !row.fullWidthImage;
    // 요청("RTO Profile 도 Clamp Ring 측정 그래프 같은 디자인으로 그려줘",
    // "엑셀 그래프처럼 나오게 해줘. 범례 색깔도 실제 선 색과 맞게, 데이터가
    // 없을 때도 X·Y축/범례/기본 제목은 있어야 돼"): graphInput 행은 값을
    // 입력했든 안 했든 항상 같은 RtoExcelChartPainter로 그려진 네이티브
    // 차트를 보여준다. 값을 입력하기 전에는 emptyRtoProfileChart()가 만든
    // "빈 틀"(X·Y축/격자/범례/기본 제목 + Reference·상하한 고정값, PM1~3은
    // 빈 선)을 보여주고, 값을 입력하면 저장된 chartDataJson으로 교체된다.
    // 더 이상 원본 엑셀 스캔 사진을 결과처럼 보여주지 않는다(참고용으로만
    // 접어서 제공).
    final unitLocation = data.unitById(session.equipUnitId)?.location;
    final nativeChart = row.graphInput
        ? (tryBuildRtoProfileChart(row.chartDataJson) ??
              RtoProfileChart(
                data: emptyRtoProfileChart(session, unitLocation: unitLocation),
              ))
        : null;
    final showReferenceAsResult =
        !row.graphInput && row.referenceImageUrls.isNotEmpty;
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (nativeChart != null) ...[
            Text(
              row.chartDataJson == null
                  ? '[${row.label}] 그래프 (값 입력 전 기본 틀)'
                  : '[${row.label}] 측정 결과',
              style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
            ),
            const SizedBox(height: 8),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: nativeChart,
              ),
            ),
          ] else if (showReferenceAsResult) ...[
            Text(
              '[${row.label}] 참고 사진 (원본 문서, 눌러서 확대)',
              style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
            ),
            const SizedBox(height: 8),
            if (multiImage)
              _referenceImageGrid(row)
            else
              for (var i = 0; i < row.referenceImageUrls.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (i < row.referenceImageLabels.length &&
                          row.referenceImageLabels[i].isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Text(
                            '<${row.referenceImageLabels[i]}>',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: Colors.grey.shade700,
                            ),
                          ),
                        ),
                      // 요청(임원 보고용 개선): 참고 사진이 화면을 과도하게
                      // 차지하지 않도록 기본 크기를 컴팩트하게 제한한다.
                      // fullWidthImage(원래 크게 봐야 하는 특수 항목)만
                      // 예외적으로 폭 제한 없이 크게 표시. item.
                      // referenceImageScale(기본 1.0)로 항목별 추가 축소
                      // 가능 (예: ELEC SETTING/JUMPER는 0.7).
                      referenceImageFull(
                        row.referenceImageUrls[i],
                        // [수정] 기존 240은 _rowReferenceImagePair()의 220과
                        // 달라, 같은 항목 안에서 사진(Maglev Purge/Gas
                        // Injector 쌍 vs Heater Exhaust 단독)의 표시 높이가
                        // 서로 달라 보이는 문제가 있었다. 220으로 통일.
                        maxHeight: row.fullWidthImage
                            ? 480
                            : 220 * item.referenceImageScale,
                        maxWidth: row.fullWidthImage
                            ? null
                            : 420 * item.referenceImageScale,
                        onReplace: (dataUrl) =>
                            _replaceRowReferenceImage(row, i, dataUrl),
                      ),
                    ],
                  ),
                ),
            // 요청(Footnote 재배치): 이 참고 사진에 대한 개별 설명은 표
            // 하단 footnote가 아니라 사진 바로 아래에 표시한다(예: Cavity
            // Factor Table 사진 아래 Excel 붙여넣기 설명).
            if (row.imageNote.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  row.imageNote,
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                ),
              ),
          ],
          if (row.graphInput)
            Padding(
              padding: const EdgeInsets.only(top: 4, bottom: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: OutlinedButton.icon(
                      onPressed: () => _toggleGraphEditor(row),
                      icon: Icon(
                        _graphEditorOpenRows.contains(row)
                            ? Icons.close
                            : Icons.show_chart,
                        size: 18,
                      ),
                      label: Text(
                        _graphEditorOpenRows.contains(row)
                            ? '그래프 입력 닫기'
                            : (row.chartDataJson == null
                                  ? '사진 보고 그래프 값 입력하기'
                                  : '그래프 값 다시 입력/수정'),
                      ),
                    ),
                  ),
                  if (_graphEditorOpenRows.contains(row))
                    (row.graphTargetValue != null
                        ? _flatGraphEditorPanel(row)
                        : _graphEditorPanel(row)),
                ],
              ),
            ),
        ],
      ),
    );
  }

  // 한 행에 참고 사진이 여러 장(2장 이상)인 경우 LayoutBuilder로 가용 폭을
  // 확인해 한 줄에 2~4장씩 나란히 배치하는 Wrap 격자로 표시한다. 사진 장수가
  // 많은 항목(예: I-Mark 15장)도 세로 스크롤 없이 몇 줄로 압축되어 스크롤
  // 길이를 최대한 줄인다. 사진 사이 간격은 12px, 캡션은 각 사진 바로 위에
  // 작게 표시한다.
  Widget _referenceImageGrid(TableRowResult row) {
    const spacing = 10.0;
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        // 화면 폭에 따라 한 줄에 표시할 사진 장수를 조절(좁으면 2장, 넓으면
        // 최대 4장)해 각 사진이 너무 작아지지 않게 한다.
        int columns;
        if (width >= 760) {
          columns = 4;
        } else if (width >= 520) {
          columns = 3;
        } else {
          columns = 2;
        }
        final tileWidth = (width - spacing * (columns - 1)) / columns;
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            for (var i = 0; i < row.referenceImageUrls.length; i++)
              SizedBox(
                width: tileWidth,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (i < row.referenceImageLabels.length &&
                        row.referenceImageLabels[i].isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text(
                          '<${row.referenceImageLabels[i]}>',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: Colors.grey.shade700,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    referenceImageFull(
                      row.referenceImageUrls[i],
                      maxHeight: 150 * item.referenceImageScale,
                      maxWidth: tileWidth,
                      onReplace: (dataUrl) =>
                          _replaceRowReferenceImage(row, i, dataUrl),
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }

  // 참고 사진이 1장뿐인 행 N개(2개 이상)를 원본 Inspection Check Sheet처럼
  // 한 줄에 가로로 나란히 배치한다(요청: "사진 3개가 가로로 배치되면 안될까?
  // 원본처럼"). 좁은 화면(모바일 폭)에서는 한 장의 폭이 너무 작아지지 않도록
  // LayoutBuilder로 가용 폭을 확인해 한 장당 최소 폭 미만이 되면 세로 배치로
  // 되돌린다.
  Widget _rowReferenceImageGroup(List<TableRowResult> rows) {
    const minItemWidth = 220.0; // 이보다 좁아지면 가로 배치를 포기하고 세로로
    Widget singleImage(TableRowResult row) {
      final url = row.referenceImageUrls.first;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '[${row.label}] 참고 사진 (원본 문서, 눌러서 확대)',
            style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
          ),
          const SizedBox(height: 8),
          referenceImageFull(
            url,
            maxHeight: 220 * item.referenceImageScale,
            maxWidth: null,
            onReplace: (dataUrl) => _replaceRowReferenceImage(row, 0, dataUrl),
          ),
          if (row.imageNote.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                row.imageNote,
                style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
              ),
            ),
        ],
      );
    }

    const gap = 12.0;
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 0),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final n = rows.length;
          if (constraints.maxWidth < minItemWidth * n + gap * (n - 1)) {
            // 화면이 좁으면 가로 배치 대신 세로로 쌓아 표시.
            // [수정] 요청("사진 3개가 중앙에 위치했으면 좋겠네 전체적으로
            // 왼쪽으로 치우쳐져 있어서"): 원본 문서(Inspection Check
            // Sheet)는 사진들이 페이지 중앙에 배치되어 있다. 세로로 쌓일
            // 때도 각 사진(제목+사진 묶음)을 화면 가운데로 정렬한다.
            return Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                for (var k = 0; k < rows.length; k++) ...[
                  if (k != 0) const SizedBox(height: 14),
                  singleImage(rows[k]),
                ],
              ],
            );
          }
          // 요청("박스에서 사진만 들어가야돼"): Expanded는 자식(사진 박스)을
          // 실제 크기와 무관하게 Row 폭의 n분의 1까지 강제로 늘려서, 사진보다
          // 넓어진 빈 박스 안에 사진이 치우쳐 보이고 여백이 남는 문제가
          // 있었다. Flexible(fit: loose)로 바꿔 각 사진 박스가 자기 실제
          // 비율만큼만 차지하도록 한다.
          // [수정] 요청("사진 3개가 중앙에 위치했으면 좋겠네 전체적으로
          // 왼쪽으로 치우쳐져 있어서"): 이전에는 각 사진(제목+사진) 블록의
          // 좌측 기준선을 맞추기 위해 start로 두었으나, 원본 문서처럼 사진
          // 묶음 전체가 화면 가운데 오도록 center로 변경한다. 각 사진의
          // 제목은 자신의 사진과 같은 폭(Column 안)에서 왼쪽 정렬되어 사진
          // 바로 위에 붙으므로 그룹을 가운데로 옮겨도 제목과 사진의 상대
          // 위치는 그대로 유지된다.
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var k = 0; k < rows.length; k++) ...[
                if (k != 0) const SizedBox(width: gap),
                Flexible(fit: FlexFit.loose, child: singleImage(rows[k])),
              ],
            ],
          );
        },
      ),
    );
  }

  // 행별 NG 사유/상세/사진 패널 (한 화면에 NG 행이 여러 개일 수 있으므로 해당 NG 행
  // 바로 아래에 인라인으로 표시한다 — 선택 즉시 사유 입력이 가능하도록)
  // 엑셀 그래프처럼 X축(49개 포인트)/Reference/상한/하한은 항상 고정값을
  // 사용하고, 검사할 때마다 달라지는 PM1/PM2/PM3 값만 엑셀에서 3열을 그대로
  // 복사하여 붙여넣으면(탭 또는 줄바꿈 구분) 자동으로 파싱되어, 원본과 동일한
  // 스타일의 그래프 이미지를 앱이 직접 그려서 row.referenceImageUrls에 저장한다
  // (사진을 그대로 첨부하는 대신, 값으로부터 재생성된 이미지).
  // 요청(모든 수기 입력 팝업 제거): 버튼을 누르면 팝업 대신 버튼 바로
  // 아래에 입력 패널을 펼친다/접는다. 상태(_RtoEditState)는 패널이 접혀도
  // 입력값을 잃지 않도록 row별로 보존된다.
  void _toggleGraphEditor(TableRowResult row) {
    // 요청(4.4 Process Profile Check): graphTargetValue가 설정된 행은
    // RTO Profile(4.2)의 굴곡진 곡선/동적 제목 방식이 아니라 "목표값 기준
    // 평평한 상하한 + 데이터만" 단순 모드를 쓰므로 별도 분기 처리한다.
    if (row.graphTargetValue != null) {
      _toggleFlatGraphEditor(row);
      return;
    }
    setState(() {
      if (_graphEditorOpenRows.contains(row)) {
        _graphEditorOpenRows.remove(row);
        return;
      }
      _graphEditorOpenRows.add(row);
      if (!_rtoEditStates.containsKey(row)) {
        final unitLocationForNew = data.unitById(session.equipUnitId)?.location;
        ChartInputData newChart() =>
            emptyRtoProfileChart(session, unitLocation: unitLocationForNew);
        ChartInputData chart;
        if (row.chartDataJson != null) {
          try {
            chart = ChartInputData.fromJson(
              Map<dynamic, dynamic>.from(
                jsonDecode(row.chartDataJson!) as Map,
              ),
            );
            if (chart.xValues.length != RtoProfileData.pointCount) {
              chart = newChart();
            }
          } catch (_) {
            chart = newChart();
          }
        } else {
          chart = newChart();
        }
        final unitLocation = data.unitById(session.equipUnitId)?.location;
        _rtoEditStates[row] = _RtoEditState(
          chart: chart,
          titlePrefix: rtoProfileTitlePrefix(
            session,
            unitLocation: unitLocation,
          ),
          unitLocation: unitLocation,
        );
      }
    });
  }

  void _toggleFlatGraphEditor(TableRowResult row) {
    setState(() {
      if (_graphEditorOpenRows.contains(row)) {
        _graphEditorOpenRows.remove(row);
        return;
      }
      _graphEditorOpenRows.add(row);
      if (!_flatEditStates.containsKey(row)) {
        final targetValue = row.graphTargetValue!;
        ChartInputData newChart() => emptyFlatTargetChart(
          title: row.graphTitle.isNotEmpty ? row.graphTitle : row.label,
          targetValue: targetValue,
          defaultTolerance: row.graphDefaultTolerance,
        );
        ChartInputData chart;
        if (row.chartDataJson != null) {
          try {
            chart = ChartInputData.fromJson(
              Map<dynamic, dynamic>.from(
                jsonDecode(row.chartDataJson!) as Map,
              ),
            );
          } catch (_) {
            chart = newChart();
          }
        } else {
          chart = newChart();
        }
        _flatEditStates[row] = _FlatEditState(chart: chart);
      }
    });
  }

  void _applyFlatPmPaste(_FlatEditState st, String text) {
    final lines = text
        .split(RegExp(r'\r?\n'))
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();
    if (lines.isEmpty) {
      setState(() => st.errorMsg = '붙여넣은 데이터가 비어있습니다.');
      return;
    }
    final rows = lines
        .map((l) => l.split(RegExp(r'\t|,|\s{2,}')).map((e) => e.trim()).toList())
        .toList();
    final newPm1 = <String>[];
    final newPm2 = <String>[];
    final newPm3 = <String>[];
    for (final r in rows) {
      newPm1.add(r.isNotEmpty ? r[0] : '');
      newPm2.add(r.length > 1 ? r[1] : '');
      newPm3.add(r.length > 2 ? r[2] : '');
    }
    setState(() {
      st.pm1 = newPm1;
      st.pm2 = newPm2;
      st.pm3 = newPm3;
      st.errorMsg = null;
    });
  }

  Future<void> _generateFlatChart(TableRowResult row, _FlatEditState st) async {
    setState(() => st.saving = true);
    final chart = st.chart;
    final n = chart.xValues.length;
    List<double?> pad(List<String> src) {
      final out = List<double?>.filled(n, null);
      for (var i = 0; i < src.length && i < n; i++) {
        out[i] = double.tryParse(src[i]);
      }
      return out;
    }

    chart.series['PM1'] = pad(st.pm1);
    chart.series['PM2'] = pad(st.pm2);
    chart.series['PM3'] = pad(st.pm3);
    final targetValue = row.graphTargetValue!;
    final tol = double.tryParse(st.toleranceCtrl.text.trim());
    chart.toleranceMargin = tol;
    if (tol != null) {
      chart.tolUpper = List<double?>.filled(n, targetValue + tol);
      chart.tolLower = List<double?>.filled(n, targetValue - tol);
    } else {
      chart.tolUpper = null;
      chart.tolLower = null;
    }
    chart.title = st.titleCtrl.text.trim().isNotEmpty
        ? st.titleCtrl.text.trim()
        : row.label;
    row.graphTitle = chart.title;
    final dataUrl = await ChartImageGenerator.generateDataUrl(chart);
    row.referenceImageUrls = [dataUrl];
    row.chartDataJson = jsonEncode(chart.toJson());
    await _save();
    if (!mounted) return;
    setState(() {
      st.saving = false;
      _graphEditorOpenRows.remove(row);
    });
  }

  // 요청(4.4 Process Profile Check): 113Å(Flat RTO Tuning)은 상하한 1Å
  // 이내(±0.5Å)로 들어와야 하므로 graphDefaultTolerance가 기본으로 채워져
  // 있고, 나머지 4개(64Å/50Å/35Å/24.5Å)는 상하한 없이 시작해 검사자가
  // 데이터만 입력하면 그래프가 그려지되, 필요 시 상하한을 직접 입력하면
  // 표시되고 비우면 다시 숨겨진다.
  Widget _flatGraphEditorPanel(TableRowResult row) {
    final st = _flatEditStates[row];
    if (st == null) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.selectedBg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '그래프 제목',
            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          TextField(
            controller: st.titleCtrl,
            style: const TextStyle(fontSize: 12.5),
            decoration: const InputDecoration(
              isDense: true,
              border: OutlineInputBorder(),
            ),
            onChanged: (_) => setState(() {}),
          ),
          const Divider(height: 24),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(
                '목표값 ${row.graphTargetValue} ± ',
                style: const TextStyle(fontSize: 12.5),
              ),
              SizedBox(
                width: 90,
                child: TextField(
                  controller: st.toleranceCtrl,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                    signed: false,
                  ),
                  style: const TextStyle(fontSize: 12.5),
                  decoration: const InputDecoration(
                    isDense: true,
                    border: OutlineInputBorder(),
                    hintText: '비워두면 숨김',
                  ),
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(width: 6),
              const Text('Å', style: TextStyle(fontSize: 12, color: Colors.grey)),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '상하한을 입력하면 그래프에 점선으로 표시되고, 비워두면 상하한선 없이 '
            '데이터만 표시됩니다.',
            style: TextStyle(fontSize: 10.5, color: Colors.grey.shade500),
          ),
          const Divider(height: 24),
          Text(
            '엑셀에서 PM1/PM2/PM3 측정값(최대 ${RtoProfileData.pointCount}행)을 '
            '그대로 복사(Ctrl+C)한 뒤, 아래 칸에 붙여넣으세요(Ctrl+V).',
            style: const TextStyle(fontSize: 12, color: Colors.grey),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: st.pasteCtrl,
            maxLines: 6,
            style: const TextStyle(fontSize: 12, fontFamily: 'monospace'),
            decoration: const InputDecoration(
              isDense: true,
              border: OutlineInputBorder(),
              hintText: '여기에 엑셀 PM1\\tPM2\\tPM3 3열 데이터를 붙여넣으세요',
            ),
            onChanged: (v) => _applyFlatPmPaste(st, v),
          ),
          if (st.errorMsg != null) ...[
            const SizedBox(height: 6),
            Text(
              st.errorMsg!,
              style: const TextStyle(fontSize: 12, color: Colors.red),
            ),
          ],
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerRight,
            child: ElevatedButton(
              onPressed: st.saving || !st.pm1.any((e) => e.isNotEmpty)
                  ? null
                  : () => _generateFlatChart(row, st),
              child: st.saving
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text('그래프 생성'),
            ),
          ),
        ],
      ),
    );
  }

  void _applyPmPaste(_RtoEditState st, String text) {
    final lines = text
        .split(RegExp(r'\r?\n'))
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();
    if (lines.isEmpty) {
      setState(() => st.errorMsg = '붙여넣은 데이터가 비어있습니다.');
      return;
    }
    var rows = lines
        .map((l) => l.split(RegExp(r'\t|,|\s{2,}')).map((e) => e.trim()).toList())
        .toList();
    final n = RtoProfileData.pointCount;
    bool isNumericRow(List<String> r) =>
        r.isNotEmpty && r.every((v) => double.tryParse(v) != null);
    if (rows.length == n + 1 && !isNumericRow(rows.first)) {
      rows = rows.sublist(1);
    }
    if (rows.length == n + 1 && !isNumericRow(rows.last)) {
      rows = rows.sublist(0, rows.length - 1);
    }
    if (rows.length != n) {
      setState(() {
        st.errorMsg =
            '입력한 행 수(${rows.length})가 X축 포인트 수($n)와 다릅니다. '
            '엑셀에서 X축 -147~147 전체 구간(PM1/PM2/PM3 3열, 제목 행 제외)을 그대로 복사해서 붙여넣어주세요.';
      });
      return;
    }
    if (rows.any((r) => r.length < 3)) {
      setState(() {
        st.errorMsg = '각 행에 PM1/PM2/PM3 3개 값이 모두 필요합니다. 엑셀에서 3개 열을 함께 복사해주세요.';
      });
      return;
    }
    final newPm1 = <String>[];
    final newPm2 = <String>[];
    final newPm3 = <String>[];
    for (final r in rows) {
      newPm1.add(r[0]);
      newPm2.add(r[1]);
      newPm3.add(r[2]);
    }
    setState(() {
      st.pm1 = newPm1;
      st.pm2 = newPm2;
      st.pm3 = newPm3;
      st.errorMsg = null;
    });
  }

  void _applyRefPaste(_RtoEditState st, String text) {
    final lines = text
        .split(RegExp(r'\r?\n'))
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();
    if (lines.isEmpty) {
      setState(() => st.refErrorMsg = '붙여넣은 데이터가 비어있습니다.');
      return;
    }
    var rows = lines
        .map((l) => l.split(RegExp(r'\t|,|\s{2,}')).map((e) => e.trim()).toList())
        .toList();
    final n = RtoProfileData.pointCount;
    bool isNumericRow(List<String> r) =>
        r.isNotEmpty && r.every((v) => double.tryParse(v) != null);
    if (rows.length == n + 1 && !isNumericRow(rows.first)) {
      rows = rows.sublist(1);
    }
    if (rows.length == n + 1 && !isNumericRow(rows.last)) {
      rows = rows.sublist(0, rows.length - 1);
    }
    if (rows.length != n) {
      setState(() {
        st.refErrorMsg = '입력한 행 수(${rows.length})가 X축 포인트 수($n)와 다릅니다.';
      });
      return;
    }
    setState(() {
      st.refValues = rows.map((r) => r[0]).toList();
      st.refErrorMsg = null;
    });
  }

  Future<void> _generateRtoChart(TableRowResult row, _RtoEditState st) async {
    setState(() => st.saving = true);
    final chart = st.chart;
    chart.series['PM1'] = st.pm1.map(double.tryParse).toList();
    chart.series['PM2'] = st.pm2.map(double.tryParse).toList();
    chart.series['PM3'] = st.pm3.map(double.tryParse).toList();
    if (st.refValues.any((e) => e.isNotEmpty)) {
      chart.series['Reference'] = st.refValues.map(double.tryParse).toList();
    }
    final margin = double.tryParse(st.toleranceCtrl.text.trim());
    chart.toleranceMargin = margin;
    if (margin != null) {
      chart.tolUpper = chart.series['Reference']!
          .map((r) => r == null ? null : r + margin)
          .toList();
      chart.tolLower = chart.series['Reference']!
          .map((r) => r == null ? null : r - margin)
          .toList();
    }
    chart.titleSuffix1 = st.suffix1Ctrl.text.trim();
    chart.titleSuffix2 = st.suffix2Ctrl.text.trim();
    chart.title = buildRtoProfileTitle(
      session,
      chart.titleSuffix1,
      chart.titleSuffix2,
      unitLocation: st.unitLocation,
    );
    final dataUrl = await ChartImageGenerator.generateDataUrl(chart);
    row.referenceImageUrls = [dataUrl];
    row.chartDataJson = jsonEncode(chart.toJson());
    await _save();
    if (!mounted) return;
    setState(() {
      st.saving = false;
      _graphEditorOpenRows.remove(row);
    });
  }

  // 요청: 제목 맨 앞 3단어(고객사/공정명/호기명)는 검수자가 이 검수를
  // 시작할 때 선택한 값(session)으로부터 항상 자동으로 반영되어야 하므로
  // 하드코딩하지 않는다. "Pyro1~5번"/"Measured" 같은 나머지 부분만 기본값
  // (최초 1회)으로 채워두고, 검수자가 아래 패널에서 직접 수정할 수 있다.
  // 빈 틀 생성 로직은 rto_chart_title.dart의 emptyRtoProfileChart()를
  // 공유한다(화면 미리보기 빈 상태와 동일한 기본값, 중복 로직 없음).
  // 엑셀 그래프처럼 X축(49개 포인트)/Reference/상한/하한은 항상 고정값을
  // 사용하고, 검사할 때마다 달라지는 PM1/PM2/PM3 값만 엑셀에서 3열을 그대로
  // 복사하여 붙여넣으면(탭 또는 줄바꿈 구분) 자동으로 파싱되어, 원본과 동일한
  // 스타일의 그래프 이미지를 앱이 직접 그려서 row.referenceImageUrls에 저장한다
  // (사진을 그대로 첨부하는 대신, 값으로부터 재생성된 이미지).
  Widget _graphEditorPanel(TableRowResult row) {
    final st = _rtoEditStates[row];
    if (st == null) return const SizedBox.shrink();
    final chart = st.chart;
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.selectedBg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '그래프 제목',
            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.grey.shade100,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              st.titlePrefix,
              style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 2, bottom: 4),
            child: Text(
              '↑ 고객사·공정명·호기명은 이 검수에서 선택한 정보로 자동 반영됩니다 (수정 불가)',
              style: TextStyle(fontSize: 10.5, color: Colors.grey.shade500),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: st.suffix1Ctrl,
                  style: const TextStyle(fontSize: 12.5),
                  decoration: const InputDecoration(
                    isDense: true,
                    border: OutlineInputBorder(),
                    labelText: '예: Pyro1~5번',
                  ),
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: st.suffix2Ctrl,
                  style: const TextStyle(fontSize: 12.5),
                  decoration: const InputDecoration(
                    isDense: true,
                    border: OutlineInputBorder(),
                    labelText: '예: Measured',
                  ),
                  onChanged: (_) => setState(() {}),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '최종 제목: ${st.titlePrefix}${st.suffix1Ctrl.text} ${st.suffix2Ctrl.text}설정',
            style: TextStyle(
              fontSize: 11,
              fontStyle: FontStyle.italic,
              color: Colors.grey.shade600,
            ),
          ),
          const Divider(height: 24),
          const Text(
            '레퍼런스(기준) 데이터 & 허용오차',
            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            '기본적으로 원본 엑셀 Reference 고정값이 반영되어 있습니다. 다른 '
            '레퍼런스 데이터를 쓰려면 엑셀에서 1개 열(${RtoProfileData.pointCount}행)을 '
            '복사해 아래 칸에 붙여넣으세요.',
            style: const TextStyle(fontSize: 11.5, color: Colors.grey),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: st.refPasteCtrl,
            maxLines: 3,
            style: const TextStyle(fontSize: 12, fontFamily: 'monospace'),
            decoration: const InputDecoration(
              isDense: true,
              border: OutlineInputBorder(),
              hintText: '여기에 엑셀 Reference 1열 데이터를 붙여넣으세요 (선택)',
            ),
            onChanged: (v) => _applyRefPaste(st, v),
          ),
          if (st.refErrorMsg != null) ...[
            const SizedBox(height: 6),
            Text(
              st.refErrorMsg!,
              style: const TextStyle(fontSize: 12, color: Colors.red),
            ),
          ],
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const Text('상한/하한 = 레퍼런스 ±', style: TextStyle(fontSize: 12.5)),
              const SizedBox(width: 8),
              SizedBox(
                width: 90,
                child: TextField(
                  controller: st.toleranceCtrl,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                    signed: false,
                  ),
                  style: const TextStyle(fontSize: 12.5),
                  decoration: const InputDecoration(
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(width: 6),
              Text(
                chart.yLabel.contains('(')
                    ? chart.yLabel.substring(
                        chart.yLabel.indexOf('(') + 1,
                        chart.yLabel.indexOf(')'),
                      )
                    : '',
                style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '예: 3.0 입력 시 상한선 = 레퍼런스 + 3.0, 하한선 = 레퍼런스 − 3.0',
            style: TextStyle(fontSize: 10.5, color: Colors.grey.shade500),
          ),
          const Divider(height: 24),
          Text(
            'X축(${RtoProfileData.pointCount}개 포인트, -147~147mm)은 고정값으로 '
            '이미 반영되어 있습니다. 엑셀에서 PM1/PM2/PM3 3개 열'
            '(${RtoProfileData.pointCount}행)을 그대로 복사(Ctrl+C)한 뒤, 아래 칸에 붙여넣으세요(Ctrl+V).',
            style: const TextStyle(fontSize: 12, color: Colors.grey),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: st.pasteCtrl,
            maxLines: 6,
            style: const TextStyle(fontSize: 12, fontFamily: 'monospace'),
            decoration: const InputDecoration(
              isDense: true,
              border: OutlineInputBorder(),
              hintText: '여기에 엑셀 PM1\\tPM2\\tPM3 3열 데이터를 붙여넣으세요',
            ),
            onChanged: (v) => _applyPmPaste(st, v),
          ),
          if (st.errorMsg != null) ...[
            const SizedBox(height: 6),
            Text(
              st.errorMsg!,
              style: const TextStyle(fontSize: 12, color: Colors.red),
            ),
          ],
          const SizedBox(height: 12),
          if (st.pm1.any((e) => e.isNotEmpty)) ...[
            const Text(
              '인식된 값 미리보기 (앞 5개)',
              style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            ...List.generate(
              st.pm1.length < 5 ? st.pm1.length : 5,
              (i) => Text(
                '${RtoProfileData.xValues[i].toStringAsFixed(0)}mm : '
                'PM1=${st.pm1[i]}  PM2=${st.pm2[i]}  PM3=${st.pm3[i]}',
                style: const TextStyle(fontSize: 11, color: Colors.black87),
              ),
            ),
            if (st.pm1.length > 5)
              Text(
                '... 외 ${st.pm1.length - 5}개 행',
                style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
              ),
          ],
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerRight,
            child: ElevatedButton(
              onPressed: st.saving || !st.pm1.any((e) => e.isNotEmpty)
                  ? null
                  : () => _generateRtoChart(row, st),
              child: st.saving
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text('그래프 생성'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _rowNgPanel(TableRowResult row) {
    final reasons = _ngReasonOptions();
    // 버그 수정(제보: "NG 내용 적히는 게 이상하다"): Reflection Check처럼
    // 같은 label(PM1 등)로 여러 행(Pyro No.1~5)이 존재하는 표에서는 NG
    // 패널 제목이 전부 "PM1 - NG 사유"로 똑같이 표시돼 어느 Pyro 번호의
    // NG인지 구분할 수 없었다. 같은 label을 쓰는 행이 2개 이상이고
    // specText(Pyro No 등 행 구분값)가 있으면 specColumnHeader와 함께
    // "PM1 (Pyro. No 3) - NG 사유"처럼 덧붙여 행을 명확히 구분한다.
    // (대다수 항목처럼 label이 행마다 고유하면 기존과 동일하게 label만 표시)
    final sameLabelCount = item.tableRows
        .where((r) => r.label == row.label)
        .length;
    final titleLabel = sameLabelCount > 1 && row.specText.isNotEmpty
        ? '${row.label} (${item.specColumnHeader} ${row.specText})'
        : row.label;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.ng.withValues(alpha: 0.05),
        border: Border.all(color: AppColors.ng.withValues(alpha: 0.3)),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.warning_amber, color: AppColors.ng, size: 18),
              const SizedBox(width: 6),
              Text(
                '$titleLabel - NG 사유',
                style: const TextStyle(
                  color: AppColors.ng,
                  fontWeight: FontWeight.w800,
                  fontSize: 13,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: reasons.map((r) {
              final selected = row.ngCauses.contains(r);
              return GestureDetector(
                onTap: () {
                  setState(() {
                    if (selected) {
                      row.ngCauses = row.ngCauses.where((e) => e != r).toList();
                    } else {
                      row.ngCauses = [...row.ngCauses, r];
                    }
                  });
                  _save();
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: selected ? AppColors.ng : Colors.white,
                    border: Border.all(color: AppColors.ng),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Text(
                    r,
                    style: TextStyle(
                      fontSize: 12,
                      color: selected ? Colors.white : AppColors.ng,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _rowNgDetailCtrl(row),
            maxLines: 2,
            style: const TextStyle(fontSize: 13),
            decoration: const InputDecoration(
              isDense: true,
              hintText: '상세 내용 / 조치사항',
            ),
            onChanged: (v) => row.ngDetail = v,
            onEditingComplete: _save,
          ),
          const SizedBox(height: 8),
          _ngResolvedDatePicker(
            value: row.ngResolvedDate,
            onChanged: (d) {
              setState(() => row.ngResolvedDate = d);
              _save();
            },
          ),
          const SizedBox(height: 8),
          _ngPhotoListWrap(
            photos: row.ngPhotos,
            minTileSize: 72,
            maxTileSize: 140,
            onChanged: (updated) {
              row.ngPhotos = updated;
              _save();
            },
          ),
        ],
      ),
    );
  }

  final Map<TableRowResult, TextEditingController> _rowNgCtrls = {};
  TextEditingController _rowNgDetailCtrl(TableRowResult row) {
    return _rowNgCtrls.putIfAbsent(
      row,
      () => TextEditingController(text: row.ngDetail),
    );
  }

  // 요청(창을 새로 띄우지 말고 그 자리에서 입력): Maker/P·N/S·N 3필드를
  // 더 이상 팝업(AlertDialog)으로 열지 않고, 표 셀 안에 TextField 3개를
  // 바로 배치해 탭 한 번 없이 그 자리에서 입력할 수 있게 한다. 컨트롤러는
  // cell 객체를 키로 캐싱해 재입력 시마다 새로 만들지 않도록 한다
  // (didUpdateWidget/dispose에서 일괄 해제).
  final Map<TableCellResult, TextEditingController> _makerCtrls = {};
  final Map<TableCellResult, TextEditingController> _pnCtrls = {};
  final Map<TableCellResult, TextEditingController> _snCtrls = {};
  // 요청(APC Serial Number Check "Maker/Model 기본값은 MKS/T2BA-35723으로
  // 들어가되 수정 가능해야 함"): 행 전용 참고정보 Maker/Model 열은 기존에
  // 템플릿 고정값만 보여주는 읽기 전용 텍스트였다. TableRowResult.makerLabel
  // /modelLabel을 직접 편집 가능하게 하여, 값이 비어있으면 입력란에 기본값
  // (placeholder)을 보여주고 탭해서 수정할 수 있도록 한다. row 객체를 키로
  // 캐싱.
  final Map<TableRowResult, TextEditingController> _rowMakerCtrls = {};
  final Map<TableRowResult, TextEditingController> _rowModelCtrls = {};
  // 요청(2.18 Lamp Check Lot Number/개수 확인): 팝업 대신 표 안에서 바로
  // 입력하는 인라인 멀티라인 text 셀용 컨트롤러 캐시.
  final Map<TableCellResult, TextEditingController> _inlineTextCtrls = {};

  // 요청(가스 종류는 설비군/고객사 사양서에 따라 달라질 수 있어, 양식을 매번
  // 코드로 고쳐야 하는 상황을 막기 위함): item.gasRowEditable이 true인
  // 항목(Gas Flow Test, Regulator Leak Check 등 가스 종류가 행으로
  // 나열되는 항목)에 한해, 현장 검수자가 이 세션의 tableRows만(템플릿/다른
  // 세션에는 영향 없음) 직접 추가/삭제하고 가스명·Spec을 수정할 수 있는
  // 버튼 + 다이얼로그.
  // 요청(모든 수기 입력 팝업 제거): 가스 종류 수정도 팝업 대신 버튼 아래에
  // 바로 펼쳐지는 인라인 패널로 표시한다.
  Widget _gasRowEditBar() {
    if (!item.gasRowEditable) return const SizedBox.shrink();
    void refresh() {
      setState(() {});
      _save();
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton.icon(
              onPressed: () => setState(() => _gasEditorOpen = !_gasEditorOpen),
              icon: Icon(
                _gasEditorOpen ? Icons.close : Icons.science_outlined,
                size: 18,
              ),
              label: Text(_gasEditorOpen ? '가스 종류 수정 닫기' : '가스 종류 수정 (추가 / 삭제)'),
            ),
          ),
          if (_gasEditorOpen)
            Container(
              margin: const EdgeInsets.only(top: 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.selectedBg,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.cardBorder),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    '양식에 정의된 가스 종류는 기본으로 표시되며, 설비 사양에 맞게 '
                    '이름·Spec을 수정하거나 행을 추가/삭제할 수 있습니다.',
                    style: TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                  const SizedBox(height: 12),
                  for (var i = 0; i < item.tableRows.length; i++)
                    _gasRowEditorTile(i, refresh),
                  const SizedBox(height: 4),
                  TextButton.icon(
                    onPressed: () {
                      final template = item.tableRows.isNotEmpty
                          ? item.tableRows.last
                          : null;
                      item.tableRows.add(_duplicateGasRow(template, '새 가스'));
                      refresh();
                    },
                    icon: const Icon(Icons.add),
                    label: const Text('가스 행 추가 (마지막 행과 동일 Spec)'),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  // 기존 행(template)의 Spec 구성(specText/specMin/specMax/unit/
  // cellSpecMin/cellSpecMax)을 그대로 복사하고 가스명(label)과 입력값
  // (cells)만 새로 만든다. template이 없으면(모든 행 삭제 후) 빈 number
  // 행을 만든다.
  TableRowResult _duplicateGasRow(TableRowResult? template, String label) {
    final colCount = item.tableColumns.isEmpty ? 1 : item.tableColumns.length;
    if (template == null) {
      return TableRowResult(
        label: label,
        cellKindStr: 'number',
        unit: 'slm',
        cells: List.generate(colCount, (_) => TableCellResult()),
      );
    }
    return TableRowResult(
      label: label,
      specText: template.specText,
      cellKindStr: template.cellKindStr,
      specMin: template.specMin,
      specMax: template.specMax,
      unit: template.unit,
      merged: template.merged,
      cellSpecMin: template.cellSpecMin == null
          ? null
          : List<double?>.from(template.cellSpecMin!),
      cellSpecMax: template.cellSpecMax == null
          ? null
          : List<double?>.from(template.cellSpecMax!),
      cells: List.generate(
        template.merged ? 1 : colCount,
        (_) => TableCellResult(),
      ),
    );
  }

  // 행 1개(가스명/Spec)를 수정하는 카드.
  // - cellSpecMin/cellSpecMax가 컬럼별로 설정된 행(Gas Flow Test, PM1~3 x
  //   0/50/100% 9개 컬럼)은 "기준 유량(Set값)" 숫자 하나만 입력받아 0%는
  //   ±0.5slm 고정, 50%/100%는 Set값 대비 ±1%로 자동 재계산한다(원본
  //   _gasFlowRow와 동일한 공식).
  // - 그 외(Regulator Leak Check처럼 행 전체에 단일 상/하한이 적용되는
  //   행)는 Spec 문구·상한값·단위를 직접 수정한다.
  Widget _gasRowEditorTile(int index, VoidCallback refresh) {
    final row = item.tableRows[index];
    final isPerColumnSpec =
        row.cellSpecMin != null && row.cellSpecMin!.isNotEmpty;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: TextEditingController(text: row.label),
                    decoration: const InputDecoration(
                      labelText: '가스명 (Check Point)',
                      isDense: true,
                    ),
                    onChanged: (v) {
                      row.label = v;
                      refresh();
                    },
                  ),
                ),
                IconButton(
                  icon: const Icon(
                    Icons.remove_circle_outline,
                    color: Colors.red,
                  ),
                  tooltip: '이 가스 행 삭제',
                  onPressed: () {
                    item.tableRows.removeAt(index);
                    refresh();
                  },
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (isPerColumnSpec)
              _gasFlowSetValueField(row, refresh)
            else
              Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: TextField(
                      controller: TextEditingController(text: row.specText),
                      decoration: const InputDecoration(
                        labelText: 'Spec 표시 문구',
                        isDense: true,
                      ),
                      onChanged: (v) {
                        row.specText = v;
                        refresh();
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: TextEditingController(
                        text: row.specMax?.toString() ?? '',
                      ),
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: const InputDecoration(
                        labelText: '상한값',
                        isDense: true,
                      ),
                      onChanged: (v) {
                        row.specMax = double.tryParse(v);
                        refresh();
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 64,
                    child: TextField(
                      controller: TextEditingController(text: row.unit),
                      decoration: const InputDecoration(
                        labelText: '단위',
                        isDense: true,
                      ),
                      onChanged: (v) {
                        row.unit = v;
                        refresh();
                      },
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  // Gas Flow Test형 행(9개 컬럼: PM1/PM2/PM3 x 0%/50%/100%)의 "기준 유량
  // (Set값)" 입력 필드. fullMax(index 2, PM1 100%)로부터 역산해 현재
  // Set값을 보여주고, 수정 시 _gasFlowRow와 동일한 공식으로 cellSpecMin/
  // cellSpecMax 9개 값을 전부 재계산한다.
  Widget _gasFlowSetValueField(TableRowResult row, VoidCallback refresh) {
    final maxList = row.cellSpecMax;
    final currentSet = (maxList != null && maxList.length > 2)
        ? (maxList[2] ?? 0) / 1.01
        : 0.0;
    final display = currentSet == 0
        ? ''
        : (currentSet == currentSet.roundToDouble()
              ? currentSet.toInt().toString()
              : currentSet.toString());
    return TextField(
      controller: TextEditingController(text: display),
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: const InputDecoration(
        labelText:
            '기준 유량 Set값 (slm) · 0%는 0±0.5 고정, 50%/100%는 Set값 대비 ±1% 자동 계산',
        isDense: true,
      ),
      onChanged: (v) {
        final setValue = double.tryParse(v);
        if (setValue == null) return;
        const zeroMin = -0.5, zeroMax = 0.5;
        final halfMin = setValue * 0.5 * 0.99, halfMax = setValue * 0.5 * 1.01;
        final fullMin = setValue * 0.99, fullMax = setValue * 1.01;
        row.cellSpecMin = [
          zeroMin, halfMin, fullMin, // PM1
          zeroMin, halfMin, fullMin, // PM2
          zeroMin, halfMin, fullMin, // PM3
        ];
        row.cellSpecMax = [
          zeroMax,
          halfMax,
          fullMax,
          zeroMax,
          halfMax,
          fullMax,
          zeroMax,
          halfMax,
          fullMax,
        ];
        refresh();
      },
    );
  }

  // 요청(WIRE CONNECTION CHECK / ELEC SETTING·JUMPER CONNECTOR CHECK 전체
  // 반영): 행 수가 매우 많은(427건/30건) 이 두 항목에 한해 ① OK/NG 타입
  // 행 전체를 한 번에 OK로 적용하는 버튼과 ② 자유 텍스트(설정값) 행에
  // 엑셀 등에서 복사한 값을 붙여넣어 행 순서대로 일괄 입력하는 버튼을
  // 상단에 표시한다. 다른 모든 항목은 영향 없음(기존 UI 그대로 유지).
  static const Set<String> _bulkApplyTemplateIds = {
    'rtp_5_wire_connection_check_1',
    'rtp_5_wire_connection_check_2',
    'rtp_6_elec_setting_jumper',
    'lr_5_wire_connection_check_1',
    'lr_5_wire_connection_check_2',
    'lr_6_elec_setting_jumper',
    'mp_5_wire_connection_check_1',
    'mp_5_wire_connection_check_2',
    'mp_skh_5_wire_connection_check_1',
    'mp_skh_5_wire_connection_check_2',
    'mpn_5_wire_connection_check_1',
    'mpn_5_wire_connection_check_2',
    'lpo_5_wire_connection_check_1',
    'lpo_5_wire_connection_check_2',
    'lpo_skh_5_wire_connection_check_1',
    'lpo_skh_5_wire_connection_check_2',
    'lprr_5_wire_connection_check_1',
    'lprr_5_wire_connection_check_2',
    'lprr_6_elec_setting_jumper',
    'rpna_kr_5_wire_connection_check_1',
    'rpna_kr_5_wire_connection_check_2',
    'rpna_kr_6_elec_setting_jumper',
  };

  bool get _supportsBulkApply =>
      _bulkApplyTemplateIds.contains(item.templateId);

  Widget _bulkApplyBar() {
    if (!_supportsBulkApply) return const SizedBox.shrink();
    final okNgRows = item.tableRows
        .where((r) => !r.displayOnly && r.cellKindStr == 'okNg')
        .toList();
    final textRows = item.tableRows
        .where((r) => !r.displayOnly && r.cellKindStr == 'text')
        .toList();
    if (okNgRows.isEmpty && textRows.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (okNgRows.isNotEmpty)
                OutlinedButton.icon(
                  onPressed: () => _confirmBulkOk(okNgRows),
                  icon: const Icon(Icons.done_all, size: 18),
                  label: Text('전체 OK 일괄 적용 (${okNgRows.length}건)'),
                ),
              if (textRows.isNotEmpty)
                OutlinedButton.icon(
                  onPressed: () => setState(() {
                    _bulkPasteOpen = !_bulkPasteOpen;
                    if (_bulkPasteOpen) {
                      _bulkPasteCtrl ??= TextEditingController();
                      _bulkPasteCtrl!.text = textRows
                          .map((r) => r.cells.isNotEmpty
                              ? r.cells.first.textValue
                              : '')
                          .join('\n');
                    }
                  }),
                  icon: Icon(
                    _bulkPasteOpen ? Icons.close : Icons.content_paste,
                    size: 18,
                  ),
                  label: Text(
                    _bulkPasteOpen
                        ? '붙여넣기 닫기'
                        : '붙여넣기로 일괄 입력 (${textRows.length}건)',
                  ),
                ),
            ],
          ),
          if (_bulkPasteOpen && textRows.isNotEmpty)
            Container(
              margin: const EdgeInsets.only(top: 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.selectedBg,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.cardBorder),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '엑셀 등에서 값을 복사해 한 줄에 하나씩 붙여넣으세요. '
                    '총 ${textRows.length}행이 순서대로(위에서 아래) 매칭됩니다.',
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _bulkPasteCtrl,
                    maxLines: 8,
                    minLines: 4,
                    decoration: const InputDecoration(
                      border: OutlineInputBorder(),
                      hintText: '1행 값\n2행 값\n3행 값 ...',
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerRight,
                    child: ElevatedButton(
                      onPressed: () => _applyBulkPaste(textRows),
                      child: const Text('적용'),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _confirmBulkOk(List<TableRowResult> rows) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('전체 OK 일괄 적용'),
        content: Text(
          'OK/NG 판정 대상 ${rows.length}건을 모두 OK로 일괄 적용합니다.\n'
          '기존에 입력된 판정 값은 덮어씌워집니다. 계속하시겠습니까?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('취소'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('적용'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    setState(() {
      for (final row in rows) {
        for (final cell in row.cells) {
          cell.judge = JudgeResult.ok;
        }
      }
    });
    _save();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('${rows.length}건을 모두 OK로 일괄 적용했습니다'),
        duration: const Duration(seconds: 1),
      ),
    );
  }

  // 요청(모든 수기 입력 팝업 제거): 붙여넣기 일괄 입력도 팝업 대신 버튼
  // 아래 펼쳐진 인라인 텍스트 영역(_bulkApplyBar)의 내용을 그대로 적용한다.
  void _applyBulkPaste(List<TableRowResult> rows) {
    final text = _bulkPasteCtrl?.text ?? '';
    final lines = text.split('\n');
    var applied = 0;
    setState(() {
      for (var i = 0; i < rows.length && i < lines.length; i++) {
        if (rows[i].cells.isEmpty) continue;
        final cell = rows[i].cells.first;
        final value = lines[i].trim();
        cell.textValue = value;
        _inlineTextCtrls[cell]?.text = value;
        _textCtrls[cell]?.text = value;
        applied++;
      }
      _bulkPasteOpen = false;
    });
    _save();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$applied건을 일괄 입력했습니다'),
        duration: const Duration(seconds: 1),
      ),
    );
  }

  // 요청(2.18 Lamp Check Watt/Generation/수량): 같은 행의 첫 번째 컬럼 값을
  // 나머지 모든 컬럼(PM2, PM3 등)에 동일하게 복사한다.
  void _bulkFillTextRow(TableRowResult row, String value) {
    for (var i = 1; i < row.cells.length; i++) {
      row.cells[i].textValue = value;
    }
    setState(() {});
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('나머지 열에 동일하게 일괄 적용했습니다'),
        duration: Duration(seconds: 1),
      ),
    );
    _save();
  }

  TextEditingController _ctrlFor(
    Map<TableCellResult, TextEditingController> map,
    TableCellResult cell,
    String initialText,
  ) => map.putIfAbsent(cell, () => TextEditingController(text: initialText));

  // 같은 groupKey를 가진 다른 PM 행에 Maker/P·N 값을 일괄 적용한다
  // (S·N은 고유값이라 일괄적용 대상에서 제외, 기존 모달의 체크박스 기능을
  // 그대로 유지하되 인라인 "복사" 아이콘 버튼으로 대체).
  void _applyToGroup(TableRowResult row, {String? maker, String? pn}) {
    final groupKey = row.groupKey;
    if (groupKey == null) return;
    for (final other in item.tableRows) {
      if (other == row || other.groupKey != groupKey) continue;
      final otherCell = other.cells.first;
      if (maker != null) {
        otherCell.makerValue = maker;
        _ctrlFor(_makerCtrls, otherCell, maker).text = maker;
      }
      if (pn != null) {
        otherCell.pnValue = pn;
        _ctrlFor(_pnCtrls, otherCell, pn).text = pn;
      }
    }
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('같은 그룹의 다른 PM에 일괄 적용했습니다'),
        duration: Duration(seconds: 1),
      ),
    );
    _save();
  }

  // 같은 PM(pmIndex) 안에서 맨 위 첫 번째 MFC 행에 Maker를 입력하면, 같은 PM
  // 안의 나머지 모든 MFC 행에도 자동으로 동일한 Maker 값을 채운다. 개별 PM
  // 안에서는 MFC 제조사가 보통 모두 동일하기 때문. 기존 "복사 아이콘"(다른
  // PM에 일괄 적용하는 _applyToGroup)과는 별개 기능으로, 축이 다르다
  // (기존: PM 간 가로 복사, 신규: 같은 PM 안 세로 자동 전파).
  void _autoFillMakerWithinPm(TableRowResult row, String maker) {
    final pmIndex = row.pmIndex;
    if (pmIndex == null) return;
    for (final other in item.tableRows) {
      if (other == row || other.pmIndex != pmIndex || !other.makerPnSn) {
        continue;
      }
      final otherCell = other.cells.first;
      otherCell.makerValue = maker;
      _ctrlFor(_makerCtrls, otherCell, maker).text = maker;
    }
  }

  // Maker/P·N/S·N 3필드 입력 셀 (MFC S/N Check 등). 원본 문서와 동일하게
  // Maker/P·N/S·N을 3개의 개별 열로 그 자리에서 바로 입력한다. groupKey가
  // 있는 행은 Maker/P·N 입력란에 작은 복사 아이콘이 붙어 탭 한 번으로
  // 같은 그룹의 다른 PM에도 동일 값을 적용할 수 있다.
  // 요청(APC Serial Number Check "Maker, Model은 기본적으로는 MKS,
  // T2BA-35723로 들어가게 해주고 수정할 수 있게 해줘"): 참고정보 Maker/Model
  // 열을 읽기 전용 텍스트에서 직접 수정 가능한 입력란으로 바꾼다. 값이
  // 비어있으면(기본값 미입력 상태) 템플릿의 makerLabel/modelLabel(기본값)을
  // 입력란에 채워 보여주되, 사용자가 지우거나 다른 값으로 바꾸면 그 값이
  // row.makerLabel/modelLabel에 그대로 저장되어(문서 출력에도 동일하게
  // 반영됨) 다음에 다시 열어도 유지된다.
  Widget _rowMakerModelField(TableRowResult row, {required bool isMaker}) {
    final ctrls = isMaker ? _rowMakerCtrls : _rowModelCtrls;
    final current = isMaker ? row.makerLabel : row.modelLabel;
    final ctrl = ctrls.putIfAbsent(
      row,
      () => TextEditingController(text: current ?? ''),
    );
    return SizedBox(
      height: 32,
      child: TextField(
        controller: ctrl,
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 12.5),
        decoration: const InputDecoration(
          isDense: true,
          contentPadding: EdgeInsets.symmetric(horizontal: 4, vertical: 6),
          border: OutlineInputBorder(),
        ),
        onChanged: (v) {
          final value = v.trim().isEmpty ? null : v;
          if (isMaker) {
            row.makerLabel = value;
          } else {
            row.modelLabel = value;
          }
          _save();
        },
      ),
    );
  }

  Widget _makerPnSnCell(TableRowResult row, int colCount) {
    final cell = row.cells.first;
    final colWidth = colCount > 0
        ? _dataColWidth * colCount / 3
        : _dataColWidth;
    final canBulk = row.groupKey != null;
    // 같은 pmIndex를 가진 makerPnSn 행들 중 item.tableRows 상 가장 먼저
    // 나오는 행인지 판별한다(= 해당 PM 안에서 "맨 위" 행).
    final isFirstInPm =
        row.pmIndex != null &&
        item.tableRows.firstWhere(
              (r) => r.pmIndex == row.pmIndex && r.makerPnSn,
              orElse: () => row,
            ) ==
            row;
    final makerCtrl = _ctrlFor(_makerCtrls, cell, cell.makerValue);
    final pnCtrl = _ctrlFor(_pnCtrls, cell, cell.pnValue);
    final snCtrl = _ctrlFor(_snCtrls, cell, cell.snValue);

    Widget field({
      required TextEditingController ctrl,
      required String hint,
      required ValueChanged<String> onChanged,
      VoidCallback? onApply,
    }) {
      // 요청(모든 수기 입력 팝업 제거): 펜 아이콘을 탭하면 다이얼로그 대신
      // 이 입력칸 바로 아래에 손글씨 패드를 펼쳐서(인라인) 보여준다. 긴
      // P/N·S/N은 한 번에 쓰기 어려우므로, 이미 입력된 값이 있으면
      // 이어붙이고 없으면 그대로 채운다(기존 팝업 동작과 동일).
      final penKey = 'makerpnsn_${identityHashCode(cell)}_$hint';
      final penOpen = _penOpenKeys.contains(penKey);

      final icons = <Widget>[
        if (onApply != null)
          Tooltip(
            message: '같은 그룹의 다른 PM에 일괄 적용',
            child: InkWell(
              onTap: onApply,
              child: const Icon(Icons.copy_all, size: 14),
            ),
          ),
        if (DigitalInkService.isSupported)
          Tooltip(
            message: penOpen ? '펜 입력 닫기' : '펜으로 수기 입력',
            child: InkWell(
              onTap: () => setState(() {
                if (penOpen) {
                  _penOpenKeys.remove(penKey);
                } else {
                  _penOpenKeys.add(penKey);
                }
              }),
              child: Icon(
                penOpen ? Icons.keyboard : Icons.edit,
                size: 14,
                color: penOpen ? AppColors.primary : null,
              ),
            ),
          ),
      ];

      return SizedBox(
        width: colWidth,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 36,
              child: TextField(
                controller: ctrl,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
                decoration: InputDecoration(
                  isDense: true,
                  hintText: hint,
                  hintStyle: TextStyle(
                    fontSize: 11,
                    color: Colors.grey.shade400,
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 6,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(6),
                    borderSide: BorderSide(color: AppColors.cardBorder),
                  ),
                  isCollapsed: false,
                  suffixIcon: icons.isEmpty
                      ? null
                      : Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (var i = 0; i < icons.length; i++) ...[
                              if (i > 0) const SizedBox(width: 2),
                              icons[i],
                            ],
                          ],
                        ),
                  suffixIconConstraints: BoxConstraints(
                    minWidth: icons.length > 1 ? 40 : 22,
                    minHeight: 22,
                  ),
                ),
                onChanged: onChanged,
              ),
            ),
            if (penOpen)
              Container(
                margin: const EdgeInsets.only(top: 4),
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.selectedBg,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppColors.cardBorder),
                ),
                child: HandwritingPad(
                  isTextMode: true,
                  onTextRecognized: (text) {
                    ctrl.text = ctrl.text.isEmpty ? text : '${ctrl.text} $text';
                    onChanged(ctrl.text);
                    setState(() {});
                  },
                ),
              ),
          ],
        ),
      );
    }

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        field(
          ctrl: makerCtrl,
          hint: 'Maker',
          onChanged: (v) {
            cell.makerValue = v;
            if (isFirstInPm) _autoFillMakerWithinPm(row, v);
            _save();
          },
          onApply: canBulk
              ? () => _applyToGroup(row, maker: makerCtrl.text)
              : null,
        ),
        field(
          ctrl: pnCtrl,
          hint: 'P/N',
          onChanged: (v) {
            cell.pnValue = v;
            _save();
          },
          onApply: canBulk ? () => _applyToGroup(row, pn: pnCtrl.text) : null,
        ),
        field(
          ctrl: snCtrl,
          hint: 'S/N',
          onChanged: (v) {
            cell.snValue = v;
            _save();
          },
        ),
      ],
    );
  }

  Widget _dataCellWidget(TableRowResult row, int ci, {bool fullWidth = false}) {
    final cell = row.cells[ci];
    // 요청(-2Q1 UPS MCCB: PM1만 결과 존재): 특정 PM 열이 원본 문서상 아예
    // 측정 대상이 아닌 행은 OK/NG 버튼 대신 항상 회색 "N/A" 고정 표시로
    // 렌더링하고 탭을 막는다(완료/NG 판정에서도 제외됨, TableRowResult.
    // isComplete/hasNg 참고).
    if (row.disabledCellIndexes.contains(ci)) {
      return Container(
        width: fullWidth ? double.infinity : 68,
        height: 40,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Colors.grey.shade200,
          borderRadius: BorderRadius.circular(9),
        ),
        child: Text(
          'N/A',
          style: TextStyle(
            color: Colors.grey.shade500,
            fontWeight: FontWeight.w800,
            fontSize: 13,
            letterSpacing: 0.2,
          ),
        ),
      );
    }
    // 요청(2.18/2.20 Reflection Check "0.225" 열): 원본 문서상 판정 기준이
    // 없는 열은 입력 없이 항상 초록색 "OK"로 고정 표시하고 탭을 막는다
    // (완료/NG 판정에서도 항상 정상 처리됨, TableRowResult.isComplete/
    // hasNg 참고).
    if (row.fixedOkCellIndexes.contains(ci)) {
      return Container(
        width: fullWidth ? double.infinity : 68,
        height: 40,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: AppColors.ok.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(9),
          border: Border.all(color: AppColors.ok, width: 1.3),
        ),
        child: Text(
          'OK',
          style: TextStyle(
            color: AppColors.ok,
            fontWeight: FontWeight.w800,
            fontSize: 13,
            letterSpacing: 0.2,
          ),
        ),
      );
    }
    switch (row.cellKindStr) {
      case 'number':
        return _numberCell(row, ci, cell);
      case 'text':
        // 요청(2.18 Lamp Check Lot Number/개수 확인): 팝업 대신 표 셀 안에서
        // 바로 여러 줄 입력 가능한 인라인 편집 셀로 대체.
        if (row.inlineTextEdit) return _inlineTextCell(row, ci, cell);
        // 요청(2.18 Lamp Check Watt/Generation/수량): PM1~3이 대부분 같은
        // 값이므로 첫 번째 컬럼에 "일괄 적용" 버튼을 붙여 나머지 컬럼에
        // 동일 값을 복사할 수 있게 한다.
        if (row.bulkFillRow && ci == 0 && row.cells.length > 1) {
          return Stack(
            clipBehavior: Clip.none,
            children: [
              _textCell(row, ci, cell),
              Positioned(
                right: -6,
                top: -6,
                child: Tooltip(
                  message: '나머지 열에 동일하게 일괄 적용',
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => _bulkFillTextRow(row, cell.textValue),
                    child: Container(
                      padding: const EdgeInsets.all(3),
                      decoration: const BoxDecoration(
                        color: AppColors.primary,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.copy_all,
                        size: 12,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        }
        return _textCell(row, ci, cell);
      case 'choice':
        return _choiceCell(row, ci, cell);
      case 'okNg':
      default:
        return _okNgCell(row, ci, cell, fullWidth: fullWidth);
    }
  }

  // 요청(모든 수기 입력 팝업 제거): 정해진 옵션(예: I/Fork, K/W,
  // Original/Point Contact) 중 하나를 선택하는 셀. 바텀시트 팝업 대신
  // 옵션 버튼들을 셀 자리에 바로 Wrap으로 펼쳐서 보여주고, 탭 한 번으로
  // 바로 선택되도록 한다(선택 즉시 다른 패널이 열리지 않음).
  Widget _choiceCell(TableRowResult row, int ci, TableCellResult cell) {
    final options = row.choiceOptions;
    if (options.isEmpty) {
      return const SizedBox(width: 84, height: 40);
    }
    return Wrap(
      spacing: 4,
      runSpacing: 4,
      alignment: WrapAlignment.center,
      children: options.map((opt) {
        final selected = cell.textValue == opt;
        return InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: () {
            setState(() => cell.textValue = opt);
            _save();
          },
          child: Container(
            height: 36,
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: selected ? AppColors.primary : AppColors.pending,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: selected ? AppColors.primary : AppColors.cardBorder,
              ),
            ),
            child: Text(
              opt,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: selected ? Colors.white : AppColors.pendingText,
                fontWeight: FontWeight.w700,
                fontSize: 11.5,
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _okNgCell(
    TableRowResult row,
    int ci,
    TableCellResult cell, {
    bool fullWidth = false,
  }) {
    final color = switch (cell.judge) {
      JudgeResult.ok => AppColors.ok,
      JudgeResult.ng => AppColors.ng,
      JudgeResult.na => AppColors.na,
      JudgeResult.none => AppColors.pending,
    };
    final label = switch (cell.judge) {
      JudgeResult.ok => 'OK',
      JudgeResult.ng => 'NG',
      JudgeResult.na => 'N/A',
      JudgeResult.none => '-',
    };
    return GestureDetector(
      onTap: () {
        setState(() {
          // OK -> NG -> N/A -> 미선택 순환 토글 (한 번의 탭으로 빠르게 순환)
          final next = switch (cell.judge) {
            JudgeResult.none => JudgeResult.ok,
            JudgeResult.ok => JudgeResult.ng,
            JudgeResult.ng => JudgeResult.na,
            JudgeResult.na => JudgeResult.none,
          };
          cell.judge = next;
          // 병합된 행이면 나머지 컬럼의 셀도 동일하게 동기화
          if (row.merged) {
            for (final c in row.cells) {
              c.judge = next;
            }
          }
        });
        _save();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        // EFEM/TM 등 PM1/PM2/PM3 구분 없는 공통 항목(merged)은 fullWidth로
        // 전달되어 데이터 열 전체 폭을 채우는 가로로 긴 버튼이 되고, 그 외
        // 일반 셀은 기존과 동일한 68x40 고정 크기를 유지한다.
        width: fullWidth ? double.infinity : 68,
        height: 40,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(9),
          boxShadow: cell.judge == JudgeResult.none
              ? null
              : [
                  BoxShadow(
                    color: color.withValues(alpha: 0.3),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ],
        ),
        child: Text(
          label,
          style: TextStyle(
            color: cell.judge == JudgeResult.none
                ? AppColors.pendingText
                : Colors.white,
            fontWeight: FontWeight.w800,
            fontSize: 13,
            letterSpacing: 0.2,
          ),
        ),
      ),
    );
  }

  // 요청(모든 수기 입력 팝업 제거): 숫자 입력도 팝업(AlertDialog) 대신 표
  // 셀 안에 바로 TextField로 입력한다. 값이 Spec을 벗어나면(outOfSpec)
  // 배경을 빨강/초록으로 즉시 보여주던 기존 피드백은 테두리 색으로 대체.
  Widget _numberCell(TableRowResult row, int ci, TableCellResult cell) {
    final min = row.specMinFor(ci);
    final max = row.specMaxFor(ci);
    // 요청(2.17 Reflection Check): SPEC In/Out 자동 판정(빨강/초록) 없이
    // 입력값을 있는 그대로만 보여주는 행은 noOutOfSpecColoring이 true.
    final outOfSpec =
        !row.noOutOfSpecColoring &&
        cell.numberValue != null &&
        ((min != null && cell.numberValue! < min) ||
            (max != null && cell.numberValue! > max));
    final ctrl = _numberCtrls.putIfAbsent(
      cell,
      () => TextEditingController(
        text: cell.numberRawText.isNotEmpty
            ? cell.numberRawText
            : (cell.numberValue?.toString() ?? ''),
      ),
    );
    final borderColor = cell.numberValue == null
        ? AppColors.cardBorder
        : (row.noOutOfSpecColoring
              ? AppColors.cardBorder
              : (outOfSpec ? AppColors.ng : AppColors.ok));
    void apply(String v) {
      final trimmed = v.trim();
      cell.numberValue = double.tryParse(trimmed);
      cell.numberRawText = trimmed;
      setState(() {});
      _save();
    }

    // 요청(단위가 긴 항목, 예: mTorr/min에서 "4.5mTorr/min" 같은 값이
    // 캡슐 안에서 서로 겹쳐 보임): 기존 고정폭(86)은 "sec"처럼 짧은 단위
    // 기준이었다. 단위 문자열 길이에 비례해 셀 폭을 넉넉히 넓혀 숫자와
    // 단위가 겹치지 않고 또렷하게 보이도록 한다. 단위가 없거나 짧은
    // 항목(기존 대다수)은 그대로 86을 유지해 시각적 변화가 없다.
    final cellWidth = row.unit.length > 3
        ? 86.0 + (row.unit.length - 3) * 6.5
        : 86.0;

    return SizedBox(
      width: cellWidth,
      height: 40,
      child: TextField(
        controller: ctrl,
        textAlign: TextAlign.center,
        keyboardType: const TextInputType.numberWithOptions(
          decimal: true,
          signed: true,
        ),
        style: TextStyle(
          color: cell.numberValue == null
              ? AppColors.pendingText
              : (row.noOutOfSpecColoring ? AppColors.primary : Colors.white),
          fontWeight: FontWeight.w700,
          fontSize: 12,
        ),
        decoration: InputDecoration(
          isDense: true,
          filled: true,
          fillColor: cell.numberValue == null
              ? AppColors.pending
              : (row.noOutOfSpecColoring
                    ? AppColors.selectedBg
                    : (outOfSpec ? AppColors.ng : AppColors.ok)),
          hintText: '입력',
          suffixText: row.unit,
          suffixStyle: TextStyle(
            fontSize: 10,
            color: cell.numberValue == null || row.noOutOfSpecColoring
                ? null
                : Colors.white,
          ),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 6,
            vertical: 6,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide(color: borderColor),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide(color: borderColor),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide(color: borderColor, width: 2),
          ),
        ),
        onChanged: apply,
      ),
    );
  }

  // 요청(모든 수기 입력 팝업 제거): 자유 텍스트 셀도 팝업(AlertDialog)
  // 대신 표 셀 안에 바로 TextField로 입력한다.
  Widget _textCell(TableRowResult row, int ci, TableCellResult cell) {
    final ctrl = _textCtrls.putIfAbsent(
      cell,
      () => TextEditingController(text: cell.textValue),
    );
    // 버그 수정("Serial, Host/Firmware Ver. 내용이 짤려 있어"): 셀 고정폭이
    // 88px이라, dataColumnScale로 열 슬롯 자체는 넓혀도(예: Pyrometer S/N
    // Check의 144px) 그 안의 입력 캡슐은 좁은 채로 남아 값이 잘려 보였다.
    // 슬롯 폭(_dataColWidth)에서 좌우 여백만 뺀 만큼 캡슐도 함께 넓힌다.
    final cellWidth = math.max(88.0, _dataColWidth - 8);
    return SizedBox(
      width: cellWidth,
      height: 40,
      child: TextField(
        controller: ctrl,
        textAlign: TextAlign.center,
        style: const TextStyle(
          fontWeight: FontWeight.w700,
          fontSize: 11.5,
          color: AppColors.primary,
        ),
        decoration: InputDecoration(
          isDense: true,
          filled: true,
          fillColor: cell.textValue.isEmpty
              ? AppColors.pending
              : AppColors.selectedBg,
          hintText: '입력',
          hintStyle: TextStyle(fontSize: 11, color: Colors.grey.shade400),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 6,
            vertical: 6,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: const BorderSide(color: AppColors.cardBorder),
          ),
        ),
        onChanged: (v) {
          cell.textValue = v;
          setState(() {});
          _save();
        },
      ),
    );
  }

  // 요청(2.18 Lamp Check Lot Number/개수 확인): Lot Number처럼 입력할
  // 내용이 길어 팝업(AlertDialog)으로 입력하면 불편한 text 셀을, 팝업 대신
  // 표 셀 안에 바로 여러 줄 입력 가능한 TextField로 표시한다.
  // [요청 반영] MFC P/N·S/N처럼 길게 수기로 써야 하는 항목도 태블릿 펜으로
  // 쓰면 자동 인식되도록, 연필 아이콘(suffixIcon)으로 펜 입력 다이얼로그를
  // 열 수 있게 했다 (Web 등 미지원 플랫폼에서는 아이콘 자체를 숨긴다).
  Widget _inlineTextCell(TableRowResult row, int ci, TableCellResult cell) {
    final ctrl = _inlineTextCtrls.putIfAbsent(
      cell,
      () => TextEditingController(text: cell.textValue),
    );
    // 요청(모든 수기 입력 팝업 제거): 펜 아이콘도 팝업 대신 바로 아래에
    // 손글씨 패드를 펼쳐서 보여준다.
    final penKey = 'inlinetext_${identityHashCode(cell)}';
    final penOpen = _penOpenKeys.contains(penKey);
    return SizedBox(
      width: 150,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: ctrl,
            maxLines: 4,
            minLines: 2,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
            decoration: InputDecoration(
              isDense: true,
              hintText: '입력',
              hintStyle: TextStyle(fontSize: 11, color: Colors.grey.shade400),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 6,
                vertical: 8,
              ),
              filled: true,
              fillColor: cell.textValue.isEmpty
                  ? AppColors.pending
                  : AppColors.selectedBg,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide(color: AppColors.cardBorder),
              ),
              suffixIcon: DigitalInkService.isSupported
                  ? Tooltip(
                      message: penOpen ? '펜 입력 닫기' : '펜으로 쓰기',
                      child: InkWell(
                        onTap: () => setState(() {
                          if (penOpen) {
                            _penOpenKeys.remove(penKey);
                          } else {
                            _penOpenKeys.add(penKey);
                          }
                        }),
                        child: Icon(
                          penOpen ? Icons.keyboard : Icons.edit,
                          size: 16,
                          color: penOpen ? AppColors.primary : null,
                        ),
                      ),
                    )
                  : null,
              suffixIconConstraints: const BoxConstraints(
                minWidth: 28,
                minHeight: 28,
              ),
            ),
            onChanged: (v) {
              cell.textValue = v;
              _save();
            },
          ),
          if (penOpen)
            Container(
              margin: const EdgeInsets.only(top: 4),
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppColors.selectedBg,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.cardBorder),
              ),
              child: HandwritingPad(
                isTextMode: true,
                onTextRecognized: (text) {
                  final merged = ctrl.text.isEmpty
                      ? text
                      : '${ctrl.text} $text';
                  ctrl.text = merged;
                  cell.textValue = merged;
                  _save();
                  setState(() {});
                },
              ),
            ),
        ],
      ),
    );
  }

  // -------------------- Bottom bar --------------------
  Widget _bottomBar() {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 8,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            if (widget.itemIndex > 0)
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _goToIndex(widget.itemIndex - 1),
                  icon: const Icon(Icons.arrow_back),
                  label: const Text('이전'),
                ),
              ),
            if (widget.itemIndex > 0) const SizedBox(width: 12),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _saveDraft,
                icon: const Icon(Icons.save_outlined),
                label: const Text('임시저장'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 2,
              child: ElevatedButton.icon(
                // 요청: 모든 입력을 완료하지 않아도 항상 다음으로 진행 가능.
                onPressed: _goNext,
                icon: const Icon(Icons.check),
                label: Text(
                  widget.itemIndex < session.items.length - 1
                      ? '다음'
                      : (widget.embedded ? '완료' : '목록으로'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _goToIndex(int newIndex) {
    if (widget.embedded) {
      widget.onIndexChanged?.call(newIndex);
    } else {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => ItemDetailScreen(
            sessionId: widget.sessionId,
            itemIndex: newIndex,
          ),
        ),
      );
    }
  }

  // 사진 첨부 타일(PhotoSlotWidget) 목록을 화면(가용 가로 폭)에 맞춰 자동으로
  // 크게/작게 표시하는 반응형 그리드. 모바일 좁은 화면에서는 한 줄에 3개
  // 정도의 작은 타일로, Surface/iPad 같은 태블릿의 넓은 화면에서는 타일
  // 자체가 훨씬 크게(최대 [maxTileSize]) 확대되어 사진을 더 잘 볼 수 있다.
  // GridView 대신 Wrap + LayoutBuilder를 사용해 타일 개수가 적을 때
  // (예: 사진 1~2장) 불필요하게 늘어나지 않고 자연스러운 크기를 유지한다.
  Widget _photoSlotWrap(
    List<PhotoSlotResult> slots, {
    double minTileSize = 100,
    double maxTileSize = 220,
    void Function(PhotoSlotResult slot, String? value)? onPhotoChanged,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final tileSize = _responsiveTileSize(
          constraints.maxWidth,
          minTileSize: minTileSize,
          maxTileSize: maxTileSize,
        );
        return Wrap(
          spacing: 14,
          runSpacing: 14,
          children: slots
              .map(
                (slot) => SizedBox(
                  width: tileSize,
                  child: PhotoSlotWidget(
                    label: slot.label,
                    base64Data: slot.base64Data,
                    size: tileSize,
                    onChanged: (v) {
                      if (onPhotoChanged != null) {
                        onPhotoChanged(slot, v);
                      } else {
                        slot.base64Data = v;
                        setState(() {});
                        _save();
                      }
                    },
                  ),
                ),
              )
              .toList(),
        );
      },
    );
  }

  // 좁은 화면(모바일)에서는 작게, 넓은 화면(태블릿)에서는 [maxTileSize]까지
  // 자동으로 커지는 사진 타일 한 변의 길이를 계산한다. 화면 폭에 맞춰 3~8열
  // 사이에서 자연스럽게 배치되도록 열 개수도 함께 계산한다.
  double _responsiveTileSize(
    double availableWidth, {
    required double minTileSize,
    required double maxTileSize,
  }) {
    const spacing = 14.0;
    int cols = ((availableWidth + spacing) / (minTileSize + spacing))
        .floor()
        .clamp(1, 8);
    double tileSize = (availableWidth - spacing * (cols - 1)) / cols;
    if (tileSize > maxTileSize) {
      tileSize = maxTileSize;
    }
    return tileSize;
  }

  // NG 근거 사진 목록(List<String> 형태, item.ngPhotos / row.ngPhotos 공용)을
  // 화면 폭에 맞춰 크게/작게 자동 조절되는 Wrap으로 표시한다. 마지막에는 항상
  // '사진 추가' 슬롯이 붙는다.
  Widget _ngPhotoListWrap({
    required List<String> photos,
    required ValueChanged<List<String>> onChanged,
    double minTileSize = 90,
    double maxTileSize = 180,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final tileSize = _responsiveTileSize(
          constraints.maxWidth,
          minTileSize: minTileSize,
          maxTileSize: maxTileSize,
        );
        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            ...photos.asMap().entries.map(
              (e) => SizedBox(
                width: tileSize,
                child: PhotoSlotWidget(
                  label: 'NG 사진 ${e.key + 1}',
                  base64Data: e.value,
                  size: tileSize,
                  onChanged: (v) {
                    if (v == null) {
                      onChanged(List.of(photos)..removeAt(e.key));
                    } else {
                      onChanged(List.of(photos)..[e.key] = v);
                    }
                  },
                ),
              ),
            ),
            SizedBox(
              width: tileSize,
              child: PhotoSlotWidget(
                label: '사진 추가',
                base64Data: null,
                size: tileSize,
                onChanged: (v) {
                  if (v != null) {
                    onChanged([...photos, v]);
                  }
                },
              ),
            ),
          ],
        );
      },
    );
  }
}
