import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../../models/inspection_item_template.dart';
import '../../services/data_service.dart';
import '../../services/document_export_service.dart';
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
  bool _downloading = false;

  @override
  void initState() {
    super.initState();
    _set = widget.templateSet;
  }

  /// [양식(빈 체크시트) 다운로드] 실제 검사 없이 현재 항목 구성 그대로
  /// "입력값이 비어있는" PDF/Word 파일을 내려받는다. 이 문서를 기준으로
  /// 앞으로 계속 제·개정해 나가면 된다는 요청에 따라, 템플릿 편집 화면에
  /// 바로가기를 둔다.
  Future<void> _downloadBlankTemplate({required bool pdf}) async {
    final data = context.read<DataService>();
    final group = data.groupById(_set.groupId);
    final customer = _set.customerId == null
        ? null
        : data.customerById(_set.customerId!);
    setState(() => _downloading = true);
    try {
      final blankSession = data.buildBlankSession(
        templateSet: _set,
        groupName: group?.name ?? _set.name,
        customerName: customer?.name ?? '',
      );
      if (pdf) {
        await DocumentExportService.exportAndShareBlankTemplatePdf(
          blankSession,
          revisionLabel: _set.latestRevisionLabel,
        );
      } else {
        await DocumentExportService.exportAndShareBlankTemplateWord(
          blankSession,
          revisionLabel: _set.latestRevisionLabel,
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('양식 다운로드 실패: $e')));
      }
    } finally {
      if (mounted) setState(() => _downloading = false);
    }
  }

  void _showDownloadSheet() {
    if (_set.items.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('등록된 검사 항목이 없어 양식을 만들 수 없습니다.')),
      );
      return;
    }
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                '검수 양식 다운로드',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
              ),
              const SizedBox(height: 4),
              Text(
                '입력값이 비어있는 양식지(${_set.items.length}개 항목)를 내려받습니다.',
                style: TextStyle(fontSize: 12.5, color: Colors.grey.shade600),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    _downloadBlankTemplate(pdf: true);
                  },
                  icon: const Icon(Icons.picture_as_pdf),
                  label: const Text('PDF로 다운로드'),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    _downloadBlankTemplate(pdf: false);
                  },
                  icon: const Icon(Icons.description),
                  label: const Text('Word로 다운로드'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // [버그 수정: 개정 이력 미기록 + 재정렬 시 데이터 손상]
  // 1) 기존에는 InspectionTemplateSet을 copyWith 없이 생성자로 직접
  //    재구성해 saveTemplateSet()을 호출하고 있었다. 이 방식은
  //    revisionHistory를 넘기지 않으므로 저장할 때마다 기존 개정 이력이
  //    통째로 사라지고 새 변경도 전혀 기록되지 않았다(= "제·개정 이력"
  //    패널이 갱신되지 않던 원인). 이제 saveTemplateSetWithRevision()으로
  //    교체해 변경 내용을 담은 개정 이력 한 줄을 자동 기록한다.
  // 2) _reorder()는 item을 InspectionItemTemplate(...) 생성자로 일부
  //    필드(id/order/title/shortTitle/type/description/ngReasons/
  //    checklistRows/measurementTabs/photoSlotLabels/referenceImageUrls)만
  //    옮기고 tableColumns/tableRows(PM 데이터 테이블) 등 나머지 필드는
  //    전부 기본값으로 초기화해버려, 드래그로 순서만 바꿔도 PM 컬럼 데이터가
  //    사라지는 손상이 있었다. copyWith(order: ...)로 교체해 다른 필드는
  //    전혀 건드리지 않도록 수정했다.
  Future<void> _persistWithRevision(
    InspectionTemplateSet newSet, {
    required String content,
  }) async {
    final data = context.read<DataService>();
    final saved = await data.saveTemplateSetWithRevision(
      newSet,
      content: content,
    );
    setState(() => _set = saved);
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
      await _persistWithRevision(
        _set.copyWith(items: [..._set.items, result]),
        content: '"${result.title}" 항목 추가',
      );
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
      await _persistWithRevision(
        _set.copyWith(items: items),
        content: '"${result.title}" 항목 내용 수정',
      );
    }
  }

  Future<void> _deleteItem(int index) async {
    final removedTitle = _set.items[index].title;
    final items = [..._set.items]..removeAt(index);
    await _persistWithRevision(
      _set.copyWith(items: items),
      content: '"$removedTitle" 항목 삭제',
    );
  }

  void _reorder(int oldIndex, int newIndex) {
    if (newIndex > oldIndex) newIndex -= 1;
    final items = [..._set.items];
    final item = items.removeAt(oldIndex);
    items.insert(newIndex, item);
    // reassign order values sequentially (다른 필드는 전혀 건드리지 않음)
    for (var i = 0; i < items.length; i++) {
      items[i] = items[i].copyWith(order: i + 1);
    }
    // 순서 변경은 내용 변경이 아니므로 개정 이력에는 기록하지 않는다
    // (기존 saveTemplateSet 그대로 사용, revisionHistory는 보존).
    final updated = _set.copyWith(items: items);
    setState(() => _set = updated);
    context.read<DataService>().saveTemplateSet(updated);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_set.name),
        actions: [
          _downloading
              ? const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16),
                  child: SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  ),
                )
              : IconButton(
                  icon: const Icon(Icons.download_outlined),
                  tooltip: '양식(빈 체크시트) 다운로드',
                  onPressed: _showDownloadSheet,
                ),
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
      final updated = _set.copyWith(name: ctrl.text.trim());
      setState(() => _set = updated);
      await context.read<DataService>().saveTemplateSet(updated);
    }
  }
}
