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

/// 참고 사진(그래프, 측정 결과지 등)을 적당한 크기로 절제 있게 보여주는 위젯.
/// 임원 보고 등 공식 문서에서 사용되므로 화면을 과도하게 차지하지 않도록
/// 기본 높이를 컴팩트하게(340) 제한하고, 폭도 [maxWidth]로 제한해 표(Check
/// Result 입력)와 동일한 폭으로 가운데 정렬되어 보이게 한다(요청: "참고 사진
/// 크기가 너무 커서 임원 보고에 허접해 보임" 개선). 세부 내용은 탭하면
/// 전체화면(핀치 줌)으로 확인할 수 있으므로 기본 표시 크기를 줄여도 정보
/// 손실은 없다. fullWidthImage(RTO Profile 그래프 등 원래부터 크게 봐야
/// 하는 특수 항목)만 [maxWidth]를 null로 넘겨 기존처럼 폭 전체를 사용한다.
Widget referenceImageFull(
  String url, {
  double maxHeight = 340,
  double? maxWidth = 560,
  bool fullScreenOnTap = true,
}) {
  return _ReferenceImageFull(
    url: url,
    maxHeight: maxHeight,
    maxWidth: maxWidth,
    fullScreenOnTap: fullScreenOnTap,
  );
}

/// RTO Profile 그래프처럼 [ChartImageGenerator]가 직접 그려낸 차트 이미지를
/// 표시하는 전용 위젯. 일반 참고 사진([referenceImageFull])과 달리 세로
/// 높이를 고정값(maxHeight)으로 제한하지 않고, 차트가 항상 2:1 비율(가로
/// 1400 x 세로 700)로 생성된다는 점을 이용해 [AspectRatio]로 가로 폭에 맞춰
/// 세로 높이를 자동 계산한다. 그 결과 화면/카드 폭이 얼마든 그래프가 좌우
/// 여백 없이 항상 꽉 차게 표시된다(기존 maxHeight 340 제한 때문에 가로로
/// 긴 그래프가 세로에 맞춰 축소되면서 카드 폭의 절반 정도만 채우던 문제 수정).
Widget referenceImageChart(
  String url, {
  // [개선] ChartImageGenerator가 더 이상 2:1(1400x700) 고정 비율로 그리지
  // 않고 3:2(1200x800) 비율로 그리므로 표시 위젯도 동일 비율로 맞춘다.
  // 세로 공간이 늘어나 PM1/PM2/PM3 계열의 변화가 더 잘 구분되어 보인다.
  double aspectRatio = 1.5,
  bool fullScreenOnTap = true,
}) {
  Widget image = AspectRatio(
    aspectRatio: aspectRatio,
    child: Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.grey.shade300),
      ),
      clipBehavior: Clip.hardEdge,
      child: _buildImage(
        url,
        width: double.infinity,
        height: double.infinity,
        fit: BoxFit.contain,
        errorBoxSize: 200,
      ),
    ),
  );
  if (!fullScreenOnTap) return image;
  return Builder(
    builder: (context) => GestureDetector(
      onTap: () => showFullScreenReferenceImage(context, url),
      child: Stack(
        children: [
          image,
          Positioned(
            right: 10,
            bottom: 10,
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 9,
                vertical: 6,
              ),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.55),
                borderRadius: BorderRadius.circular(6),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.zoom_in, color: Colors.white, size: 16),
                  SizedBox(width: 4),
                  Text(
                    '확대',
                    style: TextStyle(color: Colors.white, fontSize: 12),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class _ReferenceImageFull extends StatelessWidget {
  final String url;
  final double maxHeight;
  final double? maxWidth;
  final bool fullScreenOnTap;

  const _ReferenceImageFull({
    required this.url,
    required this.maxHeight,
    required this.maxWidth,
    required this.fullScreenOnTap,
  });

  @override
  Widget build(BuildContext context) {
    Widget image = Container(
      width: double.infinity,
      constraints: BoxConstraints(
        maxHeight: maxHeight,
        maxWidth: maxWidth ?? double.infinity,
      ),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.grey.shade300),
      ),
      clipBehavior: Clip.hardEdge,
      child: _buildImage(
        url,
        width: double.infinity,
        fit: BoxFit.contain,
        errorBoxSize: 200,
      ),
    );
    Widget result = image;
    if (fullScreenOnTap) {
      result = GestureDetector(
        onTap: () => showFullScreenReferenceImage(context, url),
        child: Stack(
          // maxWidth가 지정된 경우 Stack이 불필요하게 넓어지지 않도록 콘텐츠
          // 크기에 맞춘다(그렇지 않으면 확대 뱃지가 이미지가 아닌 부모 전체
          // 폭의 우측 끝에 붙어버린다).
          fit: maxWidth != null ? StackFit.passthrough : StackFit.loose,
          children: [
            image,
            Positioned(
              right: 10,
              bottom: 10,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 9,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.55),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.zoom_in, color: Colors.white, size: 16),
                    SizedBox(width: 4),
                    Text(
                      '확대',
                      style: TextStyle(color: Colors.white, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    }
    if (maxWidth != null) {
      result = Center(child: result);
    }
    return result;
  }
}
