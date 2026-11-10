import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../../models/customer.dart';
import '../../models/equip.dart';
import '../../models/site.dart';
import '../../services/data_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/customer_order.dart';
import '../../utils/group_order.dart';
import '../../widgets/app_shell.dart';
import '../../widgets/responsive_layout.dart';

/// 고객사·사이트(라인)·설비군 통합 관리 화면.
///
/// [요청 반영] 기존에는 "고객사 관리"/"사이트 관리"(+양식 관리 화면 안의
/// 설비군 목록)가 각각 별도 화면으로 나뉘어 있어, 새 고객사를 등록하고 그
/// 하위 사이트/설비군까지 연결하려면 화면을 여러 번 옮겨 다녀야 했다. 이
/// 화면은 고객사 → 사이트 → 설비군을 3단 컬럼(드릴다운)으로 한 화면에
/// 모아, 고객사를 고르면 그 고객사의 사이트만, 사이트를 고르면 그 사이트에
/// 설비 호기가 등록된 설비군만 필터링되어 보이도록 한다. 추가/수정/삭제
/// 로직은 DataService의 기존 addCustomer/updateCustomer/deleteCustomer,
/// addSite/updateSite/deleteSite 메서드를 그대로 재사용하며 중복 구현하지
/// 않는다(설비군 추가/수정/삭제는 양식과 묶여 있어 기존처럼 "양식 관리"
/// 화면에서 하도록 안내만 추가한다).
class OrgManageScreen extends StatefulWidget {
  const OrgManageScreen({super.key});

  @override
  State<OrgManageScreen> createState() => _OrgManageScreenState();
}

class _OrgManageScreenState extends State<OrgManageScreen> {
  String? _selectedCustomerId;
  String? _selectedSiteId;

