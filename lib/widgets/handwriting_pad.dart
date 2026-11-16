import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:google_mlkit_digital_ink_recognition/google_mlkit_digital_ink_recognition.dart';

import '../services/digital_ink_service.dart';
import '../theme/app_theme.dart';

/// 펜(스타일러스)/손가락으로 직접 써서 인식시키는 손글씨 입력 패드.
///
/// Android/iOS 네이티브 앱(APK)에서만 동작한다 (Web 미리보기 미지원 —
/// [DigitalInkService.isSupported] 참고). Surface 등 Windows 태블릿에서
/// 웹으로 접속하는 경우에도 현재는 지원되지 않는다.
///
/// [요청 반영] 기존에는 측정값(숫자) 전용이었으나, MFC P/N·S/N처럼 영문+숫자가
/// 섞인 긴 텍스트도 펜으로 써서 자동 인식할 수 있도록 [isTextMode]를 추가했다.
/// 숫자 모드에서는 기존처럼 [onRecognized](double)가 호출되고, 텍스트 모드에서는
/// [onTextRecognized](String)가 호출된다. 텍스트 모드는 입력 길이가 길 수 있어
/// 쓰기 칸을 더 넓게 표시한다.
class HandwritingPad extends StatefulWidget {
  /// 숫자 인식에 성공했을 때 호출된다 (숫자 모드에서만 사용).
  final ValueChanged<double>? onRecognized;

  /// 텍스트 인식에 성공했을 때 호출된다 (텍스트 모드에서만 사용).
  final ValueChanged<String>? onTextRecognized;

  /// true면 P/N·S/N 등 영문+숫자 혼합 텍스트 인식 모드로 동작한다.
  /// false(기본값)면 기존처럼 숫자만 인식하는 모드로 동작한다.
  final bool isTextMode;

  const HandwritingPad({
    super.key,
    this.onRecognized,
    this.onTextRecognized,
    this.isTextMode = false,
  }) : assert(
         (isTextMode && onTextRecognized != null) ||
             (!isTextMode && onRecognized != null),
         'isTextMode에 맞는 콜백(onRecognized/onTextRecognized)을 전달해야 합니다.',
       );

  @override
  State<HandwritingPad> createState() => _HandwritingPadState();
}

class _HandwritingPadState extends State<HandwritingPad> {
  final List<List<Offset>> _strokes = [];
  List<Offset>? _current;
  bool _recognizing = false;
  bool _modelChecking = true;
  bool _modelOk = false;
  String? _resultText;
  Size _canvasSize = const Size(280, 160);

  @override
  void initState() {
    super.initState();
    _prepareModel();
  }

  Future<void> _prepareModel() async {
    final ok = await DigitalInkService.ensureModelDownloaded();
    if (mounted) {
      setState(() {
        _modelOk = ok;
        _modelChecking = false;
      });
    }
  }

  void _clear() {
    setState(() {
      _strokes.clear();
      _current = null;
      _resultText = null;
    });
  }

