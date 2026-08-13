import 'dart:io';
import 'dart:typed_data';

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
      final numbers = <double>[];
      for (final block in result.blocks) {
        for (final line in block.lines) {
          for (final m in _numberPattern.allMatches(line.text)) {
            final v = double.tryParse(m.group(0)!);
            if (v != null) numbers.add(v);
          }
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
