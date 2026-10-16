import 'package:flutter/material.dart';

/// 앱 전역에서 공유하는 "넓은 화면(태블릿 가로/모니터)" 판단 기준폭.
///
/// [요청 반영] 검사 이력/양식 관리/관리자 모드/고객사·사이트·설비호기 관리
/// 화면이 모두 화면 크기와 무관하게 폭이 좁은 모바일 리스트 레이아웃만
/// 써서, 모니터·태블릿에서 보면 목록이 화면 전체로 늘어지거나 여백 없이
/// 밋밋해 보였다. 이 값 이상의 넓은 화면에서는 콘텐츠를 가운데 정렬하고
/// 카드형 목록을 여러 열 그리드로 배치하는 전문적인 레이아웃을 쓰고, 그
/// 미만(폰/세로 태블릿)에서는 기존 모바일 레이아웃을 한 글자도 바꾸지 않고
/// 그대로 사용해 현장 사용성 회귀를 방지한다. 홈 화면(home_screen.dart)의
/// 데스크탑 분기 기준과 동일한 값을 공유해 기기별로 화면마다 다른 기준이
/// 적용되는 비일관성을 막는다.
const double kWideScreenBreakpoint = 1000;

/// 목록/관리 화면 공용 바디 래퍼.
///
/// - 좁은 화면: 기존과 동일하게 SingleChildScrollView + 기본 패딩으로 감싸
///   전체 폭을 그대로 사용한다(모바일 회귀 방지).
/// - 넓은 화면: 콘텐츠를 가운데 정렬하고 [maxWidth]로 최대 폭을 제한하며
///   더 넉넉한 패딩을 적용해, 모니터에서 내용이 화면 가장자리까지 늘어지는
///   "모바일 앱 확대" 느낌을 없앤다.
class ResponsivePage extends StatelessWidget {
  final Widget child;
  final double maxWidth;
  final EdgeInsetsGeometry mobilePadding;
  final EdgeInsetsGeometry widePadding;

  const ResponsivePage({
    super.key,
    required this.child,
    this.maxWidth = 1100,
    this.mobilePadding = const EdgeInsets.all(14),
    this.widePadding = const EdgeInsets.all(28),
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= kWideScreenBreakpoint;
        final content = Padding(
          padding: isWide ? widePadding : mobilePadding,
          child: child,
        );
        if (!isWide) {
          return SingleChildScrollView(child: content);
        }
        return SingleChildScrollView(
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxWidth),
              child: content,
            ),
          ),
        );
      },
    );
  }
}

/// 카드 목록을 좁은 화면에서는 세로 1열(기존 ListView.separated와 동일한
/// 모양)로, 넓은 화면(태블릿 가로/모니터)에서는 2~3열 그리드처럼 Wrap으로
/// 배치하는 공용 위젯. 아코디언처럼 펼침 높이가 서로 다른 카드가 섞여
/// 있어도 Wrap은 각 항목의 실제 높이를 그대로 써서 문제없이 동작한다.
///
/// Scrollable을 직접 포함하지 않는 순수 레이아웃 위젯이라 [ResponsivePage]
/// 안에 그대로 끼워 넣어 쓴다.
class ResponsiveCardWrap extends StatelessWidget {
  final List<Widget> children;
  final double idealCardWidth;
  final double spacing;

  const ResponsiveCardWrap({
    super.key,
    required this.children,
    this.idealCardWidth = 420,
    this.spacing = 12,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final maxWidth = constraints.maxWidth;
        if (maxWidth < kWideScreenBreakpoint || children.isEmpty) {
          // 모바일: 기존처럼 세로 1열 (간격 포함)
          return Column(
            children: [
              for (int i = 0; i < children.length; i++) ...[
                if (i > 0) SizedBox(height: spacing),
                children[i],
              ],
            ],
          );
        }
        final cols = (maxWidth / (idealCardWidth + spacing))
            .floor()
            .clamp(2, 3);
        final cardWidth = (maxWidth - spacing * (cols - 1)) / cols;
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: children
              .map((c) => SizedBox(width: cardWidth, child: c))
              .toList(),
        );
      },
    );
  }
}
