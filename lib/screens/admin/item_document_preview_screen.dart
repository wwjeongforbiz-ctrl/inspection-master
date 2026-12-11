import 'package:flutter/material.dart';
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';

import '../../models/inspection_item_template.dart';
import '../../services/data_service.dart';
import '../../services/document_export_service.dart';
import '../../theme/app_theme.dart';

/// 검사 항목 하나를 "실제 Word/PDF로 출력됐을 때의 모습" 그대로 미리 보는
/// 작은 팝업 창.
///
/// [요청 반영 이력]
/// - "미리보기 누르면 해당 항목의 Word 형태가 보여야 한다" → 입력 폼이
///   아니라 실제 출력 레이아웃(PdfPreview)으로 보여준다. 웹에서 Word(.docx)
///   를 직접 렌더링할 뷰어가 없으므로, PDF와 Word가 완전히 동일한 내용을
///   공유하는 DocumentExportService.buildPdfBytes()를 그대로 재사용한다.
/// - "해당 검수 항목에 대한 이미지만 보여달라" → itemOnly: true로 표지/
///   Summary/서명 페이지를 생략하고 그 항목만 렌더링한다.
/// - "미리보기가 너무 오래 걸린다, 창으로 간단하게 띄워줄 수 있게 해달라
///   (확인 목적)" → 전체 화면 Navigator.push 대신 작은 Dialog 팝업으로
///   띄우고(화면 전환 애니메이션/리빌드 비용 절감), PdfPreview의 래스터
///   해상도를 dpi 고정값으로 낮춰(기본값은 브라우저 창 폭 기준으로 계산되어
///   큰 모니터에서 불필요하게 고해상도로 렌더링됨) 렌더링 속도를 높인다.
///   확인 목적의 미리보기이므로 인쇄급 고해상도가 필요 없다.
Future<void> showItemDocumentPreviewDialog(
  BuildContext context, {
  required InspectionItemTemplate item,
  String groupName = '',
}) {
  return showDialog<void>(
    context: context,
    builder: (_) => Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560, maxHeight: 760),
        child: _ItemDocumentPreviewDialog(item: item, groupName: groupName),
      ),
    ),
  );
}

class _ItemDocumentPreviewDialog extends StatelessWidget {
  final InspectionItemTemplate item;
  final String groupName;

  const _ItemDocumentPreviewDialog({
    required this.item,
    required this.groupName,
  });

  @override
  Widget build(BuildContext context) {
    final data = context.read<DataService>();
    final session = data.buildSingleItemPreviewSession(
      item,
      groupName: groupName,
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            color: AppColors.primary,
            padding: const EdgeInsets.fromLTRB(16, 10, 6, 10),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    '미리보기 · ${item.title}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                IconButton(
                  tooltip: 'Word로 다운로드',
                  icon: const Icon(
                    Icons.description_outlined,
                    color: Colors.white,
                    size: 20,
                  ),
                  onPressed: () async {
                    try {
                      await DocumentExportService.exportAndShareBlankTemplateWord(
                        session,
                        itemOnly: true,
                      );
                    } catch (e) {
                      if (context.mounted) {
                        ScaffoldMessenger.of(
                          context,
                        ).showSnackBar(SnackBar(content: Text('다운로드 실패: $e')));
                      }
                    }
                  },
                ),
                IconButton(
                  tooltip: '닫기',
                  icon: const Icon(Icons.close, color: Colors.white, size: 20),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
          ),
          Expanded(
            child: Container(
              color: AppColors.bg,
              child: PdfPreview(
                build: (format) => DocumentExportService.buildPdfBytes(
                  session,
                  itemOnly: true,
                ),
                canChangeOrientation: false,
                canChangePageFormat: false,
                canDebug: false,
                allowSharing: false,
                allowPrinting: false,
                useActions: false,
                // [성능] 기본값은 브라우저 창 폭(devicePixelRatio 포함)을
                // 기준으로 DPI를 계산해 큰 모니터에서는 인쇄용에 가까운
                // 고해상도로 래스터링된다. 확인 목적의 작은 팝업이므로
                // 화면 표시에 충분한 낮은 DPI로 고정해 렌더링 시간을 줄인다.
                dpi: 100,
                maxPageWidth: 520,
                pdfFileName: '${item.shortTitle}_미리보기.pdf',
              ),
            ),
          ),
        ],
      ),
    );
  }
}
