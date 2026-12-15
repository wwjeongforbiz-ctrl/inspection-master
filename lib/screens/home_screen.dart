import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/customer.dart';
import '../models/site.dart';
import '../models/equip.dart';
import '../models/inspection_item_template.dart';
import '../models/inspection_result.dart';
import '../services/data_service.dart';
import '../theme/app_theme.dart';
import '../utils/customer_order.dart';
import '../utils/equip_cover_label.dart';
import '../utils/group_qualifier.dart';
import '../utils/item_category.dart';
import '../utils/session_label.dart';
import 'checklist_screen.dart';
import 'history_screen.dart';
import 'admin/admin_home_screen.dart';
import '../widgets/app_shell.dart';

/// 넓은 화면(모니터/가로 태블릿) 판단 기준폭.
///
/// [요청 반영] 기존 홈 화면은 화면 크기와 무관하게 항상 세로 1단 모바일
/// 레이아웃만 사용해, 모니터에서 보면 폭이 과도하게 늘어난 입력 폼만
/// 덩그러니 있는 "모바일 앱 확대" 느낌이었다. 이 값 이상의 넓은 화면에서는
/// 좌측 네비게이션 사이드바 + 히어로 배너 + 퀵 액션 카드 + 2단 그리드
/// (빠른 검사 시작 폼/최근 검사 테이블)로 구성된 전문 업무용 대시보드
/// 레이아웃(_DesktopHomeBody)을 사용하고, 그 미만(폰/세로 태블릿, 현장에서
/// 실제 사용하는 폭)에서는 기존 모바일 레이아웃(_MobileHomeBody)을 한 글자도
/// 바꾸지 않고 그대로 사용해 현장 사용성 회귀를 방지한다.
const double kDesktopBreakpoint = 1000;

/// 고객사 드롭다운 등에 "01 SEC"처럼 표준 순번을 붙여 보여준다.
String _customerLabel(Customer c) {
  final n = customerOrderLabelForCode(c.code);
  return n.isEmpty ? c.name : '$n ${c.name}';
}

/// [요청 반영: "설비군 선택 시 RPNA는 국내/해외 구분이 없다"] RPNA처럼 같은
/// 설비군(EquipGroup) 안에 고객사/사이트에 따라 국내향/해외향으로 내용이
/// 달라지는 양식이 섞여 있는 경우, 선택된 고객사+사이트 기준으로 실제
/// 적용될 양식의 국내/해외 구분을 괄호로 덧붙인다(예: "RPNA(국내)",
/// "RPNA(해외)"). RPNA는 SKH 고객사 전체가 아니라 SKH의 Wuxi 사이트(사이트
/// 코드 'C2'/'C2F')에서만 해외판이 적용되므로 siteId도 함께 넘겨
/// DataService.templateSetFor()의 siteCodes 매칭을 거치게 한다. 구분어가
/// 없는 설비군(LR, MP 등)은 이름을 그대로 보여준다. 관리자 화면의 양식 탭
/// 라벨(group_list_screen.dart)과 동일한 판정 로직(group_qualifier.dart)을
/// 공유한다.
String _groupLabel(
  DataService data,
  EquipGroup g,
  Customer? customer,
  Site? site,
) {
  final set = data.templateSetFor(g.id, customer?.id, siteId: site?.id);
  if (set == null) return g.name;
  final qualifier = groupQualifierFromSetName(set);
  return qualifier == null ? g.name : '${g.name}($qualifier)';
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  Customer? _selectedCustomer;
  Site? _selectedSite;
  EquipGroup? _selectedGroup;
  final _inspectorController = TextEditingController();
  // [담당자 다중화] 제조 담당자(기존 "작업자명")에 더해 SW/전장 담당자를
  // 추가로 입력받는다. 비워두면 제조 담당자로 자동 대체된다.
  final _swInspectorController = TextEditingController();
  final _electricInspectorController = TextEditingController();
  final _serialController = TextEditingController();
  final _locationController = TextEditingController();

  @override
  void dispose() {
    _inspectorController.dispose();
    _swInspectorController.dispose();
    _electricInspectorController.dispose();
    _serialController.dispose();
    _locationController.dispose();
    super.dispose();
  }

  void _resetFrom(_SelectLevel level) {
    setState(() {
      if (level == _SelectLevel.customer) {
        _selectedSite = null;
        _selectedGroup = null;
      } else if (level == _SelectLevel.site) {
        _selectedGroup = null;
      }
      _serialController.clear();
      _locationController.clear();
    });
  }

  void _startInspection(DataService data, InspectionTemplateSet templateSet) {
    final unit = data.findOrCreateEquipUnit(
      customerId: _selectedCustomer!.id,
      siteId: _selectedSite!.id,
      groupId: _selectedGroup!.id,
      serialNo: _serialController.text.trim(),
      location: _locationController.text.trim(),
    );
    final session = data.createSession(
      customer: _selectedCustomer!,
      site: _selectedSite,
      group: _selectedGroup!,
      unit: unit,
      templateSet: templateSet,
      inspectorName: _inspectorController.text.trim(),
      swName: _swInspectorController.text.trim(),
      electricName: _electricInspectorController.text.trim(),
    );
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => ChecklistScreen(sessionId: session.id)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final data = context.watch<DataService>();

    final sites = _selectedCustomer == null
        ? <Site>[]
        : data.sitesForCustomer(_selectedCustomer!.id);
    final groups = _selectedSite == null
        ? <EquipGroup>[]
        : data.groupsForSite(_selectedSite!.id);

    // 양식은 (설비군, 고객사) 조합으로 결정. 고객사 전용 양식이 없으면 공통 양식으로 폴백.
    final templateSet = (_selectedGroup == null || _selectedCustomer == null)
        ? null
        : data.templateSetFor(
            _selectedGroup!.id,
            _selectedCustomer!.id,
            siteId: _selectedSite?.id,
          );
    final canStart =
        _selectedCustomer != null &&
        _selectedSite != null &&
        _selectedGroup != null &&
        _serialController.text.trim().isNotEmpty &&
        _inspectorController.text.trim().isNotEmpty;

    return LayoutBuilder(
      builder: (context, constraints) {
        final isDesktop = constraints.maxWidth >= kDesktopBreakpoint;
        if (isDesktop) {
          return _DesktopHomeBody(
            data: data,
            selectedCustomer: _selectedCustomer,
            selectedSite: _selectedSite,
            selectedGroup: _selectedGroup,
            sites: sites,
            groups: groups,
            templateSet: templateSet,
            canStart: canStart,
            inspectorController: _inspectorController,
            swInspectorController: _swInspectorController,
            electricInspectorController: _electricInspectorController,
            serialController: _serialController,
            locationController: _locationController,
            onCustomerChanged: (v) {
              setState(() => _selectedCustomer = v);
              _resetFrom(_SelectLevel.customer);
            },
            onSiteChanged: (v) {
              setState(() => _selectedSite = v);
              _resetFrom(_SelectLevel.site);
            },
            onGroupChanged: (v) {
              setState(() => _selectedGroup = v);
              _resetFrom(_SelectLevel.group);
            },
            onFieldChanged: () => setState(() {}),
            onStart: templateSet == null
                ? null
                : () => _startInspection(data, templateSet),
          );
        }
        return _MobileHomeBody(
          data: data,
          selectedCustomer: _selectedCustomer,
          selectedSite: _selectedSite,
          selectedGroup: _selectedGroup,
          sites: sites,
          groups: groups,
          templateSet: templateSet,
          canStart: canStart,
          inspectorController: _inspectorController,
          swInspectorController: _swInspectorController,
          electricInspectorController: _electricInspectorController,
          serialController: _serialController,
          locationController: _locationController,
          onCustomerChanged: (v) {
            setState(() => _selectedCustomer = v);
            _resetFrom(_SelectLevel.customer);
          },
          onSiteChanged: (v) {
            setState(() => _selectedSite = v);
            _resetFrom(_SelectLevel.site);
          },
          onGroupChanged: (v) {
            setState(() => _selectedGroup = v);
            _resetFrom(_SelectLevel.group);
          },
          onFieldChanged: () => setState(() {}),
          onStart: templateSet == null
              ? null
              : () => _startInspection(data, templateSet),
        );
      },
    );
  }
}

