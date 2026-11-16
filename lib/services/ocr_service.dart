import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

/// 측정 결과 스크린샷 사진에서 숫자를 인식하여 자동 입력에 활용하는 OCR 서비스.
///
/// Google ML Kit 특성상 Android/iOS 네이티브 플랫폼에서만 동작하며, Web에서는
/// 지원되지 않는다. Web(미리보기)에서는 [isSupported]가 false를 반환하므로
/// 호출부에서 안내 메시지를 표시하고 수동 입력으로 유도해야 한다.
class OcrService {
  OcrService._();

  /// 현재 플랫폼에서 OCR 인식이 가능한지 여부 (Web은 미지원)
  static bool get isSupported => !kIsWeb;

  static final RegExp _numberPattern = RegExp(
    r'[-+]?\d+(?:\.\d+)?(?:[eE][-+]?\d+)?',
  );

  /// 이미지 바이트에서 텍스트를 인식하고, 발견된 숫자를 순서대로 추출한다.
  /// OCR을 사용할 수 없거나 인식에 실패하면 빈 리스트를 반환한다.
  ///
  /// [요청 반영] "모바일로 사진 찍으면 위쪽(1~4번)에 이상한 값이 먼저 들어가고
  /// 5번째부터 제대로 들어간다" 버그 수정 (Heater Block/Clamp Ring 등 measurement
  /// 탭 공용). 원인: Google ML Kit은 인식된 블록(block)을 화면상 위→아래 순서로
  /// 보장하지 않고, 내부 클러스터링 순서 그대로 반환한다. 계측기 사진에는 LCD
  /// 측정값 외에도 캘리퍼 몸체에 새겨진 눈금 숫자(예: 10, 20, 30mm 스케일) 등이
  /// 함께 찍히는데, 이런 "장식성" 숫자가 LCD 숫자보다 먼저 인식되면 그대로
  /// 1번 포인트부터 잘못 채워진다. 해결: (1) 모든 줄(line)을 모아 세로(top) →
  /// 가로(left) 좌표 기준으로 정렬해 실제 사진 속 읽는 순서를 복원하고,
  /// (2) LCD 측정값 숫자는 보통 눈금 숫자보다 글자 높이가 뚜렷하게 크므로,
  /// 평균 줄 높이 대비 비정상적으로 작은 줄(눈금/스케일/모델명 등)은 제외한다.
  static Future<List<double>> extractNumbers(Uint8List bytes) async {
    if (kIsWeb) return [];
    File? tmpFile;
    final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
    try {
      final dir = await getTemporaryDirectory();
      tmpFile = File(
        '${dir.path}/ocr_${DateTime.now().microsecondsSinceEpoch}.jpg',
      );
      await tmpFile.writeAsBytes(bytes);
      final input = InputImage.fromFilePath(tmpFile.path);
      final result = await recognizer.processImage(input);

      // 1) 모든 줄을 모은다 (블록 경계는 무시하고 줄 단위로 재정렬할 것이므로).
      final lines = <TextLine>[];
      for (final block in result.blocks) {
        lines.addAll(block.lines);
      }
      if (lines.isEmpty) return [];

      // 2) 줄 높이의 중앙값을 구해, 지나치게 작은 글씨(캘리퍼 몸체 눈금,
      // 모델명 각인 등)로 인식된 줄은 "측정값 숫자"가 아닌 것으로 보고 제외한다.
      final heights = lines.map((l) => l.boundingBox.height).toList()..sort();
      final medianHeight = heights[heights.length ~/ 2];
      const heightRatioThreshold = 0.6; // 중앙값의 60% 미만이면 장식성 글씨로 간주
      final filteredLines = lines.where((l) {
        if (medianHeight <= 0) return true;
        return l.boundingBox.height >= medianHeight * heightRatioThreshold;
      }).toList();
      final usableLines = filteredLines.isEmpty ? lines : filteredLines;

      // 3) 사진 속 실제 읽는 순서(위→아래, 같은 줄이면 왼쪽→오른쪽)로 정렬한다.
      usableLines.sort((a, b) {
        final cmpTop = a.boundingBox.top.compareTo(b.boundingBox.top);
        if (cmpTop != 0) return cmpTop;
        return a.boundingBox.left.compareTo(b.boundingBox.left);
      });

      final numbers = <double>[];
      for (final line in usableLines) {
        for (final m in _numberPattern.allMatches(line.text)) {
          final v = double.tryParse(m.group(0)!);
          if (v != null) numbers.add(v);
        }
      }
      return numbers;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('OCR extraction failed: $e');
      }
      return [];
    } finally {
      try {
        await recognizer.close();
      } catch (_) {}
      if (tmpFile != null) {
        try {
          if (await tmpFile.exists()) await tmpFile.delete();
        } catch (_) {}
      }
    }
  }
}
