import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../models/inspection_result.dart';
import '../services/data_service.dart';
import '../services/document_export_service.dart';
import '../theme/app_theme.dart';
import '../utils/item_category.dart';
import '../widgets/reference_image_thumb.dart';
import '../widgets/result_charts.dart';
import '../widgets/rto_profile_chart.dart';
import 'checklist_screen.dart';
import 'home_screen.dart';
import 'item_detail_screen.dart';

class CompleteScreen extends StatefulWidget {
  final String sessionId;
  const CompleteScreen({super.key, required this.sessionId});

  @override
  State<CompleteScreen> createState() => _CompleteScreenState();
}

class _CompleteScreenState extends State<CompleteScreen> {
  bool _exportingPdf = false;
  bool _exportingWord = false;

  late final TextEditingController _engineerManufactureCtrl;
  late final TextEditingController _engineerElectricCtrl;
  late final TextEditingController _engineerSwCtrl;
  late final TextEditingController _engineerProcessCtrl;
  late final TextEditingController _manufactureConfirmerCtrl;
  late final TextEditingController _fsConfirmerCtrl;
  bool _signaturesInit = false;

  @override
  void dispose() {
    _engineerManufactureCtrl.dispose();
    _engineerElectricCtrl.dispose();
    _engineerSwCtrl.dispose();
    _engineerProcessCtrl.dispose();
    _manufactureConfirmerCtrl.dispose();
    _fsConfirmerCtrl.dispose();
    super.dispose();
  }

  void _saveSignatures(DataService data, dynamic session) {
    session.engineerManufacture = _engineerManufactureCtrl.text;
    session.engineerElectric = _engineerElectricCtrl.text;
    session.engineerSw = _engineerSwCtrl.text;
    session.engineerProcess = _engineerProcessCtrl.text;
    session.manufactureConfirmer = _manufactureConfirmerCtrl.text;
    session.fsConfirmer = _fsConfirmerCtrl.text;
    // [버그 수정] notify: false로 저장만 하고 전체 화면 리빌드는 하지 않는다.
    // 매 키 입력마다 context.watch<DataService>()가 걸린 이 화면 전체가
    // 다시 그려지면서 텍스트필드 포커스가 끊기고 AppBar 아래 레이아웃이
    // 순간적으로 깨져 보이는 문제(요청 반영)가 있었다.
    data.updateSession(session, notify: false);
  }