enum _SelectLevel { customer, site, group }

// =====================================================================
// 모바일 레이아웃 (기존 UI를 그대로 유지, 현장 태블릿/폰 회귀 방지용)
// =====================================================================
class _MobileHomeBody extends StatelessWidget {
  final DataService data;
  final Customer? selectedCustomer;
  final Site? selectedSite;
  final EquipGroup? selectedGroup;
  final List<Site> sites;
  final List<EquipGroup> groups;
  final InspectionTemplateSet? templateSet;
  final bool canStart;
  final TextEditingController inspectorController;
  final TextEditingController swInspectorController;
  final TextEditingController electricInspectorController;
  final TextEditingController serialController;
  final TextEditingController locationController;
  final ValueChanged<Customer?> onCustomerChanged;
  final ValueChanged<Site?> onSiteChanged;
  final ValueChanged<EquipGroup?> onGroupChanged;
  final VoidCallback onFieldChanged;
  final VoidCallback? onStart;

  const _MobileHomeBody({
    required this.data,
    required this.selectedCustomer,
    required this.selectedSite,
    required this.selectedGroup,
    required this.sites,
    required this.groups,
    required this.templateSet,
    required this.canStart,
    required this.inspectorController,
    required this.swInspectorController,
    required this.electricInspectorController,
    required this.serialController,
    required this.locationController,
    required this.onCustomerChanged,
    required this.onSiteChanged,
    required this.onGroupChanged,
    required this.onFieldChanged,
    required this.onStart,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        title: const Text('설비 검수 시스템', style: TextStyle(letterSpacing: 0.2)),
        flexibleSpace: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [AppColors.primary, AppColors.primaryLight],
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
            ),
          ),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(2),
          child: Container(height: 2, color: AppColors.accentDark),
        ),
        actions: [
          IconButton(
            tooltip: '검사 이력',
            icon: const Icon(Icons.history),
            onPressed: () => Navigator.of(
              context,
            ).push(MaterialPageRoute(builder: (_) => const HistoryScreen())),
          ),
          IconButton(
            tooltip: '관리자 모드',
            icon: const Icon(Icons.settings),
            onPressed: () => Navigator.of(
              context,
            ).push(MaterialPageRoute(builder: (_) => const AdminHomeScreen())),
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _headerCard(),
              const SizedBox(height: 20),
              _sectionLabel('① 검사 대상 선택'),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: _selectionFormFields(context),
                ),
              ),
              const SizedBox(height: 16),
              if (selectedGroup != null) ...[
                selectionSummaryBadge(
                  customer: selectedCustomer,
                  site: selectedSite,
                  group: selectedGroup,
                  location: locationController.text,
                ),
                const SizedBox(height: 12),
                _templateStatusBanner(),
              ],
              const SizedBox(height: 22),
              _startButton(),
              const SizedBox(height: 26),
              _sectionLabel('최근 검사'),
              const SizedBox(height: 12),
              ...data.sessions
                  .take(3)
                  .map((s) => _recentSessionTile(context, s)),
              if (data.sessions.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 20),
                  child: Center(
                    child: Text(
                      '진행한 검사가 없습니다.',
                      style: TextStyle(color: Colors.grey.shade600),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sectionLabel(String text) => Row(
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
          fontSize: 16,
          fontWeight: FontWeight.w800,
          color: AppColors.primary,
          letterSpacing: 0.2,
        ),
      ),
    ],
  );

  Widget _selectionFormFields(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _dropdownLabel('고객사'),
        DropdownButtonFormField<Customer>(
          initialValue: selectedCustomer,
          hint: const Text('고객사를 선택하세요'),
          items: data.customers
              .map(
                (c) =>
                    DropdownMenuItem(value: c, child: Text(_customerLabel(c))),
              )
              .toList(),
          onChanged: onCustomerChanged,
        ),
        const SizedBox(height: 14),
        _dropdownLabel('사이트(라인)'),
        DropdownButtonFormField<Site>(
          initialValue: selectedSite,
          hint: Text(
            selectedCustomer == null ? '고객사를 먼저 선택하세요' : '사이트(라인)를 선택하세요',
          ),
          items: sites
              .map((s) => DropdownMenuItem(value: s, child: Text(s.name)))
              .toList(),
          onChanged: selectedCustomer == null ? null : onSiteChanged,
        ),
        const SizedBox(height: 14),
        _dropdownLabel('설비군'),
        DropdownButtonFormField<EquipGroup>(
          initialValue: selectedGroup,
          hint: Text(selectedSite == null ? '사이트를 먼저 선택하세요' : '설비군을 선택하세요'),
          items: groups
              .map(
                (g) => DropdownMenuItem(
                  value: g,
                  child: Text(_groupLabel(data, g, selectedCustomer, selectedSite)),
                ),
              )
              .toList(),
          onChanged: selectedSite == null ? null : onGroupChanged,
        ),
        const SizedBox(height: 14),
        _dropdownLabel('호기 (선택)'),
        TextField(
          controller: locationController,
          enabled: selectedGroup != null,
          decoration: InputDecoration(
            hintText: selectedGroup == null
                ? '설비군을 먼저 선택하세요'
                : '호기를 입력하세요 (예: 1호기)',
          ),
        ),
        const SizedBox(height: 14),
        _dropdownLabel('PJT No.'),
        TextField(
          controller: serialController,
          enabled: selectedGroup != null,
          decoration: InputDecoration(
            hintText: selectedGroup == null
                ? '설비군을 먼저 선택하세요'
                : 'PJT No.를 입력하세요 (예: SKRT211013)',
          ),
          onChanged: (_) => onFieldChanged(),
        ),
        // [담당자 다중화] 원본 문서 표지(Test Engineer)와 Summary 표
        // Inspector 열은 제조/SW/전장 담당자가 구분되어 기재되므로, 여기서
        // 3명을 모두 입력받는다. 화면 스크롤을 줄이기 위해 세로로 3칸을
        // 나열하는 대신 "담당자" 라벨 한 줄 아래 3개 입력칸을 가로로 나란히
        // 배치한다. SW/전장은 선택 입력(비워두면 제조 담당자로 자동 대체).
        const SizedBox(height: 14),
        _dropdownLabel('담당자'),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: inspectorController,
                decoration: const InputDecoration(
                  labelText: '제조',
                  hintText: '이름',
                  isDense: true,
                ),
                onChanged: (_) => onFieldChanged(),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: swInspectorController,
                decoration: const InputDecoration(
                  labelText: 'SW',
                  hintText: '이름',
                  isDense: true,
                ),
                onChanged: (_) => onFieldChanged(),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: electricInspectorController,
                decoration: const InputDecoration(
                  labelText: '전장',
                  hintText: '이름',
                  isDense: true,
                ),
                onChanged: (_) => onFieldChanged(),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _templateStatusBanner() {
    return Container(
      decoration: BoxDecoration(
        color: templateSet == null
            ? const Color(0xFFEDEFF3)
            : AppColors.accentSoft.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: templateSet == null
              ? AppColors.na.withValues(alpha: 0.5)
              : AppColors.accentDark.withValues(alpha: 0.5),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  templateSet == null
                      ? Icons.warning_amber
                      : Icons.assignment_turned_in,
                  color: templateSet == null ? AppColors.na : AppColors.primary,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    templateSet == null
                        ? '이 설비군에 등록된 검사 양식이 없습니다. 관리자 모드에서 양식을 등록하세요.'
                        : '적용 양식: ${templateSet!.name}  (총 ${templateSet!.items.length}개 항목)',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: AppColors.primary,
                    ),
                  ),
                ),
              ],
            ),
            if (templateSet != null) ...[
              const SizedBox(height: 10),
              categoryBreakdown(templateSet!.items),
            ],
          ],
        ),
      ),
    );
  }

  Widget _startButton() {
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: ElevatedButton.icon(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          disabledBackgroundColor: Colors.grey.shade300,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: (!canStart || templateSet == null)
                ? BorderSide.none
                : const BorderSide(color: AppColors.accentDark, width: 1.2),
          ),
        ),
        onPressed: (!canStart || templateSet == null) ? null : onStart,
        icon: const Icon(Icons.play_arrow),
        label: const Text(
          '검사 시작',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.3,
          ),
        ),
      ),
    );
  }

  Widget _dropdownLabel(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Text(
      text,
      style: const TextStyle(
        fontWeight: FontWeight.w600,
        fontSize: 13,
        color: Colors.black54,
      ),
    ),
  );

  Widget _headerCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 22),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.primary, AppColors.primaryDark],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppColors.accent.withValues(alpha: 0.35),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.25),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.accent.withValues(alpha: 0.16),
              border: Border.all(
                color: AppColors.accent.withValues(alpha: 0.6),
                width: 1.2,
              ),
            ),
            child: const Icon(
              Icons.fact_check,
              color: AppColors.accent,
              size: 26,
            ),
          ),
          const SizedBox(width: 16),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Inspection Master',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 21,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.3,
                  ),
                ),
                SizedBox(height: 5),
                Text(
                  '고객사·설비군별 맞춤 검수 체크시트',
                  style: TextStyle(
                    color: AppColors.darkTextSecondary,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _recentSessionTile(BuildContext context, InspectionSession s) {
    final bool completed = s.isCompleted;
    final statusColor = completed ? AppColors.ok : AppColors.na;
    return Card(
      margin: const EdgeInsets.only(bottom: 9),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => ChecklistScreen(sessionId: s.id)),
          );
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: statusColor.withValues(alpha: 0.14),
                  border: Border.all(color: statusColor.withValues(alpha: 0.5)),
                ),
                child: Icon(
                  completed ? Icons.check_circle : Icons.pending_actions,
                  color: statusColor,
                  size: 22,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      sessionSummaryLabel(s, data),
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: AppColors.primary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${s.equipSerial}  |  ${s.inspectorName}  |  진행 ${s.doneCount}/${s.totalCount}',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  completed ? '완료' : '진행중',
                  style: TextStyle(
                    color: statusColor,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// [요청 반영] "고객사, 사이트, 설비군, 호기를 각각 적지 말고 'SEC P4D LR
/// 4호기'처럼 한 줄로 간단하게 보여달라"는 요청에 따라, 검사 시작화면에서
/// 선택 중인 항목을 한 줄로 요약해 보여주는 배지. 검사 이력 화면의 제목과
/// 동일한 포맷(selectionSummaryLabel)을 재사용해 중복 로직 없이 일관된
/// 표기를 유지한다.
Widget selectionSummaryBadge({
  required Customer? customer,
  required Site? site,
  required EquipGroup? group,
  required String location,
}) {
  final label = selectionSummaryLabel(
    customerCode: customer?.code,
    siteCode: site?.code,
    groupCode: group?.code,
    location: location,
  );
  if (label.isEmpty) return const SizedBox.shrink();
  return Container(
    width: double.infinity,
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
    decoration: BoxDecoration(
      color: AppColors.primary.withValues(alpha: 0.06),
      borderRadius: BorderRadius.circular(10),
      border: Border.all(color: AppColors.primary.withValues(alpha: 0.25)),
    ),
    child: Row(
      children: [
        const Icon(Icons.label_outline, size: 16, color: AppColors.primary),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            label,
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              color: AppColors.primary,
              fontSize: 14,
            ),
          ),
        ),
      ],
    ),
  );
}

