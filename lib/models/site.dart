/// 고객사 하위의 사이트(라인) 개념. 예: CXMT의 Fab1, Fab2 / SEC의 P3, P4 라인 등.
/// 검사 양식의 내용에는 영향을 주지 않으며, 설비 호기를 조직화하는 용도로 사용된다.
class Site {
  final String id;
  final String customerId;
  final String name; // 예: Fab1, P3라인
  final String code; // 예: FAB1

  Site({
    required this.id,
    required this.customerId,
    required this.name,
    this.code = '',
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'customerId': customerId,
    'name': name,
    'code': code,
  };

  factory Site.fromJson(Map<dynamic, dynamic> json) => Site(
    id: json['id'] as String,
    customerId: json['customerId'] as String,
    name: json['name'] as String,
    code: json['code'] as String? ?? '',
  );
}
