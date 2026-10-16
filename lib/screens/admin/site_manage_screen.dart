import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../../models/customer.dart';
import '../../models/site.dart';
import '../../services/data_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_shell.dart';
import '../../widgets/responsive_layout.dart';

/// 고객사 하위 사이트(라인) 관리 화면.
/// 사이트는 검사 양식 내용에는 영향을 주지 않고, 설비 호기를 조직화하는 용도로만 사용된다.
///
/// [개선] 기존에는 전체 사이트를 하나의 평면 리스트로만 보여줘 고객사별로
/// 어떤 사이트가 있는지 한눈에 파악하기 어렵고, 사이트 추가 시마다 고객사를
/// 다시 선택해야 했다. 고객사별 섹션(아코디언)으로 그룹화하고, 각 섹션 안에
/// "+ 사이트 추가" 버튼을 둬서 고객사 선택 없이 바로 추가할 수 있도록 개선.
/// 각 사이트 항목에는 수정/삭제 버튼을 추가했다(단, 설비 호기가 이미 등록된
/// 사이트는 데이터 정합성을 위해 삭제를 막고 안내 메시지를 보여준다).
class SiteManageScreen extends StatefulWidget {
  const SiteManageScreen({super.key});

  @override
  State<SiteManageScreen> createState() => _SiteManageScreenState();
}

class _SiteManageScreenState extends State<SiteManageScreen> {
  final Set<String> _expanded = {};

  /// 요청(사이트 관리 화면 정렬): 주요 고객사를 지정된 순서로 상단에 먼저
  /// 배치하고, 목록에 없는 나머지 고객사(CHJS, JHICC, SCS 등)는 모두 맨
  /// 아래로 내린다. customer.code 기준으로 매칭하며, 우선순위 목록에 없는
  /// 고객사끼리는 원래 등록 순서를 그대로 유지한다.
  static const List<String> _priorityCodes = [
    'SEC',
    'SKH',
    'SST', // S&S Tech
    'CXMT',
    'ATST',
  ];

  int _priorityIndex(Customer c) {
    final idx = _priorityCodes.indexOf(c.code.toUpperCase());
    return idx == -1 ? _priorityCodes.length : idx;
  }

  List<Customer> _sortedCustomers(List<Customer> source) {
    final indexed = List<MapEntry<int, Customer>>.generate(
      source.length,
      (i) => MapEntry(i, source[i]),
    );
    indexed.sort((a, b) {
      final pa = _priorityIndex(a.value);
      final pb = _priorityIndex(b.value);
      if (pa != pb) return pa.compareTo(pb);
      return a.key.compareTo(b.key); // 동일 우선순위 내에서는 원래 순서 유지
    });
    return indexed.map((e) => e.value).toList();
  }

