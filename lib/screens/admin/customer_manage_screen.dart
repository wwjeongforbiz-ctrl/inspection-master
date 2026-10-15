import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../../models/customer.dart';
import '../../services/data_service.dart';
import '../../theme/app_theme.dart';

class CustomerManageScreen extends StatelessWidget {
  const CustomerManageScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final data = context.watch<DataService>();
    return Scaffold(
      appBar: AppBar(
        title: const Text('고객사 관리'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            onPressed: () => _addCustomer(context, data),
          ),
        ],
      ),
      body: SafeArea(
        child: data.customers.isEmpty
            ? const Center(child: Text('등록된 고객사가 없습니다.'))
            : ListView.separated(
                padding: const EdgeInsets.all(14),
                itemCount: data.customers.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  final c = data.customers[index];
                  return Card(
                    child: ListTile(
                      leading: const CircleAvatar(
                        backgroundColor: AppColors.bg,
                        child: Icon(Icons.apartment, color: AppColors.primary),
                      ),
                      title: Text(
                        c.name,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text('코드: ${c.code}'),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: '수정',
                            icon: const Icon(Icons.edit, size: 20),
                            onPressed: () => _editCustomer(context, data, c),
                          ),
                          IconButton(
                            tooltip: '삭제',
                            icon: const Icon(Icons.delete_outline, size: 20),
                            onPressed: () => _deleteCustomer(context, data, c),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
      ),
    );
  }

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
        Customer(
          id: c.id,
          name: nameCtrl.text.trim(),
          code: codeCtrl.text.trim(),
        ),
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
        title: const Text('고객사 삭제'),
        content: Text('"${c.name}" 고객사를 삭제하시겠습니까?'),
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
      await data.deleteCustomer(c.id);
    }
  }
}
