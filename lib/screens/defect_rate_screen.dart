import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../models/inspection_result.dart';
import '../services/data_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_shell.dart';
import '../widgets/responsive_layout.dart';

/// 불량률 통계 전용 화면.
///
/// [요청 반영] 기존에는 홈 화면 대시보드 안에 불량률 추이 카드를 끼워
/// 넣었으나, "홈 화면에서 보여주지 말고 왼쪽 메뉴 제일 하단에 추가해서
/// 새로운 화면에서 보여달라"는 요청에 따라 독립된 화면으로 분리했다.
/// 좌측 사이드바를 공유하는 다른 관리 화면(검사 이력/양식 관리 등)과
/// 동일한 패턴(좁은 화면: AppBar 기반 모바일 레이아웃 / 넓은 화면:
/// DesktopScaffold + 사이드바)을 그대로 따른다.
///
/// 불량률 통계는 "고객에게 전달되는 검사 문서"에는 절대 노출하지 않고
/// (검수 완료 시 결국 OK로 정리해서 내보내므로), 사내에서만 확인하는
/// 화면이라는 점을 배지로 명시한다.
class DefectRateScreen extends StatelessWidget {
  const DefectRateScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= kWideScreenBreakpoint;
        final body = _DefectRateBody(isWide: isWide);

        if (isWide) {
          return DesktopScaffold(
            selected: AppSection.defectRate,
            title: '불량률 통계',
            body: DesktopBody(maxWidth: 900, child: body),
          );
        }
        return Scaffold(
          backgroundColor: AppColors.bg,
          appBar: AppBar(title: const Text('불량률 통계')),
          body: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(14),
              child: body,
            ),
          ),
        );
      },
    );
  }
}

class _DefectRateBody extends StatelessWidget {
  final bool isWide;
  const _DefectRateBody({required this.isWide});

  // sessions는 최신순 정렬 -> 최근 N건을 뽑아 시간순(과거→최근)으로 뒤집는다.
  static const maxPoints = 14;