  @override
  Widget build(BuildContext context) {
    final data = context.watch<DataService>();
    final customers = _sortedCustomers(data.customers);

    // [요청 반영] 넓은 화면(태블릿 가로/모니터)에서는 다른 관리 화면과 동일한
    // 좌측 사이드바 + 카드 그리드 레이아웃을 쓰고, 좁은 화면(폰)에서는 기존
    // AppBar + 세로 1열 아코디언 리스트를 그대로 유지한다.
    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= kWideScreenBreakpoint;
        final listBody = customers.isEmpty
            ? const Center(child: Text('등록된 고객사가 없습니다. 먼저 고객사를 등록하세요.'))
            : isWide
                ? ResponsiveCardWrap(
                    idealCardWidth: 420,
                    children: customers
                        .map((c) => _customerSection(context, data, c))
                        .toList(),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(14),
                    itemCount: customers.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (context, index) =>
                        _customerSection(context, data, customers[index]),
                  );

        if (isWide) {
          return DesktopScaffold(
            selected: AppSection.sites,
            title: '사이트(라인) 관리',
            actions: [
              IconButton(
                tooltip: '사이트 추가',
                icon: const Icon(Icons.add, color: AppColors.primary),
                onPressed: () => _addSite(context, data),
              ),
            ],
            body: DesktopBody(maxWidth: 900, child: listBody),
          );
        }
        return Scaffold(
          appBar: AppBar(
            title: const Text('사이트(라인) 관리'),
            actions: [
              IconButton(
                tooltip: '사이트 추가',
                icon: const Icon(Icons.add),
                onPressed: () => _addSite(context, data),
              ),
            ],
          ),
          body: SafeArea(child: listBody),
        );
      },
    );
  }

  Widget _customerSection(
    BuildContext context,
    DataService data,
    Customer customer,
  ) {
    final sitesOfCustomer = data.sitesForCustomer(customer.id);
    final expanded = _expanded.contains(customer.id);

    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ListTile(
            leading: CircleAvatar(
              backgroundColor: AppColors.primary.withValues(alpha: 0.1),
              child: Text(
                (customer.code.isEmpty ? customer.name : customer.code)
                    .substring(0, 1),
                style: const TextStyle(
                  color: AppColors.primary,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            title: Text(
              customer.name,
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
            subtitle: Text(
              sitesOfCustomer.isEmpty
                  ? '등록된 사이트 없음'
                  : '사이트 ${sitesOfCustomer.length}개',
            ),
            trailing: IconButton(
              icon: Icon(expanded ? Icons.expand_less : Icons.expand_more),
              onPressed: () => setState(() {
                if (expanded) {
                  _expanded.remove(customer.id);
                } else {
                  _expanded.add(customer.id);
                }
              }),
            ),
            onTap: () => setState(() {
              if (expanded) {
                _expanded.remove(customer.id);
              } else {
                _expanded.add(customer.id);
              }
            }),
          ),
          if (expanded) ...[
            const Divider(height: 1),
            if (sitesOfCustomer.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                child: Text(
                  '등록된 사이트(라인)가 없습니다.',
                  style: TextStyle(color: Colors.black54),
                ),
              )
            else
              ...sitesOfCustomer.map(
                (s) => _siteTile(context, data, customer, s),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
              child: Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () => _addSite(
                    context,
                    data,
                    initialCustomer: customer,
                  ),
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('이 고객사에 사이트 추가'),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _siteTile(
    BuildContext context,
    DataService data,
    Customer customer,
    Site s,
  ) {
    final unitCount = data.unitCountForSite(s.id);
    return ListTile(
      dense: true,
      leading: const Padding(
        padding: EdgeInsets.only(left: 4),
        child: Icon(Icons.factory, color: AppColors.primary, size: 20),
      ),
      title: Text(s.name, style: const TextStyle(fontWeight: FontWeight.w700)),
      subtitle: Text(
        '코드: ${s.code.isEmpty ? "-" : s.code}'
        '${unitCount > 0 ? "  |  등록 설비 $unitCount대" : ""}',
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: '수정',
            icon: const Icon(Icons.edit, size: 20),
            onPressed: () => _editSite(context, data, customer, s),
          ),
          IconButton(
            tooltip: '삭제',
            icon: const Icon(Icons.delete_outline, size: 20),
            onPressed: () => _deleteSite(context, data, s),
          ),
        ],
      ),
    );
  }

  Future<void> _addSite(
    BuildContext context,
    DataService data, {
    Customer? initialCustomer,
  }) async {
    if (data.customers.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('먼저 고객사를 등록하세요.')));
      return;
    }
    final nameCtrl = TextEditingController();
    final codeCtrl = TextEditingController();
    Customer selected = initialCustomer ?? data.customers.first;
    final lockCustomer = initialCustomer != null;

    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text(
            lockCustomer ? '${selected.name} - 사이트 추가' : '사이트(라인) 추가',
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!lockCustomer)
                DropdownButtonFormField<Customer>(
                  initialValue: selected,
                  decoration: const InputDecoration(labelText: '고객사'),
                  items: data.customers
                      .map(
                        (c) => DropdownMenuItem(value: c, child: Text(c.name)),
                      )
                      .toList(),
                  onChanged: (v) => setState(() => selected = v!),
                ),
              if (!lockCustomer) const SizedBox(height: 8),
              TextField(
                controller: nameCtrl,
                autofocus: true,
                decoration: const InputDecoration(
                  labelText: '사이트/라인 이름 (예: Fab1, P3D)',
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: codeCtrl,
                decoration: const InputDecoration(labelText: '코드 (예: FAB1)'),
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
      ),
    );
    if (result == true && nameCtrl.text.trim().isNotEmpty) {
      const uuid = Uuid();
      final site = Site(
        id: 'site_${uuid.v4().substring(0, 8)}',
        customerId: selected.id,
        name: nameCtrl.text.trim(),
        code: codeCtrl.text.trim(),
      );
      await data.addSite(site);
      setState(() => _expanded.add(selected.id));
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

  Future<void> _deleteSite(
    BuildContext context,
    DataService data,
    Site s,
  ) async {
    final unitCount = data.unitCountForSite(s.id);
    if (unitCount > 0) {
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('삭제할 수 없습니다'),
          content: Text(
            '"${s.name}" 사이트에 등록된 설비 호기 $unitCount대가 있습니다.\n'
            '먼저 설비 호기 관리에서 해당 설비 호기를 삭제하거나 다른 사이트로 이동한 뒤 다시 시도하세요.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('확인'),
            ),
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
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('취소'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('삭제', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await data.deleteSite(s.id);
    }
  }
}