  @override
  Widget build(BuildContext context) {
    final data = context.watch<DataService>();
    final session = data.sessionById(widget.sessionId);
    if (session == null) {
      return const Scaffold(body: Center(child: Text('세션을 찾을 수 없습니다.')));
    }
    if (!_signaturesInit) {
      _engineerManufactureCtrl = TextEditingController(
        text: session.engineerManufacture,
      );
      _engineerElectricCtrl = TextEditingController(
        text: session.engineerElectric,
      );
      _engineerSwCtrl = TextEditingController(text: session.engineerSw);
      _engineerProcessCtrl = TextEditingController(
        text: session.engineerProcess,
      );
      _manufactureConfirmerCtrl = TextEditingController(
        text: session.manufactureConfirmer,
      );
      _fsConfirmerCtrl = TextEditingController(text: session.fsConfirmer);
      _signaturesInit = true;
    }
    final equipModel = data.unitById(session.equipUnitId)?.customerModel;

    // [수정] 검사 이력에서 "상세 보기"로 들어온 경우(뒤로 갈 이전 화면이
    // 있는 push) 뒤로가기 버튼을 보여주고, 검사를 막 완료한 직후(이전
    // 체크리스트 화면을 pushReplacement로 대체해 뒤로 갈 곳이 없는 경우)에는
    // 기존처럼 뒤로가기 버튼을 숨긴다.
    final canPop = Navigator.of(context).canPop();
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        title: const Text('검사 완료'),
        automaticallyImplyLeading: canPop,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              const SizedBox(height: 12),
              Container(
                width: 88,
                height: 88,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.ok,
                ),
                child: const Icon(Icons.check, color: Colors.white, size: 52),
              ),
              const SizedBox(height: 16),
              const Text(
                '검사가 완료되었습니다',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 14),
              // [추가] 요약 화면에서도 전체 검수 내용(항목/사진/표)을 처음부터
              // 다시 살펴볼 수 있도록 체크리스트 화면으로 이동하는 버튼을 둔다.
              // startFromFirst: true로 항상 첫 항목부터 보여준다(완료된 세션은
              // 모든 항목이 완료 상태라 기본 로직으로는 마지막 항목이 선택됨).
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => ChecklistScreen(
                          sessionId: session.id,
                          startFromFirst: true,
                        ),
                      ),
                    );
                  },
                  icon: const Icon(Icons.checklist, size: 18),
                  label: const Text('검수 화면 보기 (처음부터)'),
                ),
              ),
              const SizedBox(height: 20),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      _infoRow('고객사', session.customerName),
                      _infoRow('설비군', session.groupName),
                      _infoRow('설비호기', session.equipSerial),
                      _infoRow(
                        '작업자',
                        <String>{
                          session.inspectorName,
                          session.engineerSw,
                          session.engineerElectric,
                        }.where((n) => n.trim().isNotEmpty).join(', '),
                      ),
                      _infoRow(
                        '검사 일시',
                        DateFormat(
                          'yyyy-MM-dd HH:mm',
                        ).format(session.completedAt ?? session.startedAt),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              _resultOverviewCard(session),
              const SizedBox(height: 16),
              ..._graphSections(session),
              if (session.ngCount > 0) ...[
                _ngSummaryCard(session),
                const SizedBox(height: 16),
              ],
              const SizedBox(height: 0),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Acceptance of the Test 서명',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '문서 마지막 페이지에 표기될 서명자 이름을 입력하세요.',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey.shade600,
                        ),
                      ),
                      const SizedBox(height: 12),
                      // [레이아웃 개선] 6개 서명란을 세로로 쭉 나열하던 것을
                      // 넓은 화면에서는 2열 그리드로 배치해 스크롤 범위를
                      // 줄이고 한눈에 보기 좋게 정리한다(좁은 화면은 자동으로
                      // 1열로 접힘).
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final twoCol = constraints.maxWidth >= 420;
                          final fieldWidth = twoCol
                              ? (constraints.maxWidth - 12) / 2
                              : constraints.maxWidth;
                          final fields = [
                            ('Engineer(Manufacture)', _engineerManufactureCtrl),
                            ('Engineer(Electric)', _engineerElectricCtrl),
                            ('Engineer(S/W)', _engineerSwCtrl),
                            ('Engineer(Process)', _engineerProcessCtrl),
                            ('제조 Confirmer', _manufactureConfirmerCtrl),
                            ('FS Confirmer', _fsConfirmerCtrl),
                          ];
                          return Wrap(
                            spacing: 12,
                            runSpacing: 4,
                            children: [
                              for (final f in fields)
                                SizedBox(
                                  width: fieldWidth,
                                  child: _signatureField(
                                    f.$1,
                                    f.$2,
                                    data,
                                    session,
                                  ),
                                ),
                            ],
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _exportingPdf
                      ? null
                      : () async {
                          setState(() => _exportingPdf = true);
                          try {
                            await DocumentExportService.exportAndSharePdf(
                              session,
                              equipModel: equipModel,
                              // [요청 반영, Rev. 관리 A안]
                              revisionLabel: data
                                  .templateSetById(session.templateSetId)
                                  ?.latestRevisionLabel,
                            );
                          } catch (e) {
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text('PDF 출력 실패: $e')),
                              );
                            }
                          } finally {
                            if (mounted) setState(() => _exportingPdf = false);
                          }
                        },
                  icon: _exportingPdf
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.picture_as_pdf),
                  label: Text(_exportingPdf ? 'PDF 생성 중...' : 'PDF 출력'),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: _exportingWord
                      ? null
                      : () async {
                          setState(() => _exportingWord = true);
                          try {
                            await DocumentExportService.exportAndShareWord(
                              session,
                              equipModel: equipModel,
                              revisionLabel: data
                                  .templateSetById(session.templateSetId)
                                  ?.latestRevisionLabel,
                            );
                          } catch (e) {
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text('Word 출력 실패: $e')),
                              );
                            }
                          } finally {
                            if (mounted) setState(() => _exportingWord = false);
                          }
                        },
                  icon: _exportingWord
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.description),
                  label: Text(_exportingWord ? 'Word 생성 중...' : 'Word 출력'),
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: TextButton(
                  onPressed: () {
                    Navigator.of(context).pushAndRemoveUntil(
                      MaterialPageRoute(builder: (_) => const HomeScreen()),
                      (route) => false,
                    );
                  },
                  child: const Text('메인으로'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 검사 결과 비율(OK/NG) 개요 카드. 좌측에 건수 요약 3칸, 우측에 도넛
  /// 차트를 배치해 한눈에 비율을 파악할 수 있게 한다.
  Widget _resultOverviewCard(InspectionSession session) {
    final total = session.totalCount;
    final okPct = total == 0 ? 0.0 : session.okCount / total * 100;
    final ngPct = total == 0 ? 0.0 : session.ngCount / total * 100;
    return LayoutBuilder(
      builder: (context, constraints) {
        final narrow = constraints.maxWidth < 420;
        final summaryColumn = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _summaryBox(
              '전체 항목',
              session.totalCount.toString(),
              '100%',
              AppColors.primary,
            ),
            const SizedBox(height: 10),
            _summaryBox(
              'OK 항목',
              session.okCount.toString(),
              '${okPct.toStringAsFixed(1)}%',
              AppColors.ok,
            ),
            const SizedBox(height: 10),
            _summaryBox(
              'NG 항목',
              session.ngCount.toString(),
              '${ngPct.toStringAsFixed(1)}%',
              AppColors.ng,
            ),
          ],
        );
        final donutCard = Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.cardBorder),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                '검사 결과 비율',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
              ),
              const SizedBox(height: 10),
              OkNgDonutChart(
                okCount: session.okCount,
                ngCount: session.ngCount,
              ),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _legendDot(
                    AppColors.ok,
                    'OK ${session.okCount} (${okPct.toStringAsFixed(1)}%)',
                  ),
                  const SizedBox(width: 12),
                  _legendDot(
                    AppColors.ng,
                    'NG ${session.ngCount} (${ngPct.toStringAsFixed(1)}%)',
                  ),
                ],
              ),
            ],
          ),
        );
        if (narrow) {
          return Column(
            children: [summaryColumn, const SizedBox(height: 10), donutCard],
          );
        }
        // [버그 수정] 이 Row가 SingleChildScrollView 안에서 세로 높이 제약이
        // 없는(무한) 상태로 배치되는데, crossAxisAlignment.stretch는 자식을
        // Row의 세로 높이에 맞춰 늘리려고 시도해 "BoxConstraints forces an
        // infinite height" 레이아웃 예외를 일으켰다. 그 결과 이 위젯 아래의
        // 모든 내용(그래프, NG 요약, 서명란, 출력 버튼 등)이 전혀 렌더링되지
        // 않는 심각한 문제로 이어졌다. IntrinsicHeight로 감싸 Row 스스로
        // 유한한 높이를 가지도록 먼저 계산하게 하면 stretch가 정상 동작한다.
        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(flex: 3, child: summaryColumn),
              const SizedBox(width: 10),
              Expanded(flex: 2, child: donutCard),
            ],
          ),
        );
      },
    );
  }

  Widget _legendDot(Color color, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: TextStyle(fontSize: 11.5, color: Colors.grey.shade700),
        ),
      ],
    );
  }

  /// "그래프로 표현되는 항목"(측정 탭 / RTO Profile 등 graphInput 표 행)을
  /// 찾아 주요 측정 결과 요약 카드로 렌더링한다. 해당 데이터가 전혀 없는
  /// 세션(데모 템플릿 등)에서는 빈 리스트를 반환해 아무것도 표시하지 않는다.
  List<Widget> _graphSections(InspectionSession session) {
    final widgets = <Widget>[];
    for (var i = 0; i < session.items.length; i++) {
      final item = session.items[i];
      // 측정(measurement) 항목: PM별 탭에 포인트 값들이 있으면 평균/최대/
      // 최소/표준편차 통계 카드 + 포인트별 추이 그래프로 표시한다.
      if (item.measurementTabs.isNotEmpty) {
        for (final tab in item.measurementTabs) {
          final values = tab.values.whereType<double>().toList();
          if (values.isEmpty) continue;
          widgets.add(_measurementGraphCard(session, i, item, tab, values));
          widgets.add(const SizedBox(height: 16));
        }
      }
      // dataTable 항목 중 graphInput 행(RTO Profile 등): 이미 생성된 차트
      // 이미지를 그대로 보여준다(중복 렌더링 없이 기존 이미지를 재사용).
      for (final row in item.tableRows) {
        if (row.graphInput && row.referenceImageUrls.isNotEmpty) {
          widgets.add(_graphImageCard(session, i, item, row));
          widgets.add(const SizedBox(height: 16));
        }
      }
    }
    return widgets;
  }

  Widget _measurementGraphCard(
    InspectionSession session,
    int itemIndex,
    InspectionItemResult item,
    MeasurementTabResult tab,
    List<double> values,
  ) {
    final avg = values.reduce((a, b) => a + b) / values.length;
    final maxV = values.reduce((a, b) => a > b ? a : b);
    final minV = values.reduce((a, b) => a < b ? a : b);
    final variance =
        values.map((v) => (v - avg) * (v - avg)).reduce((a, b) => a + b) /
        values.length;
    final stdDev = math.sqrt(variance);
    final pass = tab.isPass;
    return _tapCard(
      onTap: () => _openItem(session, itemIndex),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.show_chart,
                  size: 16,
                  color: AppColors.primary,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    '${item.shortTitle} · ${tab.tabName}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 13.5,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                StatusChip(
                  label: pass ? 'PASS' : 'NG',
                  color: pass ? AppColors.ok : AppColors.ng,
                ),
              ],
            ),
            if (tab.specLabel.isNotEmpty) ...[
              const SizedBox(height: 3),
              Text(
                tab.specLabel,
                style: TextStyle(fontSize: 11.5, color: Colors.grey.shade600),
              ),
            ],
            const SizedBox(height: 10),
            SimpleTrendChart(
              values: values,
              specMin: tab.specMin,
              specMax: tab.specMax,
              lineColor: pass ? AppColors.ok : AppColors.ng,
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 16,
              runSpacing: 6,
              children: [
                _statChip('평균', '${avg.toStringAsFixed(3)} ${tab.unit}'),
                _statChip('최대값', '${maxV.toStringAsFixed(3)} ${tab.unit}'),
                _statChip('최소값', '${minV.toStringAsFixed(3)} ${tab.unit}'),
                _statChip('표준편차', stdDev.toStringAsFixed(4)),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _statChip(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(fontSize: 10.5, color: Colors.grey.shade600),
        ),
        Text(
          value,
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
        ),
      ],
    );
  }

  Widget _graphImageCard(
    InspectionSession session,
    int itemIndex,
    InspectionItemResult item,
    TableRowResult row,
  ) {
    final hasNg = row.hasNg;
    return _tapCard(
      onTap: () => _openItem(session, itemIndex),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.show_chart,
                  size: 16,
                  color: AppColors.primary,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    '${item.shortTitle} · ${row.label}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 13.5,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                StatusChip(
                  label: hasNg ? 'NG' : 'OK',
                  color: hasNg ? AppColors.ng : AppColors.ok,
                ),
              ],
            ),
            const SizedBox(height: 10),
            // 요청("RTO Profile 도 Clamp Ring 측정 그래프 같은 디자인으로
            // 그려줘"): chartDataJson이 있으면(값 입력 완료) 측정 항목과
            // 동일한 네이티브 CustomPainter 차트(RtoProfileChart)로 그린다.
            // 구버전 데이터 등 파싱 실패 시에만 기존 PNG(referenceImageChart)
            // 로 폴백한다.
            tryBuildRtoProfileChart(row.chartDataJson, height: 240) ??
                referenceImageChart(row.referenceImageUrls.first),
          ],
        ),
      ),
    );
  }

  Widget _tapCard({required Widget child, required VoidCallback onTap}) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(onTap: onTap, child: child),
    );
  }

  void _openItem(InspectionSession session, int itemIndex) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) =>
            ItemDetailScreen(sessionId: session.id, itemIndex: itemIndex),
      ),
    );
  }

  /// NG 항목 요약 카드. 건수와 함께 항목별로 카테고리 색상 아이콘 + NG
  /// 배지 + 화살표를 보여주고, 탭하면 해당 항목 상세로 이동한다.
  Widget _ngSummaryCard(InspectionSession session) {
    final ngItems = <MapEntry<int, InspectionItemResult>>[];
    for (var i = 0; i < session.items.length; i++) {
      if (session.items[i].hasNg) ngItems.add(MapEntry(i, session.items[i]));
    }
    return Card(
      color: AppColors.ng.withValues(alpha: 0.04),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.error, color: AppColors.ng, size: 18),
                const SizedBox(width: 6),
                Text(
                  'NG 항목 (${ngItems.length}건)',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    color: AppColors.ng,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            ...ngItems.map((e) => _ngItemTile(session, e.key, e.value)),
          ],
        ),
      ),
    );
  }

  Widget _ngItemTile(
    InspectionSession session,
    int index,
    InspectionItemResult item,
  ) {
    final category = itemCategoryForTemplateId(item.templateId);
    final color = itemCategoryColor(category);
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => _openItem(session, index),
        child: Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: AppColors.cardBorder),
          ),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  Icons.build_circle_outlined,
                  color: color,
                  size: 18,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  item.shortTitle,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 6),
              const StatusChip(label: 'NG', color: AppColors.ng),
              const SizedBox(width: 4),
              const Icon(Icons.chevron_right, color: Colors.grey, size: 20),
            ],
          ),
        ),
      ),
    );
  }

  Widget _signatureField(
    String label,
    TextEditingController controller,
    DataService data,
    dynamic session,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: TextField(
        controller: controller,
        onChanged: (_) => _saveSignatures(data, session),
        decoration: InputDecoration(
          labelText: label,
          isDense: true,
          border: const OutlineInputBorder(),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 10,
            vertical: 10,
          ),
        ),
      ),
    );
  }

  Widget _infoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          SizedBox(
            width: 80,
            child: Text(
              label,
              style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  Widget _summaryBox(String label, String value, String pct, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                color: color,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            pct,
            style: TextStyle(
              fontSize: 11.5,
              color: color.withValues(alpha: 0.8),
            ),
          ),
        ],
      ),
    );
  }
}
