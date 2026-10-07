// 비-Web(모바일/데스크톱) 플랫폼용 스텁. 실제로는 kIsWeb이 false일 때만
// 호출되므로 이 구현이 실행될 일은 없지만, 조건부 임포트를 위해 동일한
// 시그니처를 제공해야 한다.
import 'dart:typed_data';

typedef PasteImageCallback = void Function(Uint8List bytes);

void registerActivePasteTarget(PasteImageCallback? callback) {}

void unregisterActivePasteTarget(PasteImageCallback callback) {}
