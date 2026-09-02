/// 요청 #15: SPEC 텍스트 중 일부만 원본 문서처럼 빨간색으로 강조 표시하기
/// 위한 유틸리티.
///
/// 원본 PDF를 PyMuPDF로 분석한 결과, 62페이지 전체에서 유일하게 페이지
/// 24("2.11 K-Maglev Check (6) - Parameter Setting Check")의 "전류제한시간
/// 증가확인"과 "MOSFET 전압 체크" 두 행에서만 SPEC 텍스트 내 특정 숫자
/// 세그먼트가 빨간색(RGB 255,0,0)으로 강조되어 있었다.
///
/// 이를 표현하기 위해 seed_data.dart의 specText 문자열에 `{{...}}` 마커를
/// 삽입해두고(예: 'SI {{00480}},00328,...'), 각 렌더러(PDF/Word/화면)에서는
/// 이 함수로 텍스트를 (내용, 빨간색여부) 세그먼트 리스트로 분해해 사용한다.
/// 마커가 없는 일반 specText는 항상 세그먼트 1개(전체, 빨간색 아님)로
/// 반환되므로 기존 동작에 영향이 없다.
class SpecTextSegment {
  final String text;
  final bool red;
  const SpecTextSegment(this.text, this.red);
}

List<SpecTextSegment> parseSpecRedSegments(String specText) {
  if (!specText.contains('{{')) {
    return [SpecTextSegment(specText, false)];
  }
  final segments = <SpecTextSegment>[];
  final pattern = RegExp(r'\{\{(.*?)\}\}');
  var lastEnd = 0;
  for (final m in pattern.allMatches(specText)) {
    if (m.start > lastEnd) {
      segments.add(SpecTextSegment(specText.substring(lastEnd, m.start), false));
    }
    segments.add(SpecTextSegment(m.group(1) ?? '', true));
    lastEnd = m.end;
  }
  if (lastEnd < specText.length) {
    segments.add(SpecTextSegment(specText.substring(lastEnd), false));
  }
  return segments;
}

/// 마커를 제거한 순수 텍스트(비-리치텍스트 컨텍스트, 예: hintText 등에서 사용).
String stripSpecRedMarkers(String specText) =>
    specText.replaceAll('{{', '').replaceAll('}}', '');
