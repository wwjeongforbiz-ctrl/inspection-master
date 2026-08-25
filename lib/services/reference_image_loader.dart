import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;

/// PDF/Word 내보내기 시 사용할 "참고 사진"(TableRowResult.referenceImageUrls)
/// 원본 바이트를 미리 로드해두는 헬퍼.
///
/// - 'data:'로 시작하면 base64 인라인 이미지(관리자 화면에서 직접 업로드한 사진)를 디코딩한다.
/// - 'assets/'로 시작하면 Flutter 번들 asset(rootBundle)에서 로드한다.
/// - 'http://' 또는 'https://'로 시작하면 네트워크에서 로드한다.
/// - 그 외 형식이거나 로딩에 실패하면 해당 이미지는 조용히 생략한다
///   (참고 사진 하나 때문에 전체 문서 생성이 실패하면 안 되므로).
class ReferenceImageLoader {
  static final Map<String, Uint8List> _cache = {};

  /// 주어진 URL 목록(중복 허용)에 대해 { url: bytes } 맵을 만들어 반환한다.
  /// 로드에 실패한 URL은 결과 맵에서 제외된다.
  static Future<Map<String, Uint8List>> loadAll(Iterable<String> urls) async {
    final result = <String, Uint8List>{};
    for (final url in urls.toSet()) {
      if (url.isEmpty) continue;
      final bytes = await _load(url);
      if (bytes != null) result[url] = bytes;
    }
    return result;
  }

  static Future<Uint8List?> _load(String url) async {
    final cached = _cache[url];
    if (cached != null) return cached;
    try {
      Uint8List? bytes;
      if (url.startsWith('data:')) {
        final base64Part = url.contains(',') ? url.split(',').last : '';
        bytes = base64Part.isEmpty ? null : base64Decode(base64Part);
      } else if (url.startsWith('assets/')) {
        final data = await rootBundle.load(url);
        bytes = data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
      } else if (url.startsWith('http://') || url.startsWith('https://')) {
        final resp = await http.get(Uri.parse(url));
        if (resp.statusCode == 200) bytes = resp.bodyBytes;
      }
      if (bytes != null) _cache[url] = bytes;
      return bytes;
    } catch (_) {
      // 참고 사진 하나가 없거나 손상되어도 문서 생성 전체를 막지 않는다.
      return null;
    }
  }
}
