import '../models/customer.dart';
import '../models/site.dart';
import '../models/equip.dart';
import '../models/inspection_item_template.dart';

/// 초기 시드 데이터 (앱 최초 실행 시 1회 주입)
///
/// 조직 계층: Customer(고객사) → Site(사이트/라인) → EquipGroup(설비군) → EquipUnit(설비호기)
/// 양식(InspectionTemplateSet)의 실제 키는 (groupId, customerId) 조합이며,
/// customerId가 null이면 해당 설비군의 공통/기본 양식이다. Site는 양식 내용에는
/// 영향을 주지 않고 설비 호기를 조직화하는 용도로만 쓰인다.
class SeedData {
  static List<Customer> customers() => [
    Customer(id: 'cust_sec', name: 'SEC', code: 'SEC'),
    Customer(id: 'cust_skh', name: 'SKH', code: 'SKH'),
    Customer(id: 'cust_eugene', name: '유진테크', code: 'EUGENE'),
    Customer(id: 'cust_cxmt', name: 'CXMT', code: 'CXMT'),
    Customer(id: 'cust_hanwha', name: '한화세미텍', code: 'HANWHA'),
    Customer(id: 'cust_jhicc', name: 'JHICC', code: 'JHICC'),
    Customer(id: 'cust_sst', name: 'S&S Tech', code: 'SST'),
  ];

  static List<Site> sites() => [
    Site(id: 'site_sec_p3', customerId: 'cust_sec', name: 'P3라인', code: 'P3'),
    Site(id: 'site_skh_m16', customerId: 'cust_skh', name: 'M16', code: 'M16'),
    Site(
      id: 'site_eugene_main',
      customerId: 'cust_eugene',
      name: '본사',
      code: 'MAIN',
    ),
    Site(
      id: 'site_cxmt_fab1',
      customerId: 'cust_cxmt',
      name: 'Fab1',
      code: 'FAB1',
    ),
    Site(
      id: 'site_hanwha_main',
      customerId: 'cust_hanwha',
      name: '본사',
      code: 'MAIN',
    ),
    Site(
      id: 'site_jhicc_main',
      customerId: 'cust_jhicc',
      name: '본사',
      code: 'MAIN',
    ),
    Site(
      id: 'site_sst_main',
      customerId: 'cust_sst',
      name: '본사',
      code: 'MAIN',
    ),
  ];

  static List<EquipGroup> equipGroups() => [
    EquipGroup(id: 'grp_lr', name: 'LR', code: 'LR'),
    EquipGroup(id: 'grp_lprr', name: 'LPRR', code: 'LPRR'),
    EquipGroup(id: 'grp_rpna', name: 'RPNA', code: 'RPNA'),
    EquipGroup(id: 'grp_rpna2', name: 'RPNA2', code: 'RPNA2'),
    EquipGroup(id: 'grp_lr2', name: 'LR2', code: 'LR2'),
    EquipGroup(id: 'grp_lpo', name: 'LPO', code: 'LPO'),
    EquipGroup(id: 'grp_mp', name: 'MP', code: 'MP'),
    EquipGroup(id: 'grp_mpn', name: 'MPn', code: 'MPn'),
  ];

  static List<EquipUnit> equipUnits() => [
    EquipUnit(
      id: 'eq_1',
      customerId: 'cust_sec',
      siteId: 'site_sec_p3',
      groupId: 'grp_lr',
      serialNo: 'SKRT211013',
      location: '1호기',
      customerModel: 'P3D',
    ),
    EquipUnit(
      id: 'eq_2',
      customerId: 'cust_sec',
      siteId: 'site_sec_p3',
      groupId: 'grp_lr',
      serialNo: 'SKRT211014',
      location: '2호기',
      customerModel: 'P3D',
    ),
    EquipUnit(
      id: 'eq_3',
      customerId: 'cust_skh',
      siteId: 'site_skh_m16',
      groupId: 'grp_mp',
      serialNo: 'HXMP100321',
      location: '1호기',
      customerModel: 'M16',
    ),
    EquipUnit(
      id: 'eq_4',
      customerId: 'cust_cxmt',
      siteId: 'site_cxmt_fab1',
      groupId: 'grp_lprr',
      serialNo: 'SKRT2112013',
      location: '1호기',
      customerModel: 'RTP-12LPRR',
    ),
  ];

  /// 공통 항목 (모든 설비군에 공통 적용) - 예: ESD Label 확인
  static List<InspectionItemTemplate> commonItems() => [
    InspectionItemTemplate(
      id: 'common_esd',
      order: 900,
      title: 'ESD Label 부착 확인 (OK / NG)',
      shortTitle: 'ESD Label',
      type: InspectionItemType.simpleOkNg,
      description: '설비 접지 및 ESD 라벨 부착 상태를 확인하세요.',
      ngReasons: ['라벨 미부착', '라벨 훼손/오염', '부착 위치 오류', '기타'],
      photoSlotLabels: ['ESD Label 사진'],
    ),
  ];

