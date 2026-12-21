import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:desktop_drop/desktop_drop.dart';

import '../services/web_paste.dart' as web_paste;
import '../theme/app_theme.dart';

/// 사진 한 장을 촬영/첨부하고 base64로 반환하는 슬롯 위젯
///
/// 모바일(Android)에서는 기존과 동일하게 카메라 촬영/갤러리 선택만 지원한다.
/// 웹(kIsWeb)에서는 회사 보안 정책상 image_picker의 파일 선택 다이얼로그가
/// 막혀 있는 데스크탑/태블릿 브라우저 환경이 있을 수 있어, 추가로
/// (1) 파일을 끌어다 놓는 드래그&드롭과 (2) 마우스를 올린 상태에서
/// Ctrl+V로 붙여넣는 클립보드 붙여넣기를 지원한다.
class PhotoSlotWidget extends StatefulWidget {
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

  @override
  State<PhotoSlotWidget> createState() => _PhotoSlotWidgetState();
}

// [버그 수정] showModalBottomSheet<ImageSource>는 "사진 삭제"를 눌러도,
// 바깥을 탭하거나 뒤로가기로 그냥 닫아도 똑같이 null을 반환한다. 이 둘을
// 구분하지 못해 사진이 있는 칸을 클릭한 뒤 아무것도 선택하지 않고 창을
// 닫기만 해도 사진이 삭제되는 문제가 있었다("사진 위에서 클릭하면 사진이
// 사라짐"). "삭제"만의 전용 값을 둬서 명시적으로 삭제를 선택했을 때만
// 지우고, 그냥 닫혔을 때는 기존 사진을 그대로 유지하도록 구분한다.
enum _PickAction { camera, gallery, delete }

class _PhotoSlotWidgetState extends State<PhotoSlotWidget> {
  bool _dragHovering = false;

  // 현재 마우스가 이 슬롯 위에 올라가 있을 때만 전역 paste 리스너에 자기
  // 자신의 콜백을 등록한다(여러 슬롯이 동시에 화면에 있어도 마우스가 있는
  // 슬롯에만 붙여넣기가 적용되도록).
  void _onMouseEnter() {
    if (!kIsWeb) return;
    web_paste.registerActivePasteTarget(_onPasteBytes);
  }

  void _onMouseExit() {
    if (!kIsWeb) return;
    web_paste.unregisterActivePasteTarget(_onPasteBytes);
  }

  void _onPasteBytes(Uint8List bytes) {
    if (!mounted) return;
    widget.onChanged(base64Encode(bytes));
  }

  @override
  void dispose() {
    if (kIsWeb) {
      web_paste.unregisterActivePasteTarget(_onPasteBytes);
    }
    super.dispose();
  }

