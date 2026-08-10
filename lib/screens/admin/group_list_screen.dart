import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../../models/equip.dart';
import '../../models/inspection_item_template.dart';
import '../../services/data_service.dart';
import '../../theme/app_theme.dart';
import 'group_template_folders_screen.dart';

class GroupListScreen extends StatelessWidget {
  const GroupListScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final data = context.watch<DataService>();
    return Scaffold(
      appBar: AppBar(
        title: const Text('설비군 관리'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            onPressed: () => _addGroup(context, data),
          ),
        ],
      ),
      body: SafeArea(
        child: data.groups.isEmpty
            ? const Center(child: Text('등록된 설비군이 없습니다.'))
            : ListView.separated(
                padding: const EdgeInsets.all(14),
                itemCount: data.groups.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  final g = data.groups[index];
                  final tplCount = data.templateSetsForGroup(g.id).length;
                  return Card(
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: AppColors.primary.withValues(
                          alpha: 0.1,
                        ),
                        child: Text(
                          g.code,
                          style: const TextStyle(
                            color: AppColors.primary,
                            fontWeight: FontWeight.w700,
                            fontSize: 11,
                          ),
                        ),
                      ),
                      title: Text(
                        g.name,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        tplCount == 0
                            ? '등록된 양식 없음'
                            : '등록된 양식 $tplCount개 (공통/고객사별)',
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) =>
                                GroupTemplateFoldersScreen(group: g),
                          ),
                        );
                      },
                    ),
                  );
                },
              ),
      ),
    );
  }

  Future<void> _addGroup(BuildContext context, DataService data) async {
    final nameCtrl = TextEditingController();
    final codeCtrl = TextEditingController();
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('설비군 추가'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(
                labelText: '설비군 이름 (예: Load Lock Robot)',
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: codeCtrl,
              decoration: const InputDecoration(labelText: '코드 (예: LR)'),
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
      final id = 'grp_${uuid.v4().substring(0, 8)}';
      final group = EquipGroup(
        id: id,
        name: nameCtrl.text.trim(),
        code: codeCtrl.text.trim(),
      );
      final emptySet = InspectionTemplateSet(
        id: 'tpl_$id',
        groupId: id,
        name: '${group.name} 검수 양식',
        items: [],
      );
      await data.addEquipGroup(group, emptySet);
    }
  }
}
