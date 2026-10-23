import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/demo_seed.dart';
import '../../services/data_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_shell.dart';
import '../../widgets/responsive_layout.dart';
import '../checklist_screen.dart';
import '../defect_rate_screen.dart';
import 'group_list_screen.dart';
import 'equip_unit_manage_screen.dart';
import 'customer_manage_screen.dart';
import 'site_manage_screen.dart';
import 'tablet_preview_screen.dart';

class AdminHomeScreen extends StatelessWidget {
  const AdminHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final data = context.watch<DataService>();

    // [요청 반영] "설정 관리" 섹션 4개 카드(설비군/사이트/설비호기/고객사
    // 관리)는 넓은 화면(태블릿 가로/모니터)에서는 왼쪽 사이드바에 이미 동일한
    // 메뉴가 있어 완전히 중복된다. 모바일에서는 사이드바가 없어 이 화면이
    // 유일한 진입 경로이므로 그대로 유지하고, 데스크탑에서만 이 섹션을 숨겨
    // "같은 곳으로 가는 버튼"이 두 군데(사이드바+카드) 겹치는 문제를 없앴다.
    // "데모/보고용"과 "안내" 섹션은 사이드바에 없는 이 화면만의 고유 기능이라
    // 데스크탑에서도 그대로 유지한다.
    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= kWideScreenBreakpoint;