/// 양 레이아웃이 공유하는 카테고리별 항목 개수 뱃지 (Wrap). 모바일/데스크탑
/// 모두에서 동일한 디자인을 쓰도록 톱레벨 함수로 분리.
Widget categoryBreakdown(List<dynamic> items) {
  final counts = <ItemCategory, int>{};
  for (final it in items) {
    final cat = itemCategoryForTemplateId(it.id as String);
    counts[cat] = (counts[cat] ?? 0) + 1;
  }
  final order = [
    ItemCategory.appearance,
    ItemCategory.hw,
    ItemCategory.sw,
    ItemCategory.process,
  ];
  return Wrap(
    spacing: 8,
    runSpacing: 8,
    children: order.where((c) => (counts[c] ?? 0) > 0).map((c) {
      final color = itemCategoryColor(c);
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: color.withValues(alpha: 0.4)),
        ),
        child: Text(
          '${itemCategoryLabel(c)} ${counts[c]}',
          style: TextStyle(
            color: color,
            fontWeight: FontWeight.w700,
            fontSize: 12,
          ),
        ),
      );
    }).toList(),
  );
}

// =====================================================================
// 데스크탑 레이아웃 (모니터/가로 태블릿 전용 전문 대시보드)
// =====================================================================
//
// [요청 반영] "표 양옆 공백이 크고 참고사진이 너무 커... 임원 보고용으로
// 전문적"이라는 기존 요청과 같은 맥락으로, 홈 화면도 모니터/태블릿에서
// 전문적인 업무 시스템처럼 보이도록 좌측 고정 네비게이션(Inspection
// Master 로고 + 홈/검사 시작/검사 이력/양식 관리/설정 메뉴) + 우측
// 메인 콘텐츠(히어로 배너, 퀵 액션 카드 4개, "빠른 검사 시작" 폼과 "최근
// 검사 이력" 테이블을 2열로 나란히 배치)로 구성했다. 데이터/로직은 상위
// HomeScreen의 상태를 그대로 공유하며 변경하지 않는다.
class _DesktopHomeBody extends StatelessWidget {
  final DataService data;
  final Customer? selectedCustomer;
  final Site? selectedSite;
  final EquipGroup? selectedGroup;
  final List<Site> sites;
  final List<EquipGroup> groups;
  final InspectionTemplateSet? templateSet;
  final bool canStart;
  final TextEditingController inspectorController;
  final TextEditingController swInspectorController;
  final TextEditingController electricInspectorController;
  final TextEditingController serialController;
  final TextEditingController locationController;
  final ValueChanged<Customer?> onCustomerChanged;
  final ValueChanged<Site?> onSiteChanged;
  final ValueChanged<EquipGroup?> onGroupChanged;
  final VoidCallback onFieldChanged;
  final VoidCallback? onStart;