  Future<void> _pick(BuildContext context) async {
    final picker = ImagePicker();
    final action = await showModalBottomSheet<_PickAction>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Wrap(
          children: [
            if (kIsWeb)
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: Text(
                  '보안 정책으로 아래 선택창이 차단된다면, 화면 캡처(Win+Shift+S 등) 후 '
                  '이 사진 칸에 마우스를 올리고 Ctrl+V를 눌러도 바로 첨부됩니다.',
                  style: TextStyle(fontSize: 12, color: Colors.black54),
                ),
              ),
            ListTile(
              leading: const Icon(Icons.photo_camera),
              title: const Text('카메라로 촬영'),
              onTap: () => Navigator.pop(ctx, _PickAction.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text('갤러리에서 선택'),
              onTap: () => Navigator.pop(ctx, _PickAction.gallery),
            ),
            if (widget.base64Data != null)
              ListTile(
                leading: const Icon(Icons.delete, color: Colors.red),
                title: const Text('사진 삭제', style: TextStyle(color: Colors.red)),
                onTap: () => Navigator.pop(ctx, _PickAction.delete),
              ),
          ],
        ),
      ),
    );
    // 바깥을 탭하거나 뒤로가기로 그냥 닫은 경우(action == null)는 아무
    // 것도 하지 않고 기존 사진을 그대로 둔다. "사진 삭제"를 명시적으로
    // 선택했을 때만 삭제한다.
    if (action == null) return;
    if (action == _PickAction.delete) {
      widget.onChanged(null);
      return;
    }
    final source = action == _PickAction.camera
        ? ImageSource.camera
        : ImageSource.gallery;
    try {
      final file = await picker.pickImage(
        source: source,
        maxWidth: 1280,
        imageQuality: 70,
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      widget.onChanged(base64Encode(bytes));
    } catch (_) {
      // ignore errors (permission denied etc.)
    }
  }

  Future<void> _handleDropFiles(List<DropItem> files) async {
    if (files.isEmpty) return;
    // 이미지 파일만 허용(이름 확장자 기준, 웹에서는 mimeType이 비어있는
    // 경우가 있어 확장자로도 함께 판별).
    final file = files.firstWhere(
      (f) =>
          (f.mimeType?.startsWith('image/') ?? false) ||
          RegExp(
            r'\.(png|jpe?g|gif|bmp|webp)$',
            caseSensitive: false,
          ).hasMatch(f.name),
      orElse: () => files.first,
    );
    try {
      final bytes = await file.readAsBytes();
      widget.onChanged(base64Encode(bytes));
    } catch (_) {
      // ignore errors
    }
  }

  @override
  Widget build(BuildContext context) {
    Widget tile = Container(
      width: widget.size,
      height: widget.size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: _dragHovering ? AppColors.primary : AppColors.cardBorder,
          width: _dragHovering ? 2 : 1,
        ),
        color: _dragHovering ? AppColors.selectedBg : Colors.grey.shade50,
      ),
      clipBehavior: Clip.hardEdge,
      child: widget.base64Data == null
          ? (kIsWeb
                ? Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          _dragHovering
                              ? Icons.file_download
                              : Icons.content_paste,
                          size: 20,
                          color: _dragHovering
                              ? AppColors.primary
                              : Colors.grey,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          // 요청(보안 정책으로 파일 선택창이 막힌 PC): 화면
                          // 캡처(Win+Shift+S 등)로 사진을 복사한 뒤 이
                          // 슬롯에 마우스를 올리고 Ctrl+V 하면, 파일 선택
                          // 다이얼로그 없이 바로 첨부된다는 것을 안내한다.
                          'Ctrl+V\n붙여넣기',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 9.5,
                            color: Colors.grey.shade600,
                            height: 1.2,
                          ),
                        ),
                      ],
                    ),
                  )
                : const Icon(Icons.add_a_photo, color: Colors.grey))
          : Image.memory(
              base64Decode(widget.base64Data!),
              fit: BoxFit.cover,
            ),
    );

    if (kIsWeb) {
      // 웹에서만 드래그&드롭 영역으로 감싸서, 파일 탐색기에서 이미지를 끌어다
      // 놓으면 바로 첨부되도록 한다.
      tile = DropTarget(
        onDragEntered: (_) => setState(() => _dragHovering = true),
        onDragExited: (_) => setState(() => _dragHovering = false),
        onDragDone: (detail) {
          setState(() => _dragHovering = false);
          _handleDropFiles(detail.files);
        },
        child: tile,
      );
    }

    final gesture = GestureDetector(onTap: () => _pick(context), child: tile);

    return MouseRegion(
      onEnter: kIsWeb ? (_) => _onMouseEnter() : null,
      onExit: kIsWeb ? (_) => _onMouseExit() : null,
      child: Column(
        children: [
          gesture,
          const SizedBox(height: 4),
          SizedBox(
            width: widget.size + 10,
            child: Text(
              widget.label,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11, color: Colors.black54),
            ),
          ),
          if (kIsWeb && _dragHovering)
            const Padding(
              padding: EdgeInsets.only(top: 2),
              child: Text(
                '여기에 놓기',
                style: TextStyle(fontSize: 10, color: AppColors.primary),
              ),
            ),
        ],
      ),
    );
  }
}

Uint8List decodePhoto(String base64Data) => base64Decode(base64Data);
