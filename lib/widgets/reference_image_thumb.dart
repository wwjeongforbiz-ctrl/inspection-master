import 'dart:convert';

import 'package:flutter/material.dart';

/// [url] 하나를 실제 Image 위젯으로 변환한다. 'data:'로 시작하면 base64 인라인
/// 이미지(Image.memory)로, 'assets/'로 시작하면 로컬 번들 asset(Image.asset)으로,
/// 그 외에는 네트워크 이미지(Image.network)로 렌더링한다.
Widget _buildImage(
  String url, {
  double? width,
  double? height,
  BoxFit fit = BoxFit.cover,
  required double errorBoxSize,
}) {
  if (url.startsWith('data:')) {
    final base64Part = url.contains(',') ? url.split(',').last : '';
    try {
      final bytes = base64Decode(base64Part);
      return Image.memory(
        bytes,
        width: width,
        height: height,
        fit: fit,
        errorBuilder: (_, __, ___) => _brokenImageBox(errorBoxSize),
      );
    } catch (_) {
      return _brokenImageBox(errorBoxSize);
    }
  } else if (url.startsWith('assets/')) {
    return Image.asset(
      url,
      width: width,
      height: height,
      fit: fit,
      errorBuilder: (_, __, ___) => _brokenImageBox(errorBoxSize),
    );
  } else {
    return Image.network(
      url,
      width: width,
      height: height,
      fit: fit,
      errorBuilder: (_, __, ___) => _brokenImageBox(errorBoxSize),
    );
  }
}

/// 참고 사진을 화면 전체를 채워서(꽉 차게) 확대해서 보여주는 전체화면 뷰어.
/// 확대/축소(핀치 줌)도 지원한다.
void showFullScreenReferenceImage(BuildContext context, String url) {
  Navigator.of(context).push(
    PageRouteBuilder(
      opaque: false,
      barrierColor: Colors.black,
      pageBuilder: (context, animation, secondaryAnimation) {
        return Scaffold(
          backgroundColor: Colors.black,
          body: Stack(
            children: [
              Positioned.fill(
                child: InteractiveViewer(
                  minScale: 1,
                  maxScale: 6,
                  child: Center(
                    child: _buildImage(
                      url,
                      fit: BoxFit.contain,
                      errorBoxSize: 200,
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 8,
                right: 8,
                child: SafeArea(
                  child: IconButton(
                    icon: const Icon(
                      Icons.close,
                      color: Colors.white,
                      size: 30,
                    ),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    ),
  );
}

/// 고정 참고 사진 썸네일 위젯.
///
/// [url]이 'data:'로 시작하면 base64 인라인 이미지(Image.memory)로,
/// 'assets/'로 시작하면 로컬 번들 asset(Image.asset)으로,
/// 그 외에는 네트워크 이미지(Image.network)로 렌더링한다.
/// Lift Pin Type, Pyrometer Setting Check, Heater Block/Clamp Ring 측정
/// 결과지, RTO Matching Chart 등 "항상 표시되는" 참고 사진에 공통으로
/// 사용된다 (item_detail_screen.dart / admin/item_edit_screen.dart).
///
/// [fullScreenOnTap]이 true(기본값)면 썸네일을 누르면 사진이 화면에 꽉 차게
/// 확대되어 표시된다(핀치 줌 가능) — 그래프/측정결과지처럼 세부 내용을
/// 판독해야 하는 참고 사진은 작은 썸네일만으로는 확인이 어렵기 때문.
Widget referenceImageThumb(
  String url, {
  double size = 92,
  VoidCallback? onRemove,
  bool fullScreenOnTap = true,
}) {
  return _ReferenceImageThumb(
    url: url,
    size: size,
    onRemove: onRemove,
    fullScreenOnTap: fullScreenOnTap,
  );
}

class _ReferenceImageThumb extends StatelessWidget {
  final String url;
  final double size;
  final VoidCallback? onRemove;
  final bool fullScreenOnTap;

  const _ReferenceImageThumb({
    required this.url,
    required this.size,
    required this.onRemove,
    required this.fullScreenOnTap,
  });

  @override
  Widget build(BuildContext context) {
    final image = _buildImage(
      url,
      width: size,
      height: size,
      fit: BoxFit.cover,
      errorBoxSize: size,
    );

    Widget thumb = ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: image,
    );

    if (fullScreenOnTap) {
      thumb = GestureDetector(
        onTap: () => showFullScreenReferenceImage(context, url),
        child: Stack(
          children: [
            thumb,
            Positioned(
              right: 4,
              bottom: 4,
              child: Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.55),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: const Icon(
                  Icons.zoom_in,
                  color: Colors.white,
                  size: 14,
                ),
              ),
            ),
          ],
        ),
      );
    }

    if (onRemove == null) return thumb;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        thumb,
        Positioned(
          top: -8,
          right: -8,
          child: IconButton(
            icon: const Icon(Icons.cancel, color: Colors.red, size: 20),
            onPressed: onRemove,
          ),
        ),
      ],
    );
  }
}

Widget _brokenImageBox(double size) => Container(
  width: size,
  height: size,
  color: Colors.grey.shade200,
  child: const Icon(Icons.image_not_supported_outlined),
);
