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
  EquipUnit? _selectedUnit;
  final _inspectorController = TextEditingController();

  @override
  void dispose() {
    _inspectorController.dispose();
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
    final units = (_selectedSite == null || _selectedGroup == null)
        ? <EquipUnit>[]
        : data.unitsForSiteAndGroup(_selectedSite!.id, _selectedGroup!.id);

    // 양식은 (설비군, 고객사) 조합으로 결정. 고객사 전용 양식이 없으면 공통 양식으로 폴백.
    final templateSet = (_selectedGroup == null || _selectedCustomer == null)
        ? null
        : data.templateSetFor(_selectedGroup!.id, _selectedCustomer!.id);
    final canStart =
        _selectedCustomer != null &&
        _selectedSite != null &&
        _selectedGroup != null &&
        _selectedUnit != null &&
        _inspectorController.text.trim().isNotEmpty;

    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        title: const Text('설비 검수 시스템'),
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
              const SizedBox(height: 16),
              const Text(
                '① 검사 대상 선택',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 10),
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
                            _selectedUnit = null;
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
                                  _selectedUnit = null;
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
                            : (v) {
                                setState(() {
                                  _selectedGroup = v;
                                  _selectedUnit = null;
                                });
                              },
                      ),
                      const SizedBox(height: 14),
                      _dropdownLabel('설비 호기'),
                      DropdownButtonFormField<EquipUnit>(
                        initialValue: _selectedUnit,
                        hint: Text(
                          _selectedGroup == null
                              ? '설비군을 먼저 선택하세요'
                              : '설비 호기를 선택하세요',
                        ),
                        items: units
                            .map(
                              (u) => DropdownMenuItem(
                                value: u,
                                child: Text(
                                  '${u.serialNo}  (${u.location.isEmpty ? "-" : u.location})',
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: _selectedGroup == null
                            ? null
                            : (v) => setState(() => _selectedUnit = v),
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
                Card(
                  color: templateSet == null
                      ? Colors.orange.shade50
                      : Colors.blue.shade50,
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
                                  ? Colors.orange
                                  : AppColors.primary,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                templateSet == null
                                    ? '이 설비군에 등록된 검사 양식이 없습니다. 관리자 모드에서 양식을 등록하세요.'
                                    : '적용 양식: ${templateSet.name}  (총 ${templateSet.items.length}개 항목)',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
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
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: (!canStart || templateSet == null)
                      ? null
                      : () {
                          final session = data.createSession(
                            customer: _selectedCustomer!,
                            site: _selectedSite,
                            group: _selectedGroup!,
                            unit: _selectedUnit!,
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
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
              const SizedBox(height: 24),
              const Text(
                '최근 검사',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 10),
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
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.primary, AppColors.primaryDark],
        ),
        borderRadius: BorderRadius.circular(14),
      ),
      child: const Row(
        children: [
          Icon(Icons.fact_check, color: Colors.white, size: 36),
          SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Inspection Master',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  '고객사·설비군별 맞춤 검수 체크시트',
                  style: TextStyle(color: Colors.white70, fontSize: 13),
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
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => ChecklistScreen(sessionId: s.id)),
          );
        },
        leading: CircleAvatar(
          backgroundColor: completed
              ? AppColors.ok.withValues(alpha: 0.15)
              : Colors.orange.withValues(alpha: 0.15),
          child: Icon(
            completed ? Icons.check_circle : Icons.pending_actions,
            color: completed ? AppColors.ok : Colors.orange,
          ),
        ),
        title: Text(
          '${s.customerName} · ${s.groupName}',
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Text(
          '${s.equipSerial}  |  ${s.inspectorName}  |  진행 ${s.doneCount}/${s.totalCount}',
        ),
        trailing: Text(
          completed ? '완료' : '진행중',
          style: TextStyle(
            color: completed ? AppColors.ok : Colors.orange,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}