  Future<void> _recognize() async {
    if (_strokes.isEmpty) return;
    setState(() {
      _recognizing = true;
      _resultText = null;
    });
    final now = DateTime.now().millisecondsSinceEpoch;
    final groups = <List<StrokePoint>>[];
    for (final stroke in _strokes) {
      groups.add(
        stroke
            .map(
              (p) => StrokePoint(
                x: p.dx,
                y: p.dy,
                t: now,
              ),
            )
            .toList(),
      );
    }
    final candidates = await DigitalInkService.recognizeStrokes(
      groups,
      width: _canvasSize.width,
      height: _canvasSize.height,
    );
    if (!mounted) return;

    if (widget.isTextMode) {
      final text = DigitalInkService.firstTextFrom(candidates);
      setState(() {
        _recognizing = false;
        _resultText = text == null ? '인식 실패 - 다시 써주세요' : '인식됨: $text';
      });
      if (text != null) {
        widget.onTextRecognized!(text);
      }
      return;
    }

    final value = DigitalInkService.firstNumberFrom(candidates);
    setState(() {
      _recognizing = false;
      _resultText = candidates.isEmpty
          ? '인식 실패 - 다시 써주세요'
          : (value != null
                ? '인식됨: $value'
                : '숫자를 찾지 못했습니다 (${candidates.first.text})');
    });
    if (value != null) {
      widget.onRecognized!(value);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!DigitalInkService.isSupported) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.orange.shade50,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.orange.shade200),
        ),
        child: const Text(
          '손글씨 인식은 Android/iOS 앱(APK)에서만 사용할 수 있습니다.\n'
          '현재 웹 미리보기에서는 지원되지 않습니다. 숫자 키보드로 입력해주세요.',
          style: TextStyle(fontSize: 12.5, color: Colors.deepOrange),
        ),
      );
    }

    if (_modelChecking) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 24),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2.5),
              ),
              SizedBox(height: 10),
              Text('인식 모델 준비 중...', style: TextStyle(fontSize: 12)),
            ],
          ),
        ),
      );
    }

    if (!_modelOk) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.red.shade50,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '인식 모델을 준비하지 못했습니다. 인터넷 연결을 확인해주세요.',
              style: TextStyle(fontSize: 12.5, color: Colors.red),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () {
                setState(() => _modelChecking = true);
                _prepareModel();
              },
              child: const Text('다시 시도'),
            ),
          ],
        ),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          widget.isTextMode
              ? '펜(또는 손가락)으로 영문/숫자를 써주세요 (예: MKS-GE50A, SN12345)'
              : '펜(또는 손가락)으로 숫자를 써주세요',
          style: const TextStyle(fontSize: 12, color: Colors.grey),
        ),
        const SizedBox(height: 6),
        LayoutBuilder(
          builder: (context, constraints) {
            _canvasSize = Size(constraints.maxWidth, 160);
            return GestureDetector(
              onPanStart: (d) {
                setState(() {
                  _current = [d.localPosition];
                  _strokes.add(_current!);
                });
              },
              onPanUpdate: (d) {
                setState(() {
                  _current?.add(d.localPosition);
                });
              },
              onPanEnd: (_) {
                _current = null;
              },
              child: Container(
                width: double.infinity,
                height: 160,
                decoration: BoxDecoration(
                  color: Colors.white,
                  border: Border.all(color: Colors.grey.shade400),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: CustomPaint(
                    painter: _InkPainter(_strokes),
                    size: Size.infinite,
                  ),
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            TextButton.icon(
              onPressed: _strokes.isEmpty ? null : _clear,
              icon: const Icon(Icons.refresh, size: 18),
              label: const Text('지우기'),
            ),
            const Spacer(),
            ElevatedButton.icon(
              onPressed: (_strokes.isEmpty || _recognizing) ? null : _recognize,
              icon: _recognizing
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.check, size: 18),
              label: const Text('인식하기'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
              ),
            ),
          ],
        ),
        if (_resultText != null) ...[
          const SizedBox(height: 6),
          Text(
            _resultText!,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: _resultText!.startsWith('인식됨')
                  ? Colors.green.shade700
                  : Colors.red,
            ),
          ),
        ],
      ],
    );
  }
}

class _InkPainter extends CustomPainter {
  final List<List<Offset>> strokes;
  _InkPainter(this.strokes);

  @override
  void paint(Canvas canvas, ui.Size size) {
    final paint = Paint()
      ..color = Colors.black87
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    for (final stroke in strokes) {
      for (var i = 0; i < stroke.length - 1; i++) {
        canvas.drawLine(stroke[i], stroke[i + 1], paint);
      }
      if (stroke.length == 1) {
        canvas.drawCircle(stroke.first, 2, paint..style = PaintingStyle.fill);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _InkPainter oldDelegate) => true;
}
