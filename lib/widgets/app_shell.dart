import 'package:flutter/material.dart';

import '../screens/admin/admin_home_screen.dart';
import '../screens/admin/common_pool_screen.dart';
import '../screens/admin/group_list_screen.dart';
import '../screens/admin/org_manage_screen.dart';
import '../screens/admin/revision_history_screen.dart';
import '../screens/defect_rate_screen.dart';
import '../screens/history_screen.dart';
import '../theme/app_theme.dart';
import 'responsive_layout.dart';

/// 넓은 화면(태블릿 가로/모니터)에서 홈·검사 이력·양식 관리·사이트/고객사/설비
/// 호기 관리·관리자 모드 화면이 모두 공유하는 좌측 네비게이션 섹션 식별자.
///
/// [요청 반영] "검사 이력, 양식 관리, 관리자 모드에 들어가면 모바일 양식으로
/// 되어 있다"는 지적에 따라, 홈 화면에서만 쓰이던 사이드바 디자인을 이
/// 파일로 추출해 6개 화면 전부가 동일한 사이드바를 공유하도록 한다. 좁은
/// 화면(폰/세로 태블릿)에서는 기존 AppBar 기반 모바일 레이아웃을 그대로
/// 유지해 현장 사용성 회귀를 방지한다.
enum AppSection {
  home,
  history,
  templates,
  commonPool,
  revision,
  org,
  admin,
  defectRate,
}

/// 좌측 고정 네비게이션 사이드바 (홈 화면 디자인을 그대로 공용화).
class AppSidebar extends StatelessWidget {
  final AppSection selected;