  @override
  Widget build(BuildContext context) {
    final data = context.watch<DataService>();
    final customers = data.customers;

    // 선택된 고객사가 삭제되었거나 아직 선택이 없으면 첫 고객사를 기본
    // 선택한다(완전히 비어있을 때만 null 유지).
    if (_selectedCustomerId == null ||
        !customers.any((c) => c.id == _selectedCustomerId)) {
      _selectedCustomerId = customers.isEmpty ? null : customers.first.id;
      _selectedSiteId = null;
    }
    final sitesOfCustomer = _selectedCustomerId == null
        ? const <Site>[]
        : data.sitesForCustomer(_selectedCustomerId!);
    if (_selectedSiteId == null ||
        !sitesOfCustomer.any((s) => s.id == _selectedSiteId)) {
      _selectedSiteId = sitesOfCustomer.isEmpty ? null : sitesOfCustomer.first.id;
    }
    final groupsOfSite = _selectedSiteId == null
        ? const <EquipGroup>[]
        : sortGroupsCanonical(data.groupsForSite(_selectedSiteId!));

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= kWideScreenBreakpoint;
        final body = isWide
            ? _wideBody(context, data, customers, sitesOfCustomer, groupsOfSite)
            : _mobileBody(context, data, customers, sitesOfCustomer, groupsOfSite);

        if (isWide) {
          return DesktopScaffold(
            selected: AppSection.org,
            title: '고객사·사이트·설비군 관리',
            actions: [
              IconButton(
                tooltip: '고객사 추가',
                icon: const Icon(Icons.add, color: AppColors.primary),
                onPressed: () => _addCustomer(context, data),
              ),
            ],
            body: DesktopBody(maxWidth: 1100, child: body),
          );
        }
        return Scaffold(
          appBar: AppBar(
            title: const Text('고객사·사이트·설비군 관리'),
            actions: [
              IconButton(
                tooltip: '고객사 추가',
                icon: const Icon(Icons.add),
                onPressed: () => _addCustomer(context, data),
              ),
            ],
          ),
          body: SafeArea(child: body),
        );
      },
    );
  }

  // ---------------- 넓은 화면: 3단 컬럼 드릴다운 ----------------
  Widget _wideBody(
    BuildContext context,
    DataService data,
    List<Customer> customers,
    List<Site> sitesOfCustomer,
    List<EquipGroup> groupsOfSite,
  ) {
    final selectedCustomer = _selectedCustomerId == null
        ? null
        : data.customerById(_selectedCustomerId!);
    final selectedSite = _selectedSiteId == null
        ? null
        : data.siteById(_selectedSiteId!);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            _summaryStat('고객사', '${data.customers.length}'),
            const SizedBox(width: 20),
            _summaryStat('사이트/라인', '${data.sites.length}'),
            const SizedBox(width: 20),
            _summaryStat('설비군', '${data.groups.length}'),
          ],
        ),
        const SizedBox(height: 16),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _column(
                  title: '고객사',
                  icon: Icons.apartment,
                  addLabel: '+ 고객사 추가',
                  onAdd: () => _addCustomer(context, data),
                  children: [
                    for (final c in customers)
                      _rowTile(
                        label: c.name,
                        orderLabel: customerOrderLabelForCode(c.code),
                        selected: c.id == _selectedCustomerId,
                        trailingChevron: true,
                        onTap: () => setState(() {
                          _selectedCustomerId = c.id;
                          _selectedSiteId = null;
                        }),
                        onEdit: () => _editCustomer(context, data, c),
                        onDelete: () => _deleteCustomer(context, data, c),
                      ),
                    if (customers.isEmpty)
                      _emptyHint('등록된 고객사가 없습니다.'),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _column(
                  title: '사이트 / 라인',
                  icon: Icons.location_on_outlined,
                  addLabel: '+ 사이트 추가',
                  addEnabled: selectedCustomer != null,
                  onAdd: selectedCustomer == null
                      ? null
                      : () => _addSite(context, data, selectedCustomer),
                  children: [
                    if (selectedCustomer == null)
                      _emptyHint('먼저 고객사를 선택하세요.')
                    else ...[
                      for (final s in sitesOfCustomer)
                        _rowTile(
                          label: s.name,
                          selected: s.id == _selectedSiteId,
                          trailingChevron: true,
                          onTap: () => setState(() => _selectedSiteId = s.id),
                          onEdit: () =>
                              _editSite(context, data, selectedCustomer, s),
                          onDelete: () => _deleteSite(context, data, s),
                        ),
                      if (sitesOfCustomer.isEmpty)
                        _emptyHint('등록된 사이트가 없습니다.'),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _column(
                  title: '설비군',
                  icon: Icons.precision_manufacturing,
                  addLabel: '+ 설비군 연결(양식 관리)',
                  addEnabled: selectedSite != null,
                  onAdd: selectedSite == null
                      ? null
                      : () => _goToTemplateManage(context),
                  children: [
                    if (selectedSite == null)
                      _emptyHint('먼저 사이트를 선택하세요.')
                    else ...[
                      for (final g in groupsOfSite)
                        _rowTile(
                          label: g.name,
                          orderLabel: groupOrderLabelForCode(g.code),
                          selected: false,
                          trailingCheck: true,
                        ),
                      if (groupsOfSite.isEmpty)
                        _emptyHint(
                          '이 사이트에 설비 호기가 등록된 설비군이 없습니다.\n'
                          '설비군 추가/검사 양식 설정은 "양식 관리"에서 할 수 있습니다.',
                        ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        _selectedInfoCard(selectedCustomer, selectedSite, groupsOfSite),
      ],
    );
  }

  Widget _summaryStat(String label, String value) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
      const SizedBox(height: 2),
      Text(
        value,
        style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
      ),
    ],
  );

  Widget _column({
    required String title,
    required IconData icon,
    required String addLabel,
    required List<Widget> children,
    VoidCallback? onAdd,
    bool addEnabled = true,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
            child: Row(
              children: [
                Icon(icon, size: 16, color: AppColors.primary),
                const SizedBox(width: 6),
                Text(
                  title,
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(children: children),
          ),
          const SizedBox(height: 4),
          if (onAdd != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
              child: Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: addEnabled ? onAdd : null,
                  child: Text(addLabel),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _rowTile({
    required String label,
    required bool selected,
    String? orderLabel,
    VoidCallback? onTap,
    VoidCallback? onEdit,
    VoidCallback? onDelete,
    bool trailingChevron = false,
    bool trailingCheck = false,
  }) {
    return InkWell(
      onTap: onTap,
      child: Container(
        color: selected ? AppColors.selectedBg : null,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: [
            if (orderLabel != null && orderLabel.isNotEmpty) ...[
              Text(
                orderLabel,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: selected ? AppColors.primary : Colors.grey.shade400,
                ),
              ),
              const SizedBox(width: 6),
            ],
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  color: selected ? AppColors.primary : Colors.black87,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (onEdit != null)
              IconButton(
                tooltip: '수정',
                icon: const Icon(Icons.edit, size: 16),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                onPressed: onEdit,
              ),
            if (onDelete != null) ...[
              const SizedBox(width: 6),
              IconButton(
                tooltip: '삭제',
                icon: const Icon(Icons.delete_outline, size: 16),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                onPressed: onDelete,
              ),
            ],
            if (trailingChevron) ...[
              const SizedBox(width: 4),
              Icon(Icons.chevron_right, size: 16, color: Colors.grey.shade400),
            ],
            if (trailingCheck) ...[
              const SizedBox(width: 4),
              const Icon(Icons.check_circle, size: 16, color: AppColors.accentDark),
            ],
          ],
        ),
      ),
    );
  }

  Widget _emptyHint(String text) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    child: Text(
      text,
      style: TextStyle(fontSize: 12, color: Colors.grey.shade500),
    ),
  );

  Widget _selectedInfoCard(
    Customer? customer,
    Site? site,
    List<EquipGroup> groups,
  ) {
    final parts = [
      if (customer != null) customer.name,
      if (site != null) site.name,
      if (groups.isNotEmpty) groups.map((g) => g.name).join('/'),
    ];
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Text(
                  '선택된 등록 정보',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5),
                ),
                const SizedBox(width: 8),
                if (customer != null)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: AppColors.ok.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      '활성',
                      style: TextStyle(fontSize: 11, color: AppColors.ok, fontWeight: FontWeight.w700),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              parts.isEmpty ? '고객사를 선택하면 조직 구조가 표시됩니다.' : parts.join('  >  '),
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------- 좁은 화면(모바일): 기존과 동일한 아코디언 리스트 ----------------
  Widget _mobileBody(
    BuildContext context,
    DataService data,
    List<Customer> customers,
    List<Site> sitesOfCustomer,
    List<EquipGroup> groupsOfSite,
  ) {
    if (customers.isEmpty) {
      return const Center(child: Text('등록된 고객사가 없습니다.'));
    }
    return ListView.separated(
      padding: const EdgeInsets.all(14),
      itemCount: customers.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, index) =>
          _customerExpansionTile(context, data, customers[index]),
    );
  }

  Widget _customerExpansionTile(
    BuildContext context,
    DataService data,
    Customer customer,
  ) {
    final sites = data.sitesForCustomer(customer.id);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        leading: CircleAvatar(
          backgroundColor: AppColors.primary.withValues(alpha: 0.1),
          child: const Icon(Icons.apartment, color: AppColors.primary, size: 18),
        ),
        title: Text(
          _customerDisplayName(customer),
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        subtitle: Text(
          sites.isEmpty ? '등록된 사이트 없음' : '사이트 ${sites.length}개',
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              tooltip: '수정',
              icon: const Icon(Icons.edit, size: 18),
              onPressed: () => _editCustomer(context, data, customer),
            ),
            IconButton(
              tooltip: '삭제',
              icon: const Icon(Icons.delete_outline, size: 18),
              onPressed: () => _deleteCustomer(context, data, customer),
            ),
          ],
        ),
        children: [
          for (final s in sites) _siteExpansionTile(context, data, customer, s),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 12, 10),
            child: Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => _addSite(context, data, customer),
                icon: const Icon(Icons.add, size: 18),
                label: const Text('이 고객사에 사이트 추가'),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _siteExpansionTile(
    BuildContext context,
    DataService data,
    Customer customer,
    Site site,
  ) {
    final groups = sortGroupsCanonical(data.groupsForSite(site.id));
    final unitCount = data.unitCountForSite(site.id);
    return Padding(
      padding: const EdgeInsets.only(left: 12, right: 12, bottom: 4),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.grey.shade50,
          borderRadius: BorderRadius.circular(8),
        ),
        child: ListTile(
          dense: true,
          leading: const Icon(Icons.location_on_outlined, size: 18, color: AppColors.primary),
          title: Text(site.name, style: const TextStyle(fontWeight: FontWeight.w700)),
          subtitle: Text(
            groups.isEmpty
                ? (unitCount > 0 ? '등록 설비 $unitCount대' : '등록된 설비군 없음')
                : '설비군: ${groups.map((g) {
                    final n = groupOrderLabelForCode(g.code);
                    return n.isEmpty ? g.name : '$n ${g.name}';
                  }).join(', ')}',
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                tooltip: '수정',
                icon: const Icon(Icons.edit, size: 18),
                onPressed: () => _editSite(context, data, customer, site),
              ),
              IconButton(
                tooltip: '삭제',
                icon: const Icon(Icons.delete_outline, size: 18),
                onPressed: () => _deleteSite(context, data, site),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _goToTemplateManage(BuildContext context) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('설비군 추가/검사 양식 설정은 "양식 관리" 메뉴에서 할 수 있습니다.')),
    );
  }

  // ---------------- 고객사 CRUD (DataService 기존 메서드 재사용) ----------------
  Future<void> _addCustomer(BuildContext context, DataService data) async {
    final nameCtrl = TextEditingController();
    final codeCtrl = TextEditingController();
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('고객사 추가'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              autofocus: true,
              decoration: const InputDecoration(labelText: '고객사 이름'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: codeCtrl,
              decoration: const InputDecoration(labelText: '코드'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('취소'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('추가'),
          ),
        ],
      ),
    );
    if (result == true && nameCtrl.text.trim().isNotEmpty) {
      const uuid = Uuid();
      final customer = Customer(
        id: 'cust_${uuid.v4().substring(0, 8)}',
        name: nameCtrl.text.trim(),
        code: codeCtrl.text.trim(),
      );
      await data.addCustomer(customer);
      setState(() => _selectedCustomerId = customer.id);
    }
  }

  Future<void> _editCustomer(
    BuildContext context,
    DataService data,
    Customer c,
  ) async {
    final nameCtrl = TextEditingController(text: c.name);
    final codeCtrl = TextEditingController(text: c.code);
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('고객사 수정'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              autofocus: true,
              decoration: const InputDecoration(labelText: '고객사 이름'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: codeCtrl,
              decoration: const InputDecoration(labelText: '코드'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('취소'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('저장'),
          ),
        ],
      ),
    );
    if (result == true && nameCtrl.text.trim().isNotEmpty) {
      await data.updateCustomer(
        Customer(id: c.id, name: nameCtrl.text.trim(), code: codeCtrl.text.trim()),
      );
    }
  }

  Future<void> _deleteCustomer(
    BuildContext context,
    DataService data,
    Customer c,
  ) async {
    if (!data.canDeleteCustomer(c.id)) {
      final siteCount = data.siteCountForCustomer(c.id);
      final unitCount = data.unitCountForCustomer(c.id);
      if (!context.mounted) return;
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('삭제할 수 없습니다'),
          content: Text(
            '"${c.name}" 고객사에 등록된 사이트 $siteCount개, 설비 호기 $unitCount대'
            '${siteCount == 0 && unitCount == 0 ? '(또는 고객사 전용 검사 양식)' : ''}이(가) 있습니다.\n'
            '먼저 사이트/설비 호기(또는 전용 양식)를 정리한 뒤 다시 시도하세요.',
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('확인')),
          ],
        ),
      );
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('고객사 삭제'),
        content: Text('"${c.name}" 고객사를 삭제하시겠습니까?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('취소')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('삭제', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await data.deleteCustomer(c.id);
      setState(() {
        _selectedCustomerId = null;
        _selectedSiteId = null;
      });
    }
  }

  // ---------------- 사이트 CRUD (DataService 기존 메서드 재사용) ----------------
  Future<void> _addSite(
    BuildContext context,
    DataService data,
    Customer customer,
  ) async {
    final nameCtrl = TextEditingController();
    final codeCtrl = TextEditingController();
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('${customer.name} - 사이트 추가'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              autofocus: true,
              decoration: const InputDecoration(labelText: '사이트/라인 이름 (예: Fab1, P3D)'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: codeCtrl,
              decoration: const InputDecoration(labelText: '코드 (예: FAB1)'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('취소')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('추가')),
        ],
      ),
    );
    if (result == true && nameCtrl.text.trim().isNotEmpty) {
      const uuid = Uuid();
      final site = Site(
        id: 'site_${uuid.v4().substring(0, 8)}',
        customerId: customer.id,
        name: nameCtrl.text.trim(),
        code: codeCtrl.text.trim(),
      );
      await data.addSite(site);
      setState(() => _selectedSiteId = site.id);
    }
  }

  Future<void> _editSite(
    BuildContext context,
    DataService data,
    Customer customer,
    Site s,
  ) async {
    final nameCtrl = TextEditingController(text: s.name);
    final codeCtrl = TextEditingController(text: s.code);
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('${customer.name} - 사이트 수정'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              autofocus: true,
              decoration: const InputDecoration(labelText: '사이트/라인 이름'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: codeCtrl,
              decoration: const InputDecoration(labelText: '코드'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('취소')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('저장')),
        ],
      ),
    );
    if (result == true && nameCtrl.text.trim().isNotEmpty) {
      await data.updateSite(
        Site(
          id: s.id,
          customerId: s.customerId,
          name: nameCtrl.text.trim(),
          code: codeCtrl.text.trim(),
        ),
      );
    }
  }

  Future<void> _deleteSite(BuildContext context, DataService data, Site s) async {
    final unitCount = data.unitCountForSite(s.id);
    if (unitCount > 0) {
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('삭제할 수 없습니다'),
          content: Text(
            '"${s.name}" 사이트에 등록된 설비 호기 $unitCount대가 있습니다.\n'
            '해당 설비 호기로 진행된 검사 이력이 있어 데이터 보존을 위해 사이트를 삭제할 수 없습니다.',
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('확인')),
          ],
        ),
      );
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('사이트 삭제'),
        content: Text('"${s.name}" 사이트를 삭제하시겠습니까?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('취소')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('삭제', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await data.deleteSite(s.id);
      setState(() => _selectedSiteId = null);
    }
  }

  String _customerDisplayName(Customer c) {
    final n = customerOrderLabelForCode(c.code);
    return n.isEmpty ? c.name : '$n ${c.name}';
  }
}
