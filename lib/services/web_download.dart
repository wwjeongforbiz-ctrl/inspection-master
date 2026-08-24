// 플랫폼 조건부 export: Web에서는 Blob 다운로드 구현을,
// 그 외 플랫폼에서는 사용되지 않는 스텁을 사용한다.
export 'web_download_stub.dart' if (dart.library.js_interop) 'web_download_web.dart';
