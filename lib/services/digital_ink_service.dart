import 'package:flutter/foundation.dart';
import 'package:google_mlkit_digital_ink_recognition/google_mlkit_digital_ink_recognition.dart';

/// 태블릿/펜(스타일러스)으로 직접 쓴 손글씨를 인식하여 숫자로 변환하는 서비스.
///
/// Google ML Kit Digital Ink Recognition 특성상 Android/iOS 네이티브
/// 플랫폼에서만 동작하며, Web(브라우저 미리보기)에서는 지원되지 않는다.
/// Web에서는 [isSupported]가 false를 반환하므로 호출부에서 안내 메시지를
/// 표시하고 손글씨 입력 버튼 자체를 숨기거나 비활성화해야 한다.
class DigitalInkService {
  DigitalInkService._();

  /// 현재 플랫폼에서 손글씨 인식이 가능한지 여부 (Web은 미지원)
  static bool get isSupported => !kIsWeb;

  // 숫자(0~9, 소수점, 마이너스) 인식에 적합한 언어 모델. 라틴 숫자 기반이라
  // 'en'(영어) 모델로 충분하며, 별도 한글 모델을 받을 필요는 없다.
  static const String _languageCode = 'en';

  static DigitalInkRecognizer? _recognizer;
  static DigitalInkRecognizerModelManager? _modelManager;
  static bool _modelReady = false;

  static DigitalInkRecognizer get _rec =>
      _recognizer ??= DigitalInkRecognizer(languageCode: _languageCode);

  static DigitalInkRecognizerModelManager get _mgr =>
      _modelManager ??= DigitalInkRecognizerModelManager();

  /// 숫자 인식용 언어 모델이 기기에 다운로드되어 있는지 확인하고,
  /// 없으면 다운로드한다. 최초 1회만 네트워크가 필요하며 이후엔 오프라인 동작.
  static Future<bool> ensureModelDownloaded() async {
    if (!isSupported) return false;
    try {
      _modelReady = await _mgr.isModelDownloaded(_languageCode);
      if (!_modelReady) {
        _modelReady = await _mgr.downloadModel(_languageCode);
      }
      return _modelReady;
    } catch (e) {
      if (kDebugMode) debugPrint('Digital ink model download failed: $e');
      return false;
    }
  }

  /// 화면에 그려진 획(스트로크) 목록을 인식하여 텍스트 후보를 반환한다.
  /// strokePointGroups는 각 획을 이루는 좌표(시간 포함) 리스트의 리스트이다.
  static Future<List<RecognitionCandidate>> recognizeStrokes(
    List<List<StrokePoint>> strokePointGroups, {
    double? width,
    double? height,
  }) async {
    if (!isSupported) return [];
    if (strokePointGroups.isEmpty) return [];
    try {
      final ready = _modelReady || await ensureModelDownloaded();
      if (!ready) return [];

      final ink = Ink();
      ink.strokes = strokePointGroups.map((points) {
        final s = Stroke();
        s.points = points;
        return s;
      }).toList();

      final context = (width != null && height != null)
          ? DigitalInkRecognitionContext(
              writingArea: WritingArea(width: width, height: height),
            )
          : null;

      return await _rec.recognize(ink, context: context);
    } catch (e) {
      if (kDebugMode) debugPrint('Digital ink recognition failed: $e');
      return [];
    }
  }

  /// 인식 결과 후보 텍스트들 중에서 숫자로 파싱 가능한 첫 값을 반환한다.
  static double? firstNumberFrom(List<RecognitionCandidate> candidates) {
    final numPattern = RegExp(r'[-+]?\d+(?:\.\d+)?');
    for (final c in candidates) {
      final cleaned = c.text.trim().replaceAll(',', '.');
      final m = numPattern.firstMatch(cleaned);
      if (m != null) {
        final v = double.tryParse(m.group(0)!);
        if (v != null) return v;
      }
    }
    return null;
  }

  static Future<void> dispose() async {
    try {
      await _recognizer?.close();
    } catch (_) {}
    _recognizer = null;
  }
}
