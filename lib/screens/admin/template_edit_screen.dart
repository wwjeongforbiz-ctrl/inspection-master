import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../../models/inspection_item_template.dart';
import '../../services/data_service.dart';
import '../../theme/app_theme.dart';
import 'item_edit_screen.dart';

class TemplateEditScreen extends StatefulWidget {
  final InspectionTemplateSet templateSet;
  const TemplateEditScreen({super.key, required this.templateSet});

  @override
  State<TemplateEditScreen> createState() => _TemplateEditScreenState();
}

class _TemplateEditScreenState extends State<TemplateEditScreen> {
  late InspectionTemplateSet _set;

  @override
  void initState() {
    super.initState();
    _set = widget.templateSet;
  }

  Future<void> _persist() async {
    final data = context.read<DataService>();
    await data.saveTemplateSet(_set);
    setState(() {});
  }

  Future<void> _addItem() async {
    const uuid = Uuid();
    final newItem = InspectionItemTemplate(
      id: 'item_${uuid.v4().substring(0, 8)}',
      order:
          (_set.items.isEmpty
              ? 0
              : _set.items
                    .map((e) => e.order)
                    .reduce((a, b) => a > b ? a : b)) +
          1,
      title: '새 검사 항목',
      shortTitle: '새 항목',
      type: InspectionItemType.simpleOkNg,
    );
    final result = await Navigator.of(context).push<InspectionItemTemplate>(
      MaterialPageRoute(
        builder: (_) => ItemEditScreen(item: newItem, isNew: true),
      ),
    );
    if (result != null) {
      setState(() {
        _set = InspectionTemplateSet(
          id: _set.id,
          groupId: _set.groupId,
          customerId: _set.customerId,
          name: _set.name,
          items: [..._set.items, result],
        );
      });
      await _persist();
    }
  }

  Future<void> _editItem(int index) async {
    final result = await Navigator.of(context).push<InspectionItemTemplate>(
      MaterialPageRoute(
        builder: (_) => ItemEditScreen(item: _set.items[index], isNew: false),
      ),
    );
    if (result != null) {
      final items = [..._set.items];
      items[index] = result;
      setState(() {
        _set = InspectionTemplateSet(
          id: _set.id,
          groupId: _set.groupId,
          customerId: _set.customerId,
          name: _set.name,
          items: items,
        );
      });
      await _persist();
    }
  }

  Future<void> _deleteItem(int index) async {
    final items = [..._set.items]..removeAt(index);
    setState(() {
      _set = InspectionTemplateSet(
        id: _set.id,
        groupId: _set.groupId,
        customerId: _set.customerId,
        name: _set.name,
        items: items,
      );
    });
    await _persist();
  }

  void _reorder(int oldIndex, int newIndex) {
    if (newIndex > oldIndex) newIndex -= 1;
    final items = [..._set.items];
    final item = items.removeAt(oldIndex);
    items.insert(newIndex, item);
    // reassign order values sequentially
    for (var i = 0; i < items.length; i++) {
      items[i] = InspectionItemTemplate(
        id: items[i].id,
        order: i + 1,
        title: items[i].title,
        shortTitle: items[i].shortTitle,
        type: items[i].type,
        description: items[i].description,
        ngReasons: items[i].ngReasons,
        checklistRows: items[i].checklistRows,
        measurementTabs: items[i].measurementTabs,
        photoSlotLabels: items[i].photoSlotLabels,
        referenceImageUrls: items[i].referenceImageUrls,
      );
    }
    setState(() {
      _set = InspectionTemplateSet(
        id: _set.id,
        groupId: _set.groupId,
        customerId: _set.customerId,
        name: _set.name,
        items: items,
      );
    });
    _persist();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_set.name),
        actions: [
          IconButton(icon: const Icon(Icons.edit), onPressed: _renameSet),
        ],
      ),
      body: SafeArea(
        child: _set.items.isEmpty
            ? Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '등록된 검사 항목이 없습니다.',
                      style: TextStyle(color: Colors.grey.shade600),
                    ),
                    const SizedBox(height: 12),
                    ElevatedButton.icon(
                      onPressed: _addItem,
                      icon: const Icon(Icons.add),
                      label: const Text('항목 추가'),
                    ),
                  ],
                ),
              )
            : ReorderableListView.builder(
                padding: const EdgeInsets.all(14),
                itemCount: _set.items.length,
                onReorder: _reorder,
                itemBuilder: (context, index) {
                  final item = _set.items[index];
                  return Card(
                    key: ValueKey(item.id),
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: AppColors.primary.withValues(
                          alpha: 0.1,
                        ),
                        child: Text(
                          '${index + 1}',
                          style: const TextStyle(
                            color: AppColors.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      title: Text(
                        item.title,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(_typeLabel(item.type)),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: const Icon(Icons.edit, size: 20),
                            onPressed: () => _editItem(index),
                          ),
                          IconButton(
                            icon: const Icon(
                              Icons.delete_outline,
                              size: 20,
                              color: Colors.grey,
                            ),
                            onPressed: () => _deleteItem(index),
                          ),
                          const Icon(Icons.drag_handle, color: Colors.grey),
                        ],
                      ),
                    ),
                  );
                },
              ),
      ),
      floatingActionButton: _set.items.isEmpty
          ? null
          : FloatingActionButton.extended(
              onPressed: _addItem,
              icon: const Icon(Icons.add),
              label: const Text('항목 추가'),
            ),
    );
  }

  String _typeLabel(InspectionItemType t) {
    switch (t) {
      case InspectionItemType.simpleOkNg:
        return '단순 OK/NG';
      case InspectionItemType.checklistTable:
        return '체크리스트 테이블';
      case InspectionItemType.measurement:
        return '측정값 입력';
      case InspectionItemType.photoLog:
        return '사진 기록';
      case InspectionItemType.dataTable:
        return 'PM 컬럼 테이블 (OK/NG·숫자·S/N)';
    }
  }

  Future<void> _renameSet() async {
    final ctrl = TextEditingController(text: _set.name);
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('양식 이름 수정'),
        content: TextField(
          controller: ctrl,
          decoration: const InputDecoration(labelText: '양식 이름'),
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
    if (result == true && ctrl.text.trim().isNotEmpty) {
      setState(() {
        _set = InspectionTemplateSet(
          id: _set.id,
          groupId: _set.groupId,
          customerId: _set.customerId,
          name: ctrl.text.trim(),
          items: _set.items,
        );
      });
      await _persist();
    }
  }
}