  const _DesktopHomeBody({
    required this.data,
    required this.selectedCustomer,
    required this.selectedSite,
    required this.selectedGroup,
    required this.sites,
    required this.groups,
    required this.templateSet,
    required this.canStart,
    required this.inspectorController,
    required this.swInspectorController,
    required this.electricInspectorController,
    required this.serialController,
    required this.locationController,
    required this.onCustomerChanged,
    required this.onSiteChanged,
    required this.onGroupChanged,
    required this.onFieldChanged,
    required this.onStart,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const AppSidebar(selected: AppSection.home),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(28, 24, 28, 32),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _topBar(context),
                    const SizedBox(height: 20),
                    _heroBanner(),
                    const SizedBox(height: 20),
                    _quickActionRow(context),
                    const SizedBox(height: 24),
                    _mainGrid(context),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // [요청 반영] 상단바에 '검사 이력'/'관리자 모드' 아이콘 버튼이 있었으나
  // 좌측 사이드바에 동일한 메뉴가 이미 있어 같은 화면으로 이동하는 버튼이
  // 중복으로 존재했다. 내비게이션은 사이드바로 일원화하고 상단바는 현재
  // 위치를 알려주는 제목만 남긴다.
  Widget _topBar(BuildContext context) {
    return const Text(
      '홈',
      style: TextStyle(
        fontSize: 22,
        fontWeight: FontWeight.w800,
        color: AppColors.primary,
      ),
    );
  }

  Widget _heroBanner() {
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: Container(
        height: 190,
        decoration: const BoxDecoration(
          image: DecorationImage(
            image: AssetImage('assets/images/home_hero_banner.jpg'),
            fit: BoxFit.cover,
          ),
        ),
        child: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: [
                AppColors.primaryDark.withValues(alpha: 0.92),
                AppColors.primaryDark.withValues(alpha: 0.55),
                AppColors.primaryDark.withValues(alpha: 0.15),
              ],
              stops: const [0.0, 0.55, 1.0],
            ),
          ),
          padding: const EdgeInsets.fromLTRB(32, 0, 32, 0),
          alignment: Alignment.centerLeft,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'INSPECTION MASTER',
                style: TextStyle(
                  color: AppColors.accent,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 2.2,
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                '정확한 검수가\n안정적인 장비를 만듭니다.',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 25,
                  fontWeight: FontWeight.w800,
                  height: 1.25,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                '설비별 검사 양식을 확인하고, 빠르고 정확하게 검사를 진행해 보세요.',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.85),
                  fontSize: 13.5,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // [요청 반영] 기존에는 이 4개 카드 중 3개("검사 이력 조회"/"양식 관리"/
  // "관리자 모드")가 왼쪽 사이드바의 메뉴와 완전히 동일한 화면으로 이동하는
  // 버튼이라, 같은 기능으로 가는 버튼이 한 화면 안에 두 군데(사이드바+카드)
  // 겹쳐 보이는 문제가 있었다. 카드의 디자인(아이콘/색상/4개 가로 배치)은
  // 그대로 유지하되, 클릭 시 이동하는 버튼 대신 현재 등록된 데이터 현황을
  // 보여주는 요약 통계 카드로 바꿔 사이드바와 역할이 겹치지 않게 했다.
  Widget _quickActionRow(BuildContext context) {
    final items = <_QuickAction>[
      _QuickAction(
        icon: Icons.assignment_turned_in_outlined,
        iconBg: AppColors.primary,
        title: '검사 시작',
        subtitle: '설비군을 선택하여\n검사를 시작합니다.',
        onTap: null, // 바로 아래 폼에서 바로 진행하므로 별도 네비게이션 없음
      ),
      _QuickAction(
        icon: Icons.history,
        iconBg: AppColors.accentDark,
        title: '${data.sessions.length}건',
        subtitle: '총 검사 이력\n(왼쪽 메뉴에서 조회)',
        onTap: null,
      ),
      _QuickAction(
        icon: Icons.post_add,
        iconBg: AppColors.accentDark,
        title: '${data.groups.length}개',
        subtitle: '등록된 설비군\n(왼쪽 메뉴에서 관리)',
        onTap: null,
      ),
      _QuickAction(
        icon: Icons.apartment,
        iconBg: AppColors.accentDark,
        title: '${data.customers.length}개',
        subtitle: '등록된 고객사\n(왼쪽 메뉴에서 관리)',
        onTap: null,
      ),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final cardWidth = (constraints.maxWidth - 3 * 14) / 4;
        return Wrap(
          spacing: 14,
          runSpacing: 14,
          children: items
              .map(
                (it) => SizedBox(
                  width: cardWidth < 180 ? 180 : cardWidth,
                  child: it,
                ),
              )
              .toList(),
        );
      },
    );
  }

  Widget _mainGrid(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isSplit = constraints.maxWidth >= 760;
        final left = _quickStartCard(context);
        final right = _recentHistoryCard(context);
        if (!isSplit) {
          return Column(children: [left, const SizedBox(height: 16), right]);
        }
        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(flex: 5, child: left),
              const SizedBox(width: 16),
              Expanded(flex: 4, child: right),
            ],
          ),
        );
      },
    );
  }

  Widget _quickStartCard(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _cardTitle(Icons.flash_on, '빠른 검사 시작'),
            const SizedBox(height: 16),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _fieldLabel('고객사'),
                DropdownButtonFormField<Customer>(
                  initialValue: selectedCustomer,
                  hint: const Text('선택하세요'),
                  items: data.customers
                      .map(
                        (c) => DropdownMenuItem(
                          value: c,
                          child: Text(_customerLabel(c)),
                        ),
                      )
                      .toList(),
                  onChanged: onCustomerChanged,
                ),
                const SizedBox(height: 12),
                _fieldLabel('사이트(라인)'),
                DropdownButtonFormField<Site>(
                  initialValue: selectedSite,
                  hint: Text(selectedCustomer == null ? '고객사 먼저 선택' : '선택하세요'),
                  items: sites
                      .map(
                        (s) => DropdownMenuItem(value: s, child: Text(s.name)),
                      )
                      .toList(),
                  onChanged: selectedCustomer == null ? null : onSiteChanged,
                ),
                const SizedBox(height: 12),
                _fieldLabel('설비군'),
                DropdownButtonFormField<EquipGroup>(
                  initialValue: selectedGroup,
                  hint: Text(selectedSite == null ? '사이트 먼저 선택' : '선택하세요'),
                  items: groups
                      .map(
                        (g) => DropdownMenuItem(
                          value: g,
                          child: Text(_groupLabel(data, g, selectedCustomer, selectedSite)),
                        ),
                      )
                      .toList(),
                  onChanged: selectedSite == null ? null : onGroupChanged,
                ),
                const SizedBox(height: 12),
                _fieldLabel('호기 (선택)'),
                TextField(
                  controller: locationController,
                  enabled: selectedGroup != null,
                  decoration: InputDecoration(
                    hintText: selectedGroup == null ? '설비군 먼저 선택' : '예: 1호기',
                  ),
                  onChanged: (_) => onFieldChanged(),
                ),
                const SizedBox(height: 12),
                _fieldLabel('PJT No.'),
                TextField(
                  controller: serialController,
                  enabled: selectedGroup != null,
                  decoration: InputDecoration(
                    hintText: selectedGroup == null
                        ? '설비군 먼저 선택'
                        : '예: SKRT211013',
                  ),
                  onChanged: (_) => onFieldChanged(),
                ),
                // [담당자 다중화] 화면 스크롤을 줄이기 위해 세로로 3칸을
                // 나열하는 대신 "담당자" 라벨 한 줄 아래 3개 입력칸을 가로로
                // 나란히 배치한다. SW/전장은 선택 입력(비워두면 제조 담당자로
                // 자동 대체).
                const SizedBox(height: 12),
                _fieldLabel('담당자'),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: inspectorController,
                        decoration: const InputDecoration(
                          labelText: '제조',
                          hintText: '이름',
                          isDense: true,
                        ),
                        onChanged: (_) => onFieldChanged(),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: swInspectorController,
                        decoration: const InputDecoration(
                          labelText: 'SW',
                          hintText: '이름',
                          isDense: true,
                        ),
                        onChanged: (_) => onFieldChanged(),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: electricInspectorController,
                        decoration: const InputDecoration(
                          labelText: '전장',
                          hintText: '이름',
                          isDense: true,
                        ),
                        onChanged: (_) => onFieldChanged(),
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 18),
            if (selectedGroup != null) ...[
              selectionSummaryBadge(
                customer: selectedCustomer,
                site: selectedSite,
                group: selectedGroup,
                location: locationController.text,
              ),
              const SizedBox(height: 12),
              _templateStatusBanner(),
              const SizedBox(height: 16),
            ],
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  disabledBackgroundColor: Colors.grey.shade300,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                onPressed: (!canStart || templateSet == null) ? null : onStart,
                icon: const Icon(Icons.play_arrow),
                label: const Text(
                  '검사 시작하기',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _templateStatusBanner() {
    return Container(
      decoration: BoxDecoration(
        color: templateSet == null
            ? const Color(0xFFEDEFF3)
            : AppColors.accentSoft.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: templateSet == null
              ? AppColors.na.withValues(alpha: 0.5)
              : AppColors.accentDark.withValues(alpha: 0.5),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  templateSet == null
                      ? Icons.warning_amber
                      : Icons.assignment_turned_in,
                  color: templateSet == null ? AppColors.na : AppColors.primary,
                  size: 20,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    templateSet == null
                        ? '이 설비군에 등록된 검사 양식이 없습니다.'
                        : '적용 양식: ${templateSet!.name} (총 ${templateSet!.items.length}개 항목)',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: AppColors.primary,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ),
            if (templateSet != null) ...[
              const SizedBox(height: 10),
              categoryBreakdown(templateSet!.items),
            ],
          ],
        ),
      ),
    );
  }

  // [요청 반영] 기존 "최근 검사 이력" 테이블(왼쪽 메뉴의 "검사 이력"과 역할이
  // 겹침) 대신, 좌측 입력 폼(고객사/사이트/설비군/PJT No./작업자명)의 값이
  // 바뀔 때마다 실시간으로 함께 바뀌는 "문서 표지 미리보기" 카드로 교체한다.
  // 실제 PDF/Word 출력물의 표지 페이지(_coverPage, document_export_service.dart
  // originHeaderBlock+coverRow 와 동일 레이아웃: 상단 3행 머리글 표 + 중앙
  // 타이틀 + 6행 정보표)를 그대로 재현해, 작업자가 검사 시작 전에 최종
  // 문서가 어떻게 출력될지 미리 확인할 수 있게 한다.
  Widget _recentHistoryCard(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _cardTitle(Icons.description_outlined, '문서 표지 미리보기'),
            const SizedBox(height: 4),
            Text(
              '왼쪽 항목을 입력하면 PDF/Word 표지가 아래에 바로 반영됩니다.',
              style: TextStyle(fontSize: 11.5, color: Colors.grey.shade600),
            ),
            const SizedBox(height: 14),
            Expanded(
              child: _CoverPreview(
                customerName: selectedCustomer?.name ?? '',
                equipModel: selectedGroup?.name ?? '',
                equipSerial: serialController.text.trim(),
                // [담당자 다중화] 실제 표지(Test Engineer)와 동일하게 제조/SW/
                // 전장 담당자 중 입력된 이름만 콤마로 나열해 미리보기에도
                // 그대로 반영한다.
                inspectorName: {
                  inspectorController.text.trim(),
                  swInspectorController.text.trim(),
                  electricInspectorController.text.trim(),
                }.where((n) => n.isNotEmpty).join(','),
                // [요청 반영, Rev. 관리 A안] 미리보기도 실제 PDF/Word와 동일하게
                // 선택된 양식의 최신 개정 이력을 반영한다(없으면 null → 기본값 폴백).
                revisionLabel: templateSet?.latestRevisionLabel,
              ),
            ),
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

  Widget _fieldLabel(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 5),
    child: Text(
      text,
      style: const TextStyle(
        fontWeight: FontWeight.w600,
        fontSize: 12.5,
        color: Colors.black54,
      ),
    ),
  );
}

