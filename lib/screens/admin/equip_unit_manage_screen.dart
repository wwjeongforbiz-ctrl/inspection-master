import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/customer.dart';
import '../../models/equip.dart';
import '../../models/site.dart';
import '../../services/data_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_shell.dart';
import '../../widgets/responsive_layout.dart';

/// 설비 호기 관리 화면.
///
/// 설비 호기는 기본적으로 홈 화면에서 작업자가 검사를 시작할 때 Serial No.를
/// 직접 입력하면 (사이트, 설비군, Serial No.) 조합 기준으로 자동 생성/재사용
/// 되어 저장된다(DataService.findOrCreateEquipUnit). 다만 등록된 뒤에는
/// 잘못 입력된 값을 바로잡거나 더 이상 쓰지 않는 호기를 정리할 수 있어야
/// 하므로, 조회 전용이었던 이 화면에 수정/삭제 기능을 추가했다(단, 이미
/// 진행된 검사 이력이 있는 설비 호기는 데이터 정합성을 위해 삭제를 막는다).
class EquipUnitManageScreen extends StatelessWidget {
  const EquipUnitManageScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final data = context.watch<DataService>();

    // [요청 반영] 넓은 화면(태블릿 가로/모니터)에서는 다른 관리 화면과 동일한
    // 좌측 사이드바 + 카드 그리드 레이아웃을 쓰고, 좁은 화면(폰)에서는 기존
    // AppBar + 세로 1열 리스트를 그대로 유지한다.
    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= kWideScreenBreakpoint;
        final listBody = data.units.isEmpty
            ? const Center(child: Text('등록된 설비 호기가 없습니다.'))
            : isWide
                ? ResponsiveCardWrap(
                    idealCardWidth: 400,
                    children: data.units
                        .map((u) => _unitCard(context, data, u))
                        .toList(),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(14),
                    itemCount: data.units.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (context, index) =>
                        _unitCard(context, data, data.units[index]),
                  );

        if (isWide) {
          return DesktopScaffold(
            selected: AppSection.units,
            title: '설비 호기 관리',
            body: DesktopBody(maxWidth: 880, child: listBody),
          );
        }
        return Scaffold(
          appBar: AppBar(title: const Text('설비 호기 관리')),
          body: SafeArea(child: listBody),
        );
      },
    );
  }

  Widget _unitCard(BuildContext context, DataService data, EquipUnit u) {
    final customer = data.customerById(u.customerId);
    final site = data.siteById(u.siteId);
    final group = data.groupById(u.groupId);
    return Card(
      child: ListTile(
        leading: const CircleAvatar(
          backgroundColor: AppColors.bg,
          child: Icon(Icons.precision_manufacturing, color: AppColors.primary),
        ),
        title: Text(u.serialNo, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text(
          '${customer?.name ?? "-"} > ${site?.name ?? "-"}  |  ${group?.name ?? "-"}'
          '${u.location.isEmpty ? "" : "  |  ${u.location}"}',
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              tooltip: '수정',
              icon: const Icon(Icons.edit, size: 20),
              onPressed: () => _editUnit(context, data, u),
            ),
            IconButton(
              tooltip: '삭제',
              icon: const Icon(Icons.delete_outline, size: 20),
              onPressed: () => _deleteUnit(context, data, u),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _editUnit(
    BuildContext context,
    DataService data,
    EquipUnit u,
  ) async {
    final serialCtrl = TextEditingController(text: u.serialNo);
    final locationCtrl = TextEditingController(text: u.location);
    final modelCtrl = TextEditingController(text: u.customerModel);

    Customer? selectedCustomer = data.customerById(u.customerId);
    Site? selectedSite = data.siteById(u.siteId);
    EquipGroup? selectedGroup = data.groupById(u.groupId);

    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) {
          final sitesOfCustomer = selectedCustomer == null
              ? <Site>[]
              : data.sitesForCustomer(selectedCustomer!.id);
          // 현재 선택된 사이트가 고객사 변경 등으로 목록에서 벗어나면 보정한다.
          if (selectedSite != null &&
              !sitesOfCustomer.any((s) => s.id == selectedSite!.id)) {
            selectedSite = sitesOfCustomer.isEmpty ? null : sitesOfCustomer.first;
          }
          return AlertDialog(
            title: const Text('설비 호기 수정'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<Customer>(
                    initialValue: selectedCustomer,
                    decoration: const InputDecoration(labelText: '고객사'),
                    items: data.customers
                        .map(
                          (c) =>
                              DropdownMenuItem(value: c, child: Text(c.name)),
                        )
                        .toList(),
                    onChanged: (v) => setState(() {
                      selectedCustomer = v;
                      selectedSite = null;
                    }),
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<Site>(
                    initialValue: selectedSite,
                    decoration: const InputDecoration(labelText: '사이트/라인'),
                    items: sitesOfCustomer
                        .map(
                          (s) =>
                              DropdownMenuItem(value: s, child: Text(s.name)),
                        )
                        .toList(),
                    onChanged: (v) => setState(() => selectedSite = v),
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<EquipGroup>(
                    initialValue: selectedGroup,
                    decoration: const InputDecoration(labelText: '설비군'),
                    items: data.groups
                        .map(
                          (g) =>
                              DropdownMenuItem(value: g, child: Text(g.name)),
                        )
                        .toList(),
                    onChanged: (v) => setState(() => selectedGroup = v),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: serialCtrl,
                    decoration: const InputDecoration(labelText: 'Serial No.'),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: locationCtrl,
                    decoration: const InputDecoration(
                      labelText: '호기 (예: 1호기)',
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: modelCtrl,
                    decoration: const InputDecoration(labelText: '고객 자산번호'),
                  ),
                ],
              ),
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
          );
        },
      ),
    );

    if (result == true &&
        serialCtrl.text.trim().isNotEmpty &&
        selectedCustomer != null &&
        selectedSite != null &&
        selectedGroup != null) {
      await data.updateEquipUnit(
        EquipUnit(
          id: u.id,
          customerId: selectedCustomer!.id,
          siteId: selectedSite!.id,
          groupId: selectedGroup!.id,
          serialNo: serialCtrl.text.trim(),
          location: locationCtrl.text.trim(),
          customerModel: modelCtrl.text.trim(),
        ),
      );
    }
  }

  Future<void> _deleteUnit(
    BuildContext context,
    DataService data,
    EquipUnit u,
  ) async {
    if (!data.canDeleteEquipUnit(u.id)) {
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('삭제할 수 없습니다'),
          content: Text(
            '"${u.serialNo}" 설비 호기로 진행된 검사 이력이 있습니다.\n'
            '검사 이력이 있는 설비 호기는 데이터 보존을 위해 삭제할 수 없습니다.',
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
        title: const Text('설비 호기 삭제'),
        content: Text('"${u.serialNo}" 설비 호기를 삭제하시겠습니까?'),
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
      await data.deleteEquipUnit(u.id);
    }
  }
}