        if (isWide) {
          return DesktopScaffold(
            selected: AppSection.admin,
            title: '관리자 설정',
            body: DesktopBody(
              maxWidth: 820,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _sectionTitle('데모 / 보고용'),
                  _menuCard(
                    context,
                    icon: Icons.auto_awesome,
                    title: '전체 항목 데모 세션 생성',
                    subtitle:
                        'CXMT LPRR 62개 항목을 OK/NG/N-A 케이스가 모두 포함되도록 자동 완성 (보고용)',
                    onTap: () => _createDemoSession(context),
                    trailing: const Icon(
                      Icons.chevron_right,
                      color: AppColors.primary,
                    ),
                  ),
                  _menuCard(
                    context,
                    icon: Icons.tablet_mac,
                    title: '태블릿 화면 미리보기',
                    subtitle: '실제 태블릿이 없어도 태블릿(가로 화면)에서 어떻게 보이는지 미리 확인',
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const TabletPreviewScreen(),
                      ),
                    ),
                    trailing: const Icon(
                      Icons.chevron_right,
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(height: 16),
                  _sectionTitle('안내'),
                  _infoCard(),
                ],
              ),
            ),
          );
        }

        return Scaffold(
          appBar: AppBar(title: const Text('관리자 모드')),
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _sectionTitle('설정 관리'),
                _menuCard(
                  context,
                  icon: Icons.category,
                  title: '설비군 / 검사 양식 관리',
                  subtitle: '설비군별 검사 항목, 기준값(Spec), 측정포인트, 사진항목 설정',
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const GroupListScreen()),
                  ),
                  trailing: Text(
                    '${data.groups.length}개',
                    style: const TextStyle(
                      color: AppColors.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                _menuCard(
                  context,
                  icon: Icons.factory,
                  title: '사이트(라인) 관리',
                  subtitle: '고객사 하위 사이트(라인) 등록/관리 (설비 호기 조직화용)',
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const SiteManageScreen()),
                  ),
                  trailing: Text(
                    '${data.sites.length}개',
                    style: const TextStyle(
                      color: AppColors.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                _menuCard(
                  context,
                  icon: Icons.precision_manufacturing,
                  title: '설비 호기 조회',
                  subtitle: '홈 화면에서 작업자가 입력한 설비 호기(Serial No.) 목록 조회',
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const EquipUnitManageScreen(),
                    ),
                  ),
                  trailing: Text(
                    '${data.units.length}대',
                    style: const TextStyle(
                      color: AppColors.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                _menuCard(
                  context,
                  icon: Icons.apartment,
                  title: '고객사 관리',
                  subtitle: '고객사 목록 등록/관리',
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const CustomerManageScreen(),
                    ),
                  ),
                  trailing: Text(
                    '${data.customers.length}개',
                    style: const TextStyle(
                      color: AppColors.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                _sectionTitle('통계'),
                _menuCard(
                  context,
                  icon: Icons.show_chart,
                  title: '불량률 통계',
                  subtitle: '완료된 검사의 불량률 추이 확인 (사내 전용, 고객 문서 미노출)',
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const DefectRateScreen(),
                    ),
                  ),
                  trailing: const Icon(
                    Icons.chevron_right,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(height: 16),
                _sectionTitle('데모 / 보고용'),
                _menuCard(
                  context,
                  icon: Icons.auto_awesome,
                  title: '전체 항목 데모 세션 생성',
                  subtitle:
                      'CXMT LPRR 62개 항목을 OK/NG/N-A 케이스가 모두 포함되도록 자동 완성 (보고용)',
                  onTap: () => _createDemoSession(context),
                  trailing: const Icon(
                    Icons.chevron_right,
                    color: AppColors.primary,
                  ),
                ),
                _menuCard(
                  context,
                  icon: Icons.tablet_mac,
                  title: '태블릿 화면 미리보기',
                  subtitle: '실제 태블릿이 없어도 태블릿(가로 화면)에서 어떻게 보이는지 미리 확인',
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const TabletPreviewScreen(),
                    ),
                  ),
                  trailing: const Icon(
                    Icons.chevron_right,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(height: 16),
                _sectionTitle('안내'),
                _infoCard(),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _infoCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Text(
          '• 설비군을 선택하면 해당 설비군의 검사 양식(체크시트)에 포함된 항목을 순서/기준값과 함께 관리할 수 있습니다.\n'
          '• 고객사와 설비호기를 등록한 뒤, 설비군을 매핑하면 작업자 화면에서 해당 설비의 전용 검사 양식이 자동으로 표시됩니다.\n'
          '• 지원 플랫폼: 안드로이드 앱(APK)과 웹 브라우저(아이폰 Safari, 안드로이드 Chrome, '
          'Surface/PC Edge·Chrome 등 어떤 기기든 브라우저로 접속 가능)를 지원합니다. '
          'iOS/Windows 전용 네이티브 앱은 현재 별도 개발이 필요합니다.\n'
          '• 기기 간 이관: 검사 이력 화면에서 공유 아이콘(⤴)으로 검사 결과를 JSON 파일로 내보내고, '
          '다른 기기(PC 포함)의 검사 이력 화면 상단 파일 아이콘으로 그 JSON을 가져오면 동일한 검사 데이터를 볼 수 있습니다. '
          '(자동 클라우드 동기화는 아직 미구현이며, 필요 시 서버 연동을 추가로 진행할 수 있습니다.)',
          style: TextStyle(
            color: Colors.grey.shade700,
            fontSize: 13,
            height: 1.5,
          ),
        ),
      ),
    );
  }

  Future<void> _createDemoSession(BuildContext context) async {
    final data = context.read<DataService>();

    final customer = data.customerById('cust_cxmt');
    final group = data.groupById('grp_lprr');
    final unit = data.unitById('eq_4');
    final site = unit != null && unit.siteId.isNotEmpty
        ? data.siteById(unit.siteId)
        : null;
    final templateSet = (group != null && customer != null)
        ? data.templateSetFor(group.id, customer.id)
        : null;

    if (customer == null ||
        group == null ||
        unit == null ||
        templateSet == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('데모 세션 생성에 필요한 기준 데이터(CXMT/LPRR)를 찾을 수 없습니다.')),
      );
      return;
    }

    final session = data.createSession(
      customer: customer,
      site: site,
      group: group,
      unit: unit,
      templateSet: templateSet,
      inspectorName: '데모 검사자',
    );

    await DemoSeed.fillFullDemo(session);
    session.completedAt = DateTime.now();
    await data.updateSession(session);

    if (!context.mounted) return;
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => ChecklistScreen(sessionId: session.id)));
  }

  Widget _sectionTitle(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 8, top: 4),
    child: Text(
      text,
      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
    ),
  );

  Widget _menuCard(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    Widget? trailing,
  }) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        onTap: onTap,
        leading: CircleAvatar(
          backgroundColor: AppColors.primary.withValues(alpha: 0.1),
          child: Icon(icon, color: AppColors.primary),
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text(subtitle, style: const TextStyle(fontSize: 12)),
        trailing: trailing,
      ),
    );
  }
}
