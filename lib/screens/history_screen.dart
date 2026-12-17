import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../models/inspection_result.dart';
import '../services/data_service.dart';
import '../services/document_export_service.dart';
import '../theme/app_theme.dart';
import '../utils/session_label.dart';
import '../widgets/app_shell.dart';
import '../widgets/responsive_layout.dart';
import 'checklist_screen.dart';
import 'complete_screen.dart';

class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key});

  Future<void> _importSessionFromFile(BuildContext context) async {
    final data = context.read<DataService>();
    try {
      final result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['json'],
        withData: true,
      );
      if (result == null || result.files.isEmpty) return;
      final file = result.files.single;
      final bytes = file.bytes;
      if (bytes == null) {
        throw Exception('파일 내용을 읽을 수 없습니다.');
      }
      final jsonStr = utf8.decode(bytes);
      final map = Map<dynamic, dynamic>.from(jsonDecode(jsonStr) as Map);
      final session = await data.importSession(map);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '가져오기 완료: ${session.customerName} · ${session.groupName}',
            ),
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('가져오기 실패: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = context.watch<DataService>();
    final sessions = data.sessions;

    // [요청 반영] 태블릿 가로/모니터 등 넓은 화면에서는 다른 관리 화면과
    // 동일한 좌측 사이드바를 공유해 일관된 전문 대시보드처럼 보이게 하고,
    // 좁은 화면(폰)에서는 기존 AppBar 기반 모바일 레이아웃을 그대로 유지한다.
    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= kWideScreenBreakpoint;
        final listBody = sessions.isEmpty
            ? Center(
                child: Text(
                  '검사 이력이 없습니다.',
                  style: TextStyle(color: Colors.grey.shade600),
                ),
              )
            : isWide
            ? ResponsiveCardWrap(
                idealCardWidth: 380,
                children: sessions
                    .map((s) => _SessionCard(session: s, data: data))
                    .toList(),
              )
            : ListView.separated(
                padding: const EdgeInsets.all(14),
                itemCount: sessions.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (context, index) =>
                    _SessionCard(session: sessions[index], data: data),
              );

        if (isWide) {
          return DesktopScaffold(
            selected: AppSection.history,
            title: '검사 이력',
            actions: [
              IconButton(
                tooltip: '다른 기기에서 검사한 파일 가져오기 (JSON)',
                icon: const Icon(Icons.file_open, color: AppColors.primary),
                onPressed: () => _importSessionFromFile(context),
              ),
            ],
            body: DesktopBody(maxWidth: 820, child: listBody),
          );
        }
        return Scaffold(
          backgroundColor: AppColors.bg,
          appBar: AppBar(
            title: const Text('검사 이력'),
            actions: [
              IconButton(
                tooltip: '다른 기기에서 검사한 파일 가져오기 (JSON)',
                icon: const Icon(Icons.file_open),
                onPressed: () => _importSessionFromFile(context),
              ),
            ],
          ),
          body: SafeArea(child: listBody),
        );
      },
    );
  }

}

/// [버그 수정: PDF/Word 출력 버튼에 로딩 표시 없음] 기존에는 이 카드가
/// StatelessWidget(HistoryScreen) 안의 메서드로 그려져 PDF/Word 생성 중
/// 로딩 상태를 표시할 수 없었다. 51개 항목 + 이미지가 포함된 문서는 생성에
/// 몇 초가 걸리는데, 버튼을 눌러도 화면이 전혀 반응하지 않아 "눌리지 않은
/// 줄" 알고 여러 번 누르거나 한참 기다리게 되는 문제(요청 반영)가 있었다.
/// 체크리스트/완료 화면과 동일하게 _exportingPdf/_exportingWord/
/// _exportingJson 상태를 두어, 누른 즉시 스피너로 바뀌고 버튼이
/// 비활성화되도록 StatefulWidget으로 분리했다.
class _SessionCard extends StatefulWidget {
  final InspectionSession session;
  final DataService data;
  const _SessionCard({required this.session, required this.data});

  @override
  State<_SessionCard> createState() => _SessionCardState();
}

class _SessionCardState extends State<_SessionCard> {
  bool _exportingPdf = false;
  bool _exportingWord = false;
  bool _exportingJson = false;

  @override
  Widget build(BuildContext context) {
    final s = widget.session;
    final data = widget.data;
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
                    sessionSummaryLabel(s, data),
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
              'SN# ${s.equipSerial}   |   작업자: '
              '${<String>{s.inspectorName, s.engineerSw, s.engineerElectric}.where((n) => n.trim().isNotEmpty).join(', ')}',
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
                      // 완료된 이력은 결과 요약/서명 화면(CompleteScreen)을 보여주고,
                      // 그 화면 안에 있는 "검수 화면 보기" 버튼을 통해 전체 체크리스트로
                      // 이동할 수 있다(그 경우 첫 항목부터 보이도록 ChecklistScreen에서
                      // startFromFirst 옵션을 전달한다). 진행중 이력은 기존처럼 바로
                      // 체크리스트(이어하기)로 들어간다.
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
                // [요청 반영] 진행중인 검사도 현재까지 입력된 내용 그대로
                // PDF/Word로 미리 출력해볼 수 있어야 하므로, 완료 여부와
                // 무관하게 항상 출력 버튼을 노출한다.
                const SizedBox(width: 8),
                IconButton(
                  tooltip: 'PDF 출력',
                  icon: _exportingPdf
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(
                          Icons.picture_as_pdf,
                          color: AppColors.primary,
                        ),
                  onPressed: _exportingPdf
                      ? null
                      : () async {
                          setState(() => _exportingPdf = true);
                          try {
                            await DocumentExportService.exportAndSharePdf(
                              s,
                              equipModel: data
                                  .unitById(s.equipUnitId)
                                  ?.customerModel,
                              // [요청 반영, Rev. 관리 A안]
                              revisionLabel: data
                                  .templateSetById(s.templateSetId)
                                  ?.latestRevisionLabel,
                            );
                          } catch (e) {
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text('PDF 출력 실패: $e')),
                              );
                            }
                          } finally {
                            if (mounted) setState(() => _exportingPdf = false);
                          }
                        },
                ),
                IconButton(
                  tooltip: 'Word 출력',
                  icon: _exportingWord
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(
                          Icons.description,
                          color: AppColors.primary,
                        ),
                  onPressed: _exportingWord
                      ? null
                      : () async {
                          setState(() => _exportingWord = true);
                          try {
                            await DocumentExportService.exportAndShareWord(
                              s,
                              equipModel: data
                                  .unitById(s.equipUnitId)
                                  ?.customerModel,
                              revisionLabel: data
                                  .templateSetById(s.templateSetId)
                                  ?.latestRevisionLabel,
                            );
                          } catch (e) {
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text('Word 출력 실패: $e')),
                              );
                            }
                          } finally {
                            if (mounted) {
                              setState(() => _exportingWord = false);
                            }
                          }
                        },
                ),
                IconButton(
                  tooltip: '다른 컴퓨터로 옮기기 (JSON 내보내기)',
                  icon: _exportingJson
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.ios_share, color: AppColors.primary),
                  onPressed: _exportingJson
                      ? null
                      : () async {
                          setState(() => _exportingJson = true);
                          try {
                            await DocumentExportService.exportAndShareSessionJson(
                              s,
                            );
                          } catch (e) {
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text('JSON 내보내기 실패: $e')),
                              );
                            }
                          } finally {
                            if (mounted) {
                              setState(() => _exportingJson = false);
                            }
                          }
                        },
                ),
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
