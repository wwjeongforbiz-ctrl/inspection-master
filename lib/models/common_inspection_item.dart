import 'inspection_item_template.dart';

/// 공통 검수 항목 풀 구분. ATM 설비(MP/MPn/LPO)와 VAC 설비(LR/LPRR/RPNA)는
/// 서로 다른 항목 구성을 가지므로, 공통 항목도 두 개의 독립된 풀로 나눈다.
///
/// [요청 반영] "ATM 공통 양식, VAC 공통 양식으로 메뉴를 뺀다"는 사용자 설계안에
/// 따라 Firebase 등 외부 동기화 없이, 앱 내 로컬(Hive) 데이터만으로 공통 항목을
/// 한 번 수정하면 연결된 여러 설비군 양식에 자동으로 동일하게 반영(횡전개)되고
/// 개정 이력도 함께 기록되도록 한다.
enum CommonPoolId { atm, vac }

String commonPoolIdToStr(CommonPoolId p) => p.name;
CommonPoolId commonPoolIdFromStr(String s) =>
    CommonPoolId.values.firstWhere((e) => e.name == s, orElse: () => CommonPoolId.atm);

/// 공통 검수 항목 하나.
///
/// [item]은 기존 InspectionItemTemplate을 그대로 재사용하여 제목/표/사진/스펙 등
/// 모든 내용을 담는다. 이 항목이 "연결된" 설비군([linkedGroupIds])의 모든 양식
/// (공통 양식 + 고객사별 전용 양식 전부)에 동일한 id로 복사되어 들어가며,
/// 이 항목을 다시 수정하면 연결된 모든 양식의 동일 id 항목이 함께 갱신된다
/// (DataService.saveCommonPoolItem 참고 — "푸시형" 전파 방식, 외부 클라우드
/// 동기화가 아니라 로컬에서 즉시 복사-전파한다).
class CommonInspectionItem {
  final String id;
  final CommonPoolId poolId;
  final InspectionItemTemplate item;
  // 이 공통 항목이 자동 반영되는 설비군(EquipGroup.id) 목록. 기본값은 풀
  // 소속 설비군 전체이지만, 특정 설비군에는 해당 항목이 존재하지 않는 경우
  // 체크 해제하여 범위를 좁힐 수 있다.
  final List<String> linkedGroupIds;
  // 공통 항목 자체의 개정 이력 (Rev No./내용/일자/담당자).
  final List<RevisionEntry> revisionHistory;

  /// [버그 수정: 순서(order) 뒤섞임 방지] InspectionTemplateSet.id →
  /// "그 양식 안에서 이 공통 항목을 나타내는 실제 InspectionItemTemplate.id"
  /// 매핑. 같은 내용의 항목이라도 양식마다 id가 다르고(예: LR은
  /// 'lr_1_7_processkit', RPNA는 'rpna_kr_1_7_processkit') order 값도
  /// 설비군 전체 항목 수에 따라 전혀 다르다(예: LR 63, RPNA 47). 이 매핑이
  /// 없으면 전파 시 한쪽 양식의 id/order를 다른 양식에 그대로 덮어써서
  /// "이미 있던 항목인데 못 알아보고 중복 생성"되거나 "엉뚱한 순서로
  /// 튀는" 문제가 생긴다. 전파 로직(DataService._propagateCommonItem)은
  /// 이 맵으로 "그 양식에서 원래 쓰던 id"를 찾아 **그 항목의 기존 order를
  /// 그대로 유지한 채** 내용(제목/표/설명 등)만 교체한다. 매핑에 없는
  /// (아직 그 양식에 존재하지 않는) 양식에는 제목의 번호(예: "4.4")를
  /// 해석해 올바른 위치에 새로 삽입하고, 그 결과 생성된 id를 이 맵에
  /// 추가해 다음부터는 같은 방식으로 인식되도록 한다.
  final Map<String, String> setItemIds;

  CommonInspectionItem({
    required this.id,
    required this.poolId,
    required this.item,
    this.linkedGroupIds = const [],
    this.revisionHistory = const [],
    this.setItemIds = const {},
  });

  CommonInspectionItem copyWith({
    String? id,
    CommonPoolId? poolId,
    InspectionItemTemplate? item,
    List<String>? linkedGroupIds,
    List<RevisionEntry>? revisionHistory,
    Map<String, String>? setItemIds,
  }) => CommonInspectionItem(
    id: id ?? this.id,
    poolId: poolId ?? this.poolId,
    item: item ?? this.item,
    linkedGroupIds: linkedGroupIds ?? this.linkedGroupIds,
    revisionHistory: revisionHistory ?? this.revisionHistory,
    setItemIds: setItemIds ?? this.setItemIds,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'poolId': commonPoolIdToStr(poolId),
    'item': item.toJson(),
    'linkedGroupIds': linkedGroupIds,
    'revisionHistory': revisionHistory.map((e) => e.toJson()).toList(),
    'setItemIds': setItemIds,
  };

  factory CommonInspectionItem.fromJson(Map<dynamic, dynamic> j) =>
      CommonInspectionItem(
        id: j['id'] as String,
        poolId: commonPoolIdFromStr(j['poolId'] as String? ?? 'atm'),
        item: InspectionItemTemplate.fromJson(
          Map<dynamic, dynamic>.from(j['item'] as Map),
        ),
        linkedGroupIds:
            (j['linkedGroupIds'] as List?)?.map((e) => e.toString()).toList() ??
            const [],
        revisionHistory:
            (j['revisionHistory'] as List?)
                ?.map(
                  (e) => RevisionEntry.fromJson(Map<dynamic, dynamic>.from(e)),
                )
                .toList() ??
            const [],
        setItemIds: (j['setItemIds'] as Map?)?.map(
              (k, v) => MapEntry(k.toString(), v.toString()),
            ) ??
            const {},
      );
}