  const AppSidebar({super.key, required this.selected});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 220,
      color: AppColors.darkSurface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 24, 16, 20),
            child: Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppColors.accent.withValues(alpha: 0.18),
                    border: Border.all(
                      color: AppColors.accent.withValues(alpha: 0.6),
                    ),
                  ),
                  child: const Icon(
                    Icons.fact_check,
                    color: AppColors.accent,
                    size: 18,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: const [
                      Text(
                        'Inspection Master',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 13.5,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        '설비 검수 시스템',
                        style: TextStyle(
                          color: AppColors.darkTextSecondary,
                          fontSize: 10.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const Divider(color: AppColors.darkBorder, height: 1),
          const SizedBox(height: 8),
          _navItem(
            context,
            Icons.home,
            '홈',
            section: AppSection.home,
          ),
          _navItem(
            context,
            Icons.history,
            '검사 이력',
            section: AppSection.history,
          ),
          _navItem(
            context,
            Icons.post_add,
            '양식 관리',
            section: AppSection.templates,
          ),
          // [요청 반영] "ATM 공통/VAC 공통을 따로 확인할 수 있는 카테고리가
          // 안 보인다"는 지적에 따라, 각 설비군 화면에 배지로만 흩어져
          // 보이던 공통 Pool 항목(ATM 48개/VAC 17개)을 한 화면에 모아보는
          // 전용 메뉴를 복원한다(이전 CommonPoolScreen과 달리 현재
          // setItemIds 기반 모델에 맞춰 새로 작성).
          _navItem(
            context,
            Icons.hub,
            '공통 양식 (ATM/VAC)',
            section: AppSection.commonPool,
          ),
          _navItem(
            context,
            Icons.history_edu,
            '개정 이력 (Revision)',
            section: AppSection.revision,
          ),
          _navItem(
            context,
            Icons.account_tree,
            '고객사·사이트·설비군 관리',
            section: AppSection.org,
          ),
          // [요청 반영] 불량률 통계를 "고객사·사이트·설비군 관리" 바로
          // 아래로 이동(기존에는 하단 관리자 설정 옆에 있었다).
          _navItem(
            context,
            Icons.show_chart,
            '불량률 통계',
            section: AppSection.defectRate,
          ),
          const Spacer(),
          const Divider(color: AppColors.darkBorder, height: 1),
          // [요청 반영] "좌측 메뉴를 제일 끝 좌측 메뉴와 사이 공백을 좀
          // 두게 해줘" — Spacer로 위쪽 항목들과는 이미 떨어져 있지만, 맨
          // 아래 "관리자 설정"이 화면 하단 가장자리에 바짝 붙어 보이던
          // 것을 완화하기 위해 Divider와 항목 사이, 그리고 화면 최하단
          // 여백을 늘린다.
          const SizedBox(height: 12),
          _navItem(
            context,
            Icons.settings,
            '관리자 설정',
            section: AppSection.admin,
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _navItem(
    BuildContext context,
    IconData icon,
    String label, {
    required AppSection section,
  }) {
    final isSelected = section == selected;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: isSelected ? null : () => navigateToSection(context, section),
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          decoration: BoxDecoration(
            color: isSelected
                ? AppColors.accent.withValues(alpha: 0.16)
                : null,
            borderRadius: BorderRadius.circular(10),
            border: isSelected
                ? Border.all(color: AppColors.accent.withValues(alpha: 0.4))
                : null,
          ),
          child: Row(
            children: [
              Icon(
                icon,
                size: 19,
                color: isSelected
                    ? AppColors.accent
                    : AppColors.darkTextSecondary,
              ),
              const SizedBox(width: 12),
              Text(
                label,
                style: TextStyle(
                  color: isSelected ? Colors.white : AppColors.darkTextSecondary,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  fontSize: 13.5,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 사이드바 항목 탭 시 공통 내비게이션 처리.
///
/// 홈은 이미 내비게이션 스택의 최하단(root)이므로 거기까지 pop하고,
/// 그 외 섹션은 해당 화면을 push한다(기존 back 버튼 동작과 완전히 동일하게
/// 유지해 모바일/데스크탑 어디서나 예측 가능한 네비게이션을 보장한다).
void navigateToSection(BuildContext context, AppSection section) {
  if (section == AppSection.home) {
    Navigator.of(context).popUntil((route) => route.isFirst);
    return;
  }
  final screen = switch (section) {
    AppSection.home => throw StateError('unreachable'),
    AppSection.history => const HistoryScreen(),
    AppSection.templates => const GroupListScreen(),
    AppSection.commonPool => const CommonPoolScreen(),
    AppSection.revision => const RevisionHistoryScreen(),
    AppSection.org => const OrgManageScreen(),
    AppSection.admin => const AdminHomeScreen(),
    AppSection.defectRate => const DefectRateScreen(),
  };
  Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
}

/// 사이드바를 포함한 넓은 화면(태블릿 가로/모니터) 전용 공용 화면 뼈대.
///
/// 좁은 화면에서는 각 화면이 기존 Scaffold+AppBar를 그대로 쓰고, 넓은
/// 화면에서만 이 위젯으로 감싸 사이드바+상단 타이틀/액션 바를 추가한다.
/// [body]는 Scaffold나 AppBar 없이 본문 콘텐츠만 전달하면 된다.
class DesktopScaffold extends StatelessWidget {
  final AppSection selected;
  final String title;
  final List<Widget> actions;
  final Widget body;

  const DesktopScaffold({
    super.key,
    required this.selected,
    required this.title,
    this.actions = const [],
    required this.body,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppSidebar(selected: selected),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(28, 24, 28, 16),
                    child: Row(
                      children: [
                        Text(
                          title,
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            color: AppColors.primary,
                          ),
                        ),
                        const Spacer(),
                        ...actions,
                      ],
                    ),
                  ),
                  Expanded(child: body),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 넓은 화면에서 목록 콘텐츠의 최대 폭을 제한하고 가운데 정렬하는 공용
/// 래퍼. [ResponsivePage]와 동일한 기준폭을 쓰되, DesktopScaffold의 body
/// 영역(이미 사이드바로 폭이 줄어든 상태) 안에서 쓰도록 패딩을 가볍게 한다.
class DesktopBody extends StatelessWidget {
  final Widget child;
  final double maxWidth;

  const DesktopBody({super.key, required this.child, this.maxWidth = 900});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(28, 0, 28, 32),
      child: Align(
        alignment: Alignment.topLeft,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth),
          child: child,
        ),
      ),
    );
  }
}
