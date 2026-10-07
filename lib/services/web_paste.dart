// 플랫폼 조건부 export: Web에서는 클립보드 paste 이벤트 리스너 구현을,
// 그 외 플랫폼에서는 사용되지 않는 스텁을 사용한다.
export 'web_paste_stub.dart' if (dart.library.js_interop) 'web_paste_web.dart';
