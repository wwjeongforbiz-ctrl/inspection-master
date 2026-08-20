import 'package:flutter/material.dart';

/// 고정 참고 사진 썸네일 위젯.
///
/// [url]이 'assets/'로 시작하면 로컬 번들 asset(Image.asset)으로,
/// 그 외에는 네트워크 이미지(Image.network)로 렌더링한다.
/// Lift Pin Type, Pyrometer Setting Check 등 "항상 표시되는" 참고 사진에
/// 공통으로 사용된다 (item_detail_screen.dart / admin/item_edit_screen.dart).
Widget referenceImageThumb(
  String url, {
  double size = 92,
  VoidCallback? onRemove,
}) {
  final isAsset = url.startsWith('assets/');
  final image = isAsset
      ? Image.asset(
          url,
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => _brokenImageBox(size),
        )
      : Image.network(
          url,
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => _brokenImageBox(size),
        );

  final thumb = ClipRRect(borderRadius: BorderRadius.circular(8), child: image);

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

Widget _brokenImageBox(double size) => Container(
  width: size,
  height: size,
  color: Colors.grey.shade200,
  child: const Icon(Icons.image_not_supported_outlined),
);
