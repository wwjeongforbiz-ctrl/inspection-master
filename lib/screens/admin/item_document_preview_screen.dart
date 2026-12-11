import 'package:flutter/material.dart';
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';

import '../../models/inspection_item_template.dart';
import '../../services/data_service.dart';
import '../../services/document_export_service.dart';
import '../../theme/app_theme.dart';

/// 검사 항목 하나를 "실제 Word/PDF로 출력됐을 때의 모습" 그대로 미리 보는
/// 화면.
///
/// [요청 반영] "미리보기 누르면 해당 항목의 Word 형태가 보여야 한다"는
/// 지적에 따라, 기존에는 입력 폼(ItemEditScreen readOnly) 형태로만 보이던
/// 미리보기를 실제 출력 레이아웃으로 바꾼다. 웹에서 Word(.docx)를 직접
/// 렌더링할 뷰어가 없으므로, PDF와 Word가 완전히 동일한 내용을 공유하는
/// 기존 DocumentExportService.buildPdfBytes()를 그대로 재사용해 PDF
/// 형태로 보여준다(새 렌더링 로직 없음 — Word로 다운로드해도 같은 표/
/// 레이아웃이 나온다). 우측 상단 "Word로 다운로드" 버튼으로 실제 .docx
/// 파일도 받을 수 있다.
class ItemDocumentPreviewScreen extends StatelessWidget {
  final InspectionItemTemplate item;
  final String groupName;

  const ItemDocumentPreviewScreen({
    super.key,
    required this.item,
    this.groupName = '',
  });

  @override
  Widget build(BuildContext context) {
    final data = context.read<DataService>();
    final session = data.buildSingleItemPreviewSession(
      item,
      groupName: groupName,
    );
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        title: Text('미리보기 · ${item.title}', overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(
            tooltip: 'Word로 다운로드',
            icon: const Icon(Icons.description_outlined),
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
        ],
      ),
      body: PdfPreview(
        build: (format) =>
            DocumentExportService.buildPdfBytes(session, itemOnly: true),
        canChangeOrientation: false,
        canChangePageFormat: false,
        canDebug: false,
        allowSharing: false,
        allowPrinting: false,
        pdfFileName: '${item.shortTitle}_미리보기.pdf',
      ),
    );
  }
}
