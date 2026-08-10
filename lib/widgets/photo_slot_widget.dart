import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../theme/app_theme.dart';

/// 사진 한 장을 촬영/첨부하고 base64로 반환하는 슬롯 위젯
class PhotoSlotWidget extends StatelessWidget {
  final String label;
  final String? base64Data;
  final ValueChanged<String?> onChanged;
  final double size;

  const PhotoSlotWidget({
    super.key,
    required this.label,
    required this.base64Data,
    required this.onChanged,
    this.size = 90,
  });

  Future<void> _pick(BuildContext context) async {
    final picker = ImagePicker();
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera),
              title: const Text('카메라로 촬영'),
              onTap: () => Navigator.pop(ctx, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text('갤러리에서 선택'),
              onTap: () => Navigator.pop(ctx, ImageSource.gallery),
            ),
            if (base64Data != null)
              ListTile(
                leading: const Icon(Icons.delete, color: Colors.red),
                title: const Text('사진 삭제', style: TextStyle(color: Colors.red)),
                onTap: () => Navigator.pop(ctx, null),
              ),
          ],
        ),
      ),
    );
    if (source == null) {
      if (base64Data != null) {
        onChanged(null);
      }
      return;
    }
    try {
      final file = await picker.pickImage(
        source: source,
        maxWidth: 1280,
        imageQuality: 70,
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      onChanged(base64Encode(bytes));
    } catch (_) {
      // ignore errors (permission denied etc.)
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => _pick(context),
      child: Column(
        children: [
          Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.cardBorder),
              color: Colors.grey.shade50,
            ),
            clipBehavior: Clip.hardEdge,
            child: base64Data == null
                ? const Icon(Icons.add_a_photo, color: Colors.grey)
                : Image.memory(base64Decode(base64Data!), fit: BoxFit.cover),
          ),
          const SizedBox(height: 4),
          SizedBox(
            width: size + 10,
            child: Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11, color: Colors.black54),
            ),
          ),
        ],
      ),
    );
  }
}

Uint8List decodePhoto(String base64Data) => base64Decode(base64Data);
