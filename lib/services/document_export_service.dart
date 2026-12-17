import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter/services.dart' show rootBundle;
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

import '../models/inspection_result.dart';
import '../models/inspection_item_template.dart';
import '../utils/equip_cover_label.dart';
import '../utils/item_category.dart';
import '../utils/spec_red_text.dart';
import 'docx_builder.dart';
import 'reference_image_loader.dart';
import 'web_download.dart';

/// He Leak Check 등 photoSlots가 "PM1 Pre, PM1 Post, PM2 Pre, PM2 Post,
/// PM3 Pre, PM3 Post" 6칸 패턴일 때 Chamber(행)별 Pre/Post 사진 쌍으로
/// 재구성한 결과. item_detail_screen.dart의 _photoSlotGrid()와 동일한
/// 매칭 규칙을 PDF/Word 출력에도 동일하게 적용하기 위한 헬퍼(요청 #10).
class _PhotoSlotGridRow {
  final String label;
  final String? pre;
  final String? post;
  _PhotoSlotGridRow(this.label, this.pre, this.post);
}

List<_PhotoSlotGridRow>? _photoSlotGridRows(List<PhotoSlotResult> slots) {
  if (slots.length != 6) return null;
  final rows = <_PhotoSlotGridRow>[];
  for (var i = 0; i < slots.length; i += 2) {
    final preSlot = slots[i];
    final postSlot = slots[i + 1];
    final preParts = preSlot.label.trim().split(RegExp(r'\s+'));
    final postParts = postSlot.label.trim().split(RegExp(r'\s+'));
    if (preParts.length != 2 || postParts.length != 2) return null;
    if (preParts[0] != postParts[0]) return null;
    if (preParts[1] != 'Pre' || postParts[1] != 'Post') return null;
    rows.add(
      _PhotoSlotGridRow(preParts[0], preSlot.base64Data, postSlot.base64Data),
    );
  }
  return rows;
}

class DocumentExportService {
  // 요청: PDF 생성 시 매번 Google Fonts 서버(fonts.gstatic.com)에서 약 6MB의
  // 한글 폰트(NotoSansKR)를 네트워크로 다운로드하던 것이 문제였다. 사용자의
  // 네트워크 환경(회사 방화벽, 느린 연결 등)에서 이 요청이 지연/차단되면
  // 아무 타임아웃 없이 무한정 대기하게 되어 PDF 출력 버튼을 누른 브라우저
  // 탭이 완전히 멈춘 것처럼 보이는(RESULT_CODE_HUNG) 현상이 발생했다.
  // 폰트를 앱 assets에 내장하고 rootBundle로 로드하도록 바꿔 네트워크
  // 의존성을 완전히 제거한다(오프라인에서도 항상 즉시 생성됨).
  static pw.Font? _cachedFontRegular;
  static pw.Font? _cachedFontBold;

  static Future<pw.Font> _loadLocalFont(String assetPath) async {
    final data = await rootBundle.load(assetPath);
    return pw.Font.ttf(data);
  }

  static Future<pw.Font> _fontRegular() async {
    return _cachedFontRegular ??= await _loadLocalFont(
      'assets/fonts/NotoSansKR-Regular.ttf',
    );
  }

  static Future<pw.Font> _fontBold() async {
    return _cachedFontBold ??= await _loadLocalFont(
      'assets/fonts/NotoSansKR-Bold.ttf',
    );
  }

