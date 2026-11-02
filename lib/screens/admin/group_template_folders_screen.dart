import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/equip.dart';
import '../../models/inspection_item_template.dart';
import '../../services/data_service.dart';
import '../../theme/app_theme.dart';
import 'template_compare_screen.dart';
import 'template_edit_screen.dart';

/// 설비군(EquipGroup) 하나를 선택했을 때, 그 안의 고객사별 양식 폴더를 보여주는 화면.
/// 실무 관행: "설비군" 폴더 안에 "고객사"별(대부분 SEC 또는 SKH) 하위 폴더로 양식을 관리.
/// 고객사 전용 폴더가 없으면 "공통(기본) 양식"이 폴백으로 사용된다.
class GroupTemplateFoldersScreen extends StatelessWidget {
  final EquipGroup group;
  const GroupTemplateFoldersScreen({super.key, required this.group});

  @override
  Widget build(BuildContext context) {
    final data = context.watch<DataService>();
    final commonTpl = data.templateSetForGroup(group.id); // customerId == null

    return Scaffold(
      appBar: AppBar(
        title: Text('${group.name} 양식 폴더'),
        actions: [
          IconButton(
            icon: const Icon(Icons.compare_arrows),
            tooltip: '양식 비교',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => TemplateCompareScreen(group: group),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(14),
          children: [
            Card(
              color: Colors.blue.shade50,
              child: ListTile(
                leading: const CircleAvatar(
                  backgroundColor: AppColors.primary,
                  child: Icon(Icons.folder_shared, color: Colors.white),
                ),
                title: const Text(
                  '공통(기본) 양식',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  commonTpl == null
                      ? '등록된 양식 없음'
                      : '검사 항목 ${commonTpl.items.length}개',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _openTemplate(
                  context,
                  data,
                  existing: commonTpl,
                  customerId: null,
                  folderLabel: '공통(기본)',
                ),
              ),
            ),
            const SizedBox(height: 14),
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 4),
              child: Text(
                '고객사별 하위 폴더',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
              ),
            ),
            const SizedBox(height: 6),
            if (data.customers.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: Center(child: Text('등록된 고객사가 없습니다.')),
              )
            else
              ...data.customers.map((c) {
                final tpl = data.templateSetFor(group.id, c.id);
                final hasOwn = tpl != null && tpl.customerId == c.id;
                return Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: hasOwn
                          ? AppColors.primary.withValues(alpha: 0.15)
                          : Colors.grey.shade200,
                      child: Text(
                        c.code.isEmpty
                            ? c.name.substring(0, 1)
                            : c.code.substring(0, 1),
                        style: TextStyle(
                          color: hasOwn ? AppColors.primary : Colors.grey,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    title: Text(
                      c.name,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      hasOwn
                          ? '전용 양식 · 검사 항목 ${tpl.items.length}개'
                          : '전용 양식 없음 (공통 양식 사용)',
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => _openTemplate(
                      context,
                      data,
                      existing: hasOwn ? tpl : null,
                      customerId: c.id,
                      folderLabel: c.name,
                    ),
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }

  void _openTemplate(
    BuildContext context,
    DataService data, {
    required InspectionTemplateSet? existing,
    required String? customerId,
    required String folderLabel,
  }) {
    final templateSet =
        existing ??
        InspectionTemplateSet(
          id: customerId == null
              ? 'tpl_${group.id}'
              : 'tpl_${group.id}_$customerId',
          groupId: group.id,
          customerId: customerId,
          name: '${group.name} ($folderLabel) 검수 양식',
          items: [],
        );
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => TemplateEditScreen(templateSet: templateSet),
      ),
    );
  }
}