  /// Load Lock Robot(LR) 설비군 전용 검사 템플릿 세트 (이미지 예시 기반)
  static InspectionTemplateSet lrTemplateSet() {
    final items = <InspectionItemTemplate>[
      InspectionItemTemplate(
        id: 'lr_1_appearance',
        order: 1,
        title: '1.1 Slider 외관 확인 (OK / NG)',
        shortTitle: '장비 외관',
        type: InspectionItemType.simpleOkNg,
        description: '설비 외관 상태를 확인하세요.',
        ngReasons: ['외관 손상 / 파손', '이물질 / 오염', '구성품 누락', '기타'],
        photoSlotLabels: ['EFEM Front', 'EFEM Side', 'PM Gas Box'],
      ),
      InspectionItemTemplate(
        id: 'lr_2_mark',
        order: 2,
        title: '1.2 Mark 확인 (OK / NG)',
        shortTitle: 'Mark 상태',
        type: InspectionItemType.checklistTable,
        description: '각 모듈의 Mark 상태를 확인하세요.',
        checklistRows: [
          ChecklistRowTemplate(name: 'Chamber Module', location: '정면, 후면'),
          ChecklistRowTemplate(name: 'Main Module', location: '정면, 후면'),
          ChecklistRowTemplate(name: 'Gas Line', location: '정면, 후면'),
          ChecklistRowTemplate(name: 'Heater', location: '정면'),
        ],
        photoSlotLabels: ['사용 흔적(확대 사진) 1', '사용 흔적(확대 사진) 2'],
      ),
      InspectionItemTemplate(
        id: 'lr_3_cover',
        order: 3,
        title: '1.3 Cover 부착 확인 (OK / NG)',
        shortTitle: 'Cover 장착',
        type: InspectionItemType.checklistTable,
        description: '각 Cover의 고정상태 확인 결과를 입력하세요.',
        checklistRows: [
          ChecklistRowTemplate(name: 'EFEM Cover'),
          ChecklistRowTemplate(name: 'TM Cover'),
          ChecklistRowTemplate(name: 'PM Cover'),
          ChecklistRowTemplate(name: 'MPO Cover'),
        ],
        photoSlotLabels: ['사용 흔적(확대 사진) 1', '사용 흔적(확대 사진) 2'],
      ),
      InspectionItemTemplate(
        id: 'lr_4_door',
        order: 4,
        title: '1.4 외관 도어 확인 (OK / NG)',
        shortTitle: 'Door 상태',
        type: InspectionItemType.checklistTable,
        description: '각 Door의 상태 및 상시 유무를 확인하세요.',
        checklistRows: [
          ChecklistRowTemplate(name: 'EFEM Door'),
          ChecklistRowTemplate(name: 'PM Door'),
          ChecklistRowTemplate(name: 'Gas Box Door'),
          ChecklistRowTemplate(name: 'MPO Door'),
        ],
        photoSlotLabels: ['상태 사진(확대 사진) 1', '상태 사진(확대 사진) 2'],
      ),
      InspectionItemTemplate(
        id: 'lr_5_label',
        order: 5,
        title: '1.5 표시 Label 부착 확인 (OK / NG)',
        shortTitle: 'Label 부착',
        type: InspectionItemType.checklistTable,
        description: '각 케이블 및 Line의 라벨 부착 여부를 확인하세요.',
        checklistRows: [
          ChecklistRowTemplate(name: 'CP 압력 Line'),
          ChecklistRowTemplate(name: 'Signal Cable'),
          ChecklistRowTemplate(name: 'Gas Line'),
          ChecklistRowTemplate(name: 'PCW Line'),
          ChecklistRowTemplate(name: 'Fan'),
        ],
        photoSlotLabels: ['사용 흔적(확대 사진) 1', '사용 흔적(확대 사진) 2'],
      ),
      InspectionItemTemplate(
        id: 'lr_6_cable',
        order: 6,
        title: '1.6 Cable 상태 확인 (OK / NG)',
        shortTitle: 'Cable 상태',
        type: InspectionItemType.simpleOkNg,
        description: 'Cable 피복 손상 및 배선 상태를 확인하세요.',
        ngReasons: ['피복 손상', '배선 오류', '커넥터 불량', '기타'],
        photoSlotLabels: ['Cable 상태 사진'],
      ),
      InspectionItemTemplate(
        id: 'lr_7_heater',
        order: 7,
        title: '1.7 Heater Block 측정 입력',
        shortTitle: 'Heater Block 측정',
        type: InspectionItemType.measurement,
        description: '유전 RPNA M16 #6호기 각 PM 별 포인트 측정값을 입력하세요.',
        measurementTabs: [
          MeasurementTabTemplate(
            tabName: 'PM1',
            pointCount: 8,
            specMin: 15.75,
            specMax: 15.8,
            specLabel: 'Spec : 15.8mm(0/-0.05)',
          ),
          MeasurementTabTemplate(
            tabName: 'PM2',
            pointCount: 8,
            specMin: 15.75,
            specMax: 15.8,
            specLabel: 'Spec : 15.8mm(0/-0.05)',
          ),
          MeasurementTabTemplate(
            tabName: 'PM3',
            pointCount: 8,
            specMin: 15.75,
            specMax: 15.8,
            specLabel: 'Spec : 15.8mm(0/-0.05)',
          ),
        ],
      ),
      InspectionItemTemplate(
        id: 'lr_8_clamp',
        order: 8,
        title: '1.8 Clamp Ring 가공 측정 입력 (8점 측정)',
        shortTitle: 'Clamp Ring 측정',
        type: InspectionItemType.measurement,
        description: '①~⑧ 8개 포인트를 순서대로 측정하여 입력하세요. (Spec : 14.9mm +0.05/-0.10)',
        measurementTabs: [
          MeasurementTabTemplate(
            tabName: 'PM1',
            pointCount: 8,
            specMin: 14.80,
            specMax: 14.95,
            specLabel: 'Spec : 14.9mm(+0.05,-0.10)',
          ),
          MeasurementTabTemplate(
            tabName: 'PM2',
            pointCount: 8,
            specMin: 14.80,
            specMax: 14.95,
            specLabel: 'Spec : 14.9mm(+0.05,-0.10)',
          ),
          MeasurementTabTemplate(
            tabName: 'PM3',
            pointCount: 8,
            specMin: 14.80,
            specMax: 14.95,
            specLabel: 'Spec : 14.9mm(+0.05,-0.10)',
          ),
        ],
      ),
      InspectionItemTemplate(
        id: 'lr_9_photo',
        order: 9,
        title: '1.9 정비 사진 활영',
        shortTitle: '사진 기록',
        type: InspectionItemType.photoLog,
        description: '아래 항목의 정비 상태를 촬영하세요.',
        photoSlotLabels: [
          'EFEM 좌측',
          'EFEM 우측',
          'EFEM 후면',
          'EFEM 좌측2',
          'EFEM 우측2',
          'EFEM 후면2',
          'TM 좌측',
          'TM 우측',
          'TM 후면',
        ],
      ),
    ];
    // 공통 항목 병합 (마지막에 추가, order는 이미 900대)
    items.addAll(commonItems());
    items.sort((a, b) => a.order.compareTo(b.order));
    return InspectionTemplateSet(
      id: 'tpl_lr',
      groupId: 'grp_lr',
      name: 'Load Lock Robot 검수 양식',
      items: items,
    );
  }

