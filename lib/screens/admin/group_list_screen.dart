import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../../models/equip.dart';
import '../../models/inspection_item_template.dart';
import '../../services/data_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_shell.dart';
import '../../widgets/responsive_layout.dart';
import 'group_template_folders_screen.dart';
import 'template_compare_screen.dart';

class GroupListScreen extends StatelessWidget {
  const GroupListScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final data = context.watch<DataService>();

    // [요청 반영] 넓은 화면(태블릿 가로/모니터)에서는 다른 관리 화면과 동일한
    // 좌측 사이드바 + 카드 그리드 레이아웃을 쓰고, 좁은 화면(폰)에서는 기존
    // AppBar + 세로 1열 리스트를 그대로 유지한다.
    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= kWideScreenBreakpoint;
        final listBody = data.groups.isEmpty
            ? const Center(child: Text('등록된 설비군이 없습니다.'))
            : isWide
                ? ResponsiveCardWrap(
                    idealCardWidth: 380,
                    children: data.groups
                        .map((g) => _groupCard(context, data, g))
                        .toList(),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(14),
                    itemCount: data.groups.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (context, index) =>
                        _groupCard(context, data, data.groups[index]),
                  );

        if (isWide) {
          return DesktopScaffold(
            selected: AppSection.templates,
            title: '설비군 / 양식 관리',
            actions: [
              IconButton(
                tooltip: '설비군 추가',
                icon: const Icon(Icons.add, color: AppColors.primary),
                onPressed: () => _addGroup(context, data),
              ),
            ],
            body: DesktopBody(maxWidth: 860, child: listBody),
          );
        }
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
          body: SafeArea(child: listBody),
        );
      },
    );
  }

  Widget _groupCard(BuildContext context, DataService data, EquipGroup g) {
    final tplCount = data.templateSetsForGroup(g.id).length;
    return Card(
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: AppColors.primary.withValues(alpha: 0.1),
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
          tplCount == 0 ? '등록된 양식 없음' : '등록된 양식 $tplCount개 (공통/고객사별)',
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (tplCount >= 2)
              IconButton(
                tooltip: '양식 비교',
                icon: const Icon(Icons.compare_arrows, size: 20, color: AppColors.accentDark),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => TemplateCompareScreen(group: g),
                  ),
                ),
              ),
            IconButton(
              tooltip: '수정',
              icon: const Icon(Icons.edit, size: 20),
              onPressed: () => _editGroup(context, data, g),
            ),
            IconButton(
              tooltip: '삭제',
              icon: const Icon(Icons.delete_outline, size: 20),
              onPressed: () => _deleteGroup(context, data, g),
            ),
            const Icon(Icons.chevron_right),
          ],
        ),
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => GroupTemplateFoldersScreen(group: g),
            ),
          );
        },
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

  Future<void> _editGroup(
    BuildContext context,
    DataService data,
    EquipGroup g,
  ) async {
    final nameCtrl = TextEditingController(text: g.name);
    final codeCtrl = TextEditingController(text: g.code);
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('설비군 수정'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              autofocus: true,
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
            child: const Text('저장'),
          ),
        ],
      ),
    );
    if (result == true && nameCtrl.text.trim().isNotEmpty) {
      await data.updateEquipGroup(
        EquipGroup(
          id: g.id,
          name: nameCtrl.text.trim(),
          code: codeCtrl.text.trim(),
        ),
      );
    }
  }

  Future<void> _deleteGroup(
    BuildContext context,
    DataService data,
    EquipGroup g,
  ) async {
    if (!data.canDeleteEquipGroup(g.id)) {
      final unitCount = data.unitCountForGroup(g.id);
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('삭제할 수 없습니다'),
          content: Text(
            '"${g.name}" 설비군에 등록된 설비 호기 $unitCount대(또는 진행된 검사 이력)가 '
            '있습니다.\n먼저 설비 호기 관리에서 해당 설비 호기를 정리한 뒤 다시 시도하세요.',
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

    final tplCount = data.templateSetCountForGroup(g.id);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('설비군 삭제'),
        content: Text(
          '"${g.name}" 설비군을 삭제하시겠습니까?'
          '${tplCount > 0 ? '\n등록된 검사 양식 $tplCount개도 함께 삭제됩니다.' : ''}',
        ),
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
      await data.deleteEquipGroup(g.id);
    }
  }
}
