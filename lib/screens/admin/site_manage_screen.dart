import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../../models/customer.dart';
import '../../models/site.dart';
import '../../services/data_service.dart';
import '../../theme/app_theme.dart';

/// 고객사 하위 사이트(라인) 관리 화면.
/// 사이트는 검사 양식 내용에는 영향을 주지 않고, 설비 호기를 조직화하는 용도로만 사용된다.
class SiteManageScreen extends StatelessWidget {
  const SiteManageScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final data = context.watch<DataService>();
    return Scaffold(
      appBar: AppBar(
        title: const Text('사이트(라인) 관리'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            onPressed: () => _addSite(context, data),
          ),
        ],
      ),
      body: SafeArea(
        child: data.sites.isEmpty
            ? const Center(child: Text('등록된 사이트(라인)가 없습니다.'))
            : ListView.separated(
                padding: const EdgeInsets.all(14),
                itemCount: data.sites.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  final s = data.sites[index];
                  final customer = data.customerById(s.customerId);
                  return Card(
                    child: ListTile(
                      leading: const CircleAvatar(
                        backgroundColor: AppColors.bg,
                        child: Icon(Icons.factory, color: AppColors.primary),
                      ),
                      title: Text(
                        s.name,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        '${customer?.name ?? "-"}  |  코드: ${s.code}',
                      ),
                    ),
                  );
                },
              ),
      ),
    );
  }

  Future<void> _addSite(BuildContext context, DataService data) async {
    if (data.customers.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('먼저 고객사를 등록하세요.')));
      return;
    }
    final nameCtrl = TextEditingController();
    final codeCtrl = TextEditingController();
    Customer selected = data.customers.first;

    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: const Text('사이트(라인) 추가'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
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
              const SizedBox(height: 8),
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(
                  labelText: '사이트/라인 이름 (예: Fab1, P3라인)',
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
    }
  }
}
