import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../models/inspection_result.dart';
import '../services/data_service.dart';
import '../services/document_export_service.dart';
import '../theme/app_theme.dart';
import 'checklist_screen.dart';
import 'complete_screen.dart';

class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final data = context.watch<DataService>();
    final sessions = data.sessions;

    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(title: const Text('검사 이력')),
      body: SafeArea(
        child: sessions.isEmpty
            ? Center(
                child: Text(
                  '검사 이력이 없습니다.',
                  style: TextStyle(color: Colors.grey.shade600),
                ),
              )
            : ListView.separated(
                padding: const EdgeInsets.all(14),
                itemCount: sessions.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (context, index) =>
                    _sessionCard(context, sessions[index], data),
              ),
      ),
    );
  }

  Widget _sessionCard(
    BuildContext context,
    InspectionSession s,
    DataService data,
  ) {
    final completed = s.isCompleted;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${s.customerName} · ${s.groupName}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
                    ),
                  ),
                ),
                StatusChip(
                  label: completed ? '완료' : '진행중',
                  color: completed ? AppColors.ok : AppColors.na,
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'SN# ${s.equipSerial}   |   작업자: ${s.inspectorName}',
              style: TextStyle(color: Colors.grey.shade700, fontSize: 13),
            ),
            Text(
              DateFormat('yyyy-MM-dd HH:mm').format(s.startedAt),
              style: TextStyle(color: Colors.grey.shade500, fontSize: 12),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                _miniStat('전체', s.totalCount, AppColors.primary),
                const SizedBox(width: 8),
                _miniStat('OK', s.okCount, AppColors.ok),
                const SizedBox(width: 8),
                _miniStat('NG', s.ngCount, AppColors.ng),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => completed
                              ? CompleteScreen(sessionId: s.id)
                              : ChecklistScreen(sessionId: s.id),
                        ),
                      );
                    },
                    icon: Icon(
                      completed ? Icons.description : Icons.play_arrow,
                      size: 18,
                    ),
                    label: Text(completed ? '상세 보기' : '이어하기'),
                  ),
                ),
                if (completed) ...[
                  const SizedBox(width: 8),
                  IconButton(
                    tooltip: 'PDF 출력',
                    icon: const Icon(
                      Icons.picture_as_pdf,
                      color: AppColors.primary,
                    ),
                    onPressed: () async {
                      try {
                        await DocumentExportService.exportAndSharePdf(
                          s,
                          equipModel: data.unitById(s.equipUnitId)?.customerModel,
                        );
                      } catch (e) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('PDF 출력 실패: $e')),
                          );
                        }
                      }
                    },
                  ),
                  IconButton(
                    tooltip: 'Word 출력',
                    icon: const Icon(
                      Icons.description,
                      color: AppColors.primary,
                    ),
                    onPressed: () async {
                      try {
                        await DocumentExportService.exportAndShareWord(
                          s,
                          equipModel: data.unitById(s.equipUnitId)?.customerModel,
                        );
                      } catch (e) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('Word 출력 실패: $e')),
                          );
                        }
                      }
                    },
                  ),
                ],
                IconButton(
                  tooltip: '삭제',
                  icon: const Icon(Icons.delete_outline, color: Colors.grey),
                  onPressed: () async {
                    final confirm = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: const Text('삭제 확인'),
                        content: const Text('이 검사 이력을 삭제하시겠습니까?'),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(ctx, false),
                            child: const Text('취소'),
                          ),
                          TextButton(
                            onPressed: () => Navigator.pop(ctx, true),
                            child: const Text('삭제'),
                          ),
                        ],
                      ),
                    );
                    if (confirm == true) {
                      await data.deleteSession(s.id);
                    }
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _miniStat(String label, int value, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        '$label $value',
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w700,
          fontSize: 12,
        ),
      ),
    );
  }
}