  /// Mask Process(MP) 설비군 전용 검사 템플릿 세트 (간소화 예시)
  static InspectionTemplateSet mpTemplateSet() {
    final items = <InspectionItemTemplate>[
      InspectionItemTemplate(
        id: 'mp_1_appearance',
        order: 1,
        title: '1.1 설비 외관 확인 (OK / NG)',
        shortTitle: '장비 외관',
        type: InspectionItemType.simpleOkNg,
        description: '설비 외관 상태를 확인하세요.',
        ngReasons: ['외관 손상 / 파손', '이물질 / 오염', '구성품 누락', '기타'],
        photoSlotLabels: ['정면', '측면'],
      ),
      InspectionItemTemplate(
        id: 'mp_2_sputter',
        order: 2,
        title: '1.2 Sputter 상태 확인',
        shortTitle: 'Sputter 상태',
        type: InspectionItemType.checklistTable,
        description: 'Sputter 관련 모듈 상태를 확인하세요.',
        checklistRows: [
          ChecklistRowTemplate(name: 'Target'),
          ChecklistRowTemplate(name: 'Shield'),
          ChecklistRowTemplate(name: 'Shutter'),
        ],
        photoSlotLabels: ['Sputter 사진'],
      ),
      InspectionItemTemplate(
        id: 'mp_3_cvd',
        order: 3,
        title: '1.3 CVD 챔버 측정 입력',
        shortTitle: 'CVD 측정',
        type: InspectionItemType.measurement,
        description: 'CVD 챔버 갭 측정값을 입력하세요.',
        measurementTabs: [
          MeasurementTabTemplate(
            tabName: 'PM1',
            pointCount: 4,
            specMin: 10.0,
            specMax: 10.2,
            specLabel: 'Spec : 10.2mm(0/-0.2)',
          ),
        ],
      ),
      InspectionItemTemplate(
        id: 'mp_4_photo',
        order: 4,
        title: '1.4 정비 사진 촬영',
        shortTitle: '사진 기록',
        type: InspectionItemType.photoLog,
        description: '정비 상태를 촬영하세요.',
        photoSlotLabels: ['정면', '후면', '내부'],
      ),
    ];
    items.addAll(commonItems());
    items.sort((a, b) => a.order.compareTo(b.order));
    return InspectionTemplateSet(
      id: 'tpl_mp',
      groupId: 'grp_mp',
      name: 'Mask Process 검수 양식',
      items: items,
    );
  }

  static List<InspectionItemTemplate> allCommonItems() => commonItems();

  // ---------------- dataTable 생성 헬퍼 ----------------
  static TableRowTemplate _okRow(String label, [String spec = '']) =>
      TableRowTemplate(label: label, specText: spec);

  static TableRowTemplate _numRow(
    String label, {
    String spec = '',
    double? min,
    double? max,
    String unit = '',
  }) => TableRowTemplate(
    label: label,
    specText: spec,
    cellKind: CellKind.number,
    specMin: min,
    specMax: max,
    unit: unit,
  );

  static TableRowTemplate _textRow(String label, [String spec = '']) =>
      TableRowTemplate(label: label, specText: spec, cellKind: CellKind.text);