  @override
  Widget build(BuildContext context) {
    final data = context.watch<DataService>();
    final completed = data.sessions.where((s) => s.isCompleted).toList();
    final recent = completed.take(maxPoints).toList().reversed.toList();
    final rates = recent
        .map((s) => s.doneCount == 0 ? 0.0 : (s.ngCount / s.doneCount) * 100)
        .toList();
    final avgRate = rates.isEmpty
        ? 0.0
        : rates.reduce((a, b) => a + b) / rates.length;
    final lastRate = rates.isEmpty ? 0.0 : rates.last;
    final worstRate = rates.isEmpty
        ? 0.0
        : rates.reduce((a, b) => a > b ? a : b);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                isWide ? '' : '불량률 추이',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: AppColors.primary,
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 10,
                vertical: 4,
              ),
              decoration: BoxDecoration(
                color: AppColors.accentSoft.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                '사내 전용 · 고객 문서 미노출',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primary.withValues(alpha: 0.7),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        // [요청 반영] 이 화면의 불량률이 정확히 무엇을 집계한 수치인지
        // 설명이 없어 오해가 있을 수 있으므로, 제목 바로 아래에 산출 기준을
        // 명시한다.
        Text(
          '검사 이력에 저장된 완료 검사 건을 기준으로, 각 검사에서 완료된 '
          '검사 항목 중 NG(불합격)로 판정된 항목의 비율(NG 항목 수 ÷ 완료 '
          '항목 수 × 100)을 건별로 계산해 보여줍니다. 최근 완료된 ${_DefectRateBody.maxPoints}건까지의 추이를 표시하며, '
          '진행중(미완료)인 검사는 집계에서 제외됩니다.',
          style: TextStyle(
            fontSize: 12,
            color: Colors.grey.shade600,
            height: 1.4,
          ),
        ),
        const SizedBox(height: 16),
        _summaryCards(lastRate, avgRate, worstRate, recent.length),
        const SizedBox(height: 20),
        _trendCard(recent, rates),
        const SizedBox(height: 20),
        _historyTableCard(context, recent),
      ],
    );
  }

  Widget _summaryCards(
    double lastRate,
    double avgRate,
    double worstRate,
    int count,
  ) {
    final items = [
      ('최근 불량률', lastRate, lastRate > 0 ? AppColors.ng : AppColors.ok),
      ('평균 불량률', avgRate, avgRate > 0 ? AppColors.ng : AppColors.ok),
      ('최고 불량률', worstRate, worstRate > 0 ? AppColors.ng : AppColors.ok),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final cardWidth = (constraints.maxWidth - 2 * 14) / 3;
        return Wrap(
          spacing: 14,
          runSpacing: 14,
          children: items
              .map(
                (it) => SizedBox(
                  width: cardWidth < 150 ? 150 : cardWidth,
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            it.$1,
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey.shade600,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '${it.$2.toStringAsFixed(1)}%',
                            style: TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.w800,
                              color: it.$3,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              )
              .toList(),
        );
      },
    );
  }

  Widget _trendCard(List<InspectionSession> recent, List<double> rates) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _cardTitle(Icons.show_chart, '불량률 추이 (최근 ${recent.length}건)'),
            const SizedBox(height: 16),
            if (recent.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 30),
                child: Center(
                  child: Text(
                    '완료된 검사 이력이 없습니다.',
                    style: TextStyle(color: Colors.grey.shade600),
                  ),
                ),
              )
            else
              SizedBox(
                height: 220,
                child: CustomPaint(
                  painter: _DefectTrendPainter(
                    rates: rates,
                    // [요청 반영] X축에 각 점의 PJT No.(equipSerial)를 표시.
                    labels: recent.map((s) => s.equipSerial).toList(),
                  ),
                  size: Size.infinite,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _historyTableCard(
    BuildContext context,
    List<InspectionSession> recent,
  ) {
    final dateFmt = DateFormat('yyyy-MM-dd HH:mm');
    final rows = recent.reversed.toList(); // 최신순으로 표시
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _cardTitle(Icons.table_chart, '검사별 불량률 내역'),
            const SizedBox(height: 12),
            if (rows.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 20),
                child: Center(
                  child: Text(
                    '완료된 검사 이력이 없습니다.',
                    style: TextStyle(color: Colors.grey.shade600),
                  ),
                ),
              )
            else ...[
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  children: const [
                    Expanded(flex: 2, child: _ThTxt('고객사')),
                    Expanded(flex: 2, child: _ThTxt('사이트')),
                    Expanded(flex: 2, child: _ThTxt('설비군')),
                    Expanded(flex: 2, child: _ThTxt('호기')),
                    Expanded(flex: 2, child: _ThTxt('불량률')),
                    Expanded(flex: 3, child: _ThTxt('완료 일시')),
                  ],
                ),
              ),
              const Divider(height: 1),
              ...rows.map((s) {
                final rate = s.doneCount == 0
                    ? 0.0
                    : (s.ngCount / s.doneCount) * 100;
                final data = context.watch<DataService>();
                final siteName = s.siteId.isEmpty
                    ? (s.siteName.isEmpty ? '-' : s.siteName)
                    : (data.siteById(s.siteId)?.name ?? s.siteName);
                final location =
                    data.unitById(s.equipUnitId)?.location ?? '';
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: Text(
                          s.customerName,
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Expanded(
                        flex: 2,
                        child: Text(
                          siteName.isEmpty ? '-' : siteName,
                          style: const TextStyle(fontSize: 13),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Expanded(
                        flex: 2,
                        child: Text(
                          s.groupName,
                          style: const TextStyle(fontSize: 13),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Expanded(
                        flex: 2,
                        child: Text(
                          location.isEmpty ? '-' : location,
                          style: const TextStyle(fontSize: 13),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Expanded(
                        flex: 2,
                        child: Text(
                          '${rate.toStringAsFixed(1)}%',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                            color: rate > 0 ? AppColors.ng : AppColors.ok,
                          ),
                        ),
                      ),
                      Expanded(
                        flex: 3,
                        child: Text(
                          s.completedAt != null
                              ? dateFmt.format(s.completedAt!)
                              : '-',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey.shade600,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ],
          ],
        ),
      ),
    );
  }

  Widget _cardTitle(IconData icon, String text) {
    return Row(
      children: [
        Container(
          width: 4,
          height: 16,
          decoration: BoxDecoration(
            color: AppColors.accentDark,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          text,
          style: const TextStyle(
            fontSize: 15.5,
            fontWeight: FontWeight.w800,
            color: AppColors.primary,
          ),
        ),
      ],
    );
  }
}

class _ThTxt extends StatelessWidget {
  final String text;
  const _ThTxt(this.text);
  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(
        fontSize: 11.5,
        fontWeight: FontWeight.w700,
        color: Colors.grey.shade500,
      ),
    );
  }
}

/// 불량률(%) 추이를 그리는 가벼운 라인 차트.
/// 외부 차트 패키지(fl_chart 등) 의존성 없이 CustomPainter로 직접 그려
/// 신규 의존성 추가 없이 최소 코드로 구현한다.
class _DefectTrendPainter extends CustomPainter {
  final List<double> rates;
  final List<String> labels;
  _DefectTrendPainter({required this.rates, required this.labels});

  @override
  void paint(Canvas canvas, Size size) {
    if (rates.isEmpty) return;
    final maxVal = rates.reduce((a, b) => a > b ? a : b);
    final topBound = maxVal <= 0 ? 10.0 : maxVal * 1.25;
    const leftPad = 4.0;
    const rightPad = 4.0;
    const topPad = 10.0;
    // [요청 반영] 각 포인트마다 PJT No. 라벨을 비스듬히 표시해야 하므로
    // 라벨이 겹치지 않도록 하단 여백을 넉넉히 확보한다.
    const bottomPad = 48.0;
    final chartW = size.width - leftPad - rightPad;
    final chartH = size.height - topPad - bottomPad;

    double xAt(int i) => rates.length == 1
        ? leftPad + chartW / 2
        : leftPad + chartW * (i / (rates.length - 1));
    double yAt(double v) =>
        topPad + chartH * (1 - (v / topBound).clamp(0.0, 1.0));

    // 기준선(0%)
    final axisPaint = Paint()
      ..color = Colors.grey.shade300
      ..strokeWidth = 1;
    final baseY = yAt(0);
    canvas.drawLine(
      Offset(leftPad, baseY),
      Offset(size.width - rightPad, baseY),
      axisPaint,
    );

    final points = [
      for (var i = 0; i < rates.length; i++) Offset(xAt(i), yAt(rates[i])),
    ];

    // 영역 채우기 (반투명 fill)
    if (points.length > 1) {
      final fillPath = Path()..moveTo(points.first.dx, baseY);
      for (final p in points) {
        fillPath.lineTo(p.dx, p.dy);
      }
      fillPath.lineTo(points.last.dx, baseY);
      fillPath.close();
      final fillPaint = Paint()..color = AppColors.ng.withValues(alpha: 0.08);
      canvas.drawPath(fillPath, fillPaint);
    }

    // 추이 라인
    final linePaint = Paint()
      ..color = AppColors.ng.withValues(alpha: 0.85)
      ..strokeWidth = 2.4
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    if (points.length > 1) {
      final linePath = Path()..moveTo(points.first.dx, points.first.dy);
      for (final p in points.skip(1)) {
        linePath.lineTo(p.dx, p.dy);
      }
      canvas.drawPath(linePath, linePaint);
    }

    // 데이터 포인트(원)
    final dotFillPaint = Paint()..color = Colors.white;
    final dotStrokePaint = Paint()
      ..color = AppColors.ng
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;
    for (final p in points) {
      canvas.drawCircle(p, 3.6, dotFillPaint);
      canvas.drawCircle(p, 3.6, dotStrokePaint);
    }

    // [요청 반영] x축에 각 포인트의 PJT No.(equipSerial)를 표시한다. 라벨이
    // 길어 겹칠 수 있으므로 45도 회전시켜 표시한다.
    for (var i = 0; i < points.length && i < labels.length; i++) {
      final label = labels[i];
      if (label.isEmpty) continue;
      _drawRotatedLabel(
        canvas,
        label,
        Offset(points[i].dx, size.height - bottomPad + 6),
      );
    }
  }

  void _drawRotatedLabel(Canvas canvas, String text, Offset anchor) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(fontSize: 10, color: Colors.grey.shade600),
      ),
      textDirection: ui.TextDirection.ltr,
    )..layout();
    canvas.save();
    canvas.translate(anchor.dx, anchor.dy);
    canvas.rotate(-0.5); // 약 -28.6도 기울여 라벨 겹침 방지
    tp.paint(canvas, Offset(-tp.width, 0));
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _DefectTrendPainter oldDelegate) =>
      oldDelegate.rates != rates || oldDelegate.labels != labels;
}