/// 실제 PDF/Word 표지(문서_export_service.dart의 originHeaderBlock +
/// coverRow 레이아웃)를 A4 용지 비율(1:√2)로 축소 재현한 미리보기.
/// 종이처럼 흰 배경 + 그림자를 주고, 상단 3행 머리글 표 → 중앙 타이틀 →
/// 하단 6행 정보표 순서를 그대로 따른다. 전달되는 값이 비어 있으면
/// 실제 출력과 동일하게 빈 칸으로 표시된다(가짜 placeholder 텍스트 없음).
class _CoverPreview extends StatelessWidget {
  final String customerName;
  final String equipModel;
  final String equipSerial;
  final String inspectorName;
  // [요청 반영, Rev. 관리 A안] 선택된 양식(InspectionTemplateSet)의 최신 개정
  // 이력 라벨. null이면 기본값(kDefaultRevisionLabel)으로 폴백한다.
  final String? revisionLabel;

  const _CoverPreview({
    required this.customerName,
    required this.equipModel,
    required this.equipSerial,
    required this.inspectorName,
    this.revisionLabel,
  });

  static const _originGrey = Color(0xFF606060);
  static const _originBlue = Color(0xFF1F497D);
  static const _originBorder = Color(0xFF000000);

  // [요청 반영] 표지 제목/공정 라벨은 실제 PDF/Word와 동일하게
  // equipModel(=선택된 설비군 이름)에 따라 동적으로 결정한다
  // (equip_cover_label.dart, document_export_service.dart/docx_builder.dart와
  // 로직 공유).
  EquipCoverLabel get _coverLabel => resolveEquipCoverLabel(equipModel);