  static InspectionItemTemplate _tableItem({
    required String id,
    required int order,
    required String title,
    required String shortTitle,
    String description = '',
    List<String> columns = const ['PM1', 'PM2', 'PM3'],
    required List<TableRowTemplate> rows,
    List<String> photos = const [],
  }) => InspectionItemTemplate(
    id: id,
    order: order,
    title: title,
    shortTitle: shortTitle,
    type: InspectionItemType.dataTable,
    description: description,
    tableColumns: columns,
    tableRows: rows,
    photoSlotLabels: photos,
    ngReasons: const ['이상 있음', '기타'],
  );

  /// RTP600 (KORONA RTP-12LPRR) 실제 62페이지 검수 문서 기반 검사 템플릿
  ///
  /// 설계 판단 메모 (원본 문서와 다르게 처리한 부분):
  /// - Heater Block 가공 측정(1.8): 실제 문서는 외부 CMM 장비가 출력한 20포인트
  ///   방사형 측정 스크린샷이며 수동 입력용 데이터가 아니라 "측정 결과 확인+사진 첨부"
  ///   방식이 작업자에게 더 편리하다고 판단하여 OK/NG 확인 + 사진 슬롯으로 구성.
  /// - Clamp Ring 가공 측정(1.9): 실제 문서 확인 결과 4점이 아닌 8각형 8포인트(①~⑧)
  ///   측정이므로 기존 다각형 다이어그램 위젯을 8점으로 사용 (오류 수정).
  /// - K-Maglev Gain Check 등 세부 파라미터(2.11-10~14): 전용 소프트웨어 화면의
  ///   붉은색 파라미터 대조 확인이라 탭릿에서 수동 재입력하는 것이 비효율적이라
  ///   판단, 핵심 항목만 표로 남기고 나머지는 스크린샷 사진 첨부로 대체.
  static InspectionTemplateSet rtpTemplateSet() {
    final items = <InspectionItemTemplate>[
      // ===== PART I 외관 검사 =====
      _tableItem(
        id: 'rtp_1_1_sticker',
        order: 1,
        title: '1.1 Sticker 부착 확인 (OK / NG)',
        shortTitle: 'Sticker 확인',
        description: '각 모듈 명판/Sticker의 정위치 부착 여부를 확인하세요.',
        rows: [
          _okRow('EFEM', '정 위치'),
          _okRow('TM', '정 위치'),
          _okRow('PM', '정 위치'),
          _okRow('Gas Box', '정 위치'),
          _okRow('MPD', '정 위치'),
        ],
        photos: [
          'EFEM Front',
          'EFEM Side',
          'PM Gas Box',
          'PM Front',
          'MPD Front',
          'MPD Side',
          '명판',
        ],
      ),
      _tableItem(
        id: 'rtp_1_2_imark',
        order: 2,
        title: '1.2 I-Mark 확인 (OK / NG)',
        shortTitle: 'I-Mark 확인',
        description:
            '미 체결, 체결 풀림, 볼트 방치가 없어야 함\n'
            '구동 부, 기초 Bolt, Leveling Bolt, 지진방지 Bracket, 각종 Fitting류 등',
        rows: [
          _okRow('Chamber Module', '설명 참조'),
          _okRow('Heater Module', '설명 참조'),
          _okRow('Gas Line', '설명 참조'),
          _okRow('Electric', '정 위치'),
        ],
        photos: [
          'Heater Side',
          'Chamber Bottom1',
          'Chamber Bottom2',
          'Ground',
          'CP Inlet',
          'Heater Cylinder',
          'Heater Clamp_1',
          'Heater Clamp_2',
          'M/C Inlet',
          'Door Sensor',
          'M/C Inlet',
          'MCCB Inlet',
          'Stator',
          'Door Sensor',
          '공압 Tube',
        ],
      ),
      _tableItem(
        id: 'rtp_1_3_cover',
        order: 3,
        title: '1.3 Cover류 부착 확인 (OK / NG)',
        shortTitle: 'Cover 부착',
        description:
            'Frame에 고정하는 각 Cover의 고정볼트의 체결상태 확인.\n'
            '1. 고정Tap마모에 의한 체결불량은 없는가?\n'
            '2. 볼트 미 체결로 비어있는 홀은 없는가?',
        rows: [
          _okRow('EFEM', '설명 참조'),
          _okRow('TM', '설명 참조'),
          _okRow('PM', '설명 참조'),
          _okRow('MPD', '설명 참조'),
        ],
        photos: ['사진_1', '사진 2', '사진 3', '사진 4', '사진 5'],
      ),
      _tableItem(
        id: 'rtp_1_4_paint',
        order: 4,
        title: '1.4 외관 도색 확인 (OK / NG)',
        shortTitle: '외관 도색',
        description:
            'Frame, Door, Cover Painting상태 확인.\n'
            '1. 오염, 도색 벗겨짐은 없는가?\n'
            '2. Door, Cover open/close시 과도유격 및 낌은 없는가?\n'
            '3. Door, Cover 고정 볼트 누락된 곳은 없는가?\n'
            '4. Door, Cover 고정용 Tap이 위치에서 벗어나 고정 불가한 곳은 없는가?\n'
            '5. Door, Cover 고정 볼트 Tap이 파손된 곳은 없는가?',
        rows: [
          _okRow('EFEM', '설명 참조'),
          _okRow('TM', '설명 참조'),
          _okRow('PM', '설명 참조'),
          _okRow('MPD', '설명 참조'),
        ],
        photos: ['PM Front', 'PM Side', 'MPD Front'],
      ),
      _tableItem(
        id: 'rtp_1_5_label',
        order: 5,
        title: '1.5 표시 Label 부착 확인 (OK / NG)',
        shortTitle: 'Label 부착',
        description: '적절한 내용의 Label 부착 확인.',
        rows: [
          _okRow('CP 공압 Line', '표시 Label 부착'),
          _okRow('Signal Cable', '표시 Label 부착'),
          _okRow('Gas Line', 'Gas명 / Flow 방향'),
          _okRow('압력게이지 눈 관리', '표시 Sticker 부착'),
          _okRow('Fan 동작 눈 관리', '표시 Sticker 부착'),
        ],
        photos: ['CP 공압 Line', 'Signal Cable', 'GN2 Flowmeter', 'Gas Line', 'PCW 유량계', 'Fan'],
      ),
      _tableItem(
        id: 'rtp_1_6_cable',
        order: 6,
        title: '1.6 Cable 고정상태 확인 (OK / NG)',
        shortTitle: 'Cable 고정',
        description:
            '설명)\n'
            '1. 케이블 지름의 20배 원으로 설치\n'
            '2. 케이블 묶는 강도의 적정여부 - 난 연성재질(파란색): 고온이나 내압이 요구되는 Cable류\n'
            '3. 강/약전 Cable 분리 정리(약전: AC 48V이하); AC, DC, Signal 별도 분리\n'
            '4. 설비 내 말아놓지 않고 Cable 최적화 적용되어야 함',
        rows: [
          _okRow('Cable 고정도', '설명 참조'),
          _okRow('Cable 곡률반경', '설명 참조'),
          _okRow('Cable 분리 정리', '설명 참조'),
          _okRow('Cable 길이 최적화 시공', '설명 참조'),
        ],
        photos: ['Cable 고정도', '길이 최적화 시공', 'Cable 곡률반경', 'Cable 분리 정리'],
      ),
      _tableItem(
        id: 'rtp_1_7_processkit',
        order: 7,
        title: '1.7 Process Kit 육안 확인 (OK / NG)',
        shortTitle: 'Process Kit',
        description: '파손, Scratch, 오염 여부를 확인하세요.',
        rows: [
          _okRow('Edge Ring', '파손 / Scratch / 오염'),
          _okRow('Support Cylinder', '파손 / Scratch / 오염'),
          _okRow('Rotor', '파손 / Scratch / 오염'),
          _okRow('HIR', '파손 / Scratch / 오염'),
          _okRow('Quartz Plate', '파손 / Scratch / 오염'),
          _okRow('Quartz Cover', '파손 / Scratch / 오염'),
        ],
      ),
      _tableItem(
        id: 'rtp_1_8_heaterblock',
        order: 8,
        title: '1.8 Heater Block 가공 측정 확인 (OK / NG)',
        shortTitle: 'Heater Block',
        description:
            '외부 CMM 장비(초음파 측정)로 측정한 결과지를 확인 후 Spec 이내 여부를 판정하세요.\n'
            'Spec : 15.8mm (0/-0.05mm). 측정 결과 스크린샷을 사진으로 첨부하세요.',
        rows: [_okRow('H/B 가공 B 부위', '15.8mm(0/-0.05)')],
        photos: ['PM1 측정 결과', 'PM2 측정 결과', 'PM3 측정 결과'],
      ),
      InspectionItemTemplate(
        id: 'rtp_1_9_clampring',
        order: 9,
        title: '1.9 Clamp Ring 가공 측정 입력 (8점 측정)',
        shortTitle: 'Clamp Ring 측정',
        type: InspectionItemType.measurement,
        description: '①~⑧ 8개 포인트를 순서대로 측정하여 입력하세요.',
        measurementTabs: [
          MeasurementTabTemplate(
            tabName: 'PM1',
            pointCount: 8,
            specMin: 14.95,
            specMax: 15.00,
            specLabel: 'Spec : 14.9mm +0.1 +0.05 (14.95mm~15.00mm)',
          ),
          MeasurementTabTemplate(
            tabName: 'PM2',
            pointCount: 8,
            specMin: 14.95,
            specMax: 15.00,
            specLabel: 'Spec : 14.9mm +0.1 +0.05 (14.95mm~15.00mm)',
          ),
          MeasurementTabTemplate(
            tabName: 'PM3',
            pointCount: 8,
            specMin: 14.95,
            specMax: 15.00,
            specLabel: 'Spec : 14.9mm +0.1 +0.05 (14.95mm~15.00mm)',
          ),
        ],
      ),
      _tableItem(
        id: 'rtp_1_10_lamp',
        order: 10,
        title: '1.10 Lamp 진공 포장 Check',
        shortTitle: 'Lamp 진공포장',
        description:
            '해외 출고 설비는 Lamp 2중 진공 포장, 방습제 적용 (출하 2주 전 Lamp 제조사 전달)',
        rows: [_textRow('Lamp 진공 포장', '양호 / 불량')],
      ),

      // ===== PART II H/W =====
      _tableItem(
        id: 'rtp_2_1_pressure',
        order: 11,
        title: '2.1 Pressure Control Test (Vacuum Mode), Unit: Torr',
        shortTitle: 'Pressure Control',
        rows: [
          _numRow('Foreline Pressure', spec: '<9.00e-3 Torr', max: 9.00e-3, unit: 'Torr'),
          _numRow('5 Torr', spec: '<±0.1 Torr', min: 4.9, max: 5.1, unit: 'Torr'),
          _numRow('10 Torr', spec: '<±0.1 Torr', min: 9.9, max: 10.1, unit: 'Torr'),
          _numRow('760 Torr', spec: '<±0.1 Torr', min: 759.9, max: 760.1, unit: 'Torr'),
          _numRow('CH Base Pressure', spec: '<15mTorr', max: 15, unit: 'mTorr'),
          _numRow('Heater Base Pressure', spec: '<1.5e-1Torr', max: 1.5e-1, unit: 'Torr'),
        ],
      ),
      _tableItem(
        id: 'rtp_2_2_heleak',
        order: 12,
        title: '2.2 He Leak Check',
        shortTitle: 'He Leak',
        rows: [
          _okRow('Heater Block', '이상 유/무'),
          _okRow('Chamber', '이상 유/무'),
          _okRow('Gas Line', '이상 유/무'),
          _okRow('Gas Box', '이상 유/무'),
          _okRow('Foreline', '이상 유/무'),
        ],
        photos: ['PM1 Leak Test', 'PM2 Leak Test', 'PM3 Leak Test'],
      ),
      _tableItem(
        id: 'rtp_2_3_pmgasboxleak',
        order: 13,
        title: '2.3 PM & Gas Box Leak Check, Unit: mTorr',
        shortTitle: 'PM/GasBox Leak',
        rows: [
          _numRow('Heater (Vac)', spec: '≤100mTorr/min', max: 100, unit: 'mTorr/min'),
          _numRow('Chamber (Vac)', spec: '≤2mTorr/min', max: 2, unit: 'mTorr/min'),
          _numRow('Chamber (ATM)', spec: '≥50mTorr/min', min: 50, unit: 'mTorr/min'),
          _numRow('Gas Box', spec: '≤CH Leak Rate', unit: ''),
          _numRow('N2 (50SLM) N/O', spec: '≤CH Leak Rate', unit: ''),
          _numRow('N2 (50SLM)', spec: '≤CH Leak Rate', unit: ''),
          _numRow('N2 (30SLM)', spec: '≤CH Leak Rate', unit: ''),
          _numRow('O2 (50SLM)', spec: '≤CH Leak Rate', unit: ''),
          _numRow('O2 (3SLM)', spec: '≤CH Leak Rate', unit: ''),
          _numRow('N2 (30SLM)', spec: '≤CH Leak Rate', unit: ''),
          _numRow('H2 (30SLM)', spec: '≤CH Leak Rate', unit: ''),
          _numRow('H2 (5.5SLM)', spec: '≤CH Leak Rate', unit: ''),
          _numRow('N2 (50SLM)', spec: '≤CH Leak Rate', unit: ''),
        ],
      ),
      _tableItem(
        id: 'rtp_2_4_tmll',
        order: 14,
        title: '2.4 TM & LL Leak Test, Unit: mTorr',
        shortTitle: 'TM/LL Leak',
        columns: const ['TM', 'LLA', 'LLB'],
        rows: [
          _numRow('TM & LL', spec: '≤2mTorr/min', max: 2, unit: 'mTorr/min'),
        ],
      ),
      _tableItem(
        id: 'rtp_2_5_gasflow',
        order: 15,
        title: '2.5 Gas Flow Test (100% 기준), Unit: slm',
        shortTitle: 'Gas Flow',
        description: '각 Gas의 100% 유량 값을 입력하세요. (0%/50%/100% 중 100% 대표값)',
        rows: [
          _numRow('N2 (50SLM) N/O', spec: '<Set±1%', min: 49.5, max: 50.5, unit: 'slm'),
          _numRow('N2 (50SLM)', spec: '<Set±1%', min: 49.5, max: 50.5, unit: 'slm'),
          _numRow('N2 (30SLM)', spec: '<Set±1%', min: 29.7, max: 30.3, unit: 'slm'),
          _numRow('O2 (50SLM)', spec: '<Set±1%', min: 49.5, max: 50.5, unit: 'slm'),
          _numRow('O2 (3SLM)', spec: '<Set±1%', min: 2.97, max: 3.03, unit: 'slm'),
          _numRow('H2 (30SLM)', spec: '<Set±1%', min: 29.7, max: 30.3, unit: 'slm'),
          _numRow('H2 (1SLM)', spec: '<Set±1%', min: 0.99, max: 1.01, unit: 'slm'),
        ],
      ),
      _tableItem(
        id: 'rtp_2_6_mfc_sn',
        order: 16,
        title: '2.6 MFC Serial Number Check',
        shortTitle: 'MFC S/N',
        description: '각 MFC의 Maker/P·N/S·N을 확인하고 입력하세요.',
        columns: const ['S/N'],
        rows: [
          _textRow('L/L N2 (50SLM)', 'AE / HG201DUMC4V21NA5 / J220516005'),
          _textRow('TM N2 (30SLM)', 'AE / HG201DUMC4V21NA5 / J220516003'),
          _textRow('CH#A N2 (50SLM)', 'AE(N/O) / HG201DUMOBW11AA5 / C180207018'),
          _textRow('CH#A N2 (50SLM)', 'AE / HG201DUMCBW11NA5 / J220516026'),
          _textRow('CH#A N2 (30SLM)', 'AE / HG201DUMCBW11NA5 / C220329127'),
          _textRow('CH#A O2 (50SLM)', 'AE / HG201DUMCBW11NA5 / C220329161'),
          _textRow('CH#A O2 (3SLM)', 'AE / HG200DUMCBW11NA5 / J220511009'),
          _textRow('CH#A N2 (30SLM)', 'AE / HG201DUMCBW11NA5 / C220329166'),
          _textRow('CH#A H2 (30SLM)', 'AE / HG201DUMCBW11NA5 / C220329162'),
          _textRow('CH#A H2 (1SLM)', 'AE / HG200DUMCBW11NA5 / C210121052'),
          _textRow('CH#A N2 (50SLM)', 'AE / HG201DUMCBW11NA5 / J220516024'),
          _textRow('CH#B N2 (50SLM)', 'AE(N/O) / HG201DUMOBW11AA5 / C211104041'),
          _textRow('CH#B N2 (50SLM)', 'AE / HG201DUMCBW11NA5 / J220516015'),
          _textRow('CH#B N2 (30SLM)', 'AE / HG201DUMCBW11NA5 / C220329113'),
          _textRow('CH#B O2 (50SLM)', 'AE / HG201DUMCBW11NA5 / C171104022'),
          _textRow('CH#B O2 (3SLM)', 'AE / HG200DUMCBW11NA5 / J211208008'),
          _textRow('CH#B N2 (30SLM)', 'AE / HG201DUMCBW11NA5 / C220329126'),
          _textRow('CH#B H2 (30SLM)', 'AE / HG201DUMCBW11NA5 / C220329118'),
          _textRow('CH#B H2 (1SLM)', 'AE / HG200DUMCBW11NA5 / J161117001'),
          _textRow('CH#B N2 (50SLM)', 'AE / HG201DUMCBW11NA5 / J211208026'),
          _textRow('CH#C N2 (50SLM)', 'AE(N/O) / HG201DUMOBW11AA5 / J220511027'),
          _textRow('CH#C N2 (50SLM)', 'AE / HG201DUMCBW11NA5 / J220511022'),
          _textRow('CH#C N2 (30SLM)', 'AE / HG201DUMCBW11NA5 / C220329112'),
          _textRow('CH#C O2 (50SLM)', 'AE / HG201DUMCBW11NA5 / C220329167'),
          _textRow('CH#C O2 (3SLM)', 'AE / HG200DUMCBW11NA5 / J220511010'),
          _textRow('CH#C N2 (30SLM)', 'AE / HG201DUMCBW11NA5 / C220329164'),
          _textRow('CH#C H2 (30SLM)', 'AE / HG201DUMCBW11NA5 / C220329119'),
          _textRow('CH#C H2 (1SLM)', 'AE / HG200DUMCBW11NA5 / J160328029'),
          _textRow('CH#C N2 (50SLM)', 'AE / HG201DUMCBW11NA5 / J220516018'),
        ],
      ),
      _tableItem(
        id: 'rtp_2_7_pcw_gn2',
        order: 17,
        title: '2.7 PCW / GN2 Turn-On & Flowrate Check',
        shortTitle: 'PCW/GN2',
        rows: [
          _numRow('Heat', spec: '30~50LPM', min: 30, max: 50, unit: 'LPM'),
          _numRow('Chamber Wall', spec: '10~30LPM', min: 10, max: 30, unit: 'LPM'),
          _numRow('Base Plate', spec: '10~20LPM', min: 10, max: 20, unit: 'LPM'),
          _numRow('GN2', spec: '≥4bar', min: 4, unit: 'bar'),
        ],
      ),
      _tableItem(
        id: 'rtp_2_8_lifter',
        order: 18,
        title: '2.8 Wafer Lifter Up/Down Test',
        shortTitle: 'Wafer Lifter',
        rows: [
          _okRow('Pin Up position', 'Base plate 기준 22.5±1mm'),
          _numRow('Pin Up', spec: '≤5sec', max: 5, unit: 'sec'),
          _numRow('Pin Down', spec: '≤3sec', max: 3, unit: 'sec'),
          _okRow('Vibration', '없 음'),
          _okRow('Wafer Slip', '없 음'),
          _okRow('Up/Down Test', '10회'),
          _textRow('Lift Pin Type', 'S05802P-0018H'),
        ],
      ),
      _tableItem(
        id: 'rtp_2_9_orifice',
        order: 19,
        title: '2.9 Orifice 적용 유무 확인',
        shortTitle: 'Orifice',
        rows: [
          _okRow('Maglev Purge', 'Φ0.3 / 2ea'),
          _okRow('Heater Exhaust', 'Φ2 / 2ea'),
        ],
        photos: ['Orifice Φ0.3', 'Orifice Φ2.0'],
      ),
      _tableItem(
        id: 'rtp_2_10_apc_sn',
        order: 20,
        title: '2.10 APC Serial Number Check',
        shortTitle: 'APC S/N',
        description: 'Maker: MKS / Model(Maker 기준): T3BIB-34610',
        rows: [_textRow('APC Valve S/N')],
      ),
      _tableItem(
        id: 'rtp_2_11_maglev',
        order: 21,
        title: '2.11 K-Maglev Check',
        shortTitle: 'K-Maglev',
        description:
            'Gain Check 등 세부 파라미터는 전용 소프트웨어 화면(붉은색 텍스트 대조)으로 '
            '확인하며, 상세 값은 스크린샷 사진으로 첨부하세요.',
        rows: [
          _okRow('Stator Alignment 상태', '측면 밀착 유/무'),
          _numRow('SCB Signal Check (Analogue)', spec: 'DC 4.8V~6.9V', min: 4.8, max: 6.9, unit: 'V'),
          _numRow('SCB Signal Check (HA Duty)', spec: '50%±2%', min: 48, max: 52, unit: '%'),
          _numRow('SCB Signal Check (HB Duty)', spec: '50%±2%', min: 48, max: 52, unit: '%'),
          _numRow('SCB Signal Check (HC Duty)', spec: '50%±2%', min: 48, max: 52, unit: '%'),
          _textRow('Controller Serial Number'),
          _textRow('Stator Serial Number'),
          _textRow('SCB Serial Number'),
          _textRow('Firmware Version'),
          _okRow('Rotor Direction', 'CCW'),
          _numRow('Rotor Parking (X)', spec: '±0.500 이하', min: -0.5, max: 0.5, unit: 'mm'),
          _numRow('Rotor Parking (Y)', spec: '±0.500 이하', min: -0.5, max: 0.5, unit: 'mm'),
          _numRow('Rotor Parking (Z)', spec: '±0.500 이하', min: -0.5, max: 0.5, unit: 'mm'),
          _numRow('Rotor HOME (X)', spec: '±0.030 이하', min: -0.03, max: 0.03, unit: 'mm'),
          _numRow('Rotor HOME (Y)', spec: '±0.030 이하', min: -0.03, max: 0.03, unit: 'mm'),
          _numRow('Rotor HOME (Z)', spec: '±0.030 이하', min: -0.03, max: 0.03, unit: 'mm'),
          _numRow('Rotor 정 정지', spec: '6sec 이하', max: 6, unit: 'sec'),
          _okRow('Rotor RPM', '240RPM'),
          _numRow('Rotor 240RPM 도달시간', spec: '12sec', max: 12, unit: 'sec'),
        ],
        photos: ['Stator Align', 'SCB Check', 'Maglev 부상 Gain Check'],
      ),
      _tableItem(
        id: 'rtp_2_12_baseplate',
        order: 22,
        title: '2.12 Base Plate ~ Wafer 높이 확인',
        shortTitle: 'BasePlate~Wafer',
        rows: [
          _numRow('Base Plate ~ Wafer 높이', spec: '5.0±0.2mm', min: 4.8, max: 5.2, unit: 'mm'),
        ],
      ),
      _tableItem(
        id: 'rtp_2_13_pyro_setting',
        order: 23,
        title: '2.13 Pyrometer Setting Check (OK / NG)',
        shortTitle: 'Pyrometer Setting',
        description: '아래 그림 파일 확인 후 작성 바람 (Nick name, S/N 등)',
        rows: [
          _okRow('Set up 항목', '사진 참조'),
          _okRow('I/O Definitions', '사진 참조'),
        ],
        photos: ['PM1_Pyro1', 'PM1_Pyro2,3', 'PM1_Pyro5,7'],
      ),
      _tableItem(
        id: 'rtp_2_14_pyro_sn',
        order: 24,
        title: '2.14 Pyrometer Serial Number Check',
        shortTitle: 'Pyrometer S/N',
        description: 'Host & Firmware Ver : 1.20.20.54 / 1.19.8.03',
        rows: [
          _textRow('Pyro No.1'),
          _textRow('Pyro No.2&3'),
          _textRow('Pyro No.4&5'),
        ],
      ),
      _tableItem(
        id: 'rtp_2_15_blackbody',
        order: 25,
        title: '2.15 Black Body Calibration Check',
        shortTitle: 'Black Body',
        description: 'Pyro No.1~5 (Rapid Match Plus). Spec : 900℃±0.5',
        rows: [
          _numRow('Pyro No.1', spec: '900℃±0.5', min: 899.5, max: 900.5, unit: '℃'),
          _numRow('Pyro No.2', spec: '900℃±0.5', min: 899.5, max: 900.5, unit: '℃'),
          _numRow('Pyro No.3', spec: '900℃±0.5', min: 899.5, max: 900.5, unit: '℃'),
          _numRow('Pyro No.4', spec: '900℃±0.5', min: 899.5, max: 900.5, unit: '℃'),
          _numRow('Pyro No.5', spec: '900℃±0.5', min: 899.5, max: 900.5, unit: '℃'),
        ],
      ),
    ];
    items.addAll(commonItems());
    items.sort((a, b) => a.order.compareTo(b.order));
    return InspectionTemplateSet(
      id: 'tpl_lprr_cxmt',
      groupId: 'grp_lprr',
      customerId: 'cust_cxmt',
      name: 'LPRR (KORONA RTP-12LPRR) CXMT 검수 양식',
      items: items,
    );
  }
}
