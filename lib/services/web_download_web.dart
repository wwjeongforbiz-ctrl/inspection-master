// Web 전용 구현: Blob + <a download> 앵커로 브라우저 다운로드를 직접 트리거한다.
// share_plus/path_provider를 전혀 거치지 않으므로 getTemporaryDirectory
// MissingPluginException이 발생할 수 없다.
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

bool downloadBytesAsFile(Uint8List bytes, String fileName, String mimeType) {
  final blob = web.Blob(
    [bytes.toJS].toJS,
    web.BlobPropertyBag(type: mimeType),
  );
  final url = web.URL.createObjectURL(blob);
  final anchor = web.HTMLAnchorElement()
    ..href = url
    ..style.display = 'none'
    ..download = fileName;
  web.document.body?.append(anchor);
  anchor.click();
  anchor.remove();
  web.URL.revokeObjectURL(url);
  return true;
}