  // 디자인 기준 캔버스 크기(A4 210:297 비율). 내부 요소(폰트 크기, 패딩
  // 등)는 전부 이 고정 캔버스 기준으로 그려지며, build()에서 FittedBox로
  // 실제 카드 크기만큼 확대/축소해 표시한다. 이렇게 하면 카드가 커질수록
  // (모니터 등) 글자도 함께 커져 실제 "종이" 미리보기처럼 꽉 차게 보이고,
  // 작아져도(좁은 화면) 비율이 깨지지 않는다.
  static const double _canvasWidth = 420;
  static const double _canvasHeight = 594;

  // [비율 불일치 수정] 실제 PDF(document_export_service.dart의 표지 페이지,
  // PdfPageFormat.a4 = 595.28pt 폭)에 쓰인 글자 크기·여백·테두리 값을 그대로
  // 이 캔버스 폭(420px) 기준으로 축소 변환해 사용한다. 이렇게 모든 수치를
  // 하나의 배율로 환산하면 실제 출력물과 글자 크기 "비율"이 정확히 일치해,
  // 미리보기가 실제 PDF/Word 표지를 그대로 축소한 것처럼 보인다.
  static const double _scale = _canvasWidth / 595.28;
  double _px(double pt) => pt * _scale;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: FittedBox(
        fit: BoxFit.contain,
        child: SizedBox(
          width: _canvasWidth,
          height: _canvasHeight,
          // [요청 반영] 미리보기 글자체를 실제 Word/PDF 산출물과 동일하게
          // 맞추기 위해, 실제 문서 생성에 쓰이는 NotoSansKR(docx는 맑은 고딕을
          // 쓰지만 웹폰트로 번들되어 있지 않아, PDF 생성에 이미 쓰이는
          // NotoSansKR을 재사용)을 이 미리보기 전체의 기본 폰트로 지정한다.
          // 아래 모든 Text는 자신의 style에서 fontFamily를 지정하지 않으므로
          // 이 DefaultTextStyle의 폰트를 그대로 물려받는다.
          child: DefaultTextStyle.merge(
            style: const TextStyle(fontFamily: 'NotoSansKR'),
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border.all(color: Colors.grey.shade300),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.12),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              padding: EdgeInsets.fromLTRB(_px(28), _px(20), _px(28), _px(24)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _headerTable(),
                  SizedBox(height: _px(40)),
                  _titleBlock(),
                  SizedBox(height: _px(60)),
                  _infoTable(),
                  const Spacer(),
                  Center(
                    child: Text(
                      'AP SYSTEMS Corporation',
                      style: TextStyle(fontSize: _px(14), color: Colors.black),
                    ),
                  ),
                  SizedBox(height: _px(24)),
                  _footerBar(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _hdrCell(
    String text, {
    bool grey = false,
    bool bold = false,
    Color? color,
    bool showRight = true,
    bool showBottom = true,
    double fontSize = 9, // 원본 PDF 기본값(originHdrCell)과 동일
  }) {
    return Container(
      height: _px(20),
      alignment: Alignment.center,
      padding: EdgeInsets.symmetric(horizontal: _px(4)),
      decoration: BoxDecoration(
        color: grey ? _originGrey : null,
        border: Border(
          right: showRight
              ? BorderSide(color: _originBorder, width: _px(0.6))
              : BorderSide.none,
          bottom: showBottom
              ? BorderSide(color: _originBorder, width: _px(0.6))
              : BorderSide.none,
        ),
      ),
      child: Text(
        text,
        textAlign: TextAlign.center,
        maxLines: 1,
        overflow: TextOverflow.clip,
        style: TextStyle(
          fontSize: _px(fontSize),
          fontWeight: (bold || grey) ? FontWeight.w700 : FontWeight.w400,
          color: color ?? (grey ? Colors.white : Colors.black),
        ),
      ),
    );
  }

  Widget _headerTable() {
    return Container(
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(color: _originBorder, width: _px(0.6)),
          left: BorderSide(color: _originBorder, width: _px(0.6)),
          right: BorderSide(color: _originBorder, width: _px(0.6)),
        ),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                flex: 440,
                child: _hdrCell('INSPECTION CHECK SHEET', fontSize: 11),
              ),
              Expanded(
                flex: 111,
                child: _hdrCell('Page', grey: true, bold: true, fontSize: 10),
              ),
              Expanded(
                flex: 135,
                child: _hdrCell('1 / 1', showRight: false, fontSize: 10),
              ),
            ],
          ),
          Row(
            children: [
              Expanded(
                flex: 94,
                child: _hdrCell('SITE', grey: true, bold: true),
              ),
              Expanded(flex: 123, child: _hdrCell(customerName)),
              Expanded(
                flex: 87,
                child: _hdrCell('Equip. No.', grey: true, bold: true),
              ),
              Expanded(
                flex: 136,
                child: _hdrCell(equipSerial, bold: true, color: _originBlue),
              ),
              Expanded(
                flex: 111,
                child: _hdrCell('Serial Number', grey: true, bold: true),
              ),
              Expanded(
                flex: 135,
                child: _hdrCell('Equip. No.와 동일', bold: true, showRight: false),
              ),
            ],
          ),
          Row(
            children: [
              Expanded(
                flex: 94,
                child: _hdrCell(
                  'Fab-In',
                  grey: true,
                  bold: true,
                  showBottom: false,
                ),
              ),
              Expanded(flex: 123, child: _hdrCell('', showBottom: false)),
              Expanded(
                flex: 87,
                child: _hdrCell(
                  'H/W Setup',
                  grey: true,
                  bold: true,
                  showBottom: false,
                ),
              ),
              Expanded(flex: 136, child: _hdrCell('', showBottom: false)),
              Expanded(
                flex: 111,
                child: _hdrCell(
                  'Process Setup',
                  grey: true,
                  bold: true,
                  showBottom: false,
                ),
              ),
              Expanded(
                flex: 135,
                child: _hdrCell('', showRight: false, showBottom: false),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _titleBlock() {
    // [요청 반영] 왼쪽에서 설비군이 선택되지 않은 상태(equipModel이 빈 값)라면
    // "RTP-12LR" 같은 기본값을 임의로 보여주지 않고, 제목/공정명 칸을 비워둔다.
    // resolveEquipCoverLabel() 자체는 PDF/Word 내보내기(document_export_service.dart,
    // docx_builder.dart)에서도 공유해서 쓰므로 함수 자체는 건드리지 않고, 이
    // 미리보기 화면에서만 선택 여부를 따로 확인한다.
    final hasSelection = equipModel.isNotEmpty;
    return Column(
      children: [
        Text(
          hasSelection ? _coverLabel.fullTitle : '',
          style: TextStyle(
            fontSize: _px(26),
            fontWeight: FontWeight.w800,
            color: Colors.black,
          ),
        ),
        SizedBox(height: _px(4)),
        Container(
          padding: EdgeInsets.only(bottom: _px(2)),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(color: Colors.black, width: _px(1)),
            ),
          ),
          child: Text(
            'INSPECTION CHECK SHEET',
            style: TextStyle(
              fontSize: _px(24),
              fontWeight: FontWeight.w800,
              color: Colors.black,
            ),
          ),
        ),
        // [요청 반영] LR/LPRR/RPNA/LR2 등 공정명이 지정된 설비군만 "(OOO 공정용)"
        // 줄을 보여주고, MP/MPn/LPO 등 공정명이 없는 설비군은 실제 PDF/Word
        // 출력과 동일하게 이 줄의 공간 자체를 접는다(equip_cover_label.dart:
        // kGroupProcessLabels에 없으면 process=null).
        if (hasSelection && _coverLabel.process != null) ...[
          SizedBox(height: _px(8)),
          Text(
            _coverLabel.processLabelText,
            style: TextStyle(fontSize: _px(14), color: Colors.black),
          ),
        ],
      ],
    );
  }

  Widget _infoRow(
    String label,
    String value, {
    Color? valueColor,
    bool valueBold = false,
    bool isLast = false,
  }) {
    return Container(
      decoration: BoxDecoration(
        border: Border(
          bottom: isLast
              ? BorderSide.none
              : BorderSide(color: Colors.grey.shade400, width: _px(0.6)),
        ),
      ),
      padding: EdgeInsets.symmetric(vertical: _px(10), horizontal: _px(4)),
      child: Row(
        children: [
          SizedBox(
            width: _px(140),
            child: Text(
              label,
              style: TextStyle(
                fontSize: _px(11),
                fontWeight: FontWeight.w800,
                color: _originBlue,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: _px(11),
                fontWeight: valueBold ? FontWeight.w800 : FontWeight.w400,
                color: valueColor ?? Colors.black,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  Widget _infoTable() {
    final model = equipModel.isNotEmpty ? equipModel : '';
    return Container(
      margin: EdgeInsets.symmetric(horizontal: _px(40)),
      decoration: BoxDecoration(
        border: Border.all(color: Colors.black, width: _px(0.8)),
      ),
      child: Column(
        children: [
          _infoRow('Equipment Model', model),
          _infoRow(
            'Serial No',
            'Equip. No와 동일',
            valueColor: _originBlue,
            valueBold: true,
          ),
          _infoRow('Equipment Number', equipSerial),
          _infoRow('Customer Site', customerName),
          _infoRow('Test Engineer', inspectorName),
          _infoRow('Fab-In', '', isLast: true),
        ],
      ),
    );
  }

  Widget _footerBar() {
    return Column(
      children: [
        Divider(color: Colors.grey.shade400, thickness: _px(0.6), height: 1),
        SizedBox(height: _px(4)),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              (revisionLabel != null && revisionLabel!.isNotEmpty)
                  ? revisionLabel!
                  : kDefaultRevisionLabel,
              style: TextStyle(fontSize: _px(8), color: Colors.grey.shade600),
            ),
            Text(
              'AP SYSTEMS Corporation',
              style: TextStyle(
                fontSize: _px(8),
                fontWeight: FontWeight.w800,
                color: AppColors.primary,
              ),
            ),
            Text(
              // [요청 반영] 바닥글 우측에는 표지 상단 제목과 동일한
              // "KORONA™ RTP-12xx" 문구가 나와야 한다(사용자 스크린샷 기준,
              // PDF/Word와 동일 기준). equipModel(설비군 이름) 원문이 아니라
              // _coverLabel.fullTitle을 사용한다.
              _coverLabel.fullTitle,
              style: TextStyle(fontSize: _px(8), color: Colors.grey.shade600),
            ),
          ],
        ),
      ],
    );
  }
}

class _QuickAction extends StatelessWidget {
  final IconData icon;
  final Color iconBg;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  const _QuickAction({
    required this.icon,
    required this.iconBg,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final highlighted = iconBg == AppColors.primary;
    return Card(
      color: highlighted ? AppColors.primary : AppColors.surface,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: highlighted
                      ? Colors.white.withValues(alpha: 0.18)
                      : iconBg.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  icon,
                  color: highlighted ? Colors.white : iconBg,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                        color: highlighted ? Colors.white : AppColors.primary,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 11,
                        height: 1.3,
                        color: highlighted
                            ? Colors.white.withValues(alpha: 0.75)
                            : Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
              ),
              if (onTap != null)
                Icon(
                  Icons.chevron_right,
                  size: 18,
                  color: highlighted ? Colors.white70 : Colors.grey.shade400,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

// 사이드바는 lib/widgets/app_shell.dart의 AppSidebar로 공용화되어
// 검사 이력/양식 관리/사이트·고객사·설비 호기 관리/관리자 모드 화면과
// 디자인을 완전히 동일하게 공유한다 (중복 정의 제거).
