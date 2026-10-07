// Web 전용 구현: 브라우저 전역 paste(Ctrl+V) 이벤트를 감지하여, 현재 마우스가
// 올라가 있는(hover 중인) PhotoSlotWidget에 클립보드의 이미지를 전달한다.
// 회사 보안 정책으로 파일 선택 다이얼로그(image_picker)가 막힌 데스크탑/태블릿
// 브라우저에서도 캡처 도구(Win+Shift+S 등)로 복사한 이미지를 Ctrl+V로
// 바로 붙여넣을 수 있도록 하기 위함.
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

typedef PasteImageCallback = void Function(Uint8List bytes);

// 여러 PhotoSlotWidget이 한 화면에 동시에 존재할 수 있으므로, 마우스가
// 올라간(hover) 슬롯들을 스택으로 관리하고 paste 시 가장 최근에 올라간
// (가장 안쪽/위에 있는) 슬롯에만 이미지를 전달한다.
final List<PasteImageCallback> _activeTargets = [];
bool _listenerAttached = false;

void registerActivePasteTarget(PasteImageCallback? callback) {
  _ensureListener();
  if (callback == null) return;
  _activeTargets.remove(callback);
  _activeTargets.add(callback);
}

void unregisterActivePasteTarget(PasteImageCallback callback) {
  _activeTargets.remove(callback);
}

void _ensureListener() {
  if (_listenerAttached) return;
  _listenerAttached = true;
  web.document.addEventListener(
    'paste',
    ((web.Event event) => _handlePaste(event as web.ClipboardEvent)).toJS,
  );
}

void _handlePaste(web.ClipboardEvent event) {
  if (_activeTargets.isEmpty) return;
  final items = event.clipboardData?.items;
  if (items == null) return;
  for (var i = 0; i < items.length; i++) {
    final item = items[i];
    if (item.kind == 'file' && item.type.startsWith('image/')) {
      final file = item.getAsFile();
      if (file == null) continue;
      // 클립보드 붙여넣기를 소비했으므로 브라우저 기본 동작(텍스트 필드에
      // 파일명 등이 삽입되는 것)을 막는다.
      event.preventDefault();
      final callback = _activeTargets.last;
      file.arrayBuffer().toDart.then((buffer) {
        callback(buffer.toDart.asUint8List());
      });
      break;
    }
  }
}
