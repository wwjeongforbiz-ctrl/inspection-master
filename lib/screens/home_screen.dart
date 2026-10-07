import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/customer.dart';
import '../models/site.dart';
import '../models/equip.dart';
import '../services/data_service.dart';
import '../theme/app_theme.dart';
import '../utils/item_category.dart';
import 'checklist_screen.dart';
import 'history_screen.dart';
import 'admin/admin_home_screen.dart';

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
  final _serialController = TextEditingController();
  final _locationController = TextEditingController();

  @override
  void dispose() {
    _inspectorController.dispose();
    _serialController.dispose();
    _locationController.dispose();
    super.dispose();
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
        : data.templateSetFor(_selectedGroup!.id, _selectedCustomer!.id);
    final canStart =
        _selectedCustomer != null &&
        _selectedSite != null &&
        _selectedGroup != null &&
        _serialController.text.trim().isNotEmpty &&
        _inspectorController.text.trim().isNotEmpty;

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
              Row(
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
                  const Text(
                    '① 검사 대상 선택',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: AppColors.primary,
                      letterSpacing: 0.2,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _dropdownLabel('고객사'),
                      DropdownButtonFormField<Customer>(
                        initialValue: _selectedCustomer,
                        hint: const Text('고객사를 선택하세요'),
                        items: data.customers
                            .map(
                              (c) => DropdownMenuItem(
                                value: c,
                                child: Text(c.name),
                              ),
                            )
                            .toList(),
                        onChanged: (v) {
                          setState(() {
                            _selectedCustomer = v;
                            _selectedSite = null;
                            _selectedGroup = null;
                            _serialController.clear();
                            _locationController.clear();
                          });
                        },
                      ),
                      const SizedBox(height: 14),
                      _dropdownLabel('사이트(라인)'),
                      DropdownButtonFormField<Site>(
                        initialValue: _selectedSite,
                        hint: Text(
                          _selectedCustomer == null
                              ? '고객사를 먼저 선택하세요'
                              : '사이트(라인)를 선택하세요',
                        ),
                        items: sites
                            .map(
                              (s) => DropdownMenuItem(
                                value: s,
                                child: Text(s.name),
                              ),
                            )
                            .toList(),
                        onChanged: _selectedCustomer == null
                            ? null
                            : (v) {
                                setState(() {
                                  _selectedSite = v;
                                  _selectedGroup = null;
                                  _serialController.clear();
                                  _locationController.clear();
                                });
                              },
                      ),
                      const SizedBox(height: 14),
                      _dropdownLabel('설비군'),
                      DropdownButtonFormField<EquipGroup>(
                        initialValue: _selectedGroup,
                        hint: Text(
                          _selectedSite == null
                              ? '사이트를 먼저 선택하세요'
                              : '설비군을 선택하세요',
                        ),
                        items: groups
                            .map(
                              (g) => DropdownMenuItem(
                                value: g,
                                child: Text(g.name),
                              ),
                            )
                            .toList(),
                        onChanged: _selectedSite == null
                            ? null
                            : (v) => setState(() {
                                _selectedGroup = v;
                                _serialController.clear();
                                _locationController.clear();
                              }),
                      ),
                      const SizedBox(height: 14),
                      _dropdownLabel('호기 (선택)'),
                      TextField(
                        controller: _locationController,
                        enabled: _selectedGroup != null,
                        decoration: InputDecoration(
                          hintText: _selectedGroup == null
                              ? '설비군을 먼저 선택하세요'
                              : '호기를 입력하세요 (예: 1호기)',
                        ),
                      ),
                      const SizedBox(height: 14),
                      _dropdownLabel('PJT No.'),
                      TextField(
                        controller: _serialController,
                        enabled: _selectedGroup != null,
                        decoration: InputDecoration(
                          hintText: _selectedGroup == null
                              ? '설비군을 먼저 선택하세요'
                              : 'PJT No.를 입력하세요 (예: SKRT211013)',
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                      const SizedBox(height: 14),
                      _dropdownLabel('작업자명'),
                      TextField(
                        controller: _inspectorController,
                        decoration: const InputDecoration(
                          hintText: '작업자 이름을 입력하세요',
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              if (_selectedGroup != null)
                Container(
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
                              color: templateSet == null
                                  ? AppColors.na
                                  : AppColors.primary,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                templateSet == null
                                    ? '이 설비군에 등록된 검사 양식이 없습니다. 관리자 모드에서 양식을 등록하세요.'
                                    : '적용 양식: ${templateSet.name}  (총 ${templateSet.items.length}개 항목)',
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
                          _categoryBreakdown(templateSet.items),
                        ],
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: 22),
              SizedBox(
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
                          : const BorderSide(
                              color: AppColors.accentDark,
                              width: 1.2,
                            ),
                    ),
                  ),
                  onPressed: (!canStart || templateSet == null)
                      ? null
                      : () {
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
                          );
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) =>
                                  ChecklistScreen(sessionId: session.id),
                            ),
                          );
                        },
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
              ),
              const SizedBox(height: 26),
              Row(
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
                  const Text(
                    '최근 검사',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: AppColors.primary,
                      letterSpacing: 0.2,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              ...data.sessions.take(3).map((s) => _recentSessionTile(s, data)),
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

  Widget _categoryBreakdown(List<dynamic> items) {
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

  Widget _recentSessionTile(dynamic s, DataService data) {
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
                      '${s.customerName} · ${s.groupName}',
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
