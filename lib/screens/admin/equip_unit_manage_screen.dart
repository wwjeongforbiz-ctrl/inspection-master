import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../../models/equip.dart';
import '../../models/site.dart';
import '../../services/data_service.dart';
import '../../theme/app_theme.dart';

class EquipUnitManageScreen extends StatelessWidget {
  const EquipUnitManageScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final data = context.watch<DataService>();
    return Scaffold(
      appBar: AppBar(
        title: const Text('설비 호기 관리'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            onPressed: () => _addUnit(context, data),
          ),
        ],
      ),
      body: SafeArea(
        child: data.units.isEmpty
            ? const Center(child: Text('등록된 설비 호기가 없습니다.'))
            : ListView.separated(
                padding: const EdgeInsets.all(14),
                itemCount: data.units.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  final u = data.units[index];
                  final customer = data.customerById(u.customerId);
                  final site = data.siteById(u.siteId);
                  final group = data.groupById(u.groupId);
                  return Card(
                    child: ListTile(
                      leading: const CircleAvatar(
                        backgroundColor: AppColors.bg,
                        child: Icon(
                          Icons.precision_manufacturing,
                          color: AppColors.primary,
                        ),
                      ),
                      title: Text(
                        u.serialNo,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        '${customer?.name ?? "-"} > ${site?.name ?? "-"}  |  ${group?.name ?? "-"}  |  ${u.location}',
                      ),
                    ),
                  );
                },
              ),
      ),
    );
  }

  Future<void> _addUnit(BuildContext context, DataService data) async {
    if (data.customers.isEmpty || data.groups.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('먼저 고객사와 설비군을 등록하세요.')));
      return;
    }
    final serialCtrl = TextEditingController();
    final locationCtrl = TextEditingController();
    final modelCtrl = TextEditingController();
    String customerId = data.customers.first.id;
    String groupId = data.groups.first.id;
    List<Site> sitesForCustomer = data.sitesForCustomer(customerId);
    String? siteId = sitesForCustomer.isEmpty
        ? null
        : sitesForCustomer.first.id;

    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: const Text('설비 호기 추가'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: customerId,
                  decoration: const InputDecoration(labelText: '고객사'),
                  items: data.customers
                      .map(
                        (c) =>
                            DropdownMenuItem(value: c.id, child: Text(c.name)),
                      )
                      .toList(),
                  onChanged: (v) => setState(() {
                    customerId = v!;
                    sitesForCustomer = data.sitesForCustomer(customerId);
                    siteId = sitesForCustomer.isEmpty
                        ? null
                        : sitesForCustomer.first.id;
                  }),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: siteId,
                  decoration: const InputDecoration(labelText: '사이트(라인)'),
                  hint: sitesForCustomer.isEmpty
                      ? const Text('등록된 사이트 없음')
                      : const Text('사이트를 선택하세요'),
                  items: sitesForCustomer
                      .map(
                        (s) =>
                            DropdownMenuItem(value: s.id, child: Text(s.name)),
                      )
                      .toList(),
                  onChanged: sitesForCustomer.isEmpty
                      ? null
                      : (v) => setState(() => siteId = v),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: groupId,
                  decoration: const InputDecoration(labelText: '설비군'),
                  items: data.groups
                      .map(
                        (g) =>
                            DropdownMenuItem(value: g.id, child: Text(g.name)),
                      )
                      .toList(),
                  onChanged: (v) => setState(() => groupId = v!),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: serialCtrl,
                  decoration: const InputDecoration(
                    labelText: '설비 Serial No (예: SKRT211013)',
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: locationCtrl,
                  decoration: const InputDecoration(labelText: '호기 (예: 1호기)'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: modelCtrl,
                  decoration: const InputDecoration(labelText: '고객 자산번호 (선택)'),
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
              onPressed: (siteId == null)
                  ? null
                  : () => Navigator.pop(ctx, true),
              child: const Text('추가'),
            ),
          ],
        ),
      ),
    );

    if (result == true && serialCtrl.text.trim().isNotEmpty && siteId != null) {
      const uuid = Uuid();
      final unit = EquipUnit(
        id: 'eq_${uuid.v4().substring(0, 8)}',
        customerId: customerId,
        siteId: siteId!,
        groupId: groupId,
        serialNo: serialCtrl.text.trim(),
        location: locationCtrl.text.trim(),
        customerModel: modelCtrl.text.trim(),
      );
      await data.addEquipUnit(unit);
    }
  }
}
