import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:intl/intl.dart';

import '../models/inspection_result.dart';
import '../models/inspection_item_template.dart';
import '../utils/equip_cover_label.dart';
import '../utils/item_category.dart';
import '../utils/spec_red_text.dart';

/// He Leak Check 등 photoSlots가 "PM1 Pre, PM1 Post, PM2 Pre, PM2 Post,
/// PM3 Pre, PM3 Post" 6칸 패턴일 때 Chamber(행)별 Pre/Post 사진 쌍으로
/// 재구성한 결과. PDF 쪽(document_export_service.dart의 _photoSlotGridRows())
/// 및 화면(item_detail_screen.dart의 _photoSlotGrid())과 동일한 매칭 규칙을
/// Word 출력에도 동일하게 적용하기 위한 헬퍼(요청 #10).
class _DocxPhotoSlotGridRow {
  final String label;
  final String? pre;
  final String? post;
  _DocxPhotoSlotGridRow(this.label, this.pre, this.post);
}

List<_DocxPhotoSlotGridRow>? _docxPhotoSlotGridRows(
  List<PhotoSlotResult> slots,
) {
  if (slots.length != 6) return null;
  final rows = <_DocxPhotoSlotGridRow>[];
  for (var i = 0; i < slots.length; i += 2) {
    final preSlot = slots[i];
    final postSlot = slots[i + 1];
    final preParts = preSlot.label.trim().split(RegExp(r'\s+'));
    final postParts = postSlot.label.trim().split(RegExp(r'\s+'));
    if (preParts.length != 2 || postParts.length != 2) return null;
    if (preParts[0] != postParts[0]) return null;
    if (preParts[1] != 'Pre' || postParts[1] != 'Post') return null;
    rows.add(
      _DocxPhotoSlotGridRow(
        preParts[0],
        preSlot.base64Data,
        postSlot.base64Data,
      ),
    );
  }
  return rows;
}

/// 순수 OOXML(.docx)을 직접 생성하는 빌더 (외부 Word 라이브러리 없이 archive 패키지만 사용)
class DocxBuilder {
  static const int _emuPerPixel = 9525; // 96dpi 기준 1px = 9525 EMU

  /// [referenceImages]는 dataTable 행의 referenceImageUrls(예: "사진 참조" 스펙)에
  /// 대응하는 { url: 원본 바이트 } 맵으로, 호출 측(document_export_service.dart)에서
  /// asset/네트워크 로딩을 마친 뒤 전달한다. 로드에 실패한 URL은 이 맵에 없으므로
  /// 문서에서 자동으로 생략된다.
  ///
  /// 요청: 이 함수는 원래 완전히 동기(sync) 함수였다. PDF 쪽과 마찬가지로
  /// 실제 검사 데이터(60개 항목 + 수십 장의 실제 사진)를 처리할 때 OOXML
  /// 문자열 생성 + base64 디코딩 + zip(archive) 압축이 브라우저 메인
  /// 스레드를 한 번에 오래 점유해, Word 출력 버튼도 PDF와 동일하게
  /// "응답 없음"(RESULT_CODE_HUNG) 상태로 멈추는 원인이 될 수 있었다.
  /// pdf 패키지의 EventLoopBalancer와 동일한 방식(4ms 이상 경과 시
  /// 1ms yield)으로 항목(item) 단위 루프와 무거운 zip 압축 직전에
  /// 이벤트 루프에 주기적으로 양보하도록 async 함수로 전환한다.
  /// [itemOnly] true면 표지/Summary/Acceptance 서명 페이지를 모두 생략하고
  /// session.items에 들어있는 항목(들)만 머리글/바닥글이 있는 본문으로
  /// 렌더링한다(document_export_service.dart의 buildPdfBytes itemOnly와
  /// 동일한 의도 — "항목 미리보기"에서 표지/총괄표/서명란은 불필요).
  static Future<Uint8List> build(
    InspectionSession session, {
    String? equipModel,
    String? revisionLabel,
    Map<String, Uint8List> referenceImages = const {},
    bool itemOnly = false,
  }) async {
    final yieldSw = Stopwatch()..start();
    Future<void> yieldIfNeeded() async {
      if (yieldSw.elapsedMilliseconds >= 4) {
        await Future.delayed(const Duration(milliseconds: 1));
        yieldSw.reset();
      }
    }

    final images = <_ImageRef>[]; // 문서에 삽입될 이미지 목록
    final model = (equipModel != null && equipModel.isNotEmpty)
        ? equipModel
        : session.groupName;
    // [요청 반영] 표지 제목/공정 라벨은 설비군(session.groupName)에 따라
    // 동적으로 결정한다(equip_cover_label.dart, PDF와 동일 기준).
    final coverLabel = resolveEquipCoverLabel(session.groupName);
    // [요청 반영, Rev. 관리 A안] 바닥글 Rev. 표기는 호출 측(화면)에서 세션이
    // 사용한 양식(InspectionTemplateSet)의 최신 개정 이력을 조회해 전달한다.
    // 전달되지 않거나(개정 이력이 아직 없는 설비군) 빈 값이면 기존 고정
    // 문구(kDefaultRevisionLabel)로 폴백한다.
    final revLabel = (revisionLabel != null && revisionLabel.isNotEmpty)
        ? revisionLabel
        : kDefaultRevisionLabel;
    final bodyXml = StringBuffer();

    // 요청: 표지(커버) 페이지에는 머리글/바닥글이 없고, 그 이후 모든 페이지
    // (Summary, 각 항목 페이지 등)에는 동일한 머리글(_pageHeaderTable)과
    // 바닥글(_footerParagraph)이 반복되어야 한다. 기존에는 본문(body) 안에
    // 텍스트로 딱 한 번만 삽입해두고 페이지마다 반복되길 "기대"했지만,
    // 실제로는 본문 콘텐츠일 뿐이라 다른 페이지에는 나타나지 않는 문제가
    // 있었다. 이제 진짜 OOXML w:hdr/w:ftr 파트(word/header2.xml,
    // word/footer2.xml)로 만들어 sectPr에 등록하면 Word/LibreOffice가
    // "본문이 있는 모든 페이지"에 자동으로 반복 렌더링해준다. 표지 페이지는
    // w:titlePg + type="first" 빈 머리글/바닥글(header1.xml/footer1.xml)로
    // 구분해 머리글 없이 유지한다.
    if (!itemOnly) {
      bodyXml.write(_coverPage(session, model, coverLabel));
      bodyXml.write(_pageBreak());
      // 요청: "Acceptance of the Test" 서명 페이지를 표지 바로 다음 장으로
      // 옮긴다(기존에는 문서 맨 마지막 장이었음). PDF 쪽과 동일한 순서.
      bodyXml.write(_acceptanceSection(session));
      bodyXml.write(_pageBreak());
      bodyXml.write(_summarySection(session));
      bodyXml.write(_pageBreak());
    }

    String? lastPartLabel;
    for (var i = 0; i < session.items.length; i++) {
      await yieldIfNeeded();
      final item = session.items[i];
      final partTitle = partSectionTitleForTemplateId(item.templateId);
      if (partTitle != null && partTitle != lastPartLabel) {
        bodyXml.write(
          _partSectionHeader(partTitle, isFirst: lastPartLabel == null),
        );
        lastPartLabel = partTitle;
      }
      bodyXml.write(_itemSection(item, images, referenceImages));
    }

    if (!itemOnly) {
      // 요청: 문서 맨 마지막 장(서명 페이지 바로 앞)에 NG 이력 요약 표를
      // 추가한다(PDF 쪽과 동일). NG 이력이 하나도 없으면 빈 문자열이
      // 반환되어 페이지 자체가 추가되지 않는다.
      final ngHistoryXml = _ngHistorySection(session);
      if (ngHistoryXml.isNotEmpty) {
        bodyXml.write(_pageBreak());
        bodyXml.write(ngHistoryXml);
      }
    }

    bodyXml.write(_sectPr(withHeaderFooter: true));

    final documentXml =
        '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main"
  xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships"
  xmlns:wp="http://schemas.openxmlformats.org/drawingml/2006/wordprocessingDrawing"
  xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main"
  xmlns:pic="http://schemas.openxmlformats.org/drawingml/2006/picture">
  <w:body>
    $bodyXml
  </w:body>
</w:document>''';

    // 요청: 커버 페이지에는 머리글/바닥글이 없고, 그 이후 모든 페이지에는
    // "INSPECTION CHECK SHEET / Site / Group / N-M 페이지" 머리글 표와
    // "Rev. B01 | AP SYSTEMS Corporation | 모델명" 바닥글이 반복되어야
    // 한다. w:titlePg + headerReference/footerReference(type="first" /
    // type="default")로 실제 Word 머리글·바닥글 파트를 등록하면 Word/
    // LibreOffice가 본문이 있는 모든 페이지에 자동으로 반복 렌더링한다.
    // 요청 #1/#2: PDF 쪽과 마찬가지로 표지 페이지도 본문과 동일한 3행
    // 머리글(_pageHeaderTable)과 바닥글(_footerParagraph)을 반복해야 하므로,
    // "first"(표지용) 파트도 "default"(본문용) 파트와 동일한 내용으로 채운다.
    // (w:titlePg 자체는 유지하되 first/default 콘텐츠를 통일해 표지-본문
    // 구조를 완전히 일치시킨다.)
    const headerFirstRelId = 'rIdHeaderFirst';
    const headerDefaultRelId = 'rIdHeaderDefault';
    const footerFirstRelId = 'rIdFooterFirst';
    const footerDefaultRelId = 'rIdFooterDefault';
    final headerTableXml = _pageHeaderTable(session, model);
    final headerFirstXml = _hdrFtrWrap('w:hdr', headerTableXml);
    final headerDefaultXml = _hdrFtrWrap('w:hdr', headerTableXml);
    // [요청 반영] 바닥글 우측에는 표지 상단 제목과 동일한 "KORONA™
    // RTP-12xx" 문구가 나와야 하므로(사용자 스크린샷 기준, PDF와 동일 기준),
    // 실제 고객 입력 모델명(model)이 아니라 coverLabel.fullTitle로 통일한다.
    final footerTableXml = _footerParagraph(coverLabel.fullTitle, revLabel);
    final footerFirstXml = _hdrFtrWrap('w:ftr', footerTableXml);
    final footerDefaultXml = _hdrFtrWrap('w:ftr', footerTableXml);

    final archive = Archive();

    void addText(String path, String content) {
      final bytes = utf8.encode(content);
      archive.addFile(ArchiveFile(path, bytes.length, bytes));
    }

    // [Content_Types].xml
    addText(
      '[Content_Types].xml',
      '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">
  <Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>
  <Default Extension="xml" ContentType="application/xml"/>
  <Default Extension="jpeg" ContentType="image/jpeg"/>
  <Default Extension="png" ContentType="image/png"/>
  <Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/>
  <Override PartName="/word/header1.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.header+xml"/>
  <Override PartName="/word/header2.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.header+xml"/>
  <Override PartName="/word/footer1.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.footer+xml"/>
  <Override PartName="/word/footer2.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.footer+xml"/>
  <Override PartName="/docProps/core.xml" ContentType="application/vnd.openxmlformats-package.core-properties+xml"/>
  <Override PartName="/docProps/app.xml" ContentType="application/vnd.openxmlformats-officedocument.extended-properties+xml"/>
</Types>''',
    );

    // _rels/.rels
    addText(
      '_rels/.rels',
      '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
  <Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="word/document.xml"/>
  <Relationship Id="rId2" Type="http://schemas.openxmlformats.org/package/2006/relationships/metadata/core-properties" Target="docProps/core.xml"/>
  <Relationship Id="rId3" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/extended-properties" Target="docProps/app.xml"/>
</Relationships>''',
    );

    // docProps
    final now = DateTime.now().toUtc().toIso8601String();
    addText(
      'docProps/core.xml',
      '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<cp:coreProperties xmlns:cp="http://schemas.openxmlformats.org/package/2006/metadata/core-properties"
  xmlns:dc="http://purl.org/dc/elements/1.1/" xmlns:dcterms="http://purl.org/dc/terms/"
  xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance">
  <dc:title>설비 검수 결과 보고서</dc:title>
  <dc:creator>Inspection Master</dc:creator>
  <dcterms:created xsi:type="dcterms:W3CDTF">$now</dcterms:created>
  <dcterms:modified xsi:type="dcterms:W3CDTF">$now</dcterms:modified>
</cp:coreProperties>''',
    );

