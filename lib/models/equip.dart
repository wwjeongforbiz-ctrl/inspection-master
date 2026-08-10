class EquipGroup {
  final String id;
  final String name; // e.g. Load Lock Robot
  final String code; // e.g. LR

  EquipGroup({required this.id, required this.name, required this.code});

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'code': code};

  factory EquipGroup.fromJson(Map<dynamic, dynamic> json) => EquipGroup(
    id: json['id'] as String,
    name: json['name'] as String,
    code: json['code'] as String? ?? '',
  );
}

class EquipUnit {
  final String id;
  final String customerId;
  final String siteId; // 고객사 하위 사이트(라인) id
  final String groupId;
  final String serialNo; // e.g. SKRT211013 (설비호기)
  final String location; // e.g. 1호기, 2호기
  final String customerModel; // 고객 자산번호 등

  EquipUnit({
    required this.id,
    required this.customerId,
    required this.siteId,
    required this.groupId,
    required this.serialNo,
    this.location = '',
    this.customerModel = '',
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'customerId': customerId,
    'siteId': siteId,
    'groupId': groupId,
    'serialNo': serialNo,
    'location': location,
    'customerModel': customerModel,
  };

  factory EquipUnit.fromJson(Map<dynamic, dynamic> json) => EquipUnit(
    id: json['id'] as String,
    customerId: json['customerId'] as String,
    siteId: json['siteId'] as String? ?? '',
    groupId: json['groupId'] as String,
    serialNo: json['serialNo'] as String,
    location: json['location'] as String? ?? '',
    customerModel: json['customerModel'] as String? ?? '',
  );
}
