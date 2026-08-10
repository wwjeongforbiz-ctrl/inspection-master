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
}
