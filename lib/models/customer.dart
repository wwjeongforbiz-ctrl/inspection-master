class Customer {
  final String id;
  final String name; // 고객사명
  final String code; // 고객사 코드

  Customer({required this.id, required this.name, required this.code});

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'code': code};

  factory Customer.fromJson(Map<dynamic, dynamic> json) => Customer(
    id: json['id'] as String,
    name: json['name'] as String,
    code: json['code'] as String? ?? '',
  );
}