    addText(
      'docProps/app.xml',
      '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Properties xmlns="http://schemas.openxmlformats.org/officeDocument/2006/extended-properties">
  <Application>Inspection Master</Application>
</Properties>''',
    );

    // word/_rels/document.xml.rels
    final relsBuffer = StringBuffer();
    relsBuffer.write(
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?><Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">',
    );
    relsBuffer.write(
      '<Relationship Id="$headerFirstRelId" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/header" Target="header1.xml"/>'
      '<Relationship Id="$headerDefaultRelId" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/header" Target="header2.xml"/>'
      '<Relationship Id="$footerFirstRelId" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/footer" Target="footer1.xml"/>'
      '<Relationship Id="$footerDefaultRelId" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/footer" Target="footer2.xml"/>',
    );
    for (final img in images) {
      relsBuffer.write(
        '<Relationship Id="${img.relId}" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/image" Target="media/${img.fileName}"/>',
      );
    }
    relsBuffer.write('</Relationships>');
    addText('word/_rels/document.xml.rels', relsBuffer.toString());

    addText('word/document.xml', documentXml);
    addText('word/header1.xml', headerFirstXml);
    addText('word/header2.xml', headerDefaultXml);
    addText('word/footer1.xml', footerFirstXml);
    addText('word/footer2.xml', footerDefaultXml);

    // media files
    for (final img in images) {
      await yieldIfNeeded();
      archive.addFile(
        ArchiveFile('word/media/${img.fileName}', img.bytes.length, img.bytes),
      );
    }

    // 요청: zip 압축(ZipEncoder().encode)은 이미지가 많은 문서(수십 장의
    // 실제 촬영 사진)에서 CPU를 오래 점유하는 마지막 단일 블로킹 구간이다.
    // 압축 직전에 한 번 더 양보해, 그 직전까지의 문자열 생성/이미지 등록
    // 루프에서 쌓인 지연이 있다면 압축을 시작하기 전에 브라우저가 화면을
    // 갱신할 기회를 준다(압축 자체는 여전히 한 번에 동기 실행되지만,
    // 전체 흐름상 응답 없음으로 판정되는 문턱을 넘지 않도록 돕는다).
    await yieldIfNeeded();
    final zipData = ZipEncoder().encode(archive) ?? <int>[];
    return Uint8List.fromList(zipData);
  }

  // ---------------- XML helpers ----------------
  static String _esc(String s) => s
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;')
      .replaceAll("'", '&apos;');

  static String _run(
    String text, {
    bool bold = false,
    int size = 21,
    String color = '000000',
    bool underline = false,
  }) {
    final b = bold ? '<w:b/>' : '';
    final u = underline ? '<w:u w:val="single"/>' : '';
    return '<w:r><w:rPr>$b$u<w:sz w:val="$size"/><w:color w:val="$color"/><w:rFonts w:ascii="Malgun Gothic" w:eastAsia="Malgun Gothic" w:hAnsi="Malgun Gothic"/></w:rPr><w:t xml:space="preserve">${_esc(text)}</w:t></w:r>';
  }

  /// 원본 문서의 PART 구분 섹션 헤더 (예: "PART I  외관 검사"). 진한 남색
  /// 배경 + 흰색 굵은 글씨의 단일 셀 표로 표현해 PDF 쪽과 시각적으로 동일하게 맞춘다.
  static String _partSectionHeader(String title, {bool isFirst = false}) {
    final spacingBefore = isFirst ? 0 : 200;
    return '<w:p><w:pPr><w:spacing w:before="$spacingBefore" w:after="120"/></w:pPr></w:p>'
        '<w:tbl><w:tblPr><w:tblW w:w="5000" w:type="pct"/><w:tblBorders>'
        '<w:top w:val="none"/><w:left w:val="none"/><w:bottom w:val="none"/><w:right w:val="none"/>'
        '<w:insideH w:val="none"/><w:insideV w:val="none"/></w:tblBorders></w:tblPr>'
        '<w:tr><w:tc><w:tcPr><w:tcW w:w="5000" w:type="pct"/><w:shd w:val="clear" w:fill="1B365D"/></w:tcPr>'
        '<w:p><w:pPr><w:spacing w:before="60" w:after="60"/></w:pPr>${_run(title, bold: true, size: 24, color: "FFFFFF")}</w:p>'
        '</w:tc></w:tr></w:tbl>';
  }

  static String _para(
    String text, {
    bool bold = false,
    int size = 21,
    String color = '000000',
    String align = 'left',
    bool keepNext = false,
  }) {
    final keepNextXml = keepNext ? '<w:keepNext/>' : '';
    return '<w:p><w:pPr><w:jc w:val="$align"/><w:spacing w:after="80"/>$keepNextXml</w:pPr>${_run(text, bold: bold, size: size, color: color)}</w:p>';
  }

  static String _pageBreak() => '<w:p><w:r><w:br w:type="page"/></w:r></w:p>';

  static String _tcell(
    String text, {
    bool header = false,
    int widthPct = 2500,
    String widthType = 'pct',
    String color = '000000',
    int? gridSpan,
    String align = 'center',
  }) {
    final shading = header ? '<w:shd w:val="clear" w:fill="E9EEF6"/>' : '';
    final span = gridSpan != null ? '<w:gridSpan w:val="$gridSpan"/>' : '';
    // 요청 #1: 모든 표 셀을 상하좌우(수평+수직) 완전 중앙정렬한다.
    // 수평정렬은 문단 속성(jc), 수직정렬은 셀 속성(vAlign)으로 지정한다.
    // widthType: 'pct'(퍼센트, 기본) 또는 'dxa'(절대 twips) 지정 가능 —
    // 이미지와 나란히 배치되는 표처럼 폭이 콘텐츠에 흔들리지 않고 고정되어야
    // 하는 경우 'dxa'를 사용한다.
    // 요청(신규 #4): 일부 열(예: Summary "Check Point")은 텍스트가 길어
    // 가운데 정렬이 어색하므로 align 파라미터로 좌측정렬을 선택할 수 있다.
    return '<w:tc><w:tcPr><w:tcW w:w="$widthPct" w:type="$widthType"/>$span$shading<w:vAlign w:val="center"/></w:tcPr>'
        '<w:p><w:pPr><w:jc w:val="$align"/></w:pPr>${_run(text, bold: header, size: 20, color: color)}</w:p></w:tc>';
  }

  /// 요청 #15: SPEC 텍스트 중 `{{...}}` 마커로 감싼 부분만 빨간색(FF0000)
  /// 멀티런으로 분리해 강조 표시(원본 문서 페이지 24 K-Maglev Parameter
  /// Setting Check 재현). 마커가 없으면 _tcell()과 동일한 결과를 낸다.
  static String _specTcell(
    String text, {
    int widthPct = 2500,
    String widthType = 'pct',
    String align = 'center',
  }) {
    final segments = parseSpecRedSegments(text);
    if (segments.length == 1 && !segments.first.red) {
      return _tcell(
        text,
        widthPct: widthPct,
        widthType: widthType,
        align: align,
      );
    }
    final runs = segments
        .map((s) => _run(s.text, size: 20, color: s.red ? 'FF0000' : '000000'))
        .join();
    return '<w:tc><w:tcPr><w:tcW w:w="$widthPct" w:type="$widthType"/><w:vAlign w:val="center"/></w:tcPr>'
        '<w:p><w:pPr><w:jc w:val="$align"/></w:pPr>$runs</w:p></w:tc>';
  }

  // ============================= Cover Page =============================
  // 요청 #1/#2: 원본 문서(orig_page-01.png)를 픽셀 단위로 분석한 결과,
  // 표지 하단에는 6행 정보표(Equipment Model/Serial No/Equipment Number/
  // Customer Site/Test Engineer/Fab-In)가 사용된다. PDF 쪽(document_export_
  // service.dart의 coverRow())과 동일한 라벨/값 구성으로 통일한다.
  // 주의: Word의 w:tblBorders(외곽 top/left/bottom/right) + insideH(행
  // 사이 구분선)는 PDF의 pw.Border(right/bottom만 그리는 방식)와 달리
  // 이미 자체적으로 "표 바깥 테두리는 한 번만, 행 사이 구분선은 별도로"
  // 정확히 그려준다. 따라서 PDF 쪽 coverRow()의 isLast 파라미터(중복
  // 테두리 방지용)에 대응하는 로직이 Word에는 불필요하며, 오히려 마지막
  // 행에 tcBorders bottom:none을 주면 표 전체를 닫는 외곽 하단 테두리까지
  // 함께 사라지는 버그가 발생하므로 isLast 파라미터는 받지 않는다.
  static String _coverRow(
    String label,
    String value, {
    String valueColor = '000000',
    bool valueBold = false,
  }) {
    return '<w:tr>'
        '<w:tc><w:tcPr><w:tcW w:w="1600" w:type="pct"/><w:vAlign w:val="center"/></w:tcPr>'
        '<w:p><w:pPr><w:jc w:val="left"/></w:pPr>${_run(label, bold: true, size: 22, color: "1B365D")}</w:p></w:tc>'
        '<w:tc><w:tcPr><w:tcW w:w="3400" w:type="pct"/><w:vAlign w:val="center"/></w:tcPr>'
        '<w:p><w:pPr><w:jc w:val="left"/></w:pPr>${_run(value, bold: valueBold, size: 22, color: valueColor)}</w:p></w:tc>'
        '</w:tr>';
  }

  static String _coverPage(
    InspectionSession s,
    String model,
    EquipCoverLabel coverLabel,
  ) {
    final buf = StringBuffer();
    buf.write('<w:p><w:pPr><w:spacing w:before="400"/></w:pPr></w:p>');
    buf.write(
      '<w:p><w:pPr><w:jc w:val="center"/><w:spacing w:after="80"/></w:pPr>${_run(coverLabel.fullTitle, bold: true, size: 52, color: "000000")}</w:p>',
    );
    buf.write(
      '<w:p><w:pPr><w:jc w:val="center"/><w:spacing w:after="160"/></w:pPr>${_run("INSPECTION CHECK SHEET", bold: true, size: 48, color: "000000", underline: true)}</w:p>',
    );
    // [요청 반영] LR/LPRR/RPNA/LR2 등 공정명이 지정된 설비군만 "(OOO 공정용)"
    // 괄호 줄을 표시하고, MP/MPn/LPO 등 공정명이 없는 설비군은 이 문단 자체를
    // 생성하지 않는다(equip_cover_label.dart: kGroupProcessLabels에 없으면
    // process=null).
    if (coverLabel.process != null) {
      buf.write(
        '<w:p><w:pPr><w:jc w:val="center"/><w:spacing w:after="600"/></w:pPr>${_run(coverLabel.processLabelText, size: 28, color: "000000")}</w:p>',
      );
    } else {
      buf.write('<w:p><w:pPr><w:spacing w:after="600"/></w:pPr></w:p>');
    }
    // 요청(신규): 표지 정보표가 PDF(coverRow, margin: horizontal 40 좌우
    // 대칭)와 달리 Word에서는 좌측에만 tblInd(800dxa)를 주고 폭은 그대로
    // 100%(5000 pct)로 둬서, 표 오른쪽이 우측 여백을 넘어 페이지 끝까지
    // 길게 늘어나 보이는 문제가 있었다(특히 #3에서 좌우 여백을 750twips로
    // 좁힌 이후 늘어난 실사용폭만큼 더 두드러짐). 좌측 들여쓰기(800dxa)와
    // 동일한 폭만큼 우측도 비워 표가 페이지 중앙에 대칭으로 배치되도록
    // 표 폭을 (usable width - indent*2)/usable width 비율의 pct로 줄인다.
    final coverTablePct =
        (((_usablePageWidthDxa - 800 * 2) / _usablePageWidthDxa) * 5000)
            .round();
    buf.write(
      '<w:tbl><w:tblPr><w:tblW w:w="$coverTablePct" w:type="pct"/><w:tblInd w:w="800" w:type="dxa"/><w:tblBorders>'
      '<w:top w:val="single" w:sz="6" w:color="000000"/><w:left w:val="single" w:sz="6" w:color="000000"/>'
      '<w:bottom w:val="single" w:sz="6" w:color="000000"/><w:right w:val="single" w:sz="6" w:color="000000"/>'
      '<w:insideH w:val="single" w:sz="4" w:color="999999"/><w:insideV w:val="single" w:sz="4" w:color="999999"/>'
      '</w:tblBorders></w:tblPr>',
    );
    buf.write(_coverRow('Equipment Model', model));
    buf.write(
      _coverRow(
        'Serial No',
        'Equip. No와 동일',
        valueColor: '1F497D',
        valueBold: true,
      ),
    );
    buf.write(_coverRow('Equipment Number', s.equipSerial));
    buf.write(_coverRow('Customer Site', s.customerName));
    // [담당자 다중화] 제조/SW/전장 담당자를 콤마로 나열(PDF와 동일 규칙).
    buf.write(
      _coverRow(
        'Test Engineer',
        {
          s.inspectorName,
          s.engineerSw,
          s.engineerElectric,
        }.where((n) => n.trim().isNotEmpty).join(','),
      ),
    );
    buf.write(_coverRow('Fab-In', ''));
    buf.write('</w:tbl>');
    buf.write('<w:p><w:pPr><w:spacing w:before="1600"/></w:pPr></w:p>');
    buf.write(
      '<w:p><w:pPr><w:jc w:val="center"/></w:pPr>${_run("AP SYSTEMS Corporation", size: 28, color: "000000")}</w:p>',
    );
    return buf.toString();
  }

  /// PAGE / NUMPAGES 필드 코드를 사용한 "N / M 페이지" 셀. 실제 인쇄/렌더링
  /// 시점에 Word가 동적으로 값을 계산해 채워준다(정적 XML로는 페이지 번호를
  /// 미리 알 수 없으므로 필드 코드 방식이 유일한 정확한 방법).
  static String _pageFieldCell({int widthPct = 800}) {
    const fieldRun =
        '<w:r><w:rPr><w:sz w:val="18"/><w:color w:val="666666"/></w:rPr><w:fldChar w:fldCharType="begin"/></w:r>'
        '<w:r><w:rPr><w:sz w:val="18"/><w:color w:val="666666"/></w:rPr><w:instrText xml:space="preserve"> PAGE </w:instrText></w:r>'
        '<w:r><w:rPr><w:sz w:val="18"/><w:color w:val="666666"/></w:rPr><w:fldChar w:fldCharType="separate"/></w:r>'
        '<w:r><w:rPr><w:sz w:val="18"/><w:color w:val="666666"/></w:rPr><w:t>1</w:t></w:r>'
        '<w:r><w:rPr><w:sz w:val="18"/><w:color w:val="666666"/></w:rPr><w:fldChar w:fldCharType="end"/></w:r>'
        '<w:r><w:rPr><w:sz w:val="18"/><w:color w:val="666666"/></w:rPr><w:t xml:space="preserve"> / </w:t></w:r>'
        '<w:r><w:rPr><w:sz w:val="18"/><w:color w:val="666666"/></w:rPr><w:fldChar w:fldCharType="begin"/></w:r>'
        '<w:r><w:rPr><w:sz w:val="18"/><w:color w:val="666666"/></w:rPr><w:instrText xml:space="preserve"> NUMPAGES </w:instrText></w:r>'
        '<w:r><w:rPr><w:sz w:val="18"/><w:color w:val="666666"/></w:rPr><w:fldChar w:fldCharType="separate"/></w:r>'
        '<w:r><w:rPr><w:sz w:val="18"/><w:color w:val="666666"/></w:rPr><w:t>1</w:t></w:r>'
        '<w:r><w:rPr><w:sz w:val="18"/><w:color w:val="666666"/></w:rPr><w:fldChar w:fldCharType="end"/></w:r>';
    return '<w:tc><w:tcPr><w:tcW w:w="$widthPct" w:type="pct"/><w:shd w:val="clear" w:fill="E9EEF6"/><w:vAlign w:val="center"/></w:tcPr>'
        '<w:p><w:pPr><w:jc w:val="center"/></w:pPr>$fieldRun</w:p></w:tc>';
  }

  // ============================= Repeating page header/footer table =============================
  // 요청 #2: 원본 문서(orig_page-01/02.png)를 픽셀 단위로 분석한 결과,
  // 표지/본문 페이지 모두 동일한 3행 머리글 표가 사용된다. 6칸 그리드의
  // 폭 비율(94:123:87:136:111:135, 총 686px 기준)을 5000(pct) 기준으로
  // 환산해 tblGrid에 고정하고, 1행 제목 칸은 앞 4칸을 gridSpan=4로 병합해
  // PDF 쪽(originHeaderBlock)과 동일한 시각적 구조를 만든다.
  static const _hdrGridCols = [685, 897, 634, 991, 809, 984]; // sum = 5000
  static const _hdrGrey = '606060';

  static String _hdrCell({
    required int widthPct,
    required String text,
    int? gridSpan,
    bool grey = false,
    bool bold = false,
    String color = '000000',
    String align = 'center',
  }) {
    final shading = grey ? '<w:shd w:val="clear" w:fill="$_hdrGrey"/>' : '';
    final span = gridSpan != null ? '<w:gridSpan w:val="$gridSpan"/>' : '';
    final textColor = grey ? 'FFFFFF' : color;
    return '<w:tc><w:tcPr><w:tcW w:w="$widthPct" w:type="pct"/>$span$shading<w:vAlign w:val="center"/></w:tcPr>'
        '<w:p><w:pPr><w:jc w:val="$align"/></w:pPr>${_run(text, bold: bold || grey, size: 18, color: textColor)}</w:p></w:tc>';
  }

  static String _pageHeaderTable(InspectionSession s, String model) {
    final c = _hdrGridCols;
    final buf = StringBuffer();
    buf.write(
      '<w:tbl><w:tblPr><w:tblW w:w="5000" w:type="pct"/><w:tblBorders>'
      '<w:top w:val="single" w:sz="4" w:color="000000"/><w:left w:val="single" w:sz="4" w:color="000000"/>'
      '<w:bottom w:val="single" w:sz="4" w:color="000000"/><w:right w:val="single" w:sz="4" w:color="000000"/>'
      '<w:insideH w:val="single" w:sz="4" w:color="000000"/><w:insideV w:val="single" w:sz="4" w:color="000000"/>'
      '</w:tblBorders></w:tblPr>',
    );
    buf.write(
      '<w:tblGrid><w:gridCol w:w="${c[0]}"/><w:gridCol w:w="${c[1]}"/>'
      '<w:gridCol w:w="${c[2]}"/><w:gridCol w:w="${c[3]}"/>'
      '<w:gridCol w:w="${c[4]}"/><w:gridCol w:w="${c[5]}"/></w:tblGrid>',
    );
    // Row1: 제목(4칸 병합) | "Page" | "N / M" (PAGE/NUMPAGES 필드 코드는
    // 표지에서도 Word가 실제 렌더링 시점에 정확한 페이지 번호를 계산한다).
    buf.write(
      '<w:tr>'
      '${_hdrCell(widthPct: c[0] + c[1] + c[2] + c[3], gridSpan: 4, text: "INSPECTION CHECK SHEET")}'
      '${_hdrCell(widthPct: c[4], text: "Page", grey: true)}'
      '${_pageFieldCell(widthPct: c[5])}'
      '</w:tr>',
    );
    // Row2: SITE | 고객사 | Equip. No. | 시리얼번호(파란 굵게) | Serial Number | "Equip. No.와 동일"
    buf.write(
      '<w:tr>'
      '${_hdrCell(widthPct: c[0], text: "SITE", grey: true)}'
      '${_hdrCell(widthPct: c[1], text: s.customerName)}'
      '${_hdrCell(widthPct: c[2], text: "Equip. No.", grey: true)}'
      '${_hdrCell(widthPct: c[3], text: s.equipSerial, bold: true, color: "1F497D")}'
      '${_hdrCell(widthPct: c[4], text: "Serial Number", grey: true)}'
      '${_hdrCell(widthPct: c[5], text: "Equip. No.와 동일", bold: true)}'
      '</w:tr>',
    );
    // Row3: Fab-In | (공백) | H/W Setup | (공백) | Process Setup | (공백)
    buf.write(
      '<w:tr>'
      '${_hdrCell(widthPct: c[0], text: "Fab-In", grey: true)}'
      '${_hdrCell(widthPct: c[1], text: "")}'
      '${_hdrCell(widthPct: c[2], text: "H/W Setup", grey: true)}'
      '${_hdrCell(widthPct: c[3], text: "")}'
      '${_hdrCell(widthPct: c[4], text: "Process Setup", grey: true)}'
      '${_hdrCell(widthPct: c[5], text: "")}'
      '</w:tr>',
    );
    buf.write('</w:tbl><w:p/>');
    return buf.toString();
  }

  static String _footerParagraph(String model, String revLabel) {
    // 요청(Round5 #2): PDF 바닥글은 Rev. / AP SYSTEMS / 모델명 3개 항목을
    // Row(spaceBetween)로 좌측-중앙-우측 끝에 각각 배치한다. Word도 동일한
    // 레이아웃을 내도록, 테두리 없는 3칸 표(각 칸 좌/중/우 정렬)로 재구성한다.
    //
    // 주의(재발 수정, Round5 #2 추가): 구분선을 표 앞의 별도 빈 문단(w:p)에
    // 넣었더니, 그 빈 문단 자체가 폰트 크기 기준 최소 줄높이(line height)를
    // 가져 구분선과 실제 텍스트 사이에 시각적인 공백이 생겼다(빈 줄이 하나
    // 끼어든 것처럼 보임). 별도 문단을 없애고, 구분선을 표(tblBorders)의
    // top border로 직접 지정해 텍스트 바로 위에 선이 붙도록 수정한다.
    return '<w:tbl><w:tblPr><w:tblW w:w="5000" w:type="pct"/><w:tblBorders>'
        '<w:top w:val="single" w:sz="4" w:color="CCCCCC" w:space="4"/>'
        '<w:left w:val="none"/><w:bottom w:val="none"/><w:right w:val="none"/>'
        '<w:insideH w:val="none"/><w:insideV w:val="none"/></w:tblBorders></w:tblPr>'
        '<w:tblGrid><w:gridCol w:w="1667"/><w:gridCol w:w="1666"/><w:gridCol w:w="1667"/></w:tblGrid>'
        '<w:tr>'
        '<w:tc><w:tcPr><w:tcW w:w="1667" w:type="pct"/><w:tcMar><w:top w:w="40" w:type="dxa"/></w:tcMar></w:tcPr>'
        '<w:p><w:pPr><w:spacing w:before="40" w:after="0"/><w:jc w:val="left"/></w:pPr>${_run(revLabel, size: 20, color: "888888")}</w:p></w:tc>'
        '<w:tc><w:tcPr><w:tcW w:w="1666" w:type="pct"/><w:tcMar><w:top w:w="40" w:type="dxa"/></w:tcMar></w:tcPr>'
        '<w:p><w:pPr><w:spacing w:before="40" w:after="0"/><w:jc w:val="center"/></w:pPr>${_run("AP SYSTEMS Corporation", bold: true, size: 20, color: "1B365D")}</w:p></w:tc>'
        '<w:tc><w:tcPr><w:tcW w:w="1667" w:type="pct"/><w:tcMar><w:top w:w="40" w:type="dxa"/></w:tcMar></w:tcPr>'
        '<w:p><w:pPr><w:spacing w:before="40" w:after="0"/><w:jc w:val="right"/></w:pPr>${_run(model, size: 20, color: "888888")}</w:p></w:tc>'
        '</w:tr></w:tbl>';
  }

  // ============================= Summary Page =============================
  static String _summarySection(InspectionSession s) {
    final reportDate = s.completedAt ?? s.startedAt;
    final buf = StringBuffer();
    buf.write(
      '<w:p><w:pPr><w:spacing w:after="160"/></w:pPr>${_run("검수 결과 요약 (Summary)", bold: true, size: 26, color: "1B365D")}</w:p>',
    );
    buf.write(
      '<w:tbl><w:tblPr><w:tblW w:w="5000" w:type="pct"/><w:tblBorders>'
      '<w:top w:val="single" w:sz="4" w:color="CCCCCC"/><w:left w:val="single" w:sz="4" w:color="CCCCCC"/>'
      '<w:bottom w:val="single" w:sz="4" w:color="CCCCCC"/><w:right w:val="single" w:sz="4" w:color="CCCCCC"/>'
      '<w:insideH w:val="single" w:sz="4" w:color="CCCCCC"/><w:insideV w:val="single" w:sz="4" w:color="CCCCCC"/>'
      '</w:tblBorders></w:tblPr>',
    );
    buf.write(
      '<w:tr>${_tcell("구분", header: true, widthPct: 800)}'
      '${_tcell("Check Point", header: true, widthPct: 2000)}'
      '${_tcell("판정", header: true, widthPct: 600)}'
      '${_tcell("검수일/최종 검수일", header: true, widthPct: 1000)}'
      '${_tcell("검수자/최종 검수자", header: true, widthPct: 600)}</w:tr>',
    );
    final summaryDateFmt = DateFormat('yyyy-MM-dd');
    for (final item in s.items) {
      final cat = itemCategoryForTemplateId(item.templateId);
      final resultText = !item.completed ? '미완료' : (item.hasNg ? 'NG' : 'OK');
      final color = !item.completed
          ? '888888'
          : (item.hasNg ? 'DC3545' : '28A745');
      final partLabel = partLabelForTemplateId(item.templateId);
      final isBarePart =
          item.templateId.startsWith('rtp_5_') ||
          item.templateId.startsWith('rtp_6_');
      // 참고: _tcell()의 <w:t> 런 하나에는 개행이 반영되지 않으므로(줄바꿈에는
      // <w:br/>가 필요) 공백으로 구분해 "PART I 외관검사" 형태 한 줄로 표시한다.
      // PART5/6(전기 점검)은 카테고리 접미사 없이 PART 라벨만 표시한다.
      final categoryCell = partLabel == null
          ? itemCategoryLabel(cat)
          : (isBarePart ? partLabel : '$partLabel ${itemCategoryLabel(cat)}');
      final recordedDateText = item.recordedAt != null
          ? summaryDateFmt.format(item.recordedAt!)
          : (item.completed ? summaryDateFmt.format(reportDate) : '');
      final lastEditedDateText = item.lastEditedAt != null
          ? summaryDateFmt.format(item.lastEditedAt!)
          : '';
      final dateText = inspectorDateCellText(
        completed: item.completed,
        recordedDateText: recordedDateText,
        lastEditedDateText: lastEditedDateText,
      );
      final inspectorText = inspectorNameCellText(
        completed: item.completed,
        recordedBy: item.recordedBy,
        lastEditedBy: item.lastEditedBy,
        fallbackName: s.inspectorNameForItem(item),
      );
      buf.write(
        '<w:tr>${_tcell(categoryCell, widthPct: 800)}'
        '${_tcell(item.title, widthPct: 2000, align: "left")}'
        '${_tcell(resultText, widthPct: 600, color: color)}'
        '${_tcell(dateText, widthPct: 1000)}'
        '${_tcell(inspectorText, widthPct: 600)}</w:tr>',
      );
    }
    buf.write('</w:tbl><w:p/>');
    return buf.toString();
  }

  // ============================= NG 이력 요약 (사내 전용, 문서 맨 마지막 장) =============================
  // 요청: 고객에게 전달되는 문서 본문은 모두 OK로 마무리되어야 하므로(검수
  // 완료 시 NG였던 항목도 개선 후 재검사를 거쳐 최종적으로는 OK로 바뀌어
  // 나간다는 현업 관행), 본문 각 항목에는 NG 당시의 판정을 그대로 남겨두되,
  // "NG가 있었다는 이력"과 "언제 개선되었는지"는 본문에 섞지 않고 문서 맨
  // 마지막 장에 별도 표로 모아 정리한다(PDF 쪽과 동일한 구성).
  /// NG 이력이 하나도 없으면 빈 문자열을 반환해, 호출 측에서 페이지 자체를
  /// 건너뛸 수 있게 한다.
  static String _ngHistorySection(InspectionSession s) {
    final dateOnlyFmt = DateFormat('yyyy-MM-dd');
    final rows = StringBuffer();

    String row(
      String category,
      String checkPoint,
      List<String> causes,
      String detail,
      DateTime? resolvedDate,
    ) {
      final causeText = causes.isNotEmpty ? causes.join(', ') : '-';
      final detailText = detail.isNotEmpty ? detail : '-';
      final resolvedText = resolvedDate != null
          ? dateOnlyFmt.format(resolvedDate)
          : '미개선';
      final resolvedColor = resolvedDate != null ? '28A745' : 'DC3545';
      return '<w:tr>${_tcell(category, widthPct: 900, align: "left")}'
          '${_tcell(checkPoint, widthPct: 1600, align: "left")}'
          '${_tcell(causeText, widthPct: 1200, color: "DC3545", align: "left")}'
          '${_tcell(detailText, widthPct: 1700, align: "left")}'
          '${_tcell(resolvedText, widthPct: 900, color: resolvedColor)}</w:tr>';
    }

    for (final item in s.items) {
      final partLabel = partLabelForTemplateId(item.templateId);
      final cat = itemCategoryForTemplateId(item.templateId);
      final categoryText = partLabel == null
          ? itemCategoryLabel(cat)
          : '$partLabel ${itemCategoryLabel(cat)}';
      if (item.ngCauses.isNotEmpty || item.ngDetail.isNotEmpty) {
        rows.write(
          row(
            categoryText,
            item.title,
            item.ngCauses,
            item.ngDetail,
            item.ngResolvedDate,
          ),
        );
      }
      for (final r in item.tableRows) {
        if (!r.hasNg) continue;
        if (r.ngCauses.isEmpty && r.ngDetail.isEmpty) continue;
        rows.write(
          row(
            categoryText,
            '${item.title} - ${r.label}',
            r.ngCauses,
            r.ngDetail,
            r.ngResolvedDate,
          ),
        );
      }
    }

    if (rows.isEmpty) return '';

    final buf = StringBuffer();
    buf.write(
      '<w:p><w:pPr><w:spacing w:after="80"/></w:pPr>${_run("NG 이력 요약 (사내 관리용)", bold: true, size: 26, color: "1B365D")}</w:p>',
    );
    buf.write(
      '<w:p><w:pPr><w:spacing w:after="160"/></w:pPr>'
      '${_run("검사 중 NG로 판정되었던 항목의 사유/조치내용/개선완료일을 기록합니다. 본문의 최종 판정 결과와 무관하게, 검사 과정에서 발생했던 전체 NG 이력을 보존합니다.", size: 16, color: "666666")}</w:p>',
    );
    buf.write(
      '<w:tbl><w:tblPr><w:tblW w:w="5000" w:type="pct"/><w:tblBorders>'
      '<w:top w:val="single" w:sz="4" w:color="CCCCCC"/><w:left w:val="single" w:sz="4" w:color="CCCCCC"/>'
      '<w:bottom w:val="single" w:sz="4" w:color="CCCCCC"/><w:right w:val="single" w:sz="4" w:color="CCCCCC"/>'
      '<w:insideH w:val="single" w:sz="4" w:color="CCCCCC"/><w:insideV w:val="single" w:sz="4" w:color="CCCCCC"/>'
      '</w:tblBorders></w:tblPr>',
    );
    buf.write(
      '<w:tr>${_tcell("구분", header: true, widthPct: 900)}'
      '${_tcell("Check Point", header: true, widthPct: 1600)}'
      '${_tcell("NG 사유", header: true, widthPct: 1200)}'
      '${_tcell("상세 내용", header: true, widthPct: 1700)}'
      '${_tcell("개선 완료일", header: true, widthPct: 900)}</w:tr>',
    );
    buf.write(rows.toString());
    buf.write('</w:tbl><w:p/>');
    return buf.toString();
  }

  // ============================= Acceptance of the Test =============================
  // 요청 #3: 원본 문서 마지막 페이지 재현. 중앙 정렬 회색 배경 타이틀 +
  // 소개 문단(PJT no = equipSerial) + Date + 6개 서명 필드(라벨 : _값_).
  static String _acceptanceField(String label, String value) {
    final displayValue = value.trim().isEmpty
        ? '_______________'
        : '_${value.trim()}_';
    return '<w:p><w:pPr><w:spacing w:before="260" w:after="0"/><w:ind w:left="400"/></w:pPr>'
        '${_run(label, bold: true, size: 22)}'
        '<w:r><w:tab/></w:r>${_run(':', bold: true, size: 22)}'
        '<w:r><w:tab/></w:r>${_run(displayValue, size: 22)}</w:p>';
  }

  static String _acceptanceSection(InspectionSession s) {
    final dateFmt = DateFormat('yyyy-MM-dd');
    // [서명지 Date 수정 요청 반영] 사용자가 서명 화면에서 직접 지정한
    // 날짜가 있으면 그 값을, 없으면 기존처럼 완료일/시작일을 사용한다.
    final reportDate = s.acceptanceDisplayDate;
    final buf = StringBuffer();
    buf.write('<w:p><w:pPr><w:spacing w:before="400"/></w:pPr></w:p>');
    buf.write(
      '<w:tbl><w:tblPr><w:tblW w:w="5000" w:type="pct"/><w:tblBorders>'
      '<w:top w:val="none"/><w:left w:val="none"/><w:bottom w:val="none"/><w:right w:val="none"/>'
      '<w:insideH w:val="none"/><w:insideV w:val="none"/></w:tblBorders></w:tblPr>'
      '<w:tr><w:tc><w:tcPr><w:tcW w:w="5000" w:type="pct"/><w:shd w:val="clear" w:fill="D9D9D9"/></w:tcPr>'
      '<w:p><w:pPr><w:jc w:val="center"/><w:spacing w:before="120" w:after="120"/></w:pPr>'
      '${_run("Acceptance of the Test", size: 40)}</w:p>'
      '</w:tc></w:tr></w:tbl>',
    );
    buf.write('<w:p><w:pPr><w:spacing w:before="500"/></w:pPr></w:p>');
    buf.write(
      '<w:p><w:pPr><w:ind w:left="400"/><w:spacing w:after="0"/></w:pPr>'
      '${_run("We confirm that the hardware of the PJT no ", bold: true, size: 22)}'
      '${_run("_${s.equipSerial}_", bold: true, size: 22, color: "1F497D")}'
      '</w:p>',
    );
    final coverLabel = resolveEquipCoverLabel(s.groupName);
    buf.write(
      '<w:p><w:pPr><w:ind w:left="400"/><w:spacing w:after="0"/></w:pPr>'
      '${_run("(KORONA ${coverLabel.model}) system has passed all tests specified in this document.", bold: true, size: 22)}'
      '</w:p>',
    );
    buf.write(
      '<w:p><w:pPr><w:ind w:left="400"/></w:pPr>'
      '${_run("For installation and set-up details, refer to the remarks on this document.", bold: true, size: 22)}'
      '</w:p>',
    );
    buf.write(_acceptanceField('Date', dateFmt.format(reportDate)));
    buf.write(
      _acceptanceField('Engineer(Manufacture)', s.engineerManufactureDisplay),
    );
    buf.write(
      _acceptanceField('Engineer(Electric)', s.engineerElectricDisplay),
    );
    buf.write(_acceptanceField('Engineer(S/W)', s.engineerSwDisplay));
    buf.write(
      _acceptanceField('Engineer(Process)', s.engineerProcessDisplay),
    );
    buf.write(_acceptanceField('제조 Confirmer', s.manufactureConfirmer));
    buf.write(_acceptanceField('FS Confirmer', s.fsConfirmer));
    return buf.toString();
  }

  /// [withHeaderFooter]가 true이면 w:titlePg(첫 페이지=커버는 별도 빈
  /// 머리글/바닥글 사용) + headerReference/footerReference(first/default)를
  /// 포함해, 커버 페이지는 머리글/바닥글 없이, 이후 모든 페이지는 동일한
  /// 머리글/바닥글이 반복되도록 지정한다.
  static String _sectPr({bool withHeaderFooter = false}) {
    final refs = withHeaderFooter
        ? '<w:headerReference w:type="first" r:id="rIdHeaderFirst"/>'
              '<w:headerReference w:type="default" r:id="rIdHeaderDefault"/>'
              '<w:footerReference w:type="first" r:id="rIdFooterFirst"/>'
              '<w:footerReference w:type="default" r:id="rIdFooterDefault"/>'
        : '';
    final titlePg = withHeaderFooter ? '<w:titlePg/>' : '';
    // 요청 #3(페이지 수 통일): 기존 좌우 여백(1134twips=0.79in)이 PDF 쪽
    // (28pt=0.39in)보다 훨씬 넓어, 같은 A4 용지에서 Word의 실사용 폭이 PDF
    // 보다 훨씬 좁았다. 이로 인해 431개 행짜리 WIRE CONNECTION CHECK 같은
    // 큰 표에서 Check Point 텍스트 줄바꿈이 PDF보다 훨씬 자주 발생해 표 전체
    // 페이지 수가 크게 늘어나는 원인이 되었다(66페이지, 원본보다 4페이지 초과).
    // 좌우 여백을 750twips(≈0.52in)로 좁혀 실사용 폭을 넓히되, 너무 좁히면
    // (560twips 시도 시 61페이지로 원본보다 1페이지 부족) 오히려 페이지 수가
    // 초과 반대방향으로 벗어나므로, 실측을 통해 원본과 정확히 동일한
    // 62페이지가 나오는 750twips 값으로 확정했다(상/하 여백은 유지).
    return '<w:sectPr>$refs<w:pgSz w:w="11906" w:h="16838"/>'
        '<w:pgMar w:top="1134" w:right="750" w:bottom="1134" w:left="750" w:header="500" w:footer="500"/>'
        '$titlePg</w:sectPr>';
  }

  /// w:hdr 또는 w:ftr 파트 XML을 감싸는 공통 wrapper.
  static String _hdrFtrWrap(String rootTag, String innerXml) {
    return '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        '<$rootTag xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">'
        '$innerXml</$rootTag>';
  }

  static String _itemSection(
    InspectionItemResult item,
    List<_ImageRef> images,
    Map<String, Uint8List> referenceImages,
  ) {
    final buf = StringBuffer();
    final statusText = !item.completed ? '미완료' : (item.hasNg ? 'NG' : 'OK');
    final statusColor = !item.completed
        ? '888888'
        : (item.hasNg ? 'DC3545' : '28A745');

    // 요청(페이지 하단 잘림 방지): 항목 제목 문단에 w:keepNext를 지정해,
    // Word/LibreOffice가 페이지 레이아웃을 계산할 때 이 문단이 페이지 맨
    // 아래에 걸리면(다음 문단이 다음 페이지로 넘어가야 하는 상황이면)
    // 제목만 현재 페이지에 남기지 않고 통째로 다음 페이지로 밀어 보내도록
    // 한다. keepNext는 "이 문단은 다음 문단과 반드시 같은 페이지에
    // 있어야 한다"는 의미이므로, 제목→설명→표(또는 첫 표 행)까지 체인으로
    // 걸어두면 제목이 페이지 하단에서 분리되는 현상을 막을 수 있다.
    buf.write(
      '<w:p><w:pPr><w:keepNext/><w:spacing w:before="240" w:after="80"/><w:pBdr><w:bottom w:val="single" w:sz="6" w:color="1B365D"/></w:pBdr></w:pPr>',
    );
    // 요청 #9: rtp_5(Wire Connection Check)/rtp_6(Elec Setting/Jumper) 항목은
    // 바로 위에 출력된 PART 섹션 헤더와 title이 거의 동일해 중복으로 보이므로,
    // 이 두 항목만 짧은 표시명(shortTitle)을 사용한다.
    final displayTitle =
        (item.templateId.startsWith('rtp_5_') ||
            item.templateId.startsWith('rtp_6_'))
        ? item.shortTitle
        : item.title;
    buf.write(_run('$displayTitle   ', bold: true, size: 24, color: '1B365D'));
    buf.write(_run('[$statusText]', bold: true, size: 22, color: statusColor));
    buf.write('</w:p>');

    // 요청(신규 #7): 검수 제목 아래 소설명(description)을 작게 표시한다.
    // 원본 문서는 항목 제목 바로 아래에 검사 방법/설명 문구가 작은 글씨로
    // 들어가 있으나, 기존 코드에는 이를 렌더링하는 부분이 전혀 없었다.
    // description에 개행(\n)이 포함될 수 있으므로(예: 1.3 Cover, 2.13
    // Pyrometer Setting) 줄 단위로 나눠 <w:br/>로 이어붙인다.
    if (item.description.isNotEmpty) {
      final lines = item.description.split('\n');
      final runs = <String>[];
      for (var i = 0; i < lines.length; i++) {
        if (i > 0) runs.add('<w:r><w:br/></w:r>');
        runs.add(_run(lines[i], size: 17, color: '666666'));
      }
      buf.write(
        '<w:p><w:pPr><w:keepNext/><w:spacing w:after="120"/></w:pPr>${runs.join()}</w:p>',
      );
    }

    final type = itemTypeFromStr(item.typeStr);
    switch (type) {
      case InspectionItemType.simpleOkNg:
        buf.write(
          _para(
            '판정 결과 : ${item.overallResult == JudgeResult.ok ? "OK" : (item.overallResult == JudgeResult.ng ? "NG" : "-")}',
          ),
        );
        if (item.overallResult == JudgeResult.ng) {
          if (item.ngCauses.isNotEmpty)
            buf.write(
              _para('NG 사유 : ${item.ngCauses.join(", ")}', color: 'DC3545'),
            );
          if (item.ngDetail.isNotEmpty)
            buf.write(_para('상세 내용 : ${item.ngDetail}'));
        }
        break;
      case InspectionItemType.checklistTable:
        buf.write(_checklistTable(item.checklistRows));
        if (item.ngCauses.isNotEmpty)
          buf.write(
            _para('NG 사유 : ${item.ngCauses.join(", ")}', color: 'DC3545'),
          );
        if (item.ngDetail.isNotEmpty)
          buf.write(_para('상세 내용 : ${item.ngDetail}'));
        break;
      case InspectionItemType.measurement:
        for (final tab in item.measurementTabs) {
          final passText = tab.isComplete
              ? (tab.isPass ? 'PASS' : 'FAIL')
              : '미완료';
          final passColor = tab.isComplete
              ? (tab.isPass ? '28A745' : 'DC3545')
              : '888888';
          buf.write(
            _para(
              '[${tab.tabName}] ${tab.specLabel}   [$passText]',
              bold: true,
              color: passColor,
              keepNext: true,
            ),
          );
          // 요청: Heater Block/Clamp Ring 등 측정포인트 다이어그램 이미지와
          // "측정번호/측정값" 표를 분리해서 순서대로 나열하지 않고, 이미지를
          // 좌측에 두고 표를 우측에 배치해 하나의 통합 블록으로 구성한다.
          final refUrl = tab.referenceImageUrl;
          _ImageRef? diagramImage;
          if (refUrl != null) {
            final bytes = referenceImages[refUrl];
            if (bytes != null) {
              diagramImage = _registerImageBytes(images, bytes);
            }
          }
          buf.write(_measurementPointBlock(tab, diagramImage));
        }
        break;
      case InspectionItemType.photoLog:
        buf.write(_para('사진 기록 항목 ${item.photoSlots.length}건'));
        break;
      case InspectionItemType.dataTable:
        buf.write(
          _dataTable(
            item.tableColumns,
            item.tableRows,
            checkPointHeader: item.checkPointColumnHeader,
            specHeader: item.specColumnHeader,
            hideSpec: item.hideSpecColumn,
          ),
        );
        if (item.footnote.isNotEmpty) {
          buf.write(_para(item.footnote, size: 17, color: '666666'));
        }
        // 행별 고정 참고 사진 (SPEC이 숫자가 아니라 "사진 참조"인 경우 등,
        // 화면(item_detail_screen.dart)에 항상 표시되는 참고 사진을 문서에도 동일하게 삽입)
        //
        // 참고 사진이 1장뿐인 행이 연속되면 각 행마다 별도의 표(1칸, 폭 33%)를
        // 만들어 세로로 쌓았기 때문에, 사진이 작을 때 페이지 우측에 큰 여백이
        // 남는 문제가 있었다. 이를 방지하기 위해 "단일 이미지 + 일반(그래프/
        // 전체폭 아님) 행"이 연속되면 2개씩 짝지어 한 표의 한 행(각 50% 폭)에
        // 가로로 나란히 배치한다(홀수 개면 마지막 1개는 50% 폭으로 단독 표시).
        {
          String pairedImageCellXml(
            String label,
            Uint8List bytes, {
            String imageNote = '',
          }) {
            final imgRef = _registerImageBytes(images, bytes);
            // 요청(Footnote 재배치): 이 참고 사진에 대한 개별 설명은 표
            // 하단 footnote가 아니라 사진 바로 아래에 표시한다(예: Cavity
            // Factor Table 사진 아래 Excel 붙여넣기 설명).
            final noteXml = imageNote.isNotEmpty
                ? _para(imageNote, size: 16, color: '666666')
                : '';
            return '<w:tc><w:tcPr><w:tcW w:w="2500" w:type="pct"/></w:tcPr>'
                '${_para('[$label] 참고 사진 (원본 문서)', size: 18, color: '666666')}'
                '<w:p><w:pPr><w:jc w:val="center"/></w:pPr>${_drawingXml(imgRef, 300, 300)}</w:p>'
                '$noteXml'
                '</w:tc>';
          }

          final refRows = item.tableRows
              .where((r) => r.referenceImageUrls.isNotEmpty)
              .toList();
          var refIdx = 0;
          while (refIdx < refRows.length) {
            final r = refRows[refIdx];
            final refBytesList = r.referenceImageUrls
                .map((u) => referenceImages[u])
                .whereType<Uint8List>()
                .toList();
            if (refBytesList.isEmpty) {
              refIdx++;
              continue;
            }
            final isFullWidthSingle =
                (r.graphInput || r.fullWidthImage) && refBytesList.length == 1;
            if (isFullWidthSingle || refBytesList.length != 1) {
              buf.write(
                _para('[${r.label}] 참고 사진 (원본 문서)', size: 18, color: '666666'),
              );
              if (isFullWidthSingle) {
                // RTO Profile 같은 그래프 참고 사진은 작은 격자 대신 페이지
                // 좌우 폭을 꽉 채우는 큰 이미지로 표시한다.
                final imgRef = _registerImageBytes(images, refBytesList.first);
                buf.write(
                  '<w:tbl><w:tblPr><w:tblW w:w="5000" w:type="pct"/><w:tblBorders>'
                  '<w:top w:val="none"/><w:left w:val="none"/><w:bottom w:val="none"/><w:right w:val="none"/>'
                  '<w:insideH w:val="none"/><w:insideV w:val="none"/></w:tblBorders></w:tblPr><w:tr>',
                );
                buf.write(
                  '<w:tc><w:tcPr><w:tcW w:w="5000" w:type="pct"/></w:tcPr>',
                );
                buf.write('<w:p><w:pPr><w:jc w:val="center"/></w:pPr>');
                // 본문 usable width(A4, 좌우 여백 1134twips씩)는 약 642px(96dpi
                // 기준). 원본 차트 비율(1400x700=2:1)을 유지해 세로 크기를 계산한다.
                buf.write(_drawingXml(imgRef, 642, 321));
                buf.write('</w:p></w:tc>');
                buf.write('</w:tr></w:tbl><w:p/>');
              } else {
                // 주의: 이미지가 3장을 초과하는 행(예: Set up 항목 5장)에서 예전
                // 코드는 perRow(=3)를 셀 폭 계산에만 쓰고 실제로는 모든 이미지를
                // 단 하나의 <w:tr>에 다 밀어넣었다. 이러면 셀 폭 합계가 표
                // 전체 폭(100%)을 훌쩍 초과해서 표/이미지가 페이지 우측 경계를
                // 벗어나 그대로 잘려 보이는 문제가 있었다(사용자 스크린샷으로
                // 재현/확인됨). 반드시 perRow개씩 실제로 여러 <w:tr>로 나눠서
                // 각 줄의 셀 폭 합계가 항상 100%가 되도록 한다.
                const perRow = 3;
                buf.write(
                  '<w:tbl><w:tblPr><w:tblW w:w="5000" w:type="pct"/><w:tblBorders>'
                  '<w:top w:val="none"/><w:left w:val="none"/><w:bottom w:val="none"/><w:right w:val="none"/>'
                  '<w:insideH w:val="none"/><w:insideV w:val="none"/></w:tblBorders></w:tblPr>',
                );
                for (var gi = 0; gi < refBytesList.length; gi += perRow) {
                  final chunk = refBytesList.sublist(
                    gi,
                    (gi + perRow > refBytesList.length)
                        ? refBytesList.length
                        : gi + perRow,
                  );
                  final cellPct = (5000 / chunk.length).round();
                  buf.write('<w:tr>');
                  for (var ci = 0; ci < chunk.length; ci++) {
                    final bytes = chunk[ci];
                    final labelIdx = gi + ci;
                    final caption = labelIdx < r.referenceImageLabels.length
                        ? r.referenceImageLabels[labelIdx]
                        : '';
                    final imgRef = _registerImageBytes(images, bytes);
                    buf.write(
                      '<w:tc><w:tcPr><w:tcW w:w="$cellPct" w:type="pct"/></w:tcPr>',
                    );
                    if (caption.isNotEmpty) {
                      buf.write(
                        '<w:p><w:pPr><w:jc w:val="center"/></w:pPr>'
                        '<w:r><w:rPr><w:b/><w:sz w:val="16"/></w:rPr>'
                        '<w:t>&lt;$caption&gt;</w:t></w:r></w:p>',
                      );
                    }
                    buf.write('<w:p><w:pPr><w:jc w:val="center"/></w:pPr>');
                    buf.write(_drawingXml(imgRef, 200, 200));
                    buf.write('</w:p></w:tc>');
                  }
                  buf.write('</w:tr>');
                }
                buf.write('</w:tbl><w:p/>');
              }
              if (r.imageNote.isNotEmpty) {
                buf.write(_para(r.imageNote, size: 16, color: '666666'));
              }
              refIdx++;
              continue;
            }
            // 단일 이미지 + 일반 행: 다음 행도 같은 조건이면 짝지어 가로 배치.
            TableRowResult? nextR;
            Uint8List? nextBytes;
            if (refIdx + 1 < refRows.length) {
              final cand = refRows[refIdx + 1];
              final candBytesList = cand.referenceImageUrls
                  .map((u) => referenceImages[u])
                  .whereType<Uint8List>()
                  .toList();
              final candIsFullWidthSingle =
                  (cand.graphInput || cand.fullWidthImage) &&
                  candBytesList.length == 1;
              if (candBytesList.length == 1 && !candIsFullWidthSingle) {
                nextR = cand;
                nextBytes = candBytesList.first;
              }
            }
            buf.write(
              '<w:tbl><w:tblPr><w:tblW w:w="5000" w:type="pct"/><w:tblBorders>'
              '<w:top w:val="none"/><w:left w:val="none"/><w:bottom w:val="none"/><w:right w:val="none"/>'
              '<w:insideH w:val="none"/><w:insideV w:val="none"/></w:tblBorders></w:tblPr><w:tr>',
            );
            buf.write(
              pairedImageCellXml(
                r.label,
                refBytesList.first,
                imageNote: r.imageNote,
              ),
            );
            if (nextR != null && nextBytes != null) {
              buf.write(
                pairedImageCellXml(
                  nextR.label,
                  nextBytes,
                  imageNote: nextR.imageNote,
                ),
              );
              refIdx += 2;
            } else {
              // 짝지을 다음 행이 없는 마지막 1장: 나머지 50% 폭은 빈 칸으로 둔다.
              buf.write(
                '<w:tc><w:tcPr><w:tcW w:w="2500" w:type="pct"/></w:tcPr><w:p/></w:tc>',
              );
              refIdx++;
            }
            buf.write('</w:tr></w:tbl><w:p/>');
          }
        }
        // 항목(섹션) 전체 하단 고정 참고 사진(item.referenceImageUrls). 표의
        // 특정 행에 속하지 않고 원본 문서의 "사진 참조)" 텍스트 헤딩과
        // 동일하게 표 바로 아래에 한 번만 표시한다.
        {
          final itemImgs = item.referenceImageUrls
              .map((u) => referenceImages[u])
              .whereType<Uint8List>()
              .toList();
          if (itemImgs.isNotEmpty) {
            buf.write(_para('사진 참조) (원본 문서)', size: 18, color: '666666'));
            const perRow = 3;
            buf.write(
              '<w:tbl><w:tblPr><w:tblW w:w="5000" w:type="pct"/><w:tblBorders>'
              '<w:top w:val="none"/><w:left w:val="none"/><w:bottom w:val="none"/><w:right w:val="none"/>'
              '<w:insideH w:val="none"/><w:insideV w:val="none"/></w:tblBorders></w:tblPr>',
            );
            for (var gi = 0; gi < itemImgs.length; gi += perRow) {
              final chunk = itemImgs.sublist(
                gi,
                (gi + perRow > itemImgs.length) ? itemImgs.length : gi + perRow,
              );
              final cellPct = (5000 / chunk.length).round();
              buf.write('<w:tr>');
              for (var ci = 0; ci < chunk.length; ci++) {
                final bytes = chunk[ci];
                final labelIdx = gi + ci;
                final caption = labelIdx < item.itemReferenceImageLabels.length
                    ? item.itemReferenceImageLabels[labelIdx]
                    : '';
                final imgRef = _registerImageBytes(images, bytes);
                buf.write(
                  '<w:tc><w:tcPr><w:tcW w:w="$cellPct" w:type="pct"/></w:tcPr>',
                );
                if (caption.isNotEmpty) {
                  buf.write(
                    '<w:p><w:pPr><w:jc w:val="center"/></w:pPr>'
                    '<w:r><w:rPr><w:b/><w:sz w:val="16"/></w:rPr>'
                    '<w:t>&lt;$caption&gt;</w:t></w:r></w:p>',
                  );
                }
                buf.write('<w:p><w:pPr><w:jc w:val="center"/></w:pPr>');
                buf.write(_drawingXml(imgRef, 200, 200));
                buf.write('</w:p></w:tc>');
              }
              buf.write('</w:tr>');
            }
            buf.write('</w:tbl><w:p/>');
          }
        }
        for (final r in item.tableRows) {
          if (!r.hasNg) continue;
          if (r.ngCauses.isEmpty && r.ngDetail.isEmpty) continue;
          buf.write(
            _para(
              '[${r.label}] NG 사유: ${r.ngCauses.isNotEmpty ? r.ngCauses.join(", ") : "-"}'
              '${r.ngDetail.isNotEmpty ? " / 상세: ${r.ngDetail}" : ""}',
              color: 'DC3545',
              size: 18,
            ),
          );
        }
        if (item.ngCauses.isNotEmpty) {
          buf.write(
            _para('NG 사유 : ${item.ngCauses.join(", ")}', color: 'DC3545'),
          );
        }
        if (item.ngDetail.isNotEmpty) {
          buf.write(_para('상세 내용 : ${item.ngDetail}'));
        }
        break;
    }

    // Photos
    // 요청 #7: 사진이 첨부되지 않은 슬롯도 생략하지 않고, 화면(PhotoSlotWidget)과
    // 동일하게 "빈 칸(미촬영)" 플레이스홀더 박스로 표시한다. base64Data가
    // null인 경우 value를 null로 두어 아래 렌더링 루프에서 구분한다.
    final photoList = <MapEntry<String, String?>>[];
    for (final p in item.photoSlots) {
      photoList.add(MapEntry(p.label, p.base64Data));
    }
    for (var i = 0; i < item.ngPhotos.length; i++) {
      photoList.add(MapEntry('NG 사진 ${i + 1}', item.ngPhotos[i]));
    }

    // 요청 #10: He Leak Check 등 photoSlots가 "PM1 Pre, PM1 Post, PM2 Pre,
    // PM2 Post, PM3 Pre, PM3 Post" 6칸 패턴이면, PDF 쪽 및 화면
    // (item_detail_screen.dart)과 동일하게 Chamber(행) × Pre/Post(열) 표로
    // 렌더링한다. 매칭되지 않으면 기존 고정 3열 그리드 방식(#6)을 그대로 사용한다.
    final photoGrid = _docxPhotoSlotGridRows(item.photoSlots);
    if (photoGrid != null) {
      buf.write('<w:p><w:pPr><w:spacing w:before="80"/></w:pPr></w:p>');
      final chamberColDxa = (_usablePageWidthDxa * 0.14).round();
      final photoColDxa = ((_usablePageWidthDxa - chamberColDxa) / 2).round();
      final squarePx = ((photoColDxa * 0.86) / 1440 * 96).floor().clamp(
        120,
        260,
      );
      String gridCell(String text, {bool header = false, int? widthDxa}) {
        final shading = header ? '<w:shd w:val="clear" w:fill="E9EEF6"/>' : '';
        return '<w:tc><w:tcPr><w:tcW w:w="${widthDxa ?? chamberColDxa}" w:type="dxa"/>$shading<w:vAlign w:val="center"/></w:tcPr>'
            '<w:p><w:pPr><w:jc w:val="center"/></w:pPr>${_run(text, bold: header, size: 20, color: header ? "1B365D" : "000000")}</w:p></w:tc>';
      }

      String photoCellXml(String? base64Data) {
        final inner = base64Data != null
            ? (() {
                final imgRef = _registerImage(images, base64Data);
                return '<w:p><w:pPr><w:jc w:val="center"/></w:pPr>${_drawingXml(imgRef, squarePx, squarePx)}</w:p>';
              })()
            : '<w:p><w:pPr><w:jc w:val="center"/></w:pPr>${_run("미촬영", size: 18, color: "999999")}</w:p>';
        return '<w:tc><w:tcPr><w:tcW w:w="$photoColDxa" w:type="dxa"/><w:vAlign w:val="center"/>'
            '${base64Data == null ? '<w:shd w:val="clear" w:fill="F7F7F7"/>' : ''}</w:tcPr>$inner</w:tc>';
      }

      buf.write(
        '<w:tbl><w:tblPr><w:tblW w:w="$_usablePageWidthDxa" w:type="dxa"/><w:tblLayout w:type="fixed"/><w:tblBorders>'
        '<w:top w:val="single" w:sz="4" w:color="CCCCCC"/><w:left w:val="single" w:sz="4" w:color="CCCCCC"/>'
        '<w:bottom w:val="single" w:sz="4" w:color="CCCCCC"/><w:right w:val="single" w:sz="4" w:color="CCCCCC"/>'
        '<w:insideH w:val="single" w:sz="4" w:color="CCCCCC"/><w:insideV w:val="single" w:sz="4" w:color="CCCCCC"/>'
        '</w:tblBorders></w:tblPr>'
        '<w:tblGrid><w:gridCol w:w="$chamberColDxa"/><w:gridCol w:w="$photoColDxa"/><w:gridCol w:w="$photoColDxa"/></w:tblGrid>',
      );
      buf.write(
        '<w:tr>${gridCell("Chamber", header: true)}${gridCell("Pre", header: true, widthDxa: photoColDxa)}${gridCell("Post", header: true, widthDxa: photoColDxa)}</w:tr>',
      );
      for (final row in photoGrid) {
        buf.write(
          '<w:tr><w:trPr><w:cantSplit/></w:trPr>${gridCell(row.label)}${photoCellXml(row.pre)}${photoCellXml(row.post)}</w:tr>',
        );
      }
      buf.write('</w:tbl><w:p/>');
    } else if (photoList.isNotEmpty) {
      buf.write('<w:p><w:pPr><w:spacing w:before="80"/></w:pPr></w:p>');
      // Table of images, 3 per row
      const perRow = 3;
      // 요청: 첨부된 사진과 미첨부("미촬영") 플레이스홀더가 서로 다른 크기/
      // 폭 계산 방식(고정 150px vs auto 레이아웃의 2000dxa 셀)을 쓰던 탓에
      // 서로 정렬이 안 맞고, 사진이 셀 폭보다 훨씬 작아 좌우 여백이 과도한
      // 문제가 있었다. 이제 셀 폭(페이지 usable width / perRow)을 기준으로
      // 정사각형 한 변의 길이를 계산해, 첨부 사진과 플레이스홀더 모두 동일한
      // 크기 규칙을 공유하도록 통일한다(여백 축소 + 정렬 통일).
      final cellWidthDxa = (_usablePageWidthDxa / perRow).floor();
      final squarePx = ((cellWidthDxa * 0.86) / 1440 * 96).floor().clamp(
        120,
        260,
      );
      final squareDxa = (squarePx / 96 * 1440).round();
      for (var i = 0; i < photoList.length; i += perRow) {
        final rowItems = photoList.sublist(
          i,
          (i + perRow > photoList.length) ? photoList.length : i + perRow,
        );
        buf.write(
          '<w:tbl><w:tblPr><w:tblW w:w="5000" w:type="pct"/><w:tblBorders>'
          '<w:top w:val="none"/><w:left w:val="none"/><w:bottom w:val="none"/><w:right w:val="none"/>'
          '<w:insideH w:val="none"/><w:insideV w:val="none"/></w:tblBorders></w:tblPr>'
          // 요청: 사진/미촬영 박스 행이 페이지 경계에 걸치면 Word가 행을
          // 강제로 압축/분할해 박스가 애매한 크기로 잘려 보이는 문제가 있었다.
          // cantSplit을 지정해 행 전체가 다음 페이지로 통째로 넘어가도록 한다.
          '<w:tr><w:trPr><w:cantSplit/></w:trPr>',
        );
        for (final p in rowItems) {
          buf.write(
            '<w:tc><w:tcPr><w:tcW w:w="${(5000 / perRow).round()}" w:type="pct"/></w:tcPr>',
          );
          if (p.value != null) {
            buf.write('<w:p><w:pPr><w:jc w:val="center"/></w:pPr>');
            final imgRef = _registerImage(images, p.value!);
            buf.write(_drawingXml(imgRef, squarePx, squarePx));
            buf.write('</w:p>');
          } else {
            // 빈 사진 슬롯 플레이스홀더: 점선 테두리 박스 + "미촬영" 문구.
            // 주의: w:tbl(표)은 w:p(문단)의 자식으로 올 수 없으므로(OOXML 스키마
            // 위반 → Word에서 "콘텐츠를 읽을 수 없습니다" 오류 발생), 문단을
            // 열지 않고 표를 독립적으로 셀(w:tc) 안에 직접 배치한다.
            // 절대 폭(dxa) + tblLayout fixed + tblGrid로 실제 첨부 사진과
            // 동일한 정사각형 크기(squareDxa)를 고정하고, tblPr에 jc=center를
            // 지정해 부모 셀 안에서 사진과 동일하게 가운데 정렬되도록 한다.
            buf.write(
              '<w:tbl><w:tblPr><w:tblW w:w="$squareDxa" w:type="dxa"/>'
              '<w:jc w:val="center"/><w:tblLayout w:type="fixed"/><w:tblBorders>'
              '<w:top w:val="dashed" w:sz="4" w:color="BBBBBB"/><w:left w:val="dashed" w:sz="4" w:color="BBBBBB"/>'
              '<w:bottom w:val="dashed" w:sz="4" w:color="BBBBBB"/><w:right w:val="dashed" w:sz="4" w:color="BBBBBB"/>'
              '</w:tblBorders></w:tblPr><w:tblGrid><w:gridCol w:w="$squareDxa"/></w:tblGrid>'
              '<w:tr><w:trPr><w:cantSplit/><w:trHeight w:val="$squareDxa"/></w:trPr>'
              '<w:tc><w:tcPr><w:tcW w:w="$squareDxa" w:type="dxa"/><w:vAlign w:val="center"/><w:shd w:val="clear" w:fill="F7F7F7"/></w:tcPr>'
              '<w:p><w:pPr><w:jc w:val="center"/></w:pPr>${_run("미촬영", size: 18, color: "999999")}</w:p>'
              '</w:tc></w:tr></w:tbl><w:p/>',
            );
          }
          buf.write(
            '<w:p><w:pPr><w:jc w:val="center"/></w:pPr>${_run(p.key, size: 16, color: "666666")}</w:p>',
          );
          buf.write('</w:tc>');
        }
        buf.write('</w:tr></w:tbl>');
      }
      buf.write('<w:p/>');
    }

    return buf.toString();
  }

  /// 측정(measurement) 항목 1개 탭의 "측정번호 / 측정값" 2열 표 + 마지막
  /// "결과 : PASS/FAIL" 행. 원본 문서(Heater Block/Clamp Ring 등)의 CMM
  /// 측정결과지 표 형식과 동일하게 구성한다.
  ///
  /// [widthDxa]가 지정되면 절대 폭(twips, 1440=1inch) 고정 레이아웃으로
  /// 렌더링한다 — 다이어그램 이미지와 나란히(우측) 배치될 때 이미지 셀
  /// 크기에 따라 표 폭이 흔들리지 않도록 절대값으로 고정해야 하기 때문이다.
  /// 지정하지 않으면 기존과 동일하게 페이지 폭 대비 퍼센트([widthPct],
  /// 5000=100%)로 렌더링한다(단독 배치 시 사용).
  static String _measurementPointTable(
    MeasurementTabResult tab, {
    int widthPct = 2600,
    int? widthDxa,
    int? rowHeightDxa,
  }) {
    final buf = StringBuffer();
    final useDxa = widthDxa != null;
    final widthType = useDxa ? 'dxa' : 'pct';
    final totalWidth = useDxa ? widthDxa : widthPct;
    final colWidth = (totalWidth / 2).round();
    final tblLayout = useDxa ? '<w:tblLayout w:type="fixed"/>' : '';
    final grid = useDxa
        ? '<w:tblGrid><w:gridCol w:w="$colWidth"/><w:gridCol w:w="$colWidth"/></w:tblGrid>'
        : '';
    // 주의(재발 수정, Round5 #6a): 각 행에 명시적 높이를 주지 않으면 Word가
    // 자체 폰트 메트릭 기준 auto-height로 렌더링해, 왼쪽 이미지(고정 크기로
    // 계산해 삽입됨)와 우측 표의 실제 렌더링 높이가 서로 어긋나는 문제가
    // 있었다(이미지가 표보다 커 보이거나 작아 보임). rowHeightDxa가 주어지면
    // 모든 행(헤더+데이터+결과)에 동일한 <w:trHeight w:hRule="atLeast">를
    // 지정해 표의 총 높이가 이미지 높이 계산에 쓰인 목표 높이와 최대한
    // 일치하도록 강제한다.
    final trPr = rowHeightDxa != null
        ? '<w:trPr><w:trHeight w:val="$rowHeightDxa" w:hRule="atLeast"/></w:trPr>'
        : '';
    buf.write(
      '<w:tbl><w:tblPr><w:tblW w:w="$totalWidth" w:type="$widthType"/>$tblLayout<w:tblBorders>'
      '<w:top w:val="single" w:sz="4" w:color="CCCCCC"/><w:left w:val="single" w:sz="4" w:color="CCCCCC"/>'
      '<w:bottom w:val="single" w:sz="4" w:color="CCCCCC"/><w:right w:val="single" w:sz="4" w:color="CCCCCC"/>'
      '<w:insideH w:val="single" w:sz="4" w:color="CCCCCC"/><w:insideV w:val="single" w:sz="4" w:color="CCCCCC"/>'
      '</w:tblBorders></w:tblPr>$grid',
    );
    buf.write(
      '<w:tr>$trPr${_tcell("측정번호", header: true, widthPct: colWidth, widthType: widthType)}'
      '${_tcell("측정값", header: true, widthPct: colWidth, widthType: widthType)}</w:tr>',
    );
    for (var i = 0; i < tab.values.length; i++) {
      final v = tab.values[i];
      final outOfSpec = v != null && (v < tab.specMin || v > tab.specMax);
      buf.write(
        '<w:tr>$trPr${_tcell("${i + 1}", widthPct: colWidth, widthType: widthType)}'
        '${_tcell(v != null ? "${v.toStringAsFixed(3)}${tab.unit}" : "-", widthPct: colWidth, widthType: widthType, color: outOfSpec ? "DC3545" : "000000")}</w:tr>',
      );
    }
    final resultText = tab.isComplete ? (tab.isPass ? 'PASS' : 'FAIL') : '-';
    final resultColor = tab.isComplete
        ? (tab.isPass ? '28A745' : 'DC3545')
        : '888888';
    buf.write(
      '<w:tr>$trPr${_tcell("결과", header: true, widthPct: colWidth, widthType: widthType)}'
      '${_tcell(resultText, widthPct: colWidth, widthType: widthType, color: resultColor)}</w:tr>',
    );
    buf.write('</w:tbl>');
    return buf.toString();
  }

  // A4 페이지 usable width: pgSz 11906 - pgMar(좌750+우750) = 10406 twips.
  // (요청 #3: _sectPr()의 좌우 여백을 1134→750twips로 축소한 것에 맞춰
  // 이 상수도 함께 업데이트. 사진 그리드/측정포인트 다이어그램 블록 등
  // dxa 고정폭 표에서 사용됨.)
  static const int _usablePageWidthDxa = 10406;

  /// 측정포인트 다이어그램 이미지(좌측)와 "측정번호/측정값" 표(우측)를 하나의
  /// 통합 블록(2열 표)으로 구성한다. 이미지가 없으면 표만 단독으로 출력한다.
  ///
  /// 절대 폭(dxa) + tblLayout fixed 를 사용하는 이유: 퍼센트(pct) 폭 표에
  /// 큰 이미지를 넣으면 Word/LibreOffice가 이미지 크기에 맞춰 셀(열) 폭을
  /// 자동으로 다시 계산해버려 우측 표가 아래로 밀려나거나 전체 폭으로
  /// 재배치되는 문제가 있었다. 절대 폭 고정 레이아웃을 쓰면 이미지 크기와
  /// 무관하게 좌/우 셀 폭이 항상 고정되어 나란히 배치가 유지된다.
  ///
  /// 주의: w:tbl은 w:p의 자식으로 올 수 없으므로, 이미지/표를 각각의
  /// w:tc(셀) 안에 직접 배치하고 문단은 이미지 삽입 시에만 그 문단 내부에서
  /// 사용한다(문단이 표를 감싸지 않도록 유지).
  /// JPEG/PNG 바이트에서 원본 픽셀 가로/세로를 읽는다(외부 이미지 디코딩
  /// 라이브러리 없이 헤더만 파싱). 실패 시 null.
  static (int, int)? _imageDimensions(Uint8List bytes) {
    if (bytes.length > 24 &&
        bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47) {
      // PNG: IHDR 청크(8바이트 시그니처+4바이트 길이+4바이트 "IHDR" 뒤)
      // 16~19바이트=width, 20~23바이트=height (big-endian).
      final w =
          (bytes[16] << 24) | (bytes[17] << 16) | (bytes[18] << 8) | bytes[19];
      final h =
          (bytes[20] << 24) | (bytes[21] << 16) | (bytes[22] << 8) | bytes[23];
      return (w > 0 && h > 0) ? (w, h) : null;
    }
    if (bytes.length > 4 && bytes[0] == 0xFF && bytes[1] == 0xD8) {
      // JPEG: SOFx(Start Of Frame) 마커를 찾을 때까지 세그먼트를 순회한다.
      var offset = 2;
      while (offset + 9 < bytes.length) {
        if (bytes[offset] != 0xFF) {
          offset++;
          continue;
        }
        final marker = bytes[offset + 1];
        if (marker == 0xD8 ||
            marker == 0x01 ||
            (marker >= 0xD0 && marker <= 0xD7)) {
          offset += 2;
          continue;
        }
        if (marker == 0xD9) break; // EOI
        if (offset + 4 > bytes.length) break;
        final blockLen = (bytes[offset + 2] << 8) | bytes[offset + 3];
        final isSOF =
            marker >= 0xC0 &&
            marker <= 0xCF &&
            marker != 0xC4 &&
            marker != 0xC8 &&
            marker != 0xCC;
        if (isSOF) {
          if (offset + 8 >= bytes.length) return null;
          final h = (bytes[offset + 5] << 8) | bytes[offset + 6];
          final w = (bytes[offset + 7] << 8) | bytes[offset + 8];
          return (w > 0 && h > 0) ? (w, h) : null;
        }
        offset += 2 + blockLen;
      }
      return null;
    }
    return null;
  }

  static String _measurementPointBlock(
    MeasurementTabResult tab,
    _ImageRef? diagramImage,
  ) {
    if (diagramImage == null) {
      // 참고 이미지가 없는 경우: 표만 기존과 동일한 폭으로 단독 출력.
      return '${_measurementPointTable(tab)}<w:p/>';
    }
    // 요청: PDF와 동일하게 이미지 70% : 표 30% 비율로 배분하고, 측정포인트
    // 개수(행 수)에서 계산한 높이를 이미지·표 양쪽에 동일하게 고정해 두
    // 문서 간 시각적 위화감이 없도록 한다.
    const gapDxa = 200; // 두 블록 사이 여백 (10pt = 200twips)
    final leftWidth = ((_usablePageWidthDxa - gapDxa) * 0.70).round();
    final rightWidth = _usablePageWidthDxa - gapDxa - leftWidth;

    // 주의(중요 버그 수정, Round5 #6a): 기존에는 행당 22pt로 계산했으나,
    // 실제 표 셀(패딩+텍스트+테두리 포함) 렌더링 높이는 약 24~25pt/행이다.
    // Word의 <w:trHeight>는 hRule을 명시하지 않으면 "atLeast"(최소값)로
    // 동작하므로 표 자체가 잘리는 PDF와 같은 데이터 손실은 없지만, 좌측
    // 이미지는 이 값으로 계산한 고정 크기(drawW/drawH)로 삽입되기 때문에
    // 표 행이 실제로 더 크게 늘어나면(예: 12점 측정 = 14행) 이미지 쪽만
    // 짧게 보이는 좌우 높이 불일치가 발생했다. PDF의 blockHeight 수정
    // (25pt/행, 상한 900pt)과 동일하게 맞춰 좌/우 높이 추정치가 실제 표
    // 높이에 최대한 가깝도록 한다.
    final rowCount = tab.values.length + 2;
    final blockHeightPt = (rowCount * 25).clamp(90, 900);
    final blockHeightDxa = blockHeightPt * 20;

    // 이미지 원본 비율을 유지한 채(왜곡 없이) 좌측 박스에 최대한 크게
    // 맞춰 넣는다 — PDF의 BoxFit.contain과 동일한 효과를 헤더 파싱으로
    // 직접 계산한다(외부 디코딩 라이브러리 없이 archive만 사용하는
    // 이 빌더의 설계를 유지하기 위함).
    final dims = _imageDimensions(diagramImage.bytes);
    final boxWidthPx = leftWidth / 1440 * 96;
    final boxHeightPx = blockHeightPt / 72 * 96;
    int drawW;
    int drawH;
    if (dims != null) {
      final scale = (boxWidthPx / dims.$1 < boxHeightPx / dims.$2)
          ? boxWidthPx / dims.$1
          : boxHeightPx / dims.$2;
      drawW = (dims.$1 * scale).round().clamp(20, boxWidthPx.round());
      drawH = (dims.$2 * scale).round().clamp(20, boxHeightPx.round());
    } else {
      drawW = boxWidthPx.round();
      drawH = boxHeightPx.round();
    }

    final buf = StringBuffer();
    buf.write(
      '<w:tbl><w:tblPr><w:tblW w:w="$_usablePageWidthDxa" w:type="dxa"/>'
      '<w:tblLayout w:type="fixed"/><w:tblBorders>'
      '<w:top w:val="none"/><w:left w:val="none"/><w:bottom w:val="none"/><w:right w:val="none"/>'
      '<w:insideH w:val="none"/><w:insideV w:val="none"/></w:tblBorders></w:tblPr>'
      '<w:tblGrid><w:gridCol w:w="$leftWidth"/><w:gridCol w:w="$gapDxa"/><w:gridCol w:w="$rightWidth"/></w:tblGrid>'
      '<w:tr><w:trPr><w:trHeight w:val="$blockHeightDxa"/></w:trPr>',
    );
    // 좌측: 측정포인트 다이어그램 이미지 (절대 폭 고정, 원본 비율 유지)
    buf.write(
      '<w:tc><w:tcPr><w:tcW w:w="$leftWidth" w:type="dxa"/><w:vAlign w:val="center"/></w:tcPr>',
    );
    buf.write('<w:p><w:pPr><w:jc w:val="center"/></w:pPr>');
    buf.write(_drawingXml(diagramImage, drawW, drawH));
    buf.write('</w:p>');
    buf.write(
      '<w:p><w:pPr><w:jc w:val="center"/></w:pPr>${_run("[${tab.tabName}] 측정포인트 참고 사진 (원본 문서)", size: 16, color: "666666")}</w:p>',
    );
    buf.write('</w:tc>');
    // 여백 셀 (좌우 블록 사이 간격)
    buf.write(
      '<w:tc><w:tcPr><w:tcW w:w="$gapDxa" w:type="dxa"/></w:tcPr><w:p/></w:tc>',
    );
    // 우측: 측정번호/측정값 표 (절대 폭 고정), 셀 안에 표를 직접 중첩
    // (w:p로 감싸지 않음 — OOXML 스키마상 표는 문단의 자식이 될 수 없음).
    buf.write(
      '<w:tc><w:tcPr><w:tcW w:w="$rightWidth" w:type="dxa"/><w:vAlign w:val="center"/></w:tcPr>',
    );
    // 주의(재발 수정, Round5 #6a): 우측 표의 각 행에도 좌측 이미지와 동일한
    // 목표 높이(blockHeightDxa)를 rowCount로 나눈 값을 강제로 지정해, 표의
    // 실제 렌더링 높이 총합이 이미지 높이 계산 기준과 최대한 일치하도록
    // 한다(이미지만 크게/작게 보이는 좌우 불일치 방지).
    final rowHeightDxa = (blockHeightDxa / rowCount).round();
    buf.write(
      _measurementPointTable(
        tab,
        widthDxa: rightWidth - 100,
        rowHeightDxa: rowHeightDxa,
      ),
    );
    // 주의(OOXML 스키마): w:tc(셀)의 콘텐츠는 반드시 w:p(문단)로 끝나야
    // 한다 — 중첩된 w:tbl 뒤에 문단이 없으면 Word가 파일을 열지 못하거나
    // "복구" 경고를 낼 수 있으므로, 표 바로 뒤에 빈 문단을 추가한다.
    buf.write('<w:p/>');
    buf.write('</w:tc>');
    buf.write('</w:tr></w:tbl><w:p/>');
    return buf.toString();
  }

  static String _checklistTable(List<ChecklistRowResult> rows) {
    final buf = StringBuffer();
    buf.write(
      '<w:tbl><w:tblPr><w:tblW w:w="5000" w:type="pct"/><w:tblBorders>'
      '<w:top w:val="single" w:sz="4" w:color="CCCCCC"/><w:left w:val="single" w:sz="4" w:color="CCCCCC"/>'
      '<w:bottom w:val="single" w:sz="4" w:color="CCCCCC"/><w:right w:val="single" w:sz="4" w:color="CCCCCC"/>'
      '<w:insideH w:val="single" w:sz="4" w:color="CCCCCC"/><w:insideV w:val="single" w:sz="4" w:color="CCCCCC"/>'
      '</w:tblBorders></w:tblPr>',
    );
    buf.write(
      '<w:tr>${_tcell("Check Item", header: true, widthPct: 2500)}${_tcell("위치", header: true, widthPct: 1500)}${_tcell("결과", header: true, widthPct: 1000)}</w:tr>',
    );
    for (final r in rows) {
      final resultText = r.result == JudgeResult.ok
          ? 'OK'
          : (r.result == JudgeResult.ng ? 'NG' : '-');
      final color = r.result == JudgeResult.ng
          ? 'DC3545'
          : (r.result == JudgeResult.ok ? '28A745' : '000000');
      buf.write(
        '<w:tr>${_tcell(r.name, widthPct: 2500)}${_tcell(r.location, widthPct: 1500)}${_tcell(resultText, widthPct: 1000, color: color)}</w:tr>',
      );
    }
    buf.write('</w:tbl><w:p/>');
    return buf.toString();
  }

  static String _dataTable(
    List<String> cols,
    List<TableRowResult> rows, {
    String checkPointHeader = 'Check Point',
    String specHeader = 'Spec',
    bool hideSpec = false,
    double labelScale = 1.0,
    double specScale = 1.0,
    double dataScale = 1.0,
  }) {
    final buf = StringBuffer();
    // 행 중 하나라도 makerLabel/modelLabel(참고정보)이 설정되어 있으면
    // "Maker"/"Model" 열을 추가로 표시한다(예: 2.10 APC S/N Check).
    final showMakerModel = rows.any(
      (r) => r.makerLabel != null || r.modelLabel != null,
    );
    // 요청(2.17 Reflection Check): 원본 문서의 Spec 텍스트 열을 Word
    // 출력에도 동일하게 추가한다(화면의 _hasExtraSpecCol과 동일 조건).
    final showExtraSpec = rows.any((r) => r.extraSpecText.isNotEmpty);
    // 기존 상수(labelPct=2000, specPct=1200, 데이터 열 전체=나머지)에 항목별
    // 배율(labelScale/specScale/dataScale, 기본 1.0)을 곱한 뒤, 표 전체 폭
    // (w:tblW="5000")과 정확히 일치하도록 균일 배율로 정규화한다. 이렇게
    // 하면 배율이 모두 1.0인 기존 항목은 결과가 완전히 동일하고, 배율을
    // 다르게 지정한 항목(예: 2.14 Pyrometer S/N Check)만 지정한 비율대로
    // Check Point/Spec 열은 좁고 데이터 열은 넓게 렌더링된다.
    final rawMakerModelPct = showMakerModel ? 650.0 : 0.0;
    final rawLabelPct = 2000.0 * labelScale;
    final rawSpecPct = hideSpec ? 0.0 : 1200.0 * specScale;
    final rawExtraSpecPct = showExtraSpec ? 1300.0 : 0.0;
    final baseColTotal = (5000 - 2000 - rawMakerModelPct * 2 - 1200).clamp(
      0,
      5000,
    );
    final rawColTotal = baseColTotal * dataScale;
    final rawTotal =
        rawLabelPct +
        rawMakerModelPct * 2 +
        rawSpecPct +
        rawExtraSpecPct +
        rawColTotal;
    final normFactor = rawTotal > 0 ? 5000 / rawTotal : 1.0;
    final labelPct = (rawLabelPct * normFactor).round();
    final makerModelPct = (rawMakerModelPct * normFactor).round();
    final specPct = (rawSpecPct * normFactor).round();
    final extraSpecPct = (rawExtraSpecPct * normFactor).round();
    final colPct = cols.isEmpty
        ? 1000
        : ((rawColTotal * normFactor) / cols.length).round();
    buf.write(
      '<w:tbl><w:tblPr><w:tblW w:w="5000" w:type="pct"/><w:tblBorders>'
      '<w:top w:val="single" w:sz="4" w:color="CCCCCC"/><w:left w:val="single" w:sz="4" w:color="CCCCCC"/>'
      '<w:bottom w:val="single" w:sz="4" w:color="CCCCCC"/><w:right w:val="single" w:sz="4" w:color="CCCCCC"/>'
      '<w:insideH w:val="single" w:sz="4" w:color="CCCCCC"/><w:insideV w:val="single" w:sz="4" w:color="CCCCCC"/>'
      '</w:tblBorders></w:tblPr>',
    );
    buf.write('<w:tr>');
    buf.write(_tcell(checkPointHeader, header: true, widthPct: labelPct));
    if (showMakerModel) {
      buf.write(_tcell('Maker', header: true, widthPct: makerModelPct));
      buf.write(_tcell('Model', header: true, widthPct: makerModelPct));
    }
    if (!hideSpec) {
      buf.write(_tcell(specHeader, header: true, widthPct: specPct));
    }
    if (showExtraSpec) {
      buf.write(_tcell('Spec', header: true, widthPct: extraSpecPct));
    }
    for (final c in cols) {
      buf.write(_tcell(c, header: true, widthPct: colPct));
    }
    buf.write('</w:tr>');
    for (var ri = 0; ri < rows.length; ri++) {
      final r = rows[ri];
      // 원본에서 PM1/PM2/PM3 등 그룹 라벨이 여러 행에 걸쳐 세로로 병합
      // 표시되는 표(예: 2.14 Pyrometer S/N Check)를 재현하기 위해, 바로 앞
      // 행과 라벨이 같으면 반복 표시하지 않고 빈 칸으로 둔다(실제 rowspan
      // 없이도 동일한 시각 효과를 낸다).
      final showLabel = ri == 0 || rows[ri - 1].label != r.label;
      buf.write('<w:tr>');
      buf.write(_tcell(showLabel ? r.label : '', widthPct: labelPct));
      if (showMakerModel) {
        buf.write(_tcell(r.makerLabel ?? '-', widthPct: makerModelPct));
        buf.write(_tcell(r.modelLabel ?? '-', widthPct: makerModelPct));
      }
      if (!hideSpec) {
        if (r.specText.isNotEmpty) {
          buf.write(_specTcell(r.specText, widthPct: specPct));
        } else {
          final specText = r.specMin != null || r.specMax != null
              ? '${r.specMin ?? ""}~${r.specMax ?? ""}${r.unit}'
              : '-';
          buf.write(_tcell(specText, widthPct: specPct));
        }
      }
      if (showExtraSpec) {
        buf.write(
          _tcell(
            r.extraSpecText.isNotEmpty ? r.extraSpecText : '-',
            widthPct: extraSpecPct,
          ),
        );
      }
      MapEntry<String, String> cellContent(int ci) {
        final cell = ci < r.cells.length ? r.cells[ci] : TableCellResult();
        String text;
        String color = '000000';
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
            color = outOfSpec ? 'DC3545' : '28A745';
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
              ? 'DC3545'
              : (cell.judge == JudgeResult.ok ? '28A745' : '000000');
        }
        return MapEntry(text, color);
      }

      // MFC S/N Check 등: merged(cells.length==1)이지만 Maker/P·N/S·N을
      // 컬럼 헤더(Maker/P/N/S/N) 그대로 3개 별도 셀로 표시한다
      // (병합된 1칸에 "M:.. P:.. S:.." 텍스트로 합쳐 넣지 않음).
      if (r.merged && r.makerPnSn) {
        final cell = r.cells.isNotEmpty ? r.cells[0] : TableCellResult();
        final values = [
          cell.makerValue.isEmpty ? '-' : cell.makerValue,
          cell.pnValue.isEmpty ? '-' : cell.pnValue,
          cell.snValue.isEmpty ? '-' : cell.snValue,
        ];
        for (var vi = 0; vi < cols.length; vi++) {
          buf.write(
            _tcell(vi < values.length ? values[vi] : '-', widthPct: colPct),
          );
        }
      } else if (r.merged) {
        // PM1/PM2/PM3 등 공통 항목은 컬럼 폭이 각 셀에 직접 지정되므로
        // (PDF의 pw.Table과 달리 공유 컬럼폭 제약이 없음) gridSpan 없이
        // 단순히 병합된 폭(colPct * cols.length)의 셀 1개만 출력하면 된다.
        final content = cellContent(0);
        buf.write(
          _tcell(
            content.key,
            widthPct: colPct * cols.length,
            color: content.value,
            gridSpan: cols.length,
          ),
        );
      } else {
        for (var ci = 0; ci < cols.length; ci++) {
          final content = cellContent(ci);
          buf.write(
            _tcell(content.key, widthPct: colPct, color: content.value),
          );
        }
      }
      buf.write('</w:tr>');
    }
    buf.write('</w:tbl><w:p/>');
    return buf.toString();
  }

  static _ImageRef _registerImage(List<_ImageRef> images, String base64Data) {
    return _registerImageBytes(images, base64Decode(base64Data));
  }

  static _ImageRef _registerImageBytes(
    List<_ImageRef> images,
    Uint8List bytes,
  ) {
    final id = images.length + 1;
    final relId = 'rIdImg$id';
    final isPng =
        bytes.length > 8 &&
        bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47;
    // 주의: [Content_Types].xml에는 확장자 "jpeg"만 Default로 등록되어 있음
    // (OOXML은 Content Types를 파일 확장자로 정확히 매칭한다). 여기서
    // "jpg" 확장자를 쓰면 Word가 해당 확장자의 ContentType을 찾지 못해
    // 이미지 파트를 읽지 못하고 "일부 콘텐츠를 읽을 수 없습니다" /
    // "손상된 파일" 오류를 일으킨다. 반드시 "jpeg"로 통일한다.
    final fileName = isPng ? 'image$id.png' : 'image$id.jpeg';
    final ref = _ImageRef(relId: relId, fileName: fileName, bytes: bytes);
    images.add(ref);
    return ref;
  }

  static String _drawingXml(_ImageRef img, int widthPx, int heightPx) {
    final cx = widthPx * _emuPerPixel;
    final cy = heightPx * _emuPerPixel;
    return '<w:r><w:drawing><wp:inline distT="0" distB="0" distL="0" distR="0">'
        '<wp:extent cx="$cx" cy="$cy"/>'
        '<wp:effectExtent l="0" t="0" r="0" b="0"/>'
        '<wp:docPr id="${img.relId.hashCode.abs() % 100000}" name="${img.fileName}"/>'
        '<wp:cNvGraphicFramePr><a:graphicFrameLocks xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main" noChangeAspect="1"/></wp:cNvGraphicFramePr>'
        '<a:graphic xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main">'
        '<a:graphicData uri="http://schemas.openxmlformats.org/drawingml/2006/picture">'
        '<pic:pic xmlns:pic="http://schemas.openxmlformats.org/drawingml/2006/picture">'
        '<pic:nvPicPr><pic:cNvPr id="0" name="${img.fileName}"/><pic:cNvPicPr/></pic:nvPicPr>'
        '<pic:blipFill><a:blip r:embed="${img.relId}"/><a:stretch><a:fillRect/></a:stretch></pic:blipFill>'
        '<pic:spPr><a:xfrm><a:off x="0" y="0"/><a:ext cx="$cx" cy="$cy"/></a:xfrm>'
        '<a:prstGeom prst="rect"><a:avLst/></a:prstGeom></pic:spPr>'
        '</pic:pic></a:graphicData></a:graphic></wp:inline></w:drawing></w:r>';
  }
}

class _ImageRef {
  final String relId;
  final String fileName;
  final Uint8List bytes;
  _ImageRef({required this.relId, required this.fileName, required this.bytes});
}