  // Windows(및 Linux/macOS) 데스크톱에서는 share_plus/printing이 모바일과
  // 동일하게 OS의 "공유" 패널(Windows는 WinRT DataTransferManager Share UI,
  // 즉 카카오톡/Zoom/Teams 등으로 보내기 창)을 띄운다. 데스크톱에서는 이
  // 패널이 자연스럽지 않고(보낼 대상 앱이 마땅치 않음) 사용자가 기대하는
  // 동작은 "다른 이름으로 저장" 다이얼로그이므로, 데스크톱 플랫폼에서는
  // file_picker의 네이티브 저장 다이얼로그로 바이트를 직접 저장한다.
  static bool get _isDesktop =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.windows ||
          defaultTargetPlatform == TargetPlatform.linux ||
          defaultTargetPlatform == TargetPlatform.macOS);

  static Future<void> _saveOrShare(
    Uint8List bytes,
    String fileName,
    String mimeType, {
    List<String>? allowedExtensions,
  }) async {
    if (kIsWeb) {
      downloadBytesAsFile(bytes, fileName, mimeType);
      return;
    }
    if (_isDesktop) {
      await FilePicker.saveFile(
        dialogTitle: '파일 저장',
        fileName: fileName,
        type: FileType.custom,
        allowedExtensions: allowedExtensions,
        bytes: bytes,
      );
      return;
    }
    // 모바일(Android/iOS): 기존과 동일하게 공유 시트 사용.
    final xFile = XFile.fromData(bytes, name: fileName, mimeType: mimeType);
    await Share.shareXFiles([xFile], text: fileName);
  }

  static String _fileBaseName(InspectionSession s) {
    // [양식 다운로드 기능] 빈 양식 세션(buildBlankSession)은 id를 'blank_'로
    // 시작하도록 만들어두었다. 이 경우 호기 번호/시각 대신 설비군명을 쓴
    // 깔끔한 파일명(예: "검수양식_LPRR")을 사용한다.
    if (s.id.startsWith('blank_')) {
      return '검수양식_${s.groupName}';
    }
    final date = DateFormat(
      'yyyyMMdd_HHmm',
    ).format(s.completedAt ?? s.startedAt);
    return '검수결과_${s.equipSerial}_$date';
  }

  // ============================= PDF =============================
  /// [itemOnly] true면 표지/Summary/Acceptance 서명 페이지를 모두 생략하고
  /// session.items에 들어있는 항목(들)만 머리글/바닥글이 있는 본문 페이지로
  /// 렌더링한다. 검수 양식 관리 화면의 "항목 미리보기"처럼 "이 검사 항목이
  /// 실제로 어떻게 출력되는지"만 보고 싶을 때 쓴다(표지/총괄표/서명란은
  /// 항목 하나만 볼 때는 불필요한 군더더기이므로 요청에 따라 제외).
  static Future<Uint8List> buildPdfBytes(
    InspectionSession session, {
    String? equipModel,
    String? revisionLabel,
    bool itemOnly = false,
  }) async {
    final doc = pw.Document();
    final fontData = await _fontRegular();
    final fontBold = await _fontBold();

    final okColor = PdfColor.fromHex('#28A745');
    final ngColor = PdfColor.fromHex('#DC3545');
    final primaryColor = PdfColor.fromHex('#1B365D');

    final model = (equipModel != null && equipModel.isNotEmpty)
        ? equipModel
        : session.groupName;
    // [요청 반영] 표지 제목(KORONA™ RTP-12LR/LPRR)과 공정 라벨(RTS/ISSG)은
    // 설비군(session.groupName)에 따라 달라져야 하므로 하드코딩 대신 동적으로
    // 결정한다(equip_cover_label.dart).
    final coverLabel = resolveEquipCoverLabel(session.groupName);
    // [요청 반영, Rev. 관리 A안] 바닥글 Rev. 표기는 호출 측(화면)에서 세션이
    // 사용한 양식(InspectionTemplateSet)의 개정 이력 중 최신 항목을 조회해
    // 전달한다. 전달되지 않거나(개정 이력이 아직 없는 설비군) 빈 값이면
    // 기존 고정 문구(kDefaultRevisionLabel)로 폴백한다.
    final revLabel = (revisionLabel != null && revisionLabel.isNotEmpty)
        ? revisionLabel
        : kDefaultRevisionLabel;
    final reportDate = session.completedAt ?? session.startedAt;
    // [서명지 Date 수정 요청 반영] "Acceptance of the Test" 서명 페이지의
    // Date 칸은 사용자가 서명 화면에서 직접 지정했으면 그 값을 쓴다.
    final acceptanceDate = session.acceptanceDisplayDate;

    // dataTable 행에 첨부된 "참고 사진"(예: SPEC이 숫자가 아니라 "사진 참조"인 경우)을
    // 모두 미리 로드해둔다. asset 경로/네트워크 URL 모두 지원하며, 실패한 항목은
    // 조용히 생략한다.
    final referenceImageUrls = <String>{
      for (final item in session.items)
        if (itemTypeFromStr(item.typeStr) == InspectionItemType.dataTable) ...[
          for (final row in item.tableRows) ...row.referenceImageUrls,
          ...item.referenceImageUrls,
        ],
      for (final item in session.items)
        if (itemTypeFromStr(item.typeStr) == InspectionItemType.measurement)
          for (final tab in item.measurementTabs)
            if (tab.referenceImageUrl != null) tab.referenceImageUrl!,
    };
    final referenceImages = await ReferenceImageLoader.loadAll(
      referenceImageUrls,
    );

    pw.Widget statusBadge(String label, PdfColor color) => pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: pw.BoxDecoration(
        color: color,
        borderRadius: pw.BorderRadius.circular(4),
      ),
      child: pw.Text(
        label,
        style: pw.TextStyle(
          color: PdfColors.white,
          fontSize: 9,
          font: fontBold,
        ),
      ),
    );

    // ============================= Cover Page =============================
    // 요청 #1/#2: 원본 문서(orig_page-01/02.png)를 픽셀 단위로 분석한 결과,
    // 표지/본문 페이지 모두 아래와 같은 동일한 3행 머리글 표가 반복되고
    // 있음을 확인했다. 6칸 그리드의 픽셀 폭 비율(94:123:87:136:111:135,
    // 총 686px)을 그대로 flex 비율로 사용하며, 1행의 제목 칸은 이 6칸
    // 중 앞 4칸(94+123+87+136=440)을 시각적으로 병합한 폭을 갖는다.
    // pdf 패키지의 pw.TableRow는 colSpan(칸 병합)을 지원하지 않으므로
    // (pdf-3.12.0/lib/src/widgets/table.dart 확인), Table 대신 Row+Expanded
    // 조합으로 각 행을 구성해 병합 효과를 낸다. 각 셀은 개별 Container에
    // 우측/하단 테두리만 그리고, 전체를 감싸는 Container가 좌상단 테두리를
    // 담당해 격자선이 중복 없이 딱 한 번씩만 그려지도록 한다.
    const originGrey = PdfColor.fromInt(0xFF606060);
    const originBlue = PdfColor.fromInt(0xFF1F497D);
    const originBorder = PdfColor.fromInt(0xFF000000);

    pw.Widget originHdrCell({
      required int flex,
      required String text,
      bool grey = false,
      pw.Font? font,
      PdfColor? textColor,
      double fontSize = 9,
      bool showRight = true,
      bool showBottom = true,
    }) {
      return pw.Expanded(
        flex: flex,
        child: pw.Container(
          height: 20,
          decoration: pw.BoxDecoration(
            color: grey ? originGrey : null,
            border: pw.Border(
              right: showRight
                  ? const pw.BorderSide(color: originBorder, width: 0.6)
                  : pw.BorderSide.none,
              bottom: showBottom
                  ? const pw.BorderSide(color: originBorder, width: 0.6)
                  : pw.BorderSide.none,
            ),
          ),
          alignment: pw.Alignment.center,
          padding: const pw.EdgeInsets.symmetric(horizontal: 4),
          child: pw.Text(
            text,
            textAlign: pw.TextAlign.center,
            maxLines: 1,
            overflow: pw.TextOverflow.clip,
            style: pw.TextStyle(
              font: font ?? fontData,
              fontSize: fontSize,
              color: textColor ?? (grey ? PdfColors.white : PdfColors.black),
            ),
          ),
        ),
      );
    }

    // 원본과 동일한 3행 머리글 블록. 표지/본문 페이지 양쪽에서 재사용된다.
    pw.Widget originHeaderBlock(pw.Context context) {
      final pageLabel = '${context.pageNumber} / ${context.pagesCount}';
      return pw.Container(
        decoration: const pw.BoxDecoration(
          border: pw.Border(
            top: pw.BorderSide(color: originBorder, width: 0.6),
            left: pw.BorderSide(color: originBorder, width: 0.6),
            right: pw.BorderSide(color: originBorder, width: 0.6),
            bottom: pw.BorderSide(color: originBorder, width: 0.6),
          ),
        ),
        child: pw.Column(
          children: [
            pw.Row(
              children: [
                originHdrCell(
                  flex: 440,
                  text: 'INSPECTION CHECK SHEET',
                  fontSize: 11,
                ),
                originHdrCell(
                  flex: 111,
                  text: 'Page',
                  grey: true,
                  font: fontBold,
                  fontSize: 10,
                ),
                originHdrCell(
                  flex: 135,
                  text: pageLabel,
                  fontSize: 10,
                  showRight: false,
                ),
              ],
            ),
            pw.Row(
              children: [
                originHdrCell(
                  flex: 94,
                  text: 'SITE',
                  grey: true,
                  font: fontBold,
                ),
                originHdrCell(flex: 123, text: session.customerName),
                originHdrCell(
                  flex: 87,
                  text: 'Equip. No.',
                  grey: true,
                  font: fontBold,
                ),
                originHdrCell(
                  flex: 136,
                  text: session.equipSerial,
                  font: fontBold,
                  textColor: originBlue,
                ),
                originHdrCell(
                  flex: 111,
                  text: 'Serial Number',
                  grey: true,
                  font: fontBold,
                ),
                originHdrCell(
                  flex: 135,
                  text: 'Equip. No.와 동일',
                  font: fontBold,
                  showRight: false,
                ),
              ],
            ),
            pw.Row(
              children: [
                originHdrCell(
                  flex: 94,
                  text: 'Fab-In',
                  grey: true,
                  font: fontBold,
                  showBottom: false,
                ),
                originHdrCell(flex: 123, text: '', showBottom: false),
                originHdrCell(
                  flex: 87,
                  text: 'H/W Setup',
                  grey: true,
                  font: fontBold,
                  showBottom: false,
                ),
                originHdrCell(flex: 136, text: '', showBottom: false),
                originHdrCell(
                  flex: 111,
                  text: 'Process Setup',
                  grey: true,
                  font: fontBold,
                  showBottom: false,
                ),
                originHdrCell(
                  flex: 135,
                  text: '',
                  showRight: false,
                  showBottom: false,
                ),
              ],
            ),
          ],
        ),
      );
    }

    // 원본과 동일한 하단 바닥글(Rev. / AP SYSTEMS Corporation / 모델명 3단
    // 배치). 요청 #1: 기존에는 표지 페이지만 이 바닥글이 없고 자체적인
    // "AP SYSTEMS Corporation" 서명 문구만 있었는데, 원본은 표지에도
    // 본문과 동일한 바닥글이 페이지 맨 아래에 반복된다. 서명 문구는 그대로
    // 유지하고, 이 바닥글을 표지 맨 아래에 추가로 배치해 통일한다.
    // footerModel: 원본 바닥글은 페이지에 관계없이 고정된 모델명 문구를
    // 사용하는 것으로 보이나(footer_zoom.png 확인), 안전하게 파라미터로
    // 받아 표지/본문에서 각각 명시적으로 지정하도록 한다.
    pw.Widget originFooterBlock({required String footerModel}) => pw.Column(
      children: [
        pw.Divider(color: PdfColors.grey400, thickness: 0.6),
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(
              // [요청 반영, Rev. 관리 A안] 고정 문구 대신, 세션이 사용한 양식의
              // 최신 개정 이력(또는 fallback 기본값)을 클로저로 캡처해 사용한다.
              revLabel,
              style: pw.TextStyle(
                font: fontData,
                fontSize: 8,
                color: PdfColors.grey600,
              ),
            ),
            pw.Text(
              'AP SYSTEMS Corporation',
              style: pw.TextStyle(
                font: fontBold,
                fontSize: 8,
                color: primaryColor,
              ),
            ),
            pw.Text(
              footerModel,
              style: pw.TextStyle(
                font: fontData,
                fontSize: 8,
                color: PdfColors.grey600,
              ),
            ),
          ],
        ),
      ],
    );

    pw.Widget coverRow(
      String label,
      String value, {
      PdfColor? valueColor,
      bool valueBold = false,
      bool isLast = false,
    }) => pw.Container(
      decoration: pw.BoxDecoration(
        border: pw.Border(
          bottom: isLast
              ? pw.BorderSide.none
              : const pw.BorderSide(color: PdfColors.grey400, width: 0.6),
        ),
      ),
      padding: const pw.EdgeInsets.symmetric(vertical: 10, horizontal: 4),
      child: pw.Row(
        children: [
          pw.SizedBox(
            width: 140,
            child: pw.Text(
              label,
              style: pw.TextStyle(
                font: fontBold,
                fontSize: 11,
                color: primaryColor,
              ),
            ),
          ),
          pw.Expanded(
            child: pw.Text(
              value,
              style: pw.TextStyle(
                font: valueBold ? fontBold : fontData,
                fontSize: 11,
                color: valueColor,
              ),
            ),
          ),
        ],
      ),
    );

    if (!itemOnly)
      doc.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.fromLTRB(28, 20, 28, 24),
          build: (context) => pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              // 요청 #1: 표지 페이지 최상단에도 본문과 동일한 3행 머리글이
              // 반복되어야 한다(원본 orig_page-01.png 확인).
              originHeaderBlock(context),
              pw.SizedBox(height: 40),
              pw.Center(
                child: pw.Column(
                  children: [
                    pw.Text(
                      coverLabel.fullTitle,
                      style: pw.TextStyle(
                        font: fontBold,
                        fontSize: 26,
                        color: PdfColors.black,
                      ),
                    ),
                    pw.SizedBox(height: 4),
                    pw.Container(
                      decoration: const pw.BoxDecoration(
                        border: pw.Border(
                          bottom: pw.BorderSide(
                            color: PdfColors.black,
                            width: 1,
                          ),
                        ),
                      ),
                      padding: const pw.EdgeInsets.only(bottom: 2),
                      child: pw.Text(
                        'INSPECTION CHECK SHEET',
                        style: pw.TextStyle(
                          font: fontBold,
                          fontSize: 24,
                          color: PdfColors.black,
                        ),
                      ),
                    ),
                    // [요청 반영] LR/LPRR/RPNA/LR2 등 공정명이 지정된 설비군만
                    // "(OOO 공정용)" 괄호 줄을 표시하고, MP/MPn/LPO 등 공정명이
                    // 없는 설비군은 이 줄 자체를 아예 그리지 않는다
                    // (equip_cover_label.dart: kGroupProcessLabels에 없으면 process=null).
                    if (coverLabel.process != null) ...[
                      pw.SizedBox(height: 8),
                      pw.Text(
                        coverLabel.processLabelText,
                        style: pw.TextStyle(font: fontData, fontSize: 14),
                      ),
                    ],
                  ],
                ),
              ),
              pw.SizedBox(height: 60),
              // 요청 #1: 원본과 동일한 6행 정보표(Equipment Model / Serial No /
              // Equipment Number / Customer Site / Test Engineer / Fab-In)로
              // 재구성. "Serial No"는 고정 문구, "Fab-In"은 항상 공백(원본도
              // 동일)이며, 모델에 새 필드를 추가할 필요가 없다.
              pw.Container(
                margin: const pw.EdgeInsets.symmetric(horizontal: 40),
                decoration: pw.BoxDecoration(
                  border: pw.Border.all(color: PdfColors.black, width: 0.8),
                ),
                child: pw.Column(
                  children: [
                    coverRow('Equipment Model', model),
                    coverRow(
                      'Serial No',
                      'Equip. No와 동일',
                      valueColor: originBlue,
                      valueBold: true,
                    ),
                    coverRow('Equipment Number', session.equipSerial),
                    coverRow('Customer Site', session.customerName),
                    // [담당자 다중화] 원본 문서는 "김기현,이혜린,최우혁"처럼
                    // 제조/SW/전장 담당자를 콤마로 나열한다. 중복/빈 값은
                    // 제외하고 입력된 이름만 순서대로 이어붙인다.
                    coverRow(
                      'Test Engineer',
                      {
                        session.inspectorName,
                        session.engineerSw,
                        session.engineerElectric,
                      }.where((n) => n.trim().isNotEmpty).join(','),
                    ),
                    coverRow('Fab-In', '', isLast: true),
                  ],
                ),
              ),
              pw.Spacer(),
              pw.Center(
                child: pw.Text(
                  'AP SYSTEMS Corporation',
                  style: pw.TextStyle(
                    font: fontData,
                    fontSize: 14,
                    color: PdfColors.black,
                  ),
                ),
              ),
              pw.SizedBox(height: 24),
              originFooterBlock(footerModel: coverLabel.fullTitle),
            ],
          ),
        ),
      );

    // ===================== Acceptance of the Test (서명 페이지) =====================
    // 요청: 원본 문서는 마지막 장이었으나, 사용자 요청에 따라 표지 바로
    // 다음 장(2번째 페이지)으로 위치를 옮긴다. 표지/본문과 동일한 3행
    // 머리글 및 바닥글을 사용하고, 중앙에 회색 배경의 타이틀, 소개 문단
    // (PJT no = equipSerial), Date, 6명의 서명자 필드(모델의 새 필드에서
    // 값을 가져옴)를 순서대로 배치한다.
    pw.Widget acceptanceField(String label, String value) => pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 22),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.SizedBox(
            width: 170,
            child: pw.Text(
              label,
              style: pw.TextStyle(font: fontBold, fontSize: 11),
            ),
          ),
          pw.SizedBox(
            width: 14,
            child: pw.Text(
              ':',
              style: pw.TextStyle(font: fontBold, fontSize: 11),
            ),
          ),
          pw.SizedBox(width: 10),
          pw.Text(
            value.trim().isEmpty ? '_______________' : '_${value.trim()}_',
            style: pw.TextStyle(font: fontData, fontSize: 11),
          ),
        ],
      ),
    );

    if (!itemOnly)
      doc.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.fromLTRB(28, 20, 28, 24),
          build: (context) => pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              originHeaderBlock(context),
              pw.SizedBox(height: 40),
              pw.Container(
                width: double.infinity,
                color: PdfColors.grey300,
                padding: const pw.EdgeInsets.symmetric(vertical: 10),
                alignment: pw.Alignment.center,
                child: pw.Text(
                  'Acceptance of the Test',
                  style: pw.TextStyle(font: fontData, fontSize: 20),
                ),
              ),
              pw.SizedBox(height: 30),
              pw.Padding(
                padding: const pw.EdgeInsets.symmetric(horizontal: 20),
                child: pw.RichText(
                  text: pw.TextSpan(
                    style: pw.TextStyle(font: fontBold, fontSize: 11),
                    children: [
                      const pw.TextSpan(
                        text: 'We confirm that the hardware of the PJT no ',
                      ),
                      pw.TextSpan(
                        text: '_${session.equipSerial}_',
                        style: pw.TextStyle(
                          font: fontBold,
                          fontSize: 11,
                          color: originBlue,
                        ),
                      ),
                      pw.TextSpan(
                        text:
                            '\n(KORONA ${coverLabel.model}) system has passed all tests specified in this document.'
                            '\nFor installation and set-up details, refer to the remarks on this document.',
                      ),
                    ],
                  ),
                ),
              ),
              pw.SizedBox(height: 34),
              pw.Padding(
                padding: const pw.EdgeInsets.symmetric(horizontal: 20),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    acceptanceField(
                      'Date',
                      DateFormat('yyyy-MM-dd').format(acceptanceDate),
                    ),
                    acceptanceField(
                      'Engineer(Manufacture)',
                      session.engineerManufactureDisplay,
                    ),
                    acceptanceField(
                      'Engineer(Electric)',
                      session.engineerElectricDisplay,
                    ),
                    acceptanceField('Engineer(S/W)', session.engineerSwDisplay),
                    acceptanceField(
                      'Engineer(Process)',
                      session.engineerProcessDisplay,
                    ),
                    acceptanceField(
                      '제조 Confirmer',
                      session.manufactureConfirmer,
                    ),
                    acceptanceField('FS Confirmer', session.fsConfirmer),
                  ],
                ),
              ),
              pw.Spacer(),
              originFooterBlock(footerModel: coverLabel.fullTitle),
            ],
          ),
        ),
      );

    // ============================= Summary Page =============================
    List<pw.Widget> buildSummaryPage() {
      final rows = <pw.TableRow>[
        pw.TableRow(
          decoration: const pw.BoxDecoration(color: PdfColors.grey200),
          children: [
            _cell('구분', fontBold, isHeader: true),
            _cell('Check Point', fontBold, isHeader: true),
            _cell('판정', fontBold, isHeader: true),
            _cell('검수일/최종 검수일', fontBold, isHeader: true),
            _cell('검수자/최종 검수자', fontBold, isHeader: true),
          ],
        ),
      ];
      final summaryDateFmt = DateFormat('yyyy-MM-dd');
      for (final item in session.items) {
        final cat = itemCategoryForTemplateId(item.templateId);
        final partLabel = partLabelForTemplateId(item.templateId);
        final isBarePart =
            item.templateId.startsWith('rtp_5_') ||
            item.templateId.startsWith('rtp_6_');
        final categoryCell = partLabel == null
            ? itemCategoryLabel(cat)
            : (isBarePart
                  ? partLabel
                  : '$partLabel\n${itemCategoryLabel(cat)}');
        final resultText = !item.completed ? '미완료' : (item.hasNg ? 'NG' : 'OK');
        final color = !item.completed
            ? PdfColors.grey600
            : (item.hasNg ? ngColor : okColor);
        final recordedDateText = item.recordedAt != null
            ? summaryDateFmt.format(item.recordedAt!)
            : (item.completed ? summaryDateFmt.format(reportDate) : '');
        final lastEditedDateText = item.lastEditedAt != null
            ? summaryDateFmt.format(item.lastEditedAt!)
            : '';
        rows.add(
          pw.TableRow(
            children: [
              _cell(categoryCell, fontData),
              _cell(item.title, fontData, align: pw.TextAlign.left),
              _cell(resultText, fontData, color: color),
              _cell(
                inspectorDateCellText(
                  completed: item.completed,
                  recordedDateText: recordedDateText,
                  lastEditedDateText: lastEditedDateText,
                ),
                fontData,
              ),
              _cell(
                inspectorNameCellText(
                  completed: item.completed,
                  recordedBy: item.recordedBy,
                  lastEditedBy: item.lastEditedBy,
                  fallbackName: session.inspectorNameForItem(item),
                ),
                fontData,
              ),
            ],
          ),
        );
      }
      return [
        pw.Text(
          '검수 결과 요약 (Summary)',
          style: pw.TextStyle(
            font: fontBold,
            fontSize: 14,
            color: primaryColor,
          ),
        ),
        pw.SizedBox(height: 8),
        pw.Table(
          border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
          defaultVerticalAlignment: pw.TableCellVerticalAlignment.middle,
          columnWidths: const {
            0: pw.FlexColumnWidth(1.1),
            1: pw.FlexColumnWidth(3.4),
            2: pw.FlexColumnWidth(1),
            3: pw.FlexColumnWidth(1.6),
            4: pw.FlexColumnWidth(1.4),
          },
          children: rows,
        ),
      ];
    }

    // 요청(페이지 하단 잘림 방지): 항목별로 "제목 + 최소한 첫 부분"이
    // 한 페이지 안에 함께 있어야 자연스러워 보이는 최소 높이(pt)를
    // 추정한다. 실측보다 넉넉하게(과대) 잡아야 안전하며, 표 전체 높이를
    // 정확히 계산할 필요는 없다 — 목표는 "제목만 페이지 맨 아래 걸리고
    // 본문 시작 부분이 다음 페이지로 넘어가는 현상"을 막는 것뿐이므로,
    // 헤더(제목줄+description)와 표의 헤더행+첫 1~2데이터행 정도만
    // 확보하면 충분하다. 항목 자체가 이보다 훨씬 커서 어차피 여러
    // 페이지에 걸쳐야 하는 경우(MFC S/N Check 29행 등)는 이 최소값만
    // 확보되면 나머지는 원본 문서와 동일하게 표 중간에서 자연스럽게
    // 페이지가 넘어간다(정상적인 분할이며 잘림이 아님).
    double minItemBlockHeight(InspectionItemResult item) {
      final type = itemTypeFromStr(item.typeStr);
      // 제목 줄(높이 ~26) + description(있으면 ~14)
      double h = 30 + (item.description.isNotEmpty ? 14 : 0);
      switch (type) {
        case InspectionItemType.simpleOkNg:
          // 판정 결과 텍스트 한 줄 정도
          h += 20;
          break;
        case InspectionItemType.checklistTable:
          // 표 헤더 + 최소 1~2행
          h += 60;
          break;
        case InspectionItemType.measurement:
          // Clamp Ring/Heater Block처럼 다이어그램+표가 통합된 첫 탭
          // 블록 전체가 잘리지 않도록, 측정 포인트 개수 기준 표 높이를
          // 그대로 재사용한다(측정 렌더링 로직의 blockHeight 계산과 동일
          // 공식: 행당 25pt, (pointCount+2)행). 참고 사진 유무와 무관하게
          // 이미지 쪽 높이도 동일하게 맞춰지므로 이 값이 곧 첫 탭의
          // 실제 필요 높이와 거의 일치한다.
          if (item.measurementTabs.isNotEmpty) {
            final firstTab = item.measurementTabs.first;
            final rowCount = firstTab.values.length + 2;
            h += (rowCount * 25.0).clamp(90.0, 900.0).toDouble() + 20;
          } else {
            h += 90;
          }
          break;
        case InspectionItemType.photoLog:
          h += 20;
          break;
        case InspectionItemType.dataTable:
          // 표 헤더 + 최소 2행 정도
          h += 70;
          break;
      }
      return h;
    }

    List<pw.Widget> buildItemBlock(InspectionItemResult item) {
      final type = itemTypeFromStr(item.typeStr);
      final widgets = <pw.Widget>[];
      widgets.add(
        pw.Container(
          margin: const pw.EdgeInsets.only(top: 14, bottom: 6),
          padding: const pw.EdgeInsets.symmetric(vertical: 6),
          decoration: const pw.BoxDecoration(
            border: pw.Border(
              bottom: pw.BorderSide(color: PdfColors.grey400, width: 0.7),
            ),
          ),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                // 요청 #9: rtp_5/rtp_6 항목은 바로 위 PART 섹션 헤더와 title이
                // 거의 동일해 중복으로 보이므로 shortTitle을 사용한다.
                (item.templateId.startsWith('rtp_5_') ||
                        item.templateId.startsWith('rtp_6_'))
                    ? item.shortTitle
                    : item.title,
                style: pw.TextStyle(
                  font: fontBold,
                  fontSize: 12,
                  color: primaryColor,
                ),
              ),
              !item.completed
                  ? statusBadge('미완료', PdfColors.grey600)
                  : (item.hasNg
                        ? statusBadge('NG', ngColor)
                        : statusBadge('OK', okColor)),
            ],
          ),
        ),
      );

      // 요청(신규 #7): 검수 제목 아래 소설명(description)을 작게 표시한다.
      // 원본 문서는 각 검사 항목 제목 바로 아래에 검사 방법/설명 문구가
      // 작은 글씨로 들어가 있으나, 기존 코드에는 이를 렌더링하는 부분이
      // 전혀 없었다.
      if (item.description.isNotEmpty) {
        widgets.add(
          pw.Padding(
            padding: const pw.EdgeInsets.only(bottom: 6),
            child: pw.Text(
              item.description,
              style: pw.TextStyle(
                font: fontData,
                fontSize: 8.5,
                color: PdfColors.grey700,
              ),
            ),
          ),
        );
      }

      switch (type) {
        case InspectionItemType.simpleOkNg:
          widgets.add(
            pw.Text(
              '판정 결과 : ${item.overallResult == JudgeResult.ok ? 'OK' : (item.overallResult == JudgeResult.ng ? 'NG' : '-')}',
              style: pw.TextStyle(font: fontData, fontSize: 10),
            ),
          );
          if (item.overallResult == JudgeResult.ng) {
            widgets.add(pw.SizedBox(height: 3));
            widgets.add(
              pw.Text(
                'NG 사유 : ${item.ngCauses.join(", ")}',
                style: pw.TextStyle(
                  font: fontData,
                  fontSize: 10,
                  color: ngColor,
                ),
              ),
            );
            if (item.ngDetail.isNotEmpty) {
              widgets.add(
                pw.Text(
                  '상세 내용 : ${item.ngDetail}',
                  style: pw.TextStyle(font: fontData, fontSize: 10),
                ),
              );
            }
          }
          break;
        case InspectionItemType.checklistTable:
          widgets.add(
            pw.Table(
              border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
              defaultVerticalAlignment: pw.TableCellVerticalAlignment.middle,
              columnWidths: const {
                0: pw.FlexColumnWidth(3),
                1: pw.FlexColumnWidth(2),
                2: pw.FlexColumnWidth(2),
              },
              children: [
                pw.TableRow(
                  decoration: const pw.BoxDecoration(color: PdfColors.grey200),
                  children: [
                    _cell('Check Item', fontBold, isHeader: true),
                    _cell('위치', fontBold, isHeader: true),
                    _cell('결과', fontBold, isHeader: true),
                  ],
                ),
                ...item.checklistRows.map(
                  (r) => pw.TableRow(
                    children: [
                      _cell(r.name, fontData),
                      _cell(r.location, fontData),
                      _cell(
                        r.result == JudgeResult.ok
                            ? 'OK'
                            : (r.result == JudgeResult.ng ? 'NG' : '-'),
                        fontData,
                        color: r.result == JudgeResult.ng
                            ? ngColor
                            : (r.result == JudgeResult.ok ? okColor : null),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
          if (item.overallResult == JudgeResult.ng ||
              item.checklistRows.any((r) => r.result == JudgeResult.ng)) {
            if (item.ngCauses.isNotEmpty) {
              widgets.add(pw.SizedBox(height: 4));
              widgets.add(
                pw.Text(
                  'NG 사유 : ${item.ngCauses.join(", ")}',
                  style: pw.TextStyle(
                    font: fontData,
                    fontSize: 10,
                    color: ngColor,
                  ),
                ),
              );
            }
            if (item.ngDetail.isNotEmpty) {
              widgets.add(
                pw.Text(
                  '상세 내용 : ${item.ngDetail}',
                  style: pw.TextStyle(font: fontData, fontSize: 10),
                ),
              );
            }
          }
          break;
        case InspectionItemType.measurement:
          for (final tab in item.measurementTabs) {
            widgets.add(pw.SizedBox(height: 6));
            widgets.add(
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text(
                    '[${tab.tabName}]  ${tab.specLabel}',
                    style: pw.TextStyle(font: fontBold, fontSize: 10),
                  ),
                  statusBadge(
                    tab.isComplete ? (tab.isPass ? 'PASS' : 'FAIL') : '미완료',
                    tab.isComplete
                        ? (tab.isPass ? okColor : ngColor)
                        : PdfColors.grey,
                  ),
                ],
              ),
            );
            // 원본 문서(Heater Block/Clamp Ring 등)와 동일하게 "측정번호 /
            // 측정값" 2열 표 + 마지막 "결과 : PASS/FAIL" 행으로 출력한다.
            widgets.add(pw.SizedBox(height: 4));
            final measRows = <pw.TableRow>[
              pw.TableRow(
                decoration: const pw.BoxDecoration(color: PdfColors.grey200),
                children: [
                  _cell('측정번호', fontBold, isHeader: true),
                  _cell('측정값', fontBold, isHeader: true),
                ],
              ),
            ];
            for (var pi = 0; pi < tab.values.length; pi++) {
              final v = tab.values[pi];
              final outOfSpec =
                  v != null && (v < tab.specMin || v > tab.specMax);
              measRows.add(
                pw.TableRow(
                  children: [
                    _cell('${pi + 1}', fontData),
                    _cell(
                      v != null ? '${v.toStringAsFixed(3)}${tab.unit}' : '-',
                      fontData,
                      color: outOfSpec ? ngColor : null,
                    ),
                  ],
                ),
              );
            }
            final measResultText = tab.isComplete
                ? (tab.isPass ? 'PASS' : 'FAIL')
                : '-';
            final measResultColor = tab.isComplete
                ? (tab.isPass ? okColor : ngColor)
                : PdfColors.grey600;
            measRows.add(
              pw.TableRow(
                decoration: const pw.BoxDecoration(color: PdfColors.grey100),
                children: [
                  _cell('결과', fontBold, isHeader: true),
                  _cell(measResultText, fontBold, color: measResultColor),
                ],
              ),
            );
            // 요청: Word(DOCX)와 동일하게 측정포인트 다이어그램 이미지(좌측)와
            // "측정번호/측정값" 표(우측)를 하나의 통합 블록으로 나란히 배치한다.
            // 이미지 70% : 표 30% 비율로 배분하고, 측정 포인트 개수(행 수)에서
            // 계산한 높이를 이미지·표 양쪽에 동일하게 지정해 위화감 없이
            // 상하 높이가 맞도록 한다. 참고 사진이 없는 탭은 기존과 동일하게
            // 표만 단독으로 좁게 출력한다.
            final refUrl = tab.referenceImageUrl;
            final diagramBytes = refUrl != null
                ? referenceImages[refUrl]
                : null;
            if (diagramBytes != null) {
              const gap = 10.0;
              final fullWidth = PdfPageFormat.a4.width - 28 - 28;
              final leftWidth = (fullWidth - gap) * 0.70;
              final rightWidth = (fullWidth - gap) * 0.30;
              // 측정번호 행 개수 + 헤더행 + 결과행 기준으로 표의 자연스러운
              // 높이를 추정해, 이미지 쪽도 동일한 높이로 고정한다.
              // 주의(중요 버그 수정): pw.Container(height: 고정값)는 내부
              // pw.Table의 실제 필요 높이가 더 크더라도 그대로 강제 고정
              // 되어 내용이 잘려나간다(Word의 trHeight="atLeast"와 달리
              // 최소값이 아니라 절대값으로 동작). 기존 22pt/행 * 상한
              // 320pt 계산은 실측(각 행 약 23.8pt)보다 작아, 12점 측정
              // (Clamp Ring 등, rowCount=14)일 때 마지막 측정값(12번)과
              // 결과(PASS/FAIL) 행이 표에서 통째로 잘려 보이지 않는 문제가
              // 있었다. 행당 높이를 25pt로 넉넉히 잡고 상한 클램프를
              // 제거(사실상 무제한)해 어떤 포인트 개수에서도 절대 잘리지
              // 않도록 한다.
              final rowCount = tab.values.length + 2;
              final blockHeight = (rowCount * 25.0)
                  .clamp(90.0, 900.0)
                  .toDouble();
              widgets.add(
                pw.Row(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Column(
                      children: [
                        pw.Container(
                          width: leftWidth,
                          height: blockHeight,
                          decoration: pw.BoxDecoration(
                            border: pw.Border.all(color: PdfColors.grey400),
                          ),
                          child: pw.Image(
                            pw.MemoryImage(diagramBytes),
                            fit: pw.BoxFit.contain,
                          ),
                        ),
                        pw.SizedBox(height: 3),
                        pw.SizedBox(
                          width: leftWidth,
                          child: pw.Text(
                            '[${tab.tabName}] 측정포인트 참고 사진 (원본 문서)',
                            textAlign: pw.TextAlign.center,
                            style: pw.TextStyle(
                              font: fontData,
                              fontSize: 8,
                              color: PdfColors.grey700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    pw.SizedBox(width: gap),
                    pw.Container(
                      width: rightWidth,
                      height: blockHeight,
                      alignment: pw.Alignment.center,
                      child: pw.Table(
                        border: pw.TableBorder.all(
                          color: PdfColors.grey400,
                          width: 0.5,
                        ),
                        defaultVerticalAlignment:
                            pw.TableCellVerticalAlignment.middle,
                        columnWidths: const {
                          0: pw.FlexColumnWidth(1),
                          1: pw.FlexColumnWidth(1.3),
                        },
                        children: measRows,
                      ),
                    ),
                  ],
                ),
              );
            } else {
              widgets.add(
                pw.Align(
                  alignment: pw.Alignment.centerLeft,
                  child: pw.SizedBox(
                    width: 220,
                    child: pw.Table(
                      border: pw.TableBorder.all(
                        color: PdfColors.grey400,
                        width: 0.5,
                      ),
                      defaultVerticalAlignment:
                          pw.TableCellVerticalAlignment.middle,
                      columnWidths: const {
                        0: pw.FlexColumnWidth(1),
                        1: pw.FlexColumnWidth(1.3),
                      },
                      children: measRows,
                    ),
                  ),
                ),
              );
            }
          }
          break;
        case InspectionItemType.photoLog:
          widgets.add(
            pw.Text(
              '사진 기록 항목 ${item.photoSlots.length}건',
              style: pw.TextStyle(font: fontData, fontSize: 10),
            ),
          );
          break;
        case InspectionItemType.dataTable:
          final cols = item.tableColumns;
          final showSpec = !item.hideSpecColumn;
          // 요청(2.17 Reflection Check): 원본 문서의 Spec 텍스트 열을
          // PDF에도 동일하게 추가한다(화면의 _hasExtraSpecCol과 동일 조건).
          final showExtraSpec = item.tableRows.any(
            (r) => r.extraSpecText.isNotEmpty,
          );
          // 행 중 하나라도 makerLabel/modelLabel(참고정보)이 설정되어 있으면
          // "Maker"/"Model" 열을 추가로 표시한다(예: 2.10 APC S/N Check).
          final showMakerModel = item.tableRows.any(
            (r) => r.makerLabel != null || r.modelLabel != null,
          );
          // 기존 상수(baseFlex/specFlex/colFlex)에 항목별 배율(labelColumnScale
          // 등, 기본 1.0)을 곱해 실제 flex 값을 계산한다. flex는 Row 내
          // 상대적 비율이므로 합계가 정확히 일치하지 않아도 정상 렌더링된다.
          final baseFlex = 2.4 * item.labelColumnScale;
          final specFlex = 1.6 * item.specColumnScale;
          final colFlex = 1.2 * item.dataColumnScale;
          const makerFlex = 1.3;
          const modelFlex = 1.8;
          const extraSpecFlex = 2.6;

          // pw.Table은 colspan을 지원하지 않고 컬럼 폭이 위치 인덱스 기준으로
          // 테이블 전체에 공유되므로, PM1/PM2/PM3 컬럼 병합(merged) 셀을
          // 표현할 수 없다. 대신 flex 비율 기반의 커스텀 Row 구조로 표를
          // 직접 그려서, 병합 행에서는 컬럼 개수만큼의 flex 합을 가진
          // 단일 셀 1개만 렌더링해 시각적으로 colspan과 동일하게 만든다.
          pw.Widget cellBox(pw.Widget child, double flex, bool isLastInRow) {
            return pw.Expanded(
              flex: (flex * 10).round(),
              child: pw.Container(
                decoration: pw.BoxDecoration(
                  border: isLastInRow
                      ? null
                      : const pw.Border(
                          right: pw.BorderSide(
                            color: PdfColors.grey400,
                            width: 0.5,
                          ),
                        ),
                ),
                child: child,
              ),
            );
          }

          pw.Widget dataRow(
            List<MapEntry<double, pw.Widget>> cells, {
            bool isHeader = false,
            bool isLastRow = false,
          }) {
            return pw.Container(
              decoration: pw.BoxDecoration(
                color: isHeader ? PdfColors.grey200 : null,
                border: isLastRow
                    ? null
                    : const pw.Border(
                        bottom: pw.BorderSide(
                          color: PdfColors.grey400,
                          width: 0.5,
                        ),
                      ),
              ),
              child: pw.Row(
                // 요청: 이 Row가 경계 없는(unbounded height) 상위 문맥
                // (문서 본문 Column) 안에서 렌더링될 때, stretch는 무한
                // minHeight를 하위 Align/_cell까지 전파시켜 "BoxConstraints
                // forces an infinite height" 예외(및 release 모드에서는
                // 브라우저가 응답 없음 상태로 멈추는 현상, PDF 출력 hang)를
                // 유발했다. 셀 경계선은 stretch 없이도 각 셀 높이만큼은
                // 정상적으로 그려지므로 기본(start) 정렬로 되돌린다.
                children: [
                  for (var i = 0; i < cells.length; i++)
                    cellBox(
                      cells[i].value,
                      cells[i].key,
                      i == cells.length - 1,
                    ),
                ],
              ),
            );
          }

          MapEntry<String, PdfColor?> dataCellContent(
            TableRowResult r,
            int ci,
          ) {
            final cell = ci < r.cells.length ? r.cells[ci] : TableCellResult();
            String text;
            PdfColor? color;
            if (r.makerPnSn) {
              text =
                  'M:${cell.makerValue.isEmpty ? "-" : cell.makerValue} '
                  'P:${cell.pnValue.isEmpty ? "-" : cell.pnValue} '
                  'S:${cell.snValue.isEmpty ? "-" : cell.snValue}';
            } else if (r.cellKindStr == 'number') {
              text = cell.numberDisplay;
              // 요청(2.17 Reflection Check): SPEC In/Out 자동 판정 색상을
              // 끄고 입력값만 표시(noOutOfSpecColoring). 화면 동작과 동일.
              if (cell.numberValue != null && !r.noOutOfSpecColoring) {
                final min = r.specMinFor(ci);
                final max = r.specMaxFor(ci);
                final outOfSpec =
                    (min != null && cell.numberValue! < min) ||
                    (max != null && cell.numberValue! > max);
                color = outOfSpec ? ngColor : okColor;
              }
            } else if (r.cellKindStr == 'text' || r.cellKindStr == 'choice') {
              // choice(정해진 옵션 중 선택)도 내부적으로는 text 셀과 동일한
              // textValue 필드에 선택된 옵션 문자열을 저장하므로 표시 방식은
              // text와 동일하다.
              text = cell.textValue.isNotEmpty ? cell.textValue : '-';
            } else {
              text = cell.judge == JudgeResult.ok
                  ? 'OK'
                  : (cell.judge == JudgeResult.ng ? 'NG' : '-');
              color = cell.judge == JudgeResult.ng
                  ? ngColor
                  : (cell.judge == JudgeResult.ok ? okColor : null);
            }
            return MapEntry(text, color);
          }

          final tableRowsWidgets = <pw.Widget>[
            dataRow([
              MapEntry(
                baseFlex,
                _cell(item.checkPointColumnHeader, fontBold, isHeader: true),
              ),
              if (showMakerModel) ...[
                MapEntry(makerFlex, _cell('Maker', fontBold, isHeader: true)),
                MapEntry(modelFlex, _cell('Model', fontBold, isHeader: true)),
              ],
              if (showSpec)
                MapEntry(
                  specFlex,
                  _cell(item.specColumnHeader, fontBold, isHeader: true),
                ),
              if (showExtraSpec)
                MapEntry(
                  extraSpecFlex,
                  _cell('Spec', fontBold, isHeader: true),
                ),
              ...cols.map(
                (c) => MapEntry(colFlex, _cell(c, fontBold, isHeader: true)),
              ),
            ], isHeader: true),
          ];
          for (var ri = 0; ri < item.tableRows.length; ri++) {
            final r = item.tableRows[ri];
            // 원본에서 PM1/PM2/PM3 등 그룹 라벨이 여러 행에 걸쳐 세로로 병합
            // 표시되는 표(예: 2.14 Pyrometer S/N Check)를 재현하기 위해,
            // 바로 앞 행과 라벨이 같으면 반복 표시하지 않고 빈 칸으로 둔다
            // (실제 rowspan 없이도 동일한 시각 효과를 낸다).
            final showLabel =
                ri == 0 || item.tableRows[ri - 1].label != r.label;
            final rowCells = <MapEntry<double, pw.Widget>>[
              MapEntry(baseFlex, _cell(showLabel ? r.label : '', fontData)),
              if (showMakerModel) ...[
                MapEntry(makerFlex, _cell(r.makerLabel ?? '-', fontData)),
                MapEntry(modelFlex, _cell(r.modelLabel ?? '-', fontData)),
              ],
              if (showSpec)
                MapEntry(
                  specFlex,
                  r.specText.isNotEmpty
                      ? _specCell(r.specText, fontData)
                      : _cell(
                          r.specMin != null || r.specMax != null
                              ? '${r.specMin ?? ""}~${r.specMax ?? ""}${r.unit}'
                              : '-',
                          fontData,
                        ),
                ),
              if (showExtraSpec)
                MapEntry(
                  extraSpecFlex,
                  _cell(
                    r.extraSpecText.isNotEmpty ? r.extraSpecText : '-',
                    fontData,
                  ),
                ),
            ];
            if (r.merged && r.makerPnSn) {
              // MFC S/N Check 등: merged(cells.length==1)이지만 Maker/P·N/S·N을
              // 컬럼 헤더(Maker/P/N/S/N) 그대로 3개 별도 셀로 표시한다
              // (병합된 1칸에 "M:.. P:.. S:.." 텍스트로 합쳐 넣지 않음).
              final cell = r.cells.isNotEmpty ? r.cells[0] : TableCellResult();
              final values = [
                cell.makerValue.isEmpty ? '-' : cell.makerValue,
                cell.pnValue.isEmpty ? '-' : cell.pnValue,
                cell.snValue.isEmpty ? '-' : cell.snValue,
              ];
              for (var vi = 0; vi < cols.length; vi++) {
                rowCells.add(
                  MapEntry(
                    colFlex,
                    _cell(vi < values.length ? values[vi] : '-', fontData),
                  ),
                );
              }
            } else if (r.merged) {
              final content = dataCellContent(r, 0);
              rowCells.add(
                MapEntry(
                  colFlex * cols.length,
                  _cell(content.key, fontData, color: content.value),
                ),
              );
            } else {
              for (var ci = 0; ci < cols.length; ci++) {
                final content = dataCellContent(r, ci);
                rowCells.add(
                  MapEntry(
                    colFlex,
                    _cell(content.key, fontData, color: content.value),
                  ),
                );
              }
            }
            tableRowsWidgets.add(
              dataRow(rowCells, isLastRow: ri == item.tableRows.length - 1),
            );
          }
          widgets.add(
            pw.Container(
              decoration: pw.BoxDecoration(
                border: pw.Border.all(color: PdfColors.grey400, width: 0.5),
              ),
              child: pw.Column(children: tableRowsWidgets),
            ),
          );
          if (item.footnote.isNotEmpty) {
            widgets.add(
              pw.Padding(
                padding: const pw.EdgeInsets.only(top: 4),
                child: pw.Text(
                  item.footnote,
                  style: pw.TextStyle(
                    font: fontData,
                    fontSize: 8.5,
                    color: PdfColors.grey700,
                  ),
                ),
              ),
            );
          }
          // 행별 고정 참고 사진 (SPEC이 숫자가 아니라 "사진 참조"인 경우 등,
          // 화면(item_detail_screen.dart)에 항상 표시되는 참고 사진을 문서에도 동일하게 삽입)
          //
          // 참고 사진이 1장뿐인 행이 연속되면 각 행을 세로로 하나씩 쌓았을 때
          // 사진 원본이 작아 페이지 좌우에 큰 여백이 남는 문제가 있었다. 이를
          // 방지하기 위해 "단일 이미지 + 일반(그래프/전체폭 아님) 행"이 연속되면
          // 2개씩 짝지어 한 줄에 가로로 나란히 배치한다(홀수 개면 마지막 1개는
          // 단독으로 표시). 그래프/전체폭 이미지 행이나 한 행에 이미지가
          // 여러 장인 행은 기존 방식(전체폭 큰 이미지 / Wrap 격자)을 그대로 유지.
          final refFullWidth = PdfPageFormat.a4.width - 28 - 28;

          pw.Widget refCaptionedImage(
            String label,
            Uint8List bytes,
            double width,
            double height, {
            String? imageNote,
          }) {
            return pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  '[$label] 참고 사진 (원본 문서)',
                  style: pw.TextStyle(
                    font: fontData,
                    fontSize: 9,
                    color: PdfColors.grey700,
                  ),
                ),
                pw.SizedBox(height: 3),
                pw.Container(
                  width: width,
                  height: height,
                  decoration: pw.BoxDecoration(
                    border: pw.Border.all(color: PdfColors.grey400),
                  ),
                  child: pw.Image(
                    pw.MemoryImage(bytes),
                    fit: pw.BoxFit.contain,
                  ),
                ),
                // 요청(Footnote 재배치): 이 참고 사진에 대한 개별 설명은
                // 표 하단 footnote가 아니라 사진 바로 아래에 표시한다
                // (예: Cavity Factor Table 사진 아래 Excel 붙여넣기 설명).
                if (imageNote != null && imageNote.isNotEmpty) ...[
                  pw.SizedBox(height: 3),
                  pw.SizedBox(
                    width: width,
                    child: pw.Text(
                      imageNote,
                      style: pw.TextStyle(
                        font: fontData,
                        fontSize: 8,
                        color: PdfColors.grey700,
                      ),
                    ),
                  ),
                ],
              ],
            );
          }

          final refRows = item.tableRows
              .where((r) => r.referenceImageUrls.isNotEmpty)
              .toList();
          var refIdx = 0;
          while (refIdx < refRows.length) {
            final r = refRows[refIdx];
            final imgs = r.referenceImageUrls
                .map((u) => referenceImages[u])
                .whereType<Uint8List>()
                .toList();
            if (imgs.isEmpty) {
              refIdx++;
              continue;
            }
            final isFullWidthSingle =
                (r.graphInput || r.fullWidthImage) && imgs.length == 1;
            if (isFullWidthSingle || imgs.length != 1) {
              // 그래프/전체폭 이미지 1장 또는 한 행에 이미지가 여러 장인 경우:
              // 기존 방식 그대로 단독 렌더링.
              widgets.add(pw.SizedBox(height: 6));
              if (isFullWidthSingle) {
                widgets.add(
                  refCaptionedImage(
                    r.label,
                    imgs.first,
                    refFullWidth,
                    refFullWidth * 0.5,
                    imageNote: r.imageNote,
                  ),
                );
              } else {
                widgets.add(
                  pw.Text(
                    '[${r.label}] 참고 사진 (원본 문서)',
                    style: pw.TextStyle(
                      font: fontData,
                      fontSize: 9,
                      color: PdfColors.grey700,
                    ),
                  ),
                );
                widgets.add(pw.SizedBox(height: 3));
                widgets.add(
                  pw.Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (var ii = 0; ii < imgs.length; ii++)
                        pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.start,
                          children: [
                            if (ii < r.referenceImageLabels.length &&
                                r.referenceImageLabels[ii].isNotEmpty)
                              pw.Padding(
                                padding: const pw.EdgeInsets.only(bottom: 2),
                                child: pw.Text(
                                  '<${r.referenceImageLabels[ii]}>',
                                  style: pw.TextStyle(
                                    font: fontData,
                                    fontSize: 8,
                                    fontWeight: pw.FontWeight.bold,
                                    color: PdfColors.grey700,
                                  ),
                                ),
                              ),
                            pw.Container(
                              width: 160,
                              height: 160,
                              decoration: pw.BoxDecoration(
                                border: pw.Border.all(color: PdfColors.grey400),
                              ),
                              child: pw.Image(
                                pw.MemoryImage(imgs[ii]),
                                fit: pw.BoxFit.contain,
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                );
                if (r.imageNote.isNotEmpty) {
                  widgets.add(pw.SizedBox(height: 3));
                  widgets.add(
                    pw.Text(
                      r.imageNote,
                      style: pw.TextStyle(
                        font: fontData,
                        fontSize: 8,
                        color: PdfColors.grey700,
                      ),
                    ),
                  );
                }
              }
              refIdx++;
              continue;
            }
            // 단일 이미지 + 일반 행: 다음 행도 같은 조건이면 짝지어 가로 배치.
            TableRowResult? nextR;
            List<Uint8List> nextImgs = const [];
            if (refIdx + 1 < refRows.length) {
              final cand = refRows[refIdx + 1];
              final candImgs = cand.referenceImageUrls
                  .map((u) => referenceImages[u])
                  .whereType<Uint8List>()
                  .toList();
              final candIsFullWidthSingle =
                  (cand.graphInput || cand.fullWidthImage) &&
                  candImgs.length == 1;
              if (candImgs.length == 1 && !candIsFullWidthSingle) {
                nextR = cand;
                nextImgs = candImgs;
              }
            }
            widgets.add(pw.SizedBox(height: 6));
            if (nextR != null) {
              final pairWidth = (refFullWidth - 8) / 2;
              widgets.add(
                pw.Row(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    refCaptionedImage(
                      r.label,
                      imgs.first,
                      pairWidth,
                      210,
                      imageNote: r.imageNote,
                    ),
                    pw.SizedBox(width: 8),
                    refCaptionedImage(
                      nextR.label,
                      nextImgs.first,
                      pairWidth,
                      210,
                      imageNote: nextR.imageNote,
                    ),
                  ],
                ),
              );
              refIdx += 2;
            } else {
              // 짝지을 다음 행이 없는 마지막 1장: 페이지 폭 절반 크기로 표시
              // (기존 160x160보다 크게 키워 여백을 줄인다).
              widgets.add(
                refCaptionedImage(
                  r.label,
                  imgs.first,
                  (refFullWidth - 8) / 2,
                  210,
                  imageNote: r.imageNote,
                ),
              );
              refIdx++;
            }
          }
          // 항목(섹션) 전체 하단 고정 참고 사진(item.referenceImageUrls).
          // 표의 특정 행에 속하지 않고 원본 문서의 "사진 참조)" 텍스트
          // 헤딩과 동일하게 표 바로 아래에 한 번만 표시한다.
          {
            final itemImgs = item.referenceImageUrls
                .map((u) => referenceImages[u])
                .whereType<Uint8List>()
                .toList();
            if (itemImgs.isNotEmpty) {
              widgets.add(pw.SizedBox(height: 6));
              widgets.add(
                pw.Text(
                  '사진 참조) (원본 문서)',
                  style: pw.TextStyle(
                    font: fontData,
                    fontSize: 9,
                    color: PdfColors.grey700,
                  ),
                ),
              );
              widgets.add(pw.SizedBox(height: 3));
              widgets.add(
                pw.Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (var ii = 0; ii < itemImgs.length; ii++)
                      pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          if (ii < item.itemReferenceImageLabels.length &&
                              item.itemReferenceImageLabels[ii].isNotEmpty)
                            pw.Padding(
                              padding: const pw.EdgeInsets.only(bottom: 2),
                              child: pw.Text(
                                '<${item.itemReferenceImageLabels[ii]}>',
                                style: pw.TextStyle(
                                  font: fontData,
                                  fontSize: 8,
                                  fontWeight: pw.FontWeight.bold,
                                  color: PdfColors.grey700,
                                ),
                              ),
                            ),
                          pw.Container(
                            width: 160,
                            height: 160,
                            decoration: pw.BoxDecoration(
                              border: pw.Border.all(color: PdfColors.grey400),
                            ),
                            child: pw.Image(
                              pw.MemoryImage(itemImgs[ii]),
                              fit: pw.BoxFit.contain,
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              );
            }
          }
          // 행별 NG 사유 (한 화면에 NG 행이 여러 개일 수 있으므로 각 행마다 표시)
          for (final r in item.tableRows) {
            if (!r.hasNg) continue;
            if (r.ngCauses.isEmpty && r.ngDetail.isEmpty) continue;
            widgets.add(pw.SizedBox(height: 3));
            widgets.add(
              pw.Text(
                '[${r.label}] NG 사유: ${r.ngCauses.isNotEmpty ? r.ngCauses.join(", ") : "-"}'
                '${r.ngDetail.isNotEmpty ? " / 상세: ${r.ngDetail}" : ""}',
                style: pw.TextStyle(
                  font: fontData,
                  fontSize: 9,
                  color: ngColor,
                ),
              ),
            );
          }
          if (item.ngCauses.isNotEmpty) {
            widgets.add(pw.SizedBox(height: 4));
            widgets.add(
              pw.Text(
                'NG 사유 : ${item.ngCauses.join(", ")}',
                style: pw.TextStyle(
                  font: fontData,
                  fontSize: 10,
                  color: ngColor,
                ),
              ),
            );
          }
          if (item.ngDetail.isNotEmpty) {
            widgets.add(
              pw.Text(
                '상세 내용 : ${item.ngDetail}',
                style: pw.TextStyle(font: fontData, fontSize: 10),
              ),
            );
          }
          break;
      }

      // Photos
      // 요청 #7: 사진이 첨부되지 않은 슬롯도 생략하지 않고, 화면(PhotoSlotWidget)과
      // 동일하게 "빈 칸(미촬영)" 플레이스홀더 박스로 표시한다. base64Data가
      // null인 경우 value를 null로 두어 아래 렌더링 루프에서 구분한다.
      final photos = <MapEntry<String, String?>>[];
      for (final p in item.photoSlots) {
        photos.add(MapEntry(p.label, p.base64Data));
      }
      for (var i = 0; i < item.ngPhotos.length; i++) {
        photos.add(MapEntry('NG 사진 ${i + 1}', item.ngPhotos[i]));
      }
      pw.Widget photoBox(String? base64Data, {double size = 80}) {
        final imageWidget = base64Data != null
            ? pw.Image(
                pw.MemoryImage(base64Decode(base64Data)),
                fit: pw.BoxFit.cover,
              )
            : pw.Center(
                child: pw.Text(
                  '미촬영',
                  style: pw.TextStyle(
                    font: fontData,
                    fontSize: 7,
                    color: PdfColors.grey500,
                  ),
                ),
              );
        return pw.Container(
          height: size,
          width: double.infinity,
          decoration: pw.BoxDecoration(
            border: pw.Border.all(
              color: PdfColors.grey400,
              style: base64Data != null
                  ? pw.BorderStyle.solid
                  : pw.BorderStyle.dashed,
            ),
            color: base64Data != null ? null : PdfColors.grey100,
          ),
          child: imageWidget,
        );
      }

      // 요청 #10: He Leak Check 등 photoSlots가 "PM1 Pre, PM1 Post, PM2 Pre,
      // PM2 Post, PM3 Pre, PM3 Post" 6칸 패턴이면, 화면(item_detail_screen.dart)
      // 및 원본 문서(Chamber 행 × Pre/Post 열 표)와 동일하게 표 형태로 렌더링한다.
      // 매칭되지 않으면 기존 고정 3열 그리드 방식(#6)을 그대로 사용한다.
      final photoGrid = _photoSlotGridRows(item.photoSlots);
      if (photoGrid != null) {
        widgets.add(pw.SizedBox(height: 6));
        pw.Widget gridCell(String text, {bool header = false}) => pw.Container(
          padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 4),
          alignment: pw.Alignment.center,
          decoration: pw.BoxDecoration(
            border: pw.Border.all(color: PdfColors.grey400, width: 0.5),
            color: header ? PdfColors.grey200 : null,
          ),
          child: pw.Text(
            text,
            textAlign: pw.TextAlign.center,
            style: pw.TextStyle(
              font: header ? fontBold : fontData,
              fontSize: 9,
              color: header ? primaryColor : PdfColors.black,
            ),
          ),
        );
        final rows = <pw.TableRow>[
          pw.TableRow(
            children: [
              gridCell('Chamber', header: true),
              gridCell('Pre', header: true),
              gridCell('Post', header: true),
            ],
          ),
          for (final row in photoGrid)
            pw.TableRow(
              children: [
                gridCell(row.label),
                pw.Padding(
                  padding: const pw.EdgeInsets.all(3),
                  child: photoBox(row.pre, size: 90),
                ),
                pw.Padding(
                  padding: const pw.EdgeInsets.all(3),
                  child: photoBox(row.post, size: 90),
                ),
              ],
            ),
        ];
        widgets.add(
          pw.Table(
            border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
            columnWidths: const {
              0: pw.FlexColumnWidth(0.8),
              1: pw.FlexColumnWidth(2),
              2: pw.FlexColumnWidth(2),
            },
            children: rows,
          ),
        );
      } else if (photos.isNotEmpty) {
        widgets.add(pw.SizedBox(height: 6));
        // 요청 #6: Word 출력(perRow=3 고정 배열)과 시각적으로 동일하게 맞추기
        // 위해, PDF도 pw.Wrap의 가용폭 기준 자동배치(사진 개수에 따라
        // 4개/줄, 5개/줄 등으로 흔들림) 대신 고정 3열 Row 구조로 렌더링한다.
        // 원본 문서(1.1 Sticker 등) 역시 항상 3장씩 두 줄로 배치되어 있다.
        const perRow = 3;
        pw.Widget photoCell(MapEntry<String, String?> p) {
          return pw.Expanded(
            child: pw.Padding(
              padding: const pw.EdgeInsets.only(right: 6, bottom: 6),
              child: pw.Column(
                children: [
                  photoBox(p.value),
                  pw.SizedBox(height: 2),
                  pw.Text(
                    p.key,
                    textAlign: pw.TextAlign.center,
                    style: pw.TextStyle(
                      font: fontData,
                      fontSize: 7,
                      color: PdfColors.grey700,
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        for (var i = 0; i < photos.length; i += perRow) {
          final rowItems = photos.sublist(
            i,
            (i + perRow > photos.length) ? photos.length : i + perRow,
          );
          final rowChildren = <pw.Widget>[
            for (final p in rowItems) photoCell(p),
          ];
          // 마지막 줄이 perRow보다 적을 때도 각 칸의 폭이 이전 줄과 동일하게
          // 유지되도록 빈 Expanded로 나머지 칸을 채운다.
          for (var j = rowItems.length; j < perRow; j++) {
            rowChildren.add(pw.Expanded(child: pw.SizedBox()));
          }
          widgets.add(pw.Row(children: rowChildren));
        }
      }

      return widgets;
    }

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(28, 20, 28, 24),
        // 요청 #2: 표지 페이지와 동일한 3행 머리글(originHeaderBlock)을
        // 본문 페이지에도 그대로 사용해 표지-본문 헤더 구조를 통일한다.
        header: (context) => pw.Column(
          children: [originHeaderBlock(context), pw.SizedBox(height: 8)],
        ),
        // 요청 #1: 표지 페이지와 동일한 바닥글(originFooterBlock)을 본문
        // 페이지에도 그대로 사용해 표지-본문 바닥글 구조를 통일한다.
        // [요청 반영] 바닥글 우측에는 표지 상단 제목과 동일한 "KORONA™
        // RTP-12xx" 문구가 나와야 하므로(사용자 스크린샷 기준), 실제 고객
        // 입력 모델명(model)이 아니라 coverLabel.fullTitle로 통일한다.
        footer: (context) =>
            originFooterBlock(footerModel: coverLabel.fullTitle),
        build: (context) {
          final itemWidgets = <pw.Widget>[];
          String? lastPartLabel;
          for (final entry in session.items.asMap().entries) {
            final item = entry.value;
            final partTitle = partSectionTitleForTemplateId(item.templateId);
            // 요청(페이지 하단 잘림 방지): 항목 제목이 페이지 맨 아래에
            // 애매하게 걸치고 표/내용은 다음 페이지로 넘어가 버리는 현상을
            // 막기 위해, 항목을 그리기 전에 "이 항목이 최소한으로 필요로
            // 하는 공간"을 추정해 pw.NewPage(freeSpace: ...)로 남은 페이지
            // 공간과 비교한다. 남은 공간이 이보다 작으면 미리 새 페이지로
            // 넘어가 항목 제목이 다음 페이지 맨 위에서 시작하도록 한다.
            // (pw.Inseparable(canSpan:true)로 항목 전체를 통째로 묶는
            // 방식은 pdf 패키지의 Flex.hasMoreWidgets가 항상 true를
            // 반환하는 특성 때문에 TooManyPagesException(무한 페이지 생성)
            // 을 유발해 사용할 수 없었다.) 어차피 한 페이지보다 큰
            // 항목(예: 29행짜리 MFC S/N Check 표)은 최소 필요 공간만
            // 확보하면 나머지는 원본 문서와 동일하게 자연스럽게 다음
            // 페이지로 이어져 정상 분할된다(이는 잘림이 아님).
            final minBlockHeight = minItemBlockHeight(item);
            final needsPartBanner =
                partTitle != null && partTitle != lastPartLabel;
            final bannerHeight = needsPartBanner ? 45.0 : 0.0;
            itemWidgets.add(
              pw.NewPage(freeSpace: bannerHeight + minBlockHeight),
            );
            if (needsPartBanner) {
              itemWidgets.add(
                pw.Container(
                  width: double.infinity,
                  margin: pw.EdgeInsets.only(
                    top: lastPartLabel == null ? 0 : 16,
                    bottom: 6,
                  ),
                  padding: const pw.EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 7,
                  ),
                  decoration: pw.BoxDecoration(
                    color: primaryColor,
                    borderRadius: pw.BorderRadius.circular(3),
                  ),
                  child: pw.Text(
                    partTitle,
                    style: pw.TextStyle(
                      font: fontBold,
                      fontSize: 12,
                      color: PdfColors.white,
                    ),
                  ),
                ),
              );
              lastPartLabel = partTitle;
            }
            itemWidgets.addAll(buildItemBlock(item));
          }
          return itemOnly
              ? itemWidgets
              : [...buildSummaryPage(), pw.NewPage(), ...itemWidgets];
        },
      ),
    );

    // itemOnly 모드는 해당 항목(들)만 보면 되므로 NG 이력 요약/서명 페이지를
    // 만들지 않고 여기서 끝낸다(표지/Summary와 동일하게 생략).
    if (itemOnly) {
      return doc.save(enableEventLoopBalancing: true);
    }

    // ===================== NG 이력 요약 (사내 전용, 문서 맨 마지막 장) =====================
    // 요청: 고객에게 전달되는 문서 본문은 모두 OK로 마무리되어야 하므로
    // (검수 완료 시 NG였던 항목도 개선 후 재검사를 거쳐 최종적으로는 OK로
    // 바뀌어 나간다는 현업 관행), 본문 각 항목에는 NG 당시의 판정을 그대로
    // 남겨두되, "NG가 있었다는 이력"과 "언제 개선되었는지"는 본문에 섞지
    // 않고 문서 맨 마지막 장에 별도 표로 모아 정리한다. 이렇게 하면 고객은
    // 본문만 보고, 사내 담당자는 마지막 장에서 전체 NG 이력(사유/상세/
    // 개선일자)을 한눈에 확인할 수 있다.
    final dateOnlyFmt = DateFormat('yyyy-MM-dd');
    final ngHistoryRows = <pw.TableRow>[];
    for (final item in session.items) {
      final partLabel = partLabelForTemplateId(item.templateId);
      final cat = itemCategoryForTemplateId(item.templateId);
      final categoryText = partLabel == null
          ? itemCategoryLabel(cat)
          : '$partLabel ${itemCategoryLabel(cat)}';
      void addRow(
        String checkPoint,
        List<String> causes,
        String detail,
        DateTime? resolvedDate,
      ) {
        if (causes.isEmpty && detail.isEmpty) return;
        ngHistoryRows.add(
          pw.TableRow(
            children: [
              _cell(categoryText, fontData, align: pw.TextAlign.left),
              _cell(checkPoint, fontData, align: pw.TextAlign.left),
              _cell(
                causes.isNotEmpty ? causes.join(', ') : '-',
                fontData,
                align: pw.TextAlign.left,
                color: ngColor,
              ),
              _cell(
                detail.isNotEmpty ? detail : '-',
                fontData,
                align: pw.TextAlign.left,
              ),
              _cell(
                resolvedDate != null ? dateOnlyFmt.format(resolvedDate) : '미개선',
                fontData,
                color: resolvedDate != null ? okColor : ngColor,
              ),
            ],
          ),
        );
      }

      // simpleOkNg / checklistTable 등 항목 단위 NG
      addRow(item.title, item.ngCauses, item.ngDetail, item.ngResolvedDate);
      // dataTable 행 단위 NG (행별로 각각 기록)
      for (final r in item.tableRows) {
        if (!r.hasNg) continue;
        addRow(
          '${item.title} - ${r.label}',
          r.ngCauses,
          r.ngDetail,
          r.ngResolvedDate,
        );
      }
    }

    if (ngHistoryRows.isNotEmpty) {
      doc.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.fromLTRB(28, 20, 28, 24),
          header: (context) => pw.Column(
            children: [originHeaderBlock(context), pw.SizedBox(height: 8)],
          ),
          footer: (context) =>
              originFooterBlock(footerModel: coverLabel.fullTitle),
          build: (context) => [
            pw.Text(
              'NG 이력 요약 (사내 관리용)',
              style: pw.TextStyle(
                font: fontBold,
                fontSize: 14,
                color: primaryColor,
              ),
            ),
            pw.SizedBox(height: 4),
            pw.Text(
              '검사 중 NG로 판정되었던 항목의 사유/조치내용/개선완료일을 기록합니다. '
              '본문의 최종 판정 결과와 무관하게, 검사 과정에서 발생했던 전체 NG 이력을 보존합니다.',
              style: pw.TextStyle(
                font: fontData,
                fontSize: 8.5,
                color: PdfColors.grey700,
              ),
            ),
            pw.SizedBox(height: 10),
            pw.Table(
              border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
              defaultVerticalAlignment: pw.TableCellVerticalAlignment.middle,
              columnWidths: const {
                0: pw.FlexColumnWidth(1.3),
                1: pw.FlexColumnWidth(2.4),
                2: pw.FlexColumnWidth(1.8),
                3: pw.FlexColumnWidth(2.6),
                4: pw.FlexColumnWidth(1.3),
              },
              children: [
                pw.TableRow(
                  decoration: const pw.BoxDecoration(color: PdfColors.grey200),
                  children: [
                    _cell('구분', fontBold, isHeader: true),
                    _cell('Check Point', fontBold, isHeader: true),
                    _cell('NG 사유', fontBold, isHeader: true),
                    _cell('상세 내용', fontBold, isHeader: true),
                    _cell('개선 완료일', fontBold, isHeader: true),
                  ],
                ),
                ...ngHistoryRows,
              ],
            ),
          ],
        ),
      );
    }

    // 요청: 실제 검사 데이터(60페이지 분량 + 다수의 실제 촬영 사진)처럼
    // 문서가 무거우면 doc.save()의 페이지 렌더링/이미지 디코딩 연산이
    // 브라우저 메인 스레드를 오래 점유해, 크롬이 탭을 "응답 없음"으로
    // 판단하고(RESULT_CODE_HUNG) PDF 출력 버튼이 로딩 상태에서 멈추는
    // 현상이 발생했다. enableEventLoopBalancing을 켜면 pdf 패키지가
    // 페이지 단위로 이벤트 루프에 주기적으로 양보(yield)하여 브라우저가
    // 멈추지 않고 UI를 계속 처리할 수 있게 된다.
    return doc.save(enableEventLoopBalancing: true);
  }

  static pw.Widget _cell(
    String text,
    pw.Font font, {
    bool isHeader = false,
    PdfColor? color,
    pw.TextAlign align = pw.TextAlign.center,
  }) {
    // 요청 #1: 상하좌우(수평+수직) 완전 중앙정렬. pw.Table 기반 셀은
    // defaultVerticalAlignment로 처리되지만, dataTable의 커스텀
    // Row/Expanded 기반 셀(cellBox)에는 표 차원의 수직정렬이 없으므로
    // 이 헬퍼 자체에서 Align(center)으로 보정한다.
    // 요청(신규 #4): Summary "Check Point" 열은 텍스트가 길어 가운데
    // 정렬이 어색하므로 align 파라미터로 좌측정렬을 선택할 수 있게 한다.
    final alignment = align == pw.TextAlign.left
        ? pw.Alignment.centerLeft
        : (align == pw.TextAlign.right
              ? pw.Alignment.centerRight
              : pw.Alignment.center);
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 5),
      child: pw.Align(
        alignment: alignment,
        child: pw.Text(
          text,
          textAlign: align,
          style: pw.TextStyle(
            font: font,
            fontSize: isHeader ? 10 : 9.5,
            color: color ?? PdfColors.black,
          ),
        ),
      ),
    );
  }

  /// 요청 #15: SPEC 텍스트 중 `{{...}}` 마커로 감싼 부분만 빨간색으로
  /// 강조 표시(원본 PDF 페이지 24 K-Maglev Parameter Setting Check 재현).
  /// 마커가 없는 일반 SPEC 텍스트는 _cell()과 동일한 단색 렌더링으로
  /// 폴백되므로 기존 표에는 영향이 없다.
  static pw.Widget _specCell(String text, pw.Font font) {
    final segments = parseSpecRedSegments(text);
    if (segments.length == 1 && !segments.first.red) {
      return _cell(text, font);
    }
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 5),
      child: pw.Align(
        alignment: pw.Alignment.center,
        child: pw.RichText(
          textAlign: pw.TextAlign.center,
          text: pw.TextSpan(
            children: segments
                .map(
                  (s) => pw.TextSpan(
                    text: s.text,
                    style: pw.TextStyle(
                      font: font,
                      fontSize: 9.5,
                      color: s.red ? PdfColors.red : PdfColors.black,
                    ),
                  ),
                )
                .toList(),
          ),
        ),
      ),
    );
  }

  static Future<void> exportAndSharePdf(
    InspectionSession session, {
    String? equipModel,
    String? revisionLabel,
    bool itemOnly = false,
  }) async {
    final bytes = await buildPdfBytes(
      session,
      equipModel: equipModel,
      revisionLabel: revisionLabel,
      itemOnly: itemOnly,
    );
    final fileName = '${_fileBaseName(session)}.pdf';
    await _saveOrShare(
      bytes,
      fileName,
      'application/pdf',
      allowedExtensions: const ['pdf'],
    );
  }

  /// [양식(빈 체크시트) 다운로드] buildPdfBytes를 그대로 재사용해, 입력값이
  /// 비어있는 "빈 양식" PDF를 내려받는다. 렌더링 로직은 완전히 동일하고
  /// (중복 코드 없음), 세션의 입력값만 비어있을 뿐이다.
  static Future<void> exportAndShareBlankTemplatePdf(
    InspectionSession blankSession, {
    String? equipModel,
    String? revisionLabel,
    bool itemOnly = false,
  }) async {
    final bytes = await buildPdfBytes(
      blankSession,
      equipModel: equipModel,
      revisionLabel: revisionLabel,
      itemOnly: itemOnly,
    );
    final fileName = '${_fileBaseName(blankSession)}.pdf';
    await _saveOrShare(
      bytes,
      fileName,
      'application/pdf',
      allowedExtensions: const ['pdf'],
    );
  }

  // ============================= WORD (DOCX) =============================
  static Future<Uint8List> buildDocxBytes(
    InspectionSession session, {
    String? equipModel,
    String? revisionLabel,
    bool itemOnly = false,
  }) async {
    final referenceImageUrls = <String>{
      for (final item in session.items)
        if (itemTypeFromStr(item.typeStr) == InspectionItemType.dataTable) ...[
          for (final row in item.tableRows) ...row.referenceImageUrls,
          ...item.referenceImageUrls,
        ],
      for (final item in session.items)
        if (itemTypeFromStr(item.typeStr) == InspectionItemType.measurement)
          for (final tab in item.measurementTabs)
            if (tab.referenceImageUrl != null) tab.referenceImageUrl!,
    };
    final referenceImages = await ReferenceImageLoader.loadAll(
      referenceImageUrls,
    );
    return await DocxBuilder.build(
      session,
      equipModel: equipModel,
      revisionLabel: revisionLabel,
      referenceImages: referenceImages,
      itemOnly: itemOnly,
    );
  }

  static Future<void> exportAndShareWord(
    InspectionSession session, {
    String? equipModel,
    String? revisionLabel,
    bool itemOnly = false,
  }) async {
    final bytes = await buildDocxBytes(
      session,
      equipModel: equipModel,
      revisionLabel: revisionLabel,
      itemOnly: itemOnly,
    );
    final fileName = '${_fileBaseName(session)}.docx';
    const mimeType =
        'application/vnd.openxmlformats-officedocument.wordprocessingml.document';
    await _saveOrShare(
      bytes,
      fileName,
      mimeType,
      allowedExtensions: const ['docx'],
    );
  }

  /// [양식(빈 체크시트) 다운로드] buildDocxBytes를 그대로 재사용한 빈 양식
  /// Word 다운로드(중복 코드 없음, PDF와 동일한 패턴).
  static Future<void> exportAndShareBlankTemplateWord(
    InspectionSession blankSession, {
    String? equipModel,
    String? revisionLabel,
    bool itemOnly = false,
  }) async {
    final bytes = await buildDocxBytes(
      blankSession,
      equipModel: equipModel,
      revisionLabel: revisionLabel,
      itemOnly: itemOnly,
    );
    final fileName = '${_fileBaseName(blankSession)}.docx';
    const mimeType =
        'application/vnd.openxmlformats-officedocument.wordprocessingml.document';
    await _saveOrShare(
      bytes,
      fileName,
      mimeType,
      allowedExtensions: const ['docx'],
    );
  }

  // ======================= JSON (기기 간 이관용) =======================
  /// 검사 세션 전체(고객사/설비/모든 검사 항목/사진 포함)를 하나의 JSON 파일로
  /// 직렬화한다. 휴대폰/태블릿에서 이 파일을 컴퓨터로 옮긴 뒤 "가져오기"로
  /// 열면 원래 데이터가 그대로 복원된다(고객사/설비명 등이 JSON 안에 함께
  /// 저장되어 있어, 받는 쪽 기기에 동일한 마스터 데이터가 없어도 정상 동작).
  static Uint8List buildSessionJsonBytes(InspectionSession session) {
    final jsonStr = jsonEncode(session.toJson());
    return Uint8List.fromList(utf8.encode(jsonStr));
  }

  static Future<void> exportAndShareSessionJson(
    InspectionSession session,
  ) async {
    final bytes = buildSessionJsonBytes(session);
    final fileName = '${_fileBaseName(session)}.json';
    const mimeType = 'application/json';
    await _saveOrShare(
      bytes,
      fileName,
      mimeType,
      allowedExtensions: const ['json'],
    );
  }
}
