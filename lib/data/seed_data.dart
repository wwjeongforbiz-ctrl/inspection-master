import '../models/customer.dart';
import '../models/site.dart';
import '../models/equip.dart';
import '../models/inspection_item_template.dart';
import '../models/common_inspection_item.dart';

/// 초기 시드 데이터 (앱 최초 실행 시 1회 주입)
///
/// 조직 계층: Customer(고객사) → Site(사이트/라인) → EquipGroup(설비군) → EquipUnit(설비호기)
/// 양식(InspectionTemplateSet)의 실제 키는 (groupId, customerId) 조합이며,
/// customerId가 null이면 해당 설비군의 공통/기본 양식이다. Site는 양식 내용에는
/// 영향을 주지 않고 설비 호기를 조직화하는 용도로만 쓰인다.
class SeedData {
  // [요청 반영] 유진테크(EUGENE)/한화세미텍(HANWHA)는 실제 운영 대상 고객사가
  // 아니므로 목록에서 제거한다.
  static List<Customer> customers() => [
    Customer(id: 'cust_sec', name: 'SEC', code: 'SEC'),
    Customer(id: 'cust_skh', name: 'SKH', code: 'SKH'),
    Customer(id: 'cust_cxmt', name: 'CXMT', code: 'CXMT'),
    Customer(id: 'cust_jhicc', name: 'JHICC', code: 'JHICC'),
    Customer(id: 'cust_sst', name: 'S&S Tech', code: 'SST'),
    Customer(id: 'cust_scs', name: 'SCS', code: 'SCS'),
    Customer(id: 'cust_atst', name: 'ATST', code: 'ATST'),
    Customer(id: 'cust_chjs', name: 'CHJS', code: 'CHJS'),
    Customer(id: 'cust_k', name: 'K社', code: 'K'),
  ];

  /// 고객사/사이트/설비군 매핑표(2024-10 제공 스프레드시트, 48개 조합) 원본 데이터.
  /// (고객사코드, 사이트명, 사이트코드, [설비군코드...]) 형태로 한 사이트에
  /// 여러 설비군이 속할 수 있어 평면 중복 없이 한 번에 표현한다.
  /// 이 테이블 하나로 sites()/equipGroups()/equipUnits()를 모두 생성하므로
  /// 매핑표 수정 시 이 한 곳만 고치면 된다(중복 정의 방지).
  static const List<(String, String, String, List<String>)> _siteGroupMap = [
    ('SEC', 'NRD_K', 'NRD_K', ['LR3', 'LR']),
    ('SEC', 'P1F', 'P1F', ['MP', 'LR']),
    ('SEC', 'P1D', 'P1D', ['LR']),
    ('SEC', 'P2D', 'P2D', ['LR', 'LR2', 'LPO', 'RPNA']),
    ('SEC', 'P2F', 'P2F', ['MP', 'LPO']),
    ('SEC', 'P3F', 'P3F', ['MPn', 'LPO']),
    ('SEC', 'P3D', 'P3D', ['LR', 'LR2', 'RPA2']),
    ('SEC', 'P4H', 'P4H', ['LPO', 'MP', 'LR']),
    ('SEC', 'P4D', 'P4D', ['LR', 'LR2']),
    ('SEC', '15L', '15L', ['LR']),
    ('SEC', '16L', '16L', ['LR']),
    ('SEC', '17L', '17L', ['LR']),
    ('SKH', 'M14', 'M14', ['LPO', 'MP', 'RPNA']),
    ('SKH', 'M16', 'M16', ['RPNA', 'MP', 'LPO']),
    ('SKH', 'R4', 'R4', ['RPNA', 'LPO']),
    ('SKH', 'M15X', 'M15X', ['RPNA', 'MP']),
    ('SKH', 'P&T6', 'PT6', []),
    ('SKH', 'C2', 'C2', ['RPNA']),
    ('SKH', 'C2F', 'C2F', ['RPNA']),
    ('SCS', 'X1', 'X1', ['MP']),
    ('SCS', 'X2', 'X2', ['MP']),
    ('JHICC', 'JHICC', 'JHICC', ['LPRR', 'LPO']),
    ('CXMT', '중국 허페이', 'HEFEI', ['LPRR']),
    ('CXMT', '중국 베이징', 'BEIJING', ['LPRR']),
    ('ATST', '타이싱', 'TAIXING', ['LPRR']),
    ('CHJS', '중국 청두', 'CHENGDU', ['LPO']),
    ('K', 'K社', 'K', ['RTH2']),
    ('SST', 'S&S Tech', 'MAIN', ['RTP600']),
  ];

  static const Map<String, String> _customerCodeToId = {
    'SEC': 'cust_sec',
    'SKH': 'cust_skh',
    'CXMT': 'cust_cxmt',
    'JHICC': 'cust_jhicc',
    'SST': 'cust_sst',
    'SCS': 'cust_scs',
    'ATST': 'cust_atst',
    'CHJS': 'cust_chjs',
    'K': 'cust_k',
  };

  /// 설비군 코드 → 화면에 보여줄 표시 이름.
  ///
  /// [요청 반영] RPNA/RPNA(1CH)/RPNA(2CH)로 나뉘어 있던 설비군을 RPNA
  /// 하나로 통일하고, RTH2(1CH)는 RTH2로 단순화했다. SP/DGS 설비군은
  /// 요청에 따라 완전히 제거했다(해당 설비군만 있던 SEC/16L, SKH/P&T6
  /// 사이트는 _siteGroupMap에서 그룹 목록만 비우거나 LR로 대체).
  static const Map<String, String> _groupDisplayNames = {
    'LR': 'LR',
    'LR2': 'LR2',
    'LR3': 'LR3',
    'LPRR': 'LPRR',
    'LPO': 'LPO',
    'MP': 'MP',
    'MPn': 'MPn',
    'RPNA': 'RPNA',
    'RPA2': 'RPA2',
    'RTH2': 'RTH2',
    'RTP600': 'RTP600',
  };

  static String _groupId(String code) => 'grp_${code.toLowerCase()}';
  static String _siteId(String customerCode, String siteCode) =>
      'site_${customerCode.toLowerCase()}_${siteCode.toLowerCase()}';

  static List<Site> sites() {
    final seen = <String>{};
    final result = <Site>[];
    for (final (custCode, siteName, siteCode, _) in _siteGroupMap) {
      final id = _siteId(custCode, siteCode);
      if (!seen.add(id)) continue; // 동일 사이트가 매핑표에 중복 등장해도 1개만 생성
      result.add(
        Site(
          id: id,
          customerId: _customerCodeToId[custCode]!,
          name: siteName,
          code: siteCode,
        ),
      );
    }
    return result;
  }

  static List<EquipGroup> equipGroups() {
    final seen = <String>{};
    final result = <EquipGroup>[];
    for (final (_, _, _, groupCodes) in _siteGroupMap) {
      for (final gc in groupCodes) {
        final id = _groupId(gc);
        if (!seen.add(id)) continue;
        result.add(EquipGroup(id: id, name: _groupDisplayNames[gc]!, code: gc));
      }
    }
    return result;
  }

  /// 매핑표상의 각 (사이트, 설비군) 조합이 "이 사이트에 이 설비군이 존재한다"는
  /// 사실을 나타내도록 placeholder 설비 호기를 1대씩 생성한다. 현재 데이터
  /// 모델에서는 Site↔EquipGroup 관계가 EquipUnit을 거쳐 간접 계산되므로
  /// (DataService.groupsForSite), 실제 일련번호 정보가 없는 조합도 호기
  /// 데이터 없이는 홈 화면 드롭다운에 노출되지 않는다. serialNo는 "등록
  /// 대기"로 표시해 실제 설비호기 정보가 아직 입력되지 않았음을 명확히 한다.
  /// 기존 데모용 실제 호기(eq_1~eq_4, 특히 eq_4는 테스트/관리자 데모 세션에서
  /// 하드코딩 참조됨)는 절대 변경하지 않는다.
  static List<EquipUnit> equipUnits() {
    final result = <EquipUnit>[
      EquipUnit(
        id: 'eq_1',
        customerId: 'cust_sec',
        siteId: 'site_sec_p3d',
        groupId: 'grp_lr',
        serialNo: 'SKRT211013',
        location: '1호기',
        customerModel: 'P3D',
      ),
      EquipUnit(
        id: 'eq_2',
        customerId: 'cust_sec',
        siteId: 'site_sec_p3d',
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
        siteId: 'site_cxmt_hefei',
        groupId: 'grp_lprr',
        serialNo: 'SKRT2112013',
        location: '1호기',
        customerModel: 'RTP-12LPRR',
      ),
    ];
    // eq_1~eq_4가 이미 점유한 (site, group) 조합은 placeholder를 또 만들지
    // 않는다(중복 방지). eq_1/eq_2는 SEC/P3D/LR, eq_3는 SKH/M16/MP,
    // eq_4는 CXMT/허페이/LPRR을 이미 커버한다.
    final covered = <String>{
      'site_sec_p3d|grp_lr',
      'site_skh_m16|grp_mp',
      'site_cxmt_hefei|grp_lprr',
    };
    for (final (custCode, _, siteCode, groupCodes) in _siteGroupMap) {
      final siteId = _siteId(custCode, siteCode);
      for (final gc in groupCodes) {
        final groupId = _groupId(gc);
        final key = '$siteId|$groupId';
        if (!covered.add(key)) continue;
        result.add(
          EquipUnit(
            id: 'eq_${key.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '_')}',
            customerId: _customerCodeToId[custCode]!,
            siteId: siteId,
            groupId: groupId,
            serialNo: '등록 대기',
            location: '',
            customerModel: '',
          ),
        );
      }
    }
    return result;
  }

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

  /// LR 양식(KORONA RTP-12LR INSPECTION CHECK SHEET)의 개정 이력.
  /// 원본 문서 2페이지 History 표(Rev. E00~E12)를 그대로 반영.
  static List<RevisionEntry> _lrRevisionHistory() => [
    RevisionEntry(
      revNo: 'Rev. E00',
      content:
          '제본 방식 변경, History 추가, S/W 검수 항목 추가, 항목 명칭 변경, DSP Firmware Ver. Check 기준 삽입',
      date: '2024.03.26',
      author: '송상현',
    ),
    RevisionEntry(
      revNo: 'Rev. E01',
      content: '[Process Test]측에 Particle Test 항목 추가',
      date: '2024.05.07',
      author: '송상현',
    ),
    RevisionEntry(
      revNo: 'Rev. E02',
      content:
          'Process 항목 内 Cold Cycle 삭제(미실시 항목), Hot Cycle 매수 변경(200 -> 100)',
      date: '2025.02.12',
      author: '송상현',
    ),
    RevisionEntry(
      revNo: 'Rev. E03',
      content:
          '2.37 TM Wafer Sensor Position Check / 2.38 TM Robot Parameter Check 항목 추가 및 내부 Ref. 값 입력 Update',
      date: '2025.03.21',
      author: '정원우',
    ),
    RevisionEntry(
      revNo: 'Rev. E04',
      content:
          'Particle Management Action (4.4 신규 항목 추가) / Particle Test: Clean Booth 적용 명시, SPEC 추가 (4.5 내용 수정)',
      date: '2025.05.27',
      author: '정원우',
    ),
    RevisionEntry(
      revNo: 'Rev. E05',
      content:
          '품질팀 Double Check 6항목 검수 확인란 추가 (Maglev Cal., BlackBody Cal., Robot Teaching, Response Cal., RTC, Hot Cycle)',
      date: '2025.06.19',
      author: '정원우',
    ),
    RevisionEntry(
      revNo: 'Rev. E06',
      content:
          '4.4 Particle Management Actions 11번 항목: Particle 방지 목적 Cleaning 상세 작업 추가',
      date: '2025.09.08',
      author: '정원우',
    ),
    RevisionEntry(
      revNo: 'Rev. E07',
      content: '2.11 K-Maglev Check: Rotor 가속 시간 항목 추가 Update',
      date: '2025.12.23',
      author: '정원우',
    ),
    RevisionEntry(
      revNo: 'Rev. E08',
      content: '2.18 Lamp Schematic 추가 및 실물 사진 추가 Update',
      date: '2026.01.06',
      author: '소재훈',
    ),
    RevisionEntry(
      revNo: 'Rev. E09',
      content: '케이블 곡률 반경 내용 수정(20배경 -> 6배경 이상) (1.6항목)',
      date: '2026.01.12',
      author: '조성진',
    ),
    RevisionEntry(
      revNo: 'Rev. E10',
      content: '2.4 Regulator Leak Check 항목 추가 / 기존 항목 순번 조정',
      date: '2026.02.02',
      author: '정원우',
    ),
    RevisionEntry(
      revNo: 'Rev. E11',
      content: '2.2 He Leak Check SPEC 수정/ 기존 항목 강화',
      date: '2026.04.02',
      author: '소재훈',
    ),
    RevisionEntry(
      revNo: 'Rev. E12',
      content: '2.16 Response Calibration Check Emissivity 최종 측정 항목 추가',
      date: '2026.06.04',
      author: '정원우',
    ),
  ];

  /// Load Lock Robot(LR) 설비군 전용 검사 템플릿 세트
  ///
  /// 원본 문서: KORONA RTP-12LR INSPECTION CHECK SHEET (SEC/P4D Site,
  /// Rev.E12/2026.06, 73페이지) 기준 1.1~1.10(PART I 외관검사),
  /// 2.1~2.40(PART II H/W), PART III S/W, PART IIII Process Test
  /// (Cold Cycle 삭제/Hot Cycle 100매 반영, Rev.E02), PART IIIII Wire
  /// Connection Check, PART IIIIII Elec Setting/Jumper Check 전체 반영.
  static InspectionTemplateSet lrTemplateSet() {
    final items = <InspectionItemTemplate>[
      // ===== PART I 외관 검사 =====
      _tableItem(
        id: 'lr_1_1_sticker',
        order: 1,
        title: '1.1 Sticker 부착 확인 (OK / NG)',
        shortTitle: 'Sticker 확인',
        description: '각 모듈 명판/Sticker의 정위치 부착 여부를 확인하세요.',
        rows: [
          _okRow('EFEM', '정 위치', true),
          _okRow('TM', '정 위치', true),
          _okRow('PM', '정 위치'),
          _okRow('Gas Box', '정 위치'),
          _okRow('MPD', '정 위치'),
        ],
        referenceImageUrls: const [
          'assets/reference/sticker_efem_front.jpg',
          'assets/reference/sticker_efem_side.jpg',
          'assets/reference/sticker_pm_gasbox.jpg',
          'assets/reference/sticker_pm_front.jpg',
          'assets/reference/sticker_mpd_front.jpg',
          'assets/reference/sticker_mpd_side.jpg',
          'assets/reference/sticker_nameplate.jpg',
        ],
        referenceImageLabels: const [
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
        id: 'lr_1_2_imark',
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
        referenceImageUrls: const [
          'assets/reference/imark_heater_side.jpg',
          'assets/reference/imark_chamber_bottom1.jpg',
          'assets/reference/imark_chamber_bottom2.jpg',
          'assets/reference/imark_ground.jpg',
          'assets/reference/imark_cp_inlet.jpg',
          'assets/reference/imark_heater_cylinder.jpg',
          'assets/reference/imark_heater_clamp1.jpg',
          'assets/reference/imark_heater_clamp2.jpg',
          'assets/reference/imark_mc_inlet1.jpg',
          'assets/reference/imark_door_sensor1.jpg',
          'assets/reference/imark_mc_inlet2.jpg',
          'assets/reference/imark_mccb_inlet.jpg',
          'assets/reference/imark_stator.jpg',
          'assets/reference/imark_door_sensor2.jpg',
          'assets/reference/imark_pneumatic_tube.jpg',
        ],
        referenceImageLabels: const [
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
        id: 'lr_1_3_cover',
        order: 3,
        title: '1.3 Cover류 부착 확인 (OK / NG)',
        shortTitle: 'Cover 부착',
        description:
            'Frame에 고정하는 각 Cover의 고정볼트의 체결상태 확인.\n'
            '1. 고정Tap마모에 의한 체결불량은 없는가?\n'
            '2. 볼트 미 체결로 비어있는 홀은 없는가?',
        rows: [
          _okRow('EFEM', '설명 참조', true),
          _okRow('TM', '설명 참조', true),
          _okRow('PM', '설명 참조'),
          _okRow('MPD', '설명 참조'),
        ],
        // [원본 PDF 재확인] LR Inspection Check Sheet.pdf 9페이지 사진_1~5를
        // 실제로 렌더링해 대조한 결과, 사진 순서는 EFEM/TM/PM/MPD/Gas Box
        // 순서로 되어 있었다(파일명과 실제 내용이 어긋나 있었을 뿐 순서 자체는
        // 맞음). 체크 항목(EFEM/TM/PM/MPD)과 일치하도록 라벨만 수정한다.
        referenceImageUrls: const [
          'assets/reference/cover_efem.jpg',
          'assets/reference/cover_pm1.jpg',
          'assets/reference/cover_tm.jpg',
          'assets/reference/cover_pm2.jpg',
          'assets/reference/cover_mpd.jpg',
        ],
        referenceImageLabels: const [
          'EFEM',
          'TM',
          'PM',
          'MPD',
          'Gas Box',
        ],
      ),
      _tableItem(
        id: 'lr_1_4_paint',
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
          _okRow('EFEM', '설명 참조', true),
          _okRow('TM', '설명 참조', true),
          _okRow('PM', '설명 참조'),
          _okRow('MPD', '설명 참조'),
        ],
        referenceImageUrls: const [
          'assets/reference/paint_pm_front.jpg',
          'assets/reference/paint_pm_side.jpg',
          'assets/reference/paint_mpd_front.jpg',
        ],
        referenceImageLabels: const ['PM Front', 'PM Side', 'MPD Front'],
      ),
      _tableItem(
        id: 'lr_1_5_label',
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
        referenceImageUrls: const [
          'assets/reference/label_cp_line.jpg',
          'assets/reference/label_signal_cable.jpg',
          'assets/reference/label_gn2_flowmeter.jpg',
          'assets/reference/label_gas_line.jpg',
          'assets/reference/label_pcw_flowmeter.jpg',
          'assets/reference/label_fan.jpg',
        ],
        referenceImageLabels: const [
          'CP 공압 Line',
          'Signal Cable',
          'GN2 Flowmeter',
          'Gas Line',
          'PCW 유량계',
          'Fan',
        ],
      ),
      _tableItem(
        id: 'lr_1_6_cable',
        order: 6,
        title: '1.6 Cable 고정상태 확인 (OK / NG)',
        shortTitle: 'Cable 고정',
        description:
            '설명)\n'
            '1. 케이블 지름의 6배 원 이상으로 설치(광케이블의 경우 20배 이상)\n'
            '2. 케이블 묶는 강도의 적정여부 - 난 연성재질(파란색): 고온이나 내압이 요구되는 Cable류\n'
            '3. 강/약전 Cable 분리 정리(약전: AC 48V이하); AC, DC, Signal 별도 분리\n'
            '4. 설비 내 말아놓지 않고 Cable 최적화 적용되어야 함',
        rows: [
          _okRow('Cable 고정도', '설명 참조'),
          _okRow('Cable 곡률반경', '설명 참조'),
          _okRow('Cable 분리 정리', '설명 참조'),
          _okRow('Cable 길이 최적화 시공', '설명 참조'),
        ],
        referenceImageUrls: const [
          'assets/reference/cable_fixation.jpg',
          'assets/reference/cable_length_optimize.jpg',
          'assets/reference/cable_bend_radius.jpg',
          'assets/reference/cable_separation.jpg',
        ],
        referenceImageLabels: const [
          'Cable 고정도',
          '길이 최적화 시공',
          'Cable 곡률반경',
          'Cable 분리 정리',
        ],
      ),
      _tableItem(
        id: 'lr_1_7_processkit',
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
        // 고정 참고사진(합격 시편) - 원본 그대로 삽입, 촬영 슬롯 아님
        referenceImageUrls: const [
          'assets/reference/processkit_edge_ring_pass_1.jpg',
          'assets/reference/processkit_edge_ring_pass_2.jpg',
        ],
        referenceImageLabels: const ['합격 시편', '합격 시편'],
        // Edge Ring 실측 촬영 슬롯 (PM1/PM2/PM3)
        photos: const ['Edge Ring PM1', 'Edge Ring PM2', 'Edge Ring PM3'],
      ),
      InspectionItemTemplate(
        id: 'lr_1_8_heaterblock',
        order: 8,
        title: '1.8 Heater Block 가공 측정 확인 (OK / NG)',
        shortTitle: 'Heater Block',
        type: InspectionItemType.measurement,
        description:
            '①~⑫ 12개 포인트를 순서대로 측정하여 입력하세요. '
            '측정 결과지를 사진으로 첨부하면 숫자를 자동으로 인식하여 '
            '입력을 도와줍니다 (모바일 앱에서만 지원, Web 미리보기는 미지원).',
        measurementTabs: [
          MeasurementTabTemplate(
            tabName: 'PM1',
            pointCount: 12,
            specMin: 15.75,
            specMax: 15.80,
            specLabel: 'Spec : 15.8mm (0/-0.05mm) (15.75mm~15.80mm)',
            referenceImageUrl: 'assets/reference/heater_block_pm1.jpg',
          ),
          MeasurementTabTemplate(
            tabName: 'PM2',
            pointCount: 12,
            specMin: 15.75,
            specMax: 15.80,
            specLabel: 'Spec : 15.8mm (0/-0.05mm) (15.75mm~15.80mm)',
            referenceImageUrl: 'assets/reference/heater_block_pm2.jpg',
          ),
          MeasurementTabTemplate(
            tabName: 'PM3',
            pointCount: 12,
            specMin: 15.75,
            specMax: 15.80,
            specLabel: 'Spec : 15.8mm (0/-0.05mm) (15.75mm~15.80mm)',
            referenceImageUrl: 'assets/reference/heater_block_pm3.jpg',
          ),
        ],
      ),
      InspectionItemTemplate(
        id: 'lr_1_9_clampring',
        order: 9,
        title: '1.9 Clamp Ring 가공 측정 확인 (OK/NG)',
        shortTitle: 'Clamp Ring 측정',
        type: InspectionItemType.measurement,
        description: '①~⑫ 12개 포인트를 순서대로 측정하여 입력하세요.',
        measurementTabs: [
          MeasurementTabTemplate(
            tabName: 'PM1',
            pointCount: 12,
            specMin: 14.95,
            specMax: 15.00,
            specLabel: 'Spec : 14.9mm +0.1 +0.05 (14.95mm~15.00mm)',
            referenceImageUrl: 'assets/reference/clampring_pm1.jpg',
          ),
          MeasurementTabTemplate(
            tabName: 'PM2',
            pointCount: 12,
            specMin: 14.95,
            specMax: 15.00,
            specLabel: 'Spec : 14.9mm +0.1 +0.05 (14.95mm~15.00mm)',
            referenceImageUrl: 'assets/reference/clampring_pm2.jpg',
          ),
          MeasurementTabTemplate(
            tabName: 'PM3',
            pointCount: 12,
            specMin: 14.95,
            specMax: 15.00,
            specLabel: 'Spec : 14.9mm +0.1 +0.05 (14.95mm~15.00mm)',
            referenceImageUrl: 'assets/reference/clampring_pm3.jpg',
          ),
        ],
      ),
      _tableItem(
        id: 'lr_1_10_photo5d',
        order: 10,
        title: '1.10 5D 사진 확인',
        shortTitle: '5D 사진',
        description: 'EFEM/TM/PM/MPD 각 모듈의 정면·후면·측면·상단·대각선 5방향 사진을 촬영하세요.',
        columns: const ['정면', '후면', '측면', '상단', '대각선'],
        rows: [
          _okRow('EFEM', '사진 참조'),
          _okRow('TM', '사진 참조'),
          _okRow('PM', '사진 참조'),
          _okRow('MPD', '사진 참조'),
        ],
        photos: const [
          'EFEM 정면',
          'EFEM 후면',
          'EFEM 측면',
          'EFEM 상단',
          'EFEM 대각선',
          'TM 정면',
          'TM 후면',
          'TM 측면',
          'TM 상단',
          'TM 대각선',
          'PM 정면',
          'PM 후면',
          'PM 측면',
          'PM 상단',
          'PM 대각선',
          'MPD 정면',
          'MPD 후면',
          'MPD 측면',
          'MPD 상단',
          'MPD 대각선',
        ],
      ),

      // ===== PART II H/W =====
      _tableItem(
        id: 'lr_2_1_pressure',
        order: 11,
        title: '2.1 Pressure Control Test (Vacuum Mode), Unit: Torr',
        shortTitle: 'Pressure Control',
        rows: [
          _numRow(
            'Foreline Pressure',
            spec: '<9.00e-3 Torr',
            max: 9.00e-3,
            unit: 'Torr',
          ),
          _numRow(
            '5 Torr',
            spec: '<±0.1 Torr',
            min: 4.9,
            max: 5.1,
            unit: 'Torr',
          ),
          _numRow(
            '10 Torr',
            spec: '<±0.1 Torr',
            min: 9.9,
            max: 10.1,
            unit: 'Torr',
          ),
          _numRow(
            '760 Torr',
            spec: '<±0.1 Torr',
            min: 759.9,
            max: 760.1,
            unit: 'Torr',
          ),
          _numRow('CH Base Pressure', spec: '<15mTorr', max: 15, unit: 'mTorr'),
          _numRow(
            'Heater Base Pressure',
            spec: '<1.5e-1Torr',
            max: 1.5e-1,
            unit: 'Torr',
          ),
        ],
      ),
      _tableItem(
        id: 'lr_2_2_heleak',
        order: 12,
        title: '2.2 He Leak Check',
        shortTitle: 'He Leak',
        description:
            '각 Check Point를 OK/NG/N-A로 판정하고, 아래 표에 PM1/PM2/PM3의 '
            'Pre(작업 전)·Post(작업 후) 사진을 각각 첨부하세요.',
        footnote: '※ 각 Point 별 1분동안 He 살포 후 변화가 없어야 됨.',
        rows: [
          _okRow('Heater Block', '≥ 1x10E-8 Pa·m3/s'),
          _okRow('Chamber', '≥ 1x10E-8 Pa·m3/s'),
          _okRow('Gas Line', '≥ 1x10E-8 Pa·m3/s'),
          _okRow('Gas Box', '≥ 1x10E-8 Pa·m3/s'),
          _okRow('Foreline', '≥ 1x10E-8 Pa·m3/s'),
        ],
        photos: const [
          'PM1 Pre',
          'PM1 Post',
          'PM2 Pre',
          'PM2 Post',
          'PM3 Pre',
          'PM3 Post',
        ],
      ),
      _tableItem(
        id: 'lr_2_3_pmgasboxleak',
        order: 13,
        title: '2.3 PM & Gas Box Leak Check, Unit: mTorr',
        shortTitle: 'PM/GasBox Leak',
        rows: [
          _numRow(
            'Heater (Vac)',
            spec: '≤100mTorr/min',
            max: 100,
            unit: 'mTorr/min',
          ),
          _numRow(
            'Chamber (Vac)',
            spec: '≤2mTorr/min',
            max: 2,
            unit: 'mTorr/min',
          ),
          _numRow(
            'Chamber (ATM)',
            spec: '≥50mTorr/min',
            min: 50,
            unit: 'mTorr/min',
          ),
          // 원본 문서 스펙 "≤CH Leak Rate"는 같은 표의 'Chamber (Vac)' 행에서
          // 측정한 값(스펙 상한 2mTorr/min) 이하여야 한다는 상대 기준이며,
          // 현재 데이터 모델은 행 간 참조를 지원하지 않아 절대값으로 표현할 수
          // 없다. 실사용 시 판정이 항상 미판정(공백)으로 남는 문제를 막기 위해
          // 'Chamber (Vac)' 스펙 상한(2mTorr/min)을 대체 기준으로 적용한다.
          // 표시 문구(specText)는 원본 그대로 "≤CH Leak Rate"를 유지한다.
          _numRow('Gas Box', spec: '≤CH Leak Rate', max: 2, unit: 'mTorr/min'),
          _numRow(
            'N2 (50SLM) N/O',
            spec: '≤CH Leak Rate',
            max: 2,
            unit: 'mTorr/min',
          ),
          _numRow(
            'N2 (50SLM)',
            spec: '≤CH Leak Rate',
            max: 2,
            unit: 'mTorr/min',
          ),
          _numRow(
            'N2 (30SLM)',
            spec: '≤CH Leak Rate',
            max: 2,
            unit: 'mTorr/min',
          ),
          _numRow(
            'O2 (50SLM)',
            spec: '≤CH Leak Rate',
            max: 2,
            unit: 'mTorr/min',
          ),
          _numRow(
            'O2 (3SLM)',
            spec: '≤CH Leak Rate',
            max: 2,
            unit: 'mTorr/min',
          ),
          _numRow(
            'N2 (30SLM)',
            spec: '≤CH Leak Rate',
            max: 2,
            unit: 'mTorr/min',
          ),
          _numRow(
            'H2 (30SLM)',
            spec: '≤CH Leak Rate',
            max: 2,
            unit: 'mTorr/min',
          ),
          _numRow(
            'H2 (5.5SLM)',
            spec: '≤CH Leak Rate',
            max: 2,
            unit: 'mTorr/min',
          ),
          _numRow(
            'N2 (50SLM)',
            spec: '≤CH Leak Rate',
            max: 2,
            unit: 'mTorr/min',
          ),
        ],
      ),
      _tableItem(
        id: 'lr_2_4_regulator_leak',
        order: 14,
        title: '2.4 Regulator Leak Check',
        shortTitle: 'Regulator Leak',
        description:
            'SPEC: MFC 0SLM Setting 및 Regulator 압력을 50 psig 설정 후 Manual Valve를 잠그고 '
            'Gui 상 나타난 압력 변화 값(Δ)',
        rows: [
          _numRow('N2 (50SLM) N/O', spec: '≤0.3 psig', max: 0.3, unit: 'psig'),
          _numRow('N2 (50SLM)', spec: '≤0.3 psig', max: 0.3, unit: 'psig'),
          _numRow('N2 (31SLM)', spec: '≤0.3 psig', max: 0.3, unit: 'psig'),
          _numRow('O2 (50SLM)', spec: '≤0.3 psig', max: 0.3, unit: 'psig'),
          _numRow('N2 (30SLM)', spec: '≤0.3 psig', max: 0.3, unit: 'psig'),
          _numRow('N2 (50SLM)', spec: '≤0.3 psig', max: 0.3, unit: 'psig'),
        ],
        gasRowEditable: true,
      ),
      _tableItem(
        id: 'lr_2_4_tmll',
        order: 15,
        title: '2.5 TM & LL Leak Test, Unit: mTorr',
        shortTitle: 'TM/LL Leak',
        columns: const ['TM', 'LLA', 'LLB'],
        rows: [
          _numRow('TM & LL', spec: '≤2mTorr/min', max: 2, unit: 'mTorr/min'),
        ],
      ),
      _tableItem(
        id: 'lr_2_6_gasflow',
        order: 16,
        title: '2.6 Gas Flow Test, Unit: slm',
        shortTitle: 'Gas Flow',
        description:
            'PM1/PM2/PM3 각각 0% / 50% / 100% 유량 값을 입력하세요. (Set값 대비 ±1%, 0%는 0±0.5 허용)',
        columns: const [
          'PM1 0%',
          'PM1 50%',
          'PM1 100%',
          'PM2 0%',
          'PM2 50%',
          'PM2 100%',
          'PM3 0%',
          'PM3 50%',
          'PM3 100%',
        ],
        rows: [
          _gasFlowRow('N2 (50SLM) N/O', 50),
          _gasFlowRow('N2 (50SLM)', 50),
          _gasFlowRow('N2 (31SLM)', 31),
          _gasFlowRow('O2 (50SLM)', 50),
          _gasFlowRow('N2 (30SLM)', 30),
          _gasFlowRow('N2 (50SLM)', 50),
        ],
        gasRowEditable: true,
      ),
      _tableItem(
        id: 'lr_2_7_mfc_sn',
        order: 17,
        title: '2.7 MFC Serial Number Check',
        shortTitle: 'MFC S/N',
        checkPointColumnHeader: 'MFC',
        hideSpecColumn: true,
        columns: const ['Maker', 'P/N', 'S/N'],
        rows: [
          _mfcSnRow('L/L N2 (50SLM)'),
          _mfcSnRow('TM N2 (30SLM)'),
          ..._lrMfcSnChannelRows('CH#A', 0),
          ..._lrMfcSnChannelRows('CH#B', 1),
          ..._lrMfcSnChannelRows('CH#C', 2),
        ],
      ),
      _tableItem(
        id: 'lr_2_7_pcw_gn2',
        order: 18,
        title: '2.8 PCW / GN2 Turn-On & Flowrate Check',
        shortTitle: 'PCW/GN2',
        rows: [
          _numRow('Heat', spec: '30~50LPM', min: 30, max: 50, unit: 'LPM'),
          _numRow(
            'Chamber Wall',
            spec: '10~30LPM',
            min: 10,
            max: 30,
            unit: 'LPM',
          ),
          _numRow(
            'Base Plate',
            spec: '10~20LPM',
            min: 10,
            max: 20,
            unit: 'LPM',
          ),
          _numRow('GN2', spec: '≥4bar', min: 4, unit: 'bar'),
        ],
      ),
      _tableItem(
        id: 'lr_2_8_lifter',
        order: 19,
        title: '2.9 Wafer Lifter Up/Down Test',
        shortTitle: 'Wafer Lifter',
        rows: [
          _okRow('Pin Up position', 'Base plate 기준 22.5±1mm'),
          _numRow('Pin Up', spec: '≤5sec', max: 5, unit: 'sec'),
          _numRow('Pin Down', spec: '≤3sec', max: 3, unit: 'sec'),
          _okRow('Vibration', '없 음'),
          _okRow('Wafer Slip', '없 음'),
          _okRow('Up/Down Test', '10회'),
          TableRowTemplate(
            label: 'Lift Pin Type',
            specText: 'S05802P-0018H',
            merged: true,
          ),
        ],
      ),
      _tableItem(
        id: 'lr_2_9_orifice',
        order: 20,
        title: '2.10 Orifice 적용 유무 확인',
        shortTitle: 'Orifice',
        rows: [
          TableRowTemplate(
            label: 'Maglev Purge',
            specText: 'Φ0.3 / 2ea',
            referenceImageUrls: const [
              'assets/reference/orifice_maglev_purge.jpg',
            ],
          ),
          TableRowTemplate(
            label: 'Gas Injector',
            specText: 'Φ0.6 / 1ea',
            referenceImageUrls: const [
              'assets/reference/orifice_final_valve.jpg',
            ],
          ),
          TableRowTemplate(
            label: 'Heater Exhaust',
            specText: 'Φ2 / 2ea',
            referenceImageUrls: const [
              'assets/reference/orifice_heater_exhaust.jpg',
            ],
          ),
          TableRowTemplate(
            label: 'O2 Analyzer (Option 항목/ VCR Type)',
            specText: 'Φ0.3 / 1ea',
            referenceImageUrls: const [
              'assets/reference/orifice_o2_analyzer.jpg',
            ],
          ),
        ],
      ),
      _tableItem(
        id: 'lr_2_10_apc_sn',
        order: 21,
        title: '2.11 APC Serial Number Check',
        shortTitle: 'APC S/N',
        hideSpecColumn: true,
        rows: [
          TableRowTemplate(
            label: 'APC VALVE',
            cellKind: CellKind.text,
            makerLabel: 'MKS',
            modelLabel: 'T3BIB-34610',
          ),
        ],
      ),
      _tableItem(
        id: 'lr_2_11_maglev',
        order: 22,
        title: '2.12 K-Maglev Check (1) - 기본 항목',
        shortTitle: 'K-Maglev 기본',
        description: 'Maglev Controller/Stator/SCB 기본 신호 및 S/N 확인.',
        // 요청: Check Point 항목명(예: "SCB Signal Check (Analogue)")이
        // 두 줄로 줄바꿈되지 않고 한 줄에 다 보이도록 라벨 열 폭을 넓힌다.
        labelColumnScale: 1.9,
        rows: [
          _okRow('Stator Alignment 상태', '측면 밀착 유/무'),
          _numRow(
            'SCB Signal Check (Analogue)',
            spec: 'DC 4.8V~6.9V',
            min: 4.8,
            max: 6.9,
            unit: 'V',
          ),
          _numRow(
            'SCB Signal Check (HA Duty)',
            spec: '50%±2%',
            min: 48,
            max: 52,
            unit: '%',
          ),
          _numRow(
            'SCB Signal Check (HB Duty)',
            spec: '50%±2%',
            min: 48,
            max: 52,
            unit: '%',
          ),
          _numRow(
            'SCB Signal Check (HC Duty)',
            spec: '50%±2%',
            min: 48,
            max: 52,
            unit: '%',
          ),
          _textRow('Controller Serial Number'),
          _textRow('Stator Serial Number'),
          _textRow('SCB Serial Number'),
          _textRow('Firmware Version'),
        ],
        referenceImageUrls: const [
          'assets/reference/maglev_stator_align.jpg',
          'assets/reference/maglev_scb_check.jpg',
        ],
        referenceImageLabels: const [
          'Stator Align',
          'SCB Check',
        ],
      ),
      _tableItem(
        id: 'lr_2_11a_maglev_gain_check',
        order: 23,
        title: '2.12 K-Maglev Check (2) - Maglev 부상 Gain Check',
        shortTitle: 'K-Maglev Gain',
        description:
            '전용 소프트웨어 Gain 화면(붉은색 텍스트 대조)으로 각 파라미터 값을 확인하세요. '
            '1~14번은 지정 값 일치 여부(OK/NG), 15~20번은 측정값 범위를 확인합니다.',
        rows: [
          _okRow('Gain Check 1', '2.8'),
          _okRow('Gain Check 2', '0.00005'),
          _okRow('Gain Check 3', '0.5 / 0.25'),
          _okRow('Gain Check 4', '0'),
          _okRow('Gain Check 5', '2.0'),
          _okRow('Gain Check 6', '0.0001'),
          _okRow('Gain Check 7', '160'),
          _okRow('Gain Check 8', '120'),
          _okRow('Gain Check 9', '100'),
          _okRow('Gain Check 10', '110'),
          _okRow('Gain Check 11', '100'),
          _okRow('Gain Check 12', '110'),
          _okRow('Gain Check 13', '8'),
          _okRow('Gain Check 14', '512'),
          _numRow('Gain Check 15', spec: '3200~4000', min: 3200, max: 4000),
          _numRow('Gain Check 16', spec: '3200~4000', min: 3200, max: 4000),
          _numRow('Gain Check 17', spec: '3200~4000', min: 3200, max: 4000),
          _numRow('Gain Check 18', spec: '800~2000', min: 800, max: 2000),
          _numRow('Gain Check 19', spec: '800~2000', min: 800, max: 2000),
          _numRow('Gain Check 20', spec: '800~2000', min: 800, max: 2000),
        ],
        referenceImageUrls: const [
          'assets/reference/maglev_levitation_gain_check.jpg',
        ],
        referenceImageLabels: const [
          'Maglev 부상 Gain Check',
        ],
      ),
      _tableItem(
        id: 'lr_2_11b_maglev_motor_gain',
        order: 24,
        title: '2.12 K-Maglev Check (3) - Maglev Motor Gain Check',
        shortTitle: 'K-Maglev Motor Gain',
        description: '전용 소프트웨어 Motor Gain 화면으로 값 일치 여부를 확인하세요.',
        rows: [
          _okRow('Motor Gain Check 1', '50'),
          _okRow('Motor Gain Check 2', '50'),
          _okRow('Motor Gain Check 3', '20'),
          _okRow('Motor Gain Check 4', '60'),
          _okRow('Motor Gain Check 5', '1000'),
          _okRow('Motor Gain Check 6', '1000'),
          _okRow('Motor Gain Check 7', '200'),
          _okRow('Motor Gain Check 8', '130000'),
          _okRow('Motor Gain Check 9', '100'),
          _okRow('Maglev Phase Angle set Check', 'Angle 300'),
        ],
        referenceImageUrls: const [
          'assets/reference/maglev_motor_gain_check.jpg',
          'assets/reference/maglev_phase_angle_set_check.jpg',
        ],
        referenceImageLabels: const [
          'Maglev Motor Gain Check',
          'Maglev Phase Angle Set Check',
        ],
      ),
      _tableItem(
        id: 'lr_2_11c_maglev_hall_optimize',
        order: 25,
        title: '2.12 K-Maglev Check (4) - Maglev Hall Optimize Option Check',
        shortTitle: 'K-Maglev Hall Optimize',
        description: '전용 소프트웨어 Hall Optimize Option 화면으로 값 일치 여부를 확인하세요.',
        rows: [
          _okRow('Hall Optimize 1', '50'),
          _okRow('Hall Optimize 2', '20'),
          _okRow('Hall Optimize 3', '5'),
          _okRow('Hall Optimize 4', '1500'),
          _okRow('Hall Optimize 5', '1600'),
          _okRow('Hall Optimize 6', '13000'),
          _okRow('Hall Optimize 7', '50'),
          _okRow('Hall Optimize 8', '10'),
          _okRow('Hall Optimize 9', '20'),
          _okRow('Hall Optimize 10', '1'),
          _okRow('Hall Optimize 11', '50'),
          _okRow('Hall Optimize 12', '16'),
          _okRow('Hall Optimize 13', '1'),
        ],
        referenceImageUrls: const [
          'assets/reference/maglev_hall_optimize_option.jpg',
        ],
        referenceImageLabels: const [
          'Maglev Hall Optimize Option',
        ],
      ),
      _tableItem(
        id: 'lr_2_11d_maglev_xyz_sensor',
        order: 26,
        title: '2.12 K-Maglev Check (5) - Maglev X,Y,Z Sensor Check',
        shortTitle: 'K-Maglev XYZ Sensor',
        rows: [
          _okRow('Rotor Direction', 'CCW'),
          _numRow(
            'Rotor Parking (X)',
            spec: '±0.500 이하',
            min: -0.5,
            max: 0.5,
            unit: 'mm',
          ),
          _numRow(
            'Rotor Parking (Y)',
            spec: '±0.500 이하',
            min: -0.5,
            max: 0.5,
            unit: 'mm',
          ),
          _numRow(
            'Rotor Parking (Z)',
            spec: '±0.500 이하',
            min: -0.5,
            max: 0.5,
            unit: 'mm',
          ),
          _numRow(
            'Rotor HOME (X)',
            spec: '±0.030 이하',
            min: -0.03,
            max: 0.03,
            unit: 'mm',
          ),
          _numRow(
            'Rotor HOME (Y)',
            spec: '±0.030 이하',
            min: -0.03,
            max: 0.03,
            unit: 'mm',
          ),
          _numRow(
            'Rotor HOME (Z)',
            spec: '±0.030 이하',
            min: -0.03,
            max: 0.03,
            unit: 'mm',
          ),
          _numRow('Rotor 가속 시간', spec: '8sec', max: 8, unit: 'sec'),
          _numRow('Rotor 정 정지', spec: '6.5sec 이하', max: 6.5, unit: 'sec'),
          _okRow('Rotor RPM', '240RPM'),
        ],
        referenceImageUrls: const [
          'assets/reference/maglev_xyz_sensor_check.jpg',
        ],
        referenceImageLabels: const [
          'Maglev X,Y,Z Sensor Check',
        ],
      ),
      _tableItem(
        id: 'lr_2_11e_maglev_param_setting',
        order: 27,
        title: '2.12 K-Maglev Check (6) - Parameter Setting Check',
        shortTitle: 'K-Maglev Param Setting',
        description: '붉은색 텍스트 값만 대조 확인하세요.',
        rows: [
          _okRow('부상Parking Para 확인', 'Sf04000,01500,15000,02000,00010;'),
          // 요청 #15: 원본 PDF를 PyMuPDF로 분석한 결과, 이 항목(페이지 24)의
          // "전류제한시간증가확인"/"MOSFET 전압 체크" 두 행에서만 SPEC 텍스트
          // 중 특정 숫자 세그먼트가 빨간색(RGB 255,0,0)으로 강조되어 있었다.
          // `{{...}}` 마커로 감싼 부분만 렌더러(PDF/Word/화면)에서 빨간색으로
          // 표시한다(lib/utils/spec_red_text.dart 참고).
          _okRow(
            '전류제한시간증가확인 (붉은색만 확인)',
            'SI {{00480}},00328,{{03000}},01000,{{00005}},00005,{{00500}},00500;',
          ),
          _okRow(
            'MOSFET 전압 체크 (붉은색만 확인)',
            '{{Sv00800}},{{06000,00010}},04999,04999,04999,05001;',
          ),
        ],
        referenceImageUrls: const [
          'assets/reference/maglev_parking_para.jpg',
          'assets/reference/maglev_current_limit_time_increase.jpg',
        ],
        referenceImageLabels: const [
          '부상 Parking Para',
          '전류제한시간증가',
        ],
      ),
      _tableItem(
        id: 'lr_2_12_baseplate',
        order: 28,
        title: '2.13 Base Plate ~ Wafer 높이 확인',
        shortTitle: 'BasePlate~Wafer',
        rows: [
          _numRow(
            'Base Plate ~ Wafer 높이',
            spec: '5.0±0.2mm',
            min: 4.8,
            max: 5.2,
            unit: 'mm',
          ),
        ],
      ),
      _tableItem(
        id: 'lr_2_13_pyro_setting',
        order: 29,
        title: '2.14 Pyrometer Setting Check (OK / NG)',
        shortTitle: 'Pyrometer Setting',
        description: '아래 참고 사진(원본)과 동일하게 설정되어 있는지 확인 후 OK/NG 판정',
        rows: [
          TableRowTemplate(
            label: 'Set up 항목',
            specText: '사진 참조',
            referenceImageUrls: const [
              'assets/reference/pyro_nickname_pm1.jpg',
              'assets/reference/pyro_setup_pyrometer1.jpg',
              'assets/reference/pyro_setup_pyrometer2_3.jpg',
              'assets/reference/pyro_setup_pyrometer5_7.jpg',
              'assets/reference/pyro_setting_advanced.jpg',
            ],
          ),
          TableRowTemplate(
            label: 'I/O Definitions',
            specText: '사진 참조',
            referenceImageUrls: const [
              'assets/reference/pyro_io_pyrometer1.jpg',
              'assets/reference/pyro_io_pyrometer235.jpg',
            ],
          ),
          TableRowTemplate(
            label: 'Cavity Factor Table',
            specText: '사진 참조',
            referenceImageUrls: const [
              'assets/reference/pyro_cavity_factor_table.jpg',
            ],
            imageNote:
                '※ 각 Pyrometer Cavity factor table을 복사하여 Excel sheet에 순서대로 '
                '붙여넣기. Excel sheet 첫 칸이 <Re-Calibration → OK>로 전환되면 Cavity '
                'factor table 정상.',
          ),
          TableRowTemplate(
            label: 'Gain Options',
            specText: '사진 참조',
            referenceImageUrls: const [
              'assets/reference/pyro_gain_options.jpg',
            ],
            imageNote:
                '※ 12MP RTN 설비의 경우, 700℃ 이하에서 가장 높은 값 설정 (예: 654℃) / '
                '12LR RTS 설비의 경우, 전체에서 가장 높은 값으로 설정 (예: 828℃)',
          ),
        ],
      ),
      _tableItem(
        id: 'lr_2_14_pyro_sn',
        order: 30,
        title: '2.15 Pyrometer Serial Number Check',
        shortTitle: 'Pyrometer S/N',
        footnote: 'Host & Firmware Ver : 1.20.20.54 / 1.19.8.03 (전체 PM 공통)',
        specColumnHeader: 'Pyro. No',
        columns: ['Serial', 'Host&Firmware Ver.'],
        // Check Point(PM)/Pyro. No 열은 좁혀서 Serial/Host&Firmware Ver.
        // 열에 더 넓은 공간을 확보한다.
        labelColumnScale: 0.55,
        specColumnScale: 0.6,
        dataColumnScale: 1.5,
        // 요청(전면 수정: 표가 세로로 길어 스크롤해야 하는 항목들에
        // PM1/PM2/PM3 탭 전환 적용): pmIndex로 PM 그룹을 지정하면
        // _pmRowsTabbedBody()가 탭으로 묶어 한 화면에 들어오게 한다.
        rows: [
          _textRow2('PM1', '1', 0),
          _textRow2('PM1', '2&3', 0),
          _textRow2('PM1', '4(5)&5(7)', 0),
          _textRow2('PM2', '1', 1),
          _textRow2('PM2', '2&3', 1),
          _textRow2('PM2', '4(5)&5(7)', 1),
          _textRow2('PM3', '1', 2),
          _textRow2('PM3', '2&3', 2),
          _textRow2('PM3', '4(5)&5(7)', 2),
        ],
      ),
      _tableItem(
        id: 'lr_2_15_blackbody',
        order: 31,
        title: '2.16 Black Body Calibration Check',
        shortTitle: 'Black Body',
        description: 'Pyro No.1~5 (Rapid Match Plus). Spec : 900℃±0.5',
        rows: [
          _numRow(
            'Pyro No.1',
            spec: '900℃±0.5',
            min: 899.5,
            max: 900.5,
            unit: '℃',
          ),
          _numRow(
            'Pyro No.2',
            spec: '900℃±0.5',
            min: 899.5,
            max: 900.5,
            unit: '℃',
          ),
          _numRow(
            'Pyro No.3',
            spec: '900℃±0.5',
            min: 899.5,
            max: 900.5,
            unit: '℃',
          ),
          _numRow(
            'Pyro No.4',
            spec: '900℃±0.5',
            min: 899.5,
            max: 900.5,
            unit: '℃',
          ),
          _numRow(
            'Pyro No.5',
            spec: '900℃±0.5',
            min: 899.5,
            max: 900.5,
            unit: '℃',
          ),
        ],
      ),
      _tableItem(
        id: 'lr_2_16_response_cal',
        order: 32,
        title: '2.17 Response Calibration Check',
        shortTitle: 'Response Cal',
        description:
            'PM1/PM2/PM3 × Pyro No.1,2,3,5,7 최초/최종 Emissivity 측정값. '
            'Spec : 0.681±0.02\n'
            '※ 최초 측정 시점은 Response Cal. 후, 최종 측정 시점은 Particle Test 시 '
            '마지막 Bare Wafer 기준으로 측정한다.',
        columns: const ['최초 Emissivity', '최종 Emissivity'],
        rows: [
          for (final pm in [0, 1, 2])
            for (final pyro in ['1', '2', '3', '5', '7'])
              _numRow(
                'PM${pm + 1} Pyro No.$pyro',
                spec: '0.681±0.02',
                min: 0.661,
                max: 0.701,
                pmIndex: pm,
              ),
        ],
      ),
      _tableItem(
        id: 'lr_2_17_reflection',
        order: 33,
        title: '2.18 Reflection Check',
        shortTitle: 'Reflection',
        description:
            'PM1/PM2/PM3 × Pyro No.1~5 Reflection 측정값(3개 열: 0.968 / 0.681 / 0.225 순).\n'
            'Spec : Emissivity 0.681 Wafer 9000±200 / High Emissivity(ex1) Wafer ≤6200',
        // 원본: Check Point(PM1/PM2/PM3, 세로 병합) / Pyro. No(1~5) 2열이
        // 분리되어 있고, 값 3열은 "Reflection(0.968 / 0.681 / 0.225)"로
        // 표시된다. specColumnHeader로 Pyro No 열을 별도 표시.
        specColumnHeader: 'Pyro. No',
        columns: const [
          'Reflection 0.968',
          'Reflection 0.681',
          'Reflection 0.225',
        ],
        // 원본 문서(2.17 Reflection check) 확인 결과 컬럼별 스펙이 다름
        // (실측값 범위로 대조 확인: 1열 ≈5300~6200대, 2열 ≈8800~9200대,
        // 3열 ≈14000~15000대):
        // - '0.968' 열: "High Emissivity(ex1) Wafer: ≤6200" → 상한 6200만 존재
        // - '0.681' 열: "Emissivity 0.681 Wafer: 9000±200" → 8800~9200
        // - '0.225' 열: 원본에 스펙 명시 없음 (참고 기록값, 자동 판정 없음)
        // 버그 수정(제보: "0.968, 0.681은 SPEC이 있으니 그 기준으로 판정
        // 되어야 한다"): 이전에는 스펙이 반대 열에 매핑되어 있었고
        // noColor:true로 자동 NG 판정(빨강/초록)까지 꺼져 있었다. 이제
        // 올바른 열에 cellSpecMin/Max를 매핑하고 자동 판정을 켜서 Spec을
        // 벗어나면 빨강으로 표시되도록 한다.
        rows: [
          _numRow(
            'PM1',
            spec: '1',
            cellMin: const [null, 8800, null],
            cellMax: const [6200, 9200, null],
            fixedOkCellIndexes: const [2],
            extraSpec:
                'Emissivity 0.681 Wafer: 9000±200 / High Emissivity(ex1) Wafer: ≤6200',
            pmIndex: 0,
          ),
          _numRow(
            'PM1',
            spec: '2',
            cellMin: const [null, 8800, null],
            cellMax: const [6200, 9200, null],
            fixedOkCellIndexes: const [2],
            extraSpec:
                'Emissivity 0.681 Wafer: 9000±200 / High Emissivity(ex1) Wafer: ≤6200',
            pmIndex: 0,
          ),
          _numRow(
            'PM1',
            spec: '3',
            cellMin: const [null, 8800, null],
            cellMax: const [6200, 9200, null],
            fixedOkCellIndexes: const [2],
            extraSpec:
                'Emissivity 0.681 Wafer: 9000±200 / High Emissivity(ex1) Wafer: ≤6200',
            pmIndex: 0,
          ),
          _numRow(
            'PM1',
            spec: '4',
            cellMin: const [null, 8800, null],
            cellMax: const [6200, 9200, null],
            fixedOkCellIndexes: const [2],
            extraSpec:
                'Emissivity 0.681 Wafer: 9000±200 / High Emissivity(ex1) Wafer: ≤6200',
            pmIndex: 0,
          ),
          _numRow(
            'PM1',
            spec: '5',
            cellMin: const [null, 8800, null],
            cellMax: const [6200, 9200, null],
            fixedOkCellIndexes: const [2],
            extraSpec:
                'Emissivity 0.681 Wafer: 9000±200 / High Emissivity(ex1) Wafer: ≤6200',
            pmIndex: 0,
          ),
          _numRow(
            'PM2',
            spec: '1',
            cellMin: const [null, 8800, null],
            cellMax: const [6200, 9200, null],
            fixedOkCellIndexes: const [2],
            extraSpec:
                'Emissivity 0.681 Wafer: 9000±200 / High Emissivity(ex1) Wafer: ≤6200',
            pmIndex: 1,
          ),
          _numRow(
            'PM2',
            spec: '2',
            cellMin: const [null, 8800, null],
            cellMax: const [6200, 9200, null],
            fixedOkCellIndexes: const [2],
            extraSpec:
                'Emissivity 0.681 Wafer: 9000±200 / High Emissivity(ex1) Wafer: ≤6200',
            pmIndex: 1,
          ),
          _numRow(
            'PM2',
            spec: '3',
            cellMin: const [null, 8800, null],
            cellMax: const [6200, 9200, null],
            fixedOkCellIndexes: const [2],
            extraSpec:
                'Emissivity 0.681 Wafer: 9000±200 / High Emissivity(ex1) Wafer: ≤6200',
            pmIndex: 1,
          ),
          _numRow(
            'PM2',
            spec: '4',
            cellMin: const [null, 8800, null],
            cellMax: const [6200, 9200, null],
            fixedOkCellIndexes: const [2],
            extraSpec:
                'Emissivity 0.681 Wafer: 9000±200 / High Emissivity(ex1) Wafer: ≤6200',
            pmIndex: 1,
          ),
          _numRow(
            'PM2',
            spec: '5',
            cellMin: const [null, 8800, null],
            cellMax: const [6200, 9200, null],
            fixedOkCellIndexes: const [2],
            extraSpec:
                'Emissivity 0.681 Wafer: 9000±200 / High Emissivity(ex1) Wafer: ≤6200',
            pmIndex: 1,
          ),
          _numRow(
            'PM3',
            spec: '1',
            cellMin: const [null, 8800, null],
            cellMax: const [6200, 9200, null],
            fixedOkCellIndexes: const [2],
            extraSpec:
                'Emissivity 0.681 Wafer: 9000±200 / High Emissivity(ex1) Wafer: ≤6200',
            pmIndex: 2,
          ),
          _numRow(
            'PM3',
            spec: '2',
            cellMin: const [null, 8800, null],
            cellMax: const [6200, 9200, null],
            fixedOkCellIndexes: const [2],
            extraSpec:
                'Emissivity 0.681 Wafer: 9000±200 / High Emissivity(ex1) Wafer: ≤6200',
            pmIndex: 2,
          ),
          _numRow(
            'PM3',
            spec: '3',
            cellMin: const [null, 8800, null],
            cellMax: const [6200, 9200, null],
            fixedOkCellIndexes: const [2],
            extraSpec:
                'Emissivity 0.681 Wafer: 9000±200 / High Emissivity(ex1) Wafer: ≤6200',
            pmIndex: 2,
          ),
          _numRow(
            'PM3',
            spec: '4',
            cellMin: const [null, 8800, null],
            cellMax: const [6200, 9200, null],
            fixedOkCellIndexes: const [2],
            extraSpec:
                'Emissivity 0.681 Wafer: 9000±200 / High Emissivity(ex1) Wafer: ≤6200',
            pmIndex: 2,
          ),
          _numRow(
            'PM3',
            spec: '5',
            cellMin: const [null, 8800, null],
            cellMax: const [6200, 9200, null],
            fixedOkCellIndexes: const [2],
            extraSpec:
                'Emissivity 0.681 Wafer: 9000±200 / High Emissivity(ex1) Wafer: ≤6200',
            pmIndex: 2,
          ),
        ],
      ),
      _tableItem(
        id: 'lr_2_18_lamp_pyro_zone',
        order: 34,
        title: '2.19 Lamp Check',
        // 요청: 좌측 목록에 표시되는 shortTitle이 title("2.18 Lamp Check")과
        // 다르게 "Lamp-Pyro Zone"으로 남아있어 혼동을 준다는 지적에 따라
        // title과 통일한다.
        shortTitle: 'Lamp Check',
        description:
            '설명) Manual Power 12%인가. Pyrometer별 담당 Zone의 Lamp 점등(OK/NG) 확인.',
        specColumnHeader: 'Zone',
        // 원본: Pyro_1/2/3/5/7 (4,6 없음) + 각 Pyrometer가 담당하는 Zone 번호.
        rows: [
          _okRow('Pyro_1', 'Zn1,Zn2,Zn3'),
          _okRow('Pyro_2', 'Zn4,Zn5,Zn6'),
          _okRow('Pyro_3', 'Zn7,Zn8'),
          _okRow('Pyro_5', 'Zn9,Zn10,Zn11'),
          _okRow('Pyro_7', 'Zn12,Zn13,Zn14,Zn15,Zn16,Zn17'),
        ],
      ),
      _tableItem(
        id: 'lr_2_18_lamp_watt',
        order: 35,
        title: '2.19 Lamp Check - Watt/수량/Lot',
        shortTitle: 'Lamp Watt/Lot',
        hideSpecColumn: true,
        footnote: '※ RTS전용 설비 : 615W, 수량 290ea / ISSG전용 설비 : 730W, 수량 290ea',
        // 요청: Watt/Generation/수량은 PM1~3이 대부분 동일한 값이므로
        // 첫 컬럼 입력 후 버튼 한 번으로 나머지 컬럼에 일괄 적용
        // (bulkFillRow). Lot Number/개수 확인은 내용이 길어 팝업 대신 표
        // 안에서 바로 여러 줄 입력 가능하도록 인라인 편집(inlineTextEdit).
        rows: [
          _textRow('Watt Check [W]', '', true, false),
          _textRow('Generation Check [G]', '', true, false),
          _textRow('수량 확인', '', true, false),
          _textRow('Lot Number/개수 확인', '', false, true),
        ],
      ),
      _tableItem(
        id: 'lr_2_19_mux_power',
        order: 36,
        title: '2.20 Mux Board Power Set Check',
        shortTitle: 'Mux Power',
        description: 'Lamp Power 13% 인가',
        // 요청: "Power Control Board" 참고사진 안내 행 삭제(실제 점검 항목이
        // 아니므로 제거). _removeMaglevStatorScbRows()가 기존 세션에서도
        // 동일 라벨 행을 제거한다.
        // 버그 수정(제보: "Mux Board Power Set Check 참고 사진 누락"): 위
        // 더미 행을 제거하면서 원본 문서의 "Power Control Boards
        // Information" 참고 사진까지 함께 사라졌다. 항목 레벨
        // referenceImageUrls로 사진을 복원.
        referenceImageUrls: const [
          'assets/reference/mux_power_control_boards.jpg',
        ],
        referenceImageLabels: const ['Power Control Boards Information'],
        rows: [_okRow('XRMS DROP', '≥0.970'), _okRow('XRMS Hunting', '≤0.030')],
      ),
      _tableItem(
        id: 'lr_2_20_h2_detector',
        order: 37,
        title: '2.21 Smoke Detector Check',
        shortTitle: 'H2 Detector',
        rows: [
          _okRow('Alarm Test', 'Alarm 유/무'),
          _okRow('Alarm Set point', '120ppm'),
        ],
      ),
      _tableItem(
        id: 'lr_2_21_efem_fluorescent',
        order: 38,
        title: '2.22 EFEM 형광등 Type 확인',
        shortTitle: 'EFEM 형광등',
        columns: const ['결과'],
        rows: [
          _okRow('EFEM 내부 형광등 색상', 'YELLOW : 300~380LUX 준수'),
          _okRow('Protection Bar 치수 확인', '510mm, 920mm, 825mm'),
        ],
        // 요청("표 아래에 보면 빨간 박스 이거도 없애줘"): "형광등 | 사진
        // 참조 | -" 비활성 더미 행을 표에서 제거하되, 하단 참고 사진은
        // item-level referenceImageUrls로 이전해 그대로 유지한다.
        referenceImageLabels: const ['형광등'],
        referenceImageUrls: const ['assets/reference/efem_fluorescent.jpg'],
      ),
      _tableItem(
        id: 'lr_2_22_tm_robot_sn',
        order: 39,
        title: '2.23 TM & Robot Serial Number',
        shortTitle: 'TM/Robot S/N',
        columns: const ['P/N', 'S/N'],
        hideSpecColumn: true,
        rows: [
          _textRow('EFEM Serial Number(Brooks)'),
          _textRow('TM Serial Number(Brooks)'),
          _textRow('ATM Robot Serial Number(Brooks)'),
          _textRow('TM Robot Serial Number(Brooks)'),
          _textRow('TM APC Valve(MKS)'),
        ],
      ),
      _tableItem(
        id: 'lr_2_23_loadport',
        order: 40,
        title: '2.24 Load Port 동작 Check',
        shortTitle: 'Load Port',
        columns: const ['LP1', 'LP2', 'LP3'],
        rows: [
          _numRow(
            'FOUP Door Opening time(Mapping 포함)',
            spec: '≤20sec',
            max: 20,
            unit: 'sec',
          ),
          _numRow(
            'FOUP Door Closing time',
            spec: '≤10sec',
            max: 10,
            unit: 'sec',
          ),
          _okRow('FOUP Present sensor', 'On/Off'),
        ],
      ),
      _tableItem(
        id: 'lr_2_24_teaching_atm',
        order: 41,
        title: '2.25 Teaching Data - Brooks Robot (ATM)',
        shortTitle: 'Teaching ATM',
        description: 'Module 별 Z-Axis / Y / X Teaching 값',
        columns: const ['Z-Axis', 'Y', 'X'],
        hideSpecColumn: true,
        rows: [
          _textRow('CM1'),
          _textRow('CM2'),
          _textRow('CM3'),
          _textRow('Aligner'),
          _textRow('LLA'),
          _textRow('LLB'),
        ],
      ),
      _tableItem(
        id: 'lr_2_24_teaching_tm',
        order: 42,
        title: '2.25 Teaching Data - Brooks Robot (TM)',
        shortTitle: 'Teaching TM',
        description: 'Module/Arm 별 R / T / BTO / Lower Teaching 값',
        columns: const ['R', 'T', 'BTO', 'Lower'],
        hideSpecColumn: true,
        // 요청(전면 수정): PM1/PM2/PM3 Arm 행만 탭으로 묶고, LL A/B Arm
        // 행은 공통(commonRows)으로 항상 표시한다(_mfcSnTabbedBody()와
        // 동일 패턴).
        rows: [
          _textRow('PM1(Position3) A arm', '', false, false, 0),
          _textRow('PM1(Position3) B arm', '', false, false, 0),
          _textRow('PM2(Position4) A arm', '', false, false, 1),
          _textRow('PM2(Position4) B arm', '', false, false, 1),
          _textRow('PM3(Position5) A arm', '', false, false, 2),
          _textRow('PM3(Position5) B arm', '', false, false, 2),
          _textRow('LLA A arm'),
          _textRow('LLA B arm'),
          _textRow('LLB A arm'),
          _textRow('LLB B arm'),
        ],
      ),
      _tableItem(
        id: 'lr_2_25_signal_tower',
        order: 43,
        title: '2.26 Signal Tower Check (OK / NG)',
        shortTitle: 'Signal Tower',
        columns: const ['결과'],
        rows: [
          _okRow('Buzzer', 'Sound 유/무'),
          _okRow('Color 순서', '빨/노/녹(상부부터)'),
          _okRow('점등 여부 확인', 'On/Off'),
          TableRowTemplate(
            label: 'Half/Bar Type 확인',
            specText: 'Bar(봉)',
            referenceImageUrls: const [
              'assets/reference/signal_tower_half.jpg',
              'assets/reference/signal_tower_bar.jpg',
            ],
            referenceImageLabels: const ['Half', 'Bar'],
          ),
        ],
      ),
      _tableItem(
        id: 'lr_2_27_o2_analyzer_check',
        order: 44,
        title: '2.27 O2 Analyzer Check',
        shortTitle: 'O2 Analyzer',
        description:
            'PM별 O2 Analyzer Ver/P·N/S·N 식별 정보 확인 후, Sample TEMP/LPH/Sampling/'
            'Firmware Version 기능 점검.',
        hideSpecColumn: true,
        rows: [
          TableRowTemplate(
            label: 'PM1',
            specText: 'Ver.3',
            cellKind: CellKind.text,
            makerLabel: 'ZR5-1.1I',
          ),
          TableRowTemplate(
            label: 'PM2',
            specText: 'Ver.3',
            cellKind: CellKind.text,
            makerLabel: 'ZR5-1.1I',
          ),
          TableRowTemplate(
            label: 'PM3',
            specText: 'Ver.3',
            cellKind: CellKind.text,
            makerLabel: 'ZR5-1.1I',
          ),
          _numRow('Sample TEMP', spec: '750℃±3', min: 747, max: 753, unit: '℃'),
          _numRow('Sample LPH', spec: '12LPH±2', min: 10, max: 14, unit: 'LPH'),
          _numRow(
            'O2 Sampling Check',
            spec: '>200000ppm',
            min: 200000,
            unit: 'ppm',
          ),
          _okRow('Firmware Ver. Check', '230622 Ver.5'),
        ],
        referenceImageUrls: const ['assets/reference/o2_analyzer_display.jpg'],
      ),
      _tableItem(
        id: 'lr_2_26_slow_rough_valve',
        order: 45,
        title: '2.28 Slow Rough Valve Check',
        shortTitle: 'Slow Rough Valve',
        columns: const ['결과(sec)'],
        rows: [
          _numRow('L/L A', spec: '8sec±2', min: 6, max: 10, unit: 'sec'),
          TableRowTemplate(
            label: 'L/L B',
            specText: '8sec±2',
            cellKind: CellKind.number,
            specMin: 6,
            specMax: 10,
            unit: 'sec',
            referenceImageUrls: const ['assets/reference/rough_valve_nut.jpg'],
          ),
        ],
      ),
      _tableItem(
        id: 'lr_2_27_gasbox_dp',
        order: 46,
        title: '2.29 Gas Box DP Check',
        shortTitle: 'Gas Box DP',
        columns: const ['결과'],
        rows: [
          _okRow('PM1 Alarm 동작 유무', 'Alarm 동작 유무'),
          _okRow('PM2 Alarm 동작 유무', 'Alarm 동작 유무'),
          _okRow('PM3 Alarm 동작 유무', 'Alarm 동작 유무'),
          _okRow('PM1 GUI-Gauge 값 매칭 여부', 'GUI-Gauge 값 매칭 여부'),
          _okRow('PM2 GUI-Gauge 값 매칭 여부', 'GUI-Gauge 값 매칭 여부'),
          _okRow('PM3 GUI-Gauge 값 매칭 여부', 'GUI-Gauge 값 매칭 여부'),
        ],
      ),
      _tableItem(
        id: 'lr_2_28_processed_sn',
        order: 47,
        title: '2.30 가공품 Serial Number Check',
        shortTitle: '가공품 S/N',
        description: '※ AGI : Adjustable Gas Injector',
        hideSpecColumn: true,
        rows: [
          _textRow('Heater block'),
          _textRow('Chamber'),
          _textRow('Base Plate'),
          _textRow('AGI'),
          _textRow('AGI 번호'),
          _textRow('Clamp Ring'),
        ],
      ),
      _tableItem(
        id: 'lr_2_29_dsp_firmware',
        order: 48,
        title: '2.31 DSP Firmware Version Check',
        shortTitle: 'DSP Firmware',
        specColumnHeader: 'Firmware Version',
        columns: const ['결과'],
        // 버그 수정("DSP Firmware version 은 OK, NG, N/A로 적혀야 돼"):
        // 원본 문서는 Firmware Version(Spec 열, 기준값 참고용)과 별개로
        // Check Result 열에 OK/NG(/N/A)만 기록한다. 자유 텍스트 입력이
        // 아니라 OK/NG/N/A 중 선택하는 choice 셀로 전환한다.
        // cellKindStr이 바뀌므로 _resyncItemTextFromTemplates()가 기존
        // 세션에도 동일 라벨 기준으로 자동 동기화한다(기존 입력값은 선택지
        // 불일치 가능성 때문에 안전하게 초기화됨).
        rows: [
          _choiceRow('PM1', const ['OK', 'NG', 'N/A'], '33220320.0'),
          _choiceRow('PM2', const ['OK', 'NG', 'N/A'], '33220320.0'),
          _choiceRow('PM3', const ['OK', 'NG', 'N/A'], '33220320.0'),
        ],
      ),
      _tableItem(
        id: 'lr_2_30_tm_pcw',
        order: 49,
        title: '2.32 TM PCW Flow Check',
        shortTitle: 'TM PCW',
        columns: const ['결과(L)'],
        rows: [_numRow('TM PCW', spec: '12~15L', min: 12, max: 15, unit: 'L')],
      ),
      _tableItem(
        id: 'lr_2_33_tm_o2_analyzer',
        order: 50,
        title: '2.33 TM O2 Analyzer 동작 Check',
        shortTitle: 'TM O2 Analyzer',
        columns: const ['결과'],
        rows: [_okRow('O2 Analyzer', '206400')],
      ),
      _tableItem(
        id: 'lr_2_31_tm_blade',
        order: 51,
        title: '2.34 TM Robot Blade Type',
        shortTitle: 'TM Blade Type',
        columns: const ['결과'],
        rows: [
          _choiceRow('Quartz Blade', const ['I', 'Fork'], 'I or Fork'),
        ],
      ),
      _tableItem(
        id: 'lr_2_32_loadlock_shelf',
        order: 52,
        title: '2.35 Load Lock Shelf Type',
        shortTitle: 'L/L Shelf Type',
        footnote: '• RTS : Original\n• ISSG : Point Contact',
        columns: const ['결과'],
        rows: [
          _choiceRow('Load Lock A', const [
            'Original',
            'Point Contact',
          ], 'Original/Point Contact'),
          _choiceRow('Load Lock B', const [
            'Original',
            'Point Contact',
          ], 'Original/Point Contact'),
        ],
      ),
      _tableItem(
        id: 'lr_2_33_loadlock_vent',
        order: 53,
        title: '2.36 Load Lock Vent Valve Orifice 장착 여부 (Only ISSG)',
        shortTitle: 'L/L Vent Orifice',
        description: '※ N2 Main 압력 24.7 psig',
        columns: const ['결과'],
        rows: [
          _okRow('Load Lock A', 'Slow 0.5Ø, Fast 1.0Ø'),
          _okRow('Load Lock B', 'Slow 0.5Ø, Fast 1.0Ø'),
          _okRow('Load Lock A N2 Flow', 'Slow 4±0.2slm / Fast 10±0.2slm'),
          _okRow('Load Lock B N2 Flow', 'Slow 4±0.2slm / Fast 10±0.2slm'),
        ],
      ),
      _tableItem(
        id: 'lr_2_34_maglev_cover',
        order: 54,
        title: '2.37 Maglev Controller 아크릴 Cover 적용',
        shortTitle: 'Maglev Cover',
        rows: [
          TableRowTemplate(
            label: 'Maglev Controller 아크릴 Cover 적용',
            specText: '적용 유/무',
            referenceImageUrls: const [
              'assets/reference/maglev_controller_cover.jpg',
            ],
          ),
        ],
      ),
      _tableItem(
        id: 'lr_2_35_tm_wafer_sensor',
        order: 55,
        title: '2.38 TM Wafer Sensor Position Check (Only ISSG)',
        shortTitle: 'TM Wafer Sensor',
        // 요청(원본과 다름, 수정): 예전에 Station별 Left/Right Sensor Num을
        // 실제 입력 가능한 OK/NG·숫자 표로 잘못 만들었던 것을 원복한다.
        // 원본 문서는 검수 표(Check Point/Spec/Check Result)에 "TM Wafer
        // Sensor Position Patch파일 적용" 1행만 있고(Spec: "그림 참조"),
        // Station별 Left/Right Sensor Num 표와 I/Fork Type 다이어그램은
        // 그 아래 "사진 참조)" 섹션에 참고용으로만 배치되어 실제 입력 대상이
        // 아니다. columns를 단일 '결과' 열로 되돌리고, Station 표는 이미지로
        // 만들어 항목 레벨 참고 사진(referenceImageUrls)으로 다이어그램
        // 2장과 함께 표시한다(원본과 동일 순서: Station 표 → I Type → Fork
        // Type).
        columns: const ['결과'],
        rows: [_okRow('TM Wafer Sensor Position Patch파일 적용', '그림 참조')],
        referenceImageUrls: const [
          'assets/reference/tm_wafer_sensor_station_table.jpg',
          'assets/reference/tm_wafer_sensor_position1.jpg',
          'assets/reference/tm_wafer_sensor_position2.jpg',
        ],
        referenceImageLabels: const ['', 'I Type 설정', 'Fork Type 설정'],
      ),
      _tableItem(
        id: 'lr_2_39_tm_robot_param',
        order: 56,
        title: '2.39 TM Robot Parameter Check',
        shortTitle: 'TM Robot Param',
        description:
            'Waf_Cen Off SET_CORR 1개 그룹 하에 LLA/LLB/PM1/PM2/PM3 5개 모듈별 '
            '파라미터 값을 확인하세요.',
        columns: const ['LLA', 'LLB', 'PM1', 'PM2', 'PM3'],
        hideSpecColumn: true,
        rows: [
          _textRow('Enable'),
          _textRow('Wa Size'),
          _textRow('AUTO NOTCH'),
          _textRow('CK ON Pick'),
          _textRow('Off SET_CORR'),
          _textRow('Right Sensor'),
          _textRow('Left Sensor'),
          _textRow('LOCATE SENSORS'),
          _textRow('OPEN_EXT'),
        ],
      ),
      _tableItem(
        id: 'lr_2_40_o2_analyzer_vv',
        order: 57,
        title: '2.40 O2 Analyzer V/V Check',
        shortTitle: 'O2 Analyzer V/V',
        description:
            '설비 내 모든 Valve Gas Flow 방향 확인 必 - O2 Analyzer 방향으로 Gas가 '
            'Flow 되도록 화살표 방향 확인',
        rows: [_okRow('V/V 방향 확인', '사진 참조')],
        referenceImageUrls: const ['assets/reference/o2_analyzer_valve.jpg'],
      ),
      _tableItem(
        id: 'lr_3_1_sw_ctc',
        order: 58,
        title: 'PART III S/W Check (1) - CTC 설정',
        shortTitle: 'S/W CTC 설정',
        hideSpecColumn: true,
        columns: const ['결과'],
        rows: [
          _okRow('1. 방화벽 해제'),
          _okRow('2. 가상드라이버 설정'),
          _okRow('3. Host 연결 테스트'),
          _okRow('4. Pump 통신 테스트'),
          _okRow('5. FFU 동작 확인'),
          _okRow('6. Signal Tower 설치'),
          _okRow('7. Touch Screen 테스트'),
          _okRow('8. Device Net 통신 테스트'),
          _okRow('9. PIO 신호 테스트'),
          _okRow('10. MS Office 설치'),
          _okRow('11. Chamber Interlock 설정'),
          _okRow('12. Easycluster engine update'),
          _okRow('13. CTC Scheduler option 변경'),
          _okRow('14. CTC Config 항목 변경'),
          _okRow('15. LP의 MID읽기 Format을 ASCII로 설정'),
          _okRow('16. FTP Server 설치'),
          _okRow('17. Zlib1.dll 파일 복사'),
          _okRow('18. 프로그램 version 및 patch list 확인'),
          _okRow('19. 프로그램 Back up'),
          _okRow('20. HDD 이미지 백업'),
        ],
      ),
      _tableItem(
        id: 'lr_3_2_sw_process',
        order: 59,
        title: 'PART III S/W Check (2) - Process PM 설정',
        shortTitle: 'S/W Process 설정',
        hideSpecColumn: true,
        rows: [
          _okRow('1. Process 시간 검증'),
          _okRow('2. 컴퓨터 이름 설정'),
          _okRow('3. 방화벽 해제'),
          _okRow('4. Device Net 통신 테스트'),
          _okRow('5. Easycluster Runtime License'),
          _okRow('6. Pin up sensor 설정'),
          _okRow('7. K-Maglev 프로그램 설치'),
          _okRow('8. 프로그램 Back up'),
          _okRow('9. HDD 이미지 Back up'),
          _okRow('10. Opti-Temp/NTM program version 저장 여부 확인'),
          _okRow('11. Anti-Virus Inspection'),
          _okRow('12. Software Set-Up Program Check'),
        ],
      ),
      _tableItem(
        id: 'lr_4_1_hot_cycle',
        order: 60,
        title: '4.1 Hot Cycle Test (100 wafers / Chamber)',
        shortTitle: 'Hot Cycle Test',
        // 버그 수정("PM1,2,3가 열 제목으로 구분되어 있는데도 행으로 또
        // 추가돼 있다"): columns가 이미 ['PM1','PM2','PM3']로 PM별 열을
        // 나누고 있으므로, 행 라벨에까지 'PM1 '/'PM2 '/'PM3 ' 접두어를
        // 붙이면 Recipe/Heater Pressure/Hot Cycle Wafer/Error가 PM별로
        // 3번씩 중복 표시된다. 원본 문서(Module/Recipe/Heater
        // Pressure/T3B Position/Hot Cycle Wafer/Error 발생 유무 열 1세트)
        // 처럼 공통 Check Point 5행 + PM1/PM2/PM3 열 입력으로 복원.
        // 버그 수정(제보: "AP24B Position 행 제목이 빠져있다"): 원본
        // 문서에는 Heater Pressure와 Hot Cycle Wafer 사이에
        // "T3B Position(Soak:11~15%)" 측정값 열이 하나 더 있었는데 누락
        // 되어 있었음.
        rows: [
          _textRow('Recipe', '600℃ 30S'),
          _numRow(
            'Heater Pressure(Soak : 3~5Torr)',
            spec: '3~5Torr',
            min: 3,
            max: 5,
            unit: 'Torr',
          ),
          _numRow(
            'T3B Position(Soak:11~15%)',
            spec: '11~15%',
            min: 11,
            max: 15,
            unit: '%',
          ),
          _numRow('Hot Cycle Wafer', spec: '100매', min: 100, unit: '매'),
          _okRow('Error 발생 유/무', '무'),
        ],
      ),
      _tableItem(
        id: 'lr_4_2_rto_profile',
        order: 61,
        title: '4.2 RTO Profile (Zero Offset)',
        shortTitle: 'RTO Profile',
        description: 'PM1, PM2, PM3 RTO Profile (그래프 참조)',
        columns: const ['결과'],
        rows: [
          TableRowTemplate(
            label: 'RTO Profile 확인',
            specText: '그래프 참조',
            referenceImageUrls: const [
              'assets/reference/rto_matching_chart.jpg',
            ],
            graphInput: true,
          ),
        ],
      ),
      _tableItem(
        id: 'lr_4_3_edge_ring_seasoning',
        order: 62,
        title: '4.3 Edge Ring RTO Seasoning',
        shortTitle: 'Edge Ring Seasoning',
        columns: const ['결과'],
        rows: [
          _numRow('CH#A', spec: '>20매', min: 20, unit: '매'),
          _numRow('CH#B', spec: '>20매', min: 20, unit: '매'),
          _numRow('CH#C', spec: '>20매', min: 20, unit: '매'),
          _choiceRow('CH#A', const ['K', 'W'], 'Type (K or W)'),
          _choiceRow('CH#B', const ['K', 'W'], 'Type (K or W)'),
          _choiceRow('CH#C', const ['K', 'W'], 'Type (K or W)'),
          _textRow('CH#A(Support Ring)', 'S02207P-0008A'),
          _textRow('CH#B(Support Ring)', 'S02207P-0008A'),
          _textRow('CH#C(Support Ring)', 'S02207P-0008A'),
        ],
      ),
      _tableItem(
        id: 'lr_4_4_particle_management',
        order: 63,
        title: '4.4 Particle Management Action',
        shortTitle: 'Particle Mgmt',
        // 버그 수정(제보: "원본 보면 옆에 설명 엄청 많은데 설명이 다 지워져
        // 있다"): hideSpecColumn:true가 적용되어 있어 각 행의 상세 설명
        // (specText, 예: "TM Lid, L/L, FM 내부 N2 Blow 및 Cleaning 진행")이
        // 화면에서 통째로 숨겨져 있었다. hideSpecColumn을 제거해 Spec 열을
        // 복원하고, 설명 길이에 맞춰 Spec 열 폭을 넓힌다.
        specColumnScale: 3.0,
        rows: [
          _okRow(
            '1. Back Bone 반입 시 Cleaning 진행',
            'TM Lid, L/L, FM 내부 N2 Blow 및 Cleaning 진행',
          ),
          _okRow(
            '2. Utility Gas Line N2 Purge 진행',
            'Main Utility Gas Valve Open (5분)',
          ),
          _okRow(
            '3. Utility Gas Line N2 Filter 적용',
            'Filter 적용(PM,TM) + Filter N2 Gun Purge(1분)',
          ),
          _okRow(
            '4. 장비 Process Gas Line 체결 전 N2 Purge 진행',
            'VAC: RTS,MEB 9종/LPRR 8종, ATM: MP 14종/LPO 15종',
          ),
          _okRow(
            '5. Lift Pin Module 조립 전 Cleaning',
            'Guide shaft/Clamp nut/Magnet Tube/중공볼트/Guide bush/Magnet',
          ),
          _okRow('6. 장비 Clean Booth 적용', 'Clean Booth 적용 시점 확인'),
          _okRow(
            '7. Clean Room, Clean Booth Class 관리',
            'Clean Room 3000 Class, Clean Booth 100 Class 확인',
          ),
          _okRow(
            '8. 장비 Set-up 시 Cleaning',
            'Function Test/Robot Teaching 진행 시 내부 Cleaning',
          ),
          _okRow(
            '9. Load Lock Partition Check',
            'Wafer Up/Down 5회+Vent/Pumping 10회+Gate Valve 5회 후 Particle 측정',
          ),
          _okRow(
            '10. Particle Test 전 Cycle Purge 진행',
            'System/수동 Cycle Purge 총 12시간',
          ),
          _okRow(
            '11. 출하 전 장비 및 Process Kit Cleaning',
            'Process Kit 해체/Cleaning, Chamber 내부 N2 Gun Purge, 투명 랩 적용 등',
          ),
        ],
      ),
      _tableItem(
        id: 'lr_4_5_particle_test',
        order: 64,
        title: '4.5 Particle Test (Clean Booth 적용, FFU 미가동)',
        shortTitle: 'Particle Test',
        description: '각 Particle Size에서 <100EA, 각 PM Particle total < 200EA',
        columns: const ['결과'],
        rows: [
          _numRow('PM1 0.060~0.090㎛', spec: '<100EA', max: 100, unit: 'EA'),
          _numRow('PM1 0.090~0.200㎛', spec: '<100EA', max: 100, unit: 'EA'),
          _numRow('PM1 0.200이상㎛', spec: '<100EA', max: 100, unit: 'EA'),
          _numRow('PM2 0.060~0.090㎛', spec: '<100EA', max: 100, unit: 'EA'),
          _numRow('PM2 0.090~0.200㎛', spec: '<100EA', max: 100, unit: 'EA'),
          _numRow('PM2 0.200이상㎛', spec: '<100EA', max: 100, unit: 'EA'),
          _numRow('PM3 0.060~0.090㎛', spec: '<100EA', max: 100, unit: 'EA'),
          _numRow('PM3 0.090~0.200㎛', spec: '<100EA', max: 100, unit: 'EA'),
          _numRow('PM3 0.200이상㎛', spec: '<100EA', max: 100, unit: 'EA'),
        ],
      ),
      _tableItem(
        id: 'lr_5_wire_connection_check_1',
        order: 65,
        title: 'WIRE CONNECTION CHECK (1)',
        shortTitle: 'Wire Connection Check (1)',
        rows: _wireConnectionCheckRows(part: 1),
      ),
      _tableItem(
        id: 'lr_5_wire_connection_check_2',
        order: 66,
        title: 'WIRE CONNECTION CHECK (2)',
        shortTitle: 'Wire Connection Check (2)',
        rows: _wireConnectionCheckRows(part: 2),
      ),
      _tableItem(
        id: 'lr_6_elec_setting_jumper',
        order: 67,
        title: 'ELEC SETTING / JUMPER CONNECTOR CHECK',
        shortTitle: 'ELEC Setting/Jumper',
        // 버그 수정(v61): 원본 문서는 Check Result가 PM1/PM2/PM3 3개 열로
        // 구분되어 각각 독립적으로 OK/NG를 판정하는데, 예전 코드는
        // columns를 단일 열(['설정값/결과'])로 잘못 지정해 PM 구분이 사라져
        // 있었다. 기본값(PM1/PM2/PM3)을 그대로 써도록 columns 지정을 제거.
        rows: _elecSettingJumperRows(),
        // 요청: 표 하단 참고 사진(다이얼 설정/Jumper Connector 사진)이 다른
        // 항목보다 크게 느껴진다는 피드백에 따라 70% 크기로 축소.
        referenceImageScale: 0.7,
      ),
    ];
    items.sort((a, b) => a.order.compareTo(b.order));
    return InspectionTemplateSet(
      id: 'tpl_lr',
      groupId: 'grp_lr',
      name: 'LR (KORONA RTP-12LR) SEC 검수 양식',
      items: items,
      revisionHistory: _lrRevisionHistory(),
    );
  }

  static List<RevisionEntry> _mpRevisionHistory() => [
    RevisionEntry(
      revNo: 'Rev. E00',
      content:
          '채번 방식 변경, History 추가, S/W 검수 항목 추가, 항목 명칭 변경, DSP Firmware Ver. Check 기준 삽입',
      date: '2024.03.26',
      author: '송상현',
    ),
    RevisionEntry(
      revNo: 'Rev. E01',
      content: '[Process Test]측에 Particle Test 항목 추가',
      date: '2024.05.07',
      author: '송상현',
    ),
    RevisionEntry(
      revNo: 'Rev. E02',
      content: 'GN2 Line Leak Check 항목 추가(FS요청)',
      date: '2024.10.22',
      author: '송상현',
    ),
    RevisionEntry(
      revNo: 'Rev. E03',
      content: 'Hot Cycle 매수 변경(200 -> 100)',
      date: '2025.02.12',
      author: '송상현',
    ),
    RevisionEntry(
      revNo: 'Rev. E04',
      content:
          'Particle Management Action (4.5 신규 항목 추가) / Particle Test: Clean Booth 적용 명시, SPEC 추가 (4.6 내용 수정)',
      date: '2025.05.27',
      author: '정원우',
    ),
    RevisionEntry(
      revNo: 'Rev. E05',
      content:
          '품질팀 Double Check 6항목 검수 확인란 추가 (Maglev Cal., BlackBody Cal., Robot Teaching, Response Cal., RTO, Hot Cycle)',
      date: '2025.06.19',
      author: '정원우',
    ),
    RevisionEntry(
      revNo: 'Rev. E06',
      content:
          '4.5 Particle Management Actions 11번 항목: Particle 방지 목적 Cleaning 상세 작업 추가',
      date: '2025.09.08',
      author: '정원우',
    ),
    RevisionEntry(
      revNo: 'Rev. E07',
      content: '1.12 5D 사진: Gate Valve 정면, 측면 사진 추가',
      date: '2025.10.01',
      author: '정원우',
    ),
    RevisionEntry(
      revNo: 'Rev. E08',
      content: '2.18 K-Maglev Check: Rotor 가속 시간 항목 추가 Update',
      date: '2025.12.23',
      author: '정원우',
    ),
    RevisionEntry(
      revNo: 'Rev. E09',
      content: '2.27 Lamp 실물 사진 추가',
      date: '2026.01.06',
      author: '소재훈',
    ),
    RevisionEntry(
      revNo: 'Rev. E10',
      content: '케이블 곡률 반경 내용 수정(20배원 -> 6배원 이상) (1.6항목)',
      date: '2026.01.12',
      author: '조성진',
    ),
    RevisionEntry(
      revNo: 'Rev. E11',
      content: '2.3 Regulator Leak Check 항목 추가 / 기존 항목 순번 조정',
      date: '2026.02.02',
      author: '정원우',
    ),
    RevisionEntry(
      revNo: 'Rev. E12',
      content: '2.25 Response Calibration Check Emissivity 최종 측정 항목 추가',
      date: '2026.06.01',
      author: '정원우',
    ),
  ];

  /// MP(ATM, KORONA RTP-12MP) 설비군 전용 검사 템플릿 세트 (SEC 공통 기본 양식)
  ///
  /// 원본 문서: KORONA RTP-12MP INSPECTION CHECK SHEET (SCS/X1 Site,
  /// Rev.E12/2026.06, 80페이지) 기준 1.1~1.12(PART I 외관검사),
  /// 2.1~2.40(PART II H/W), PART III S/W(12항목), PART IIII Process Test
  /// (4.1~4.6), PART IIIII Wire Connection Check 전체 반영.
  /// LR과 달리 PM이 2기(PM1/PM2)뿐이라 columns를 ['PM1','PM2']로 고정하고,
  /// ELEC SETTING/JUMPER CONNECTOR CHECK 섹션은 원본에 존재하지 않는다.
  static InspectionTemplateSet mpTemplateSet() {
    const pmCols = ['PM1', 'PM2'];
    final items = <InspectionItemTemplate>[
      // ===== PART I 외관 검사 =====
      _tableItem(
        id: 'mp_1_1_sticker',
        order: 1,
        title: '1.1 Sticker 부착 확인 (OK / NG)',
        shortTitle: 'Sticker 확인',
        description: '각 모듈 명판/Sticker의 정위치 부착 여부를 확인하세요.',
        columns: pmCols,
        rows: [
          _okRow('EFEM', '정 위치'),
          _okRow('PM', '정 위치'),
          _okRow('Gas Box', '정 위치'),
          _okRow('MPD', '정 위치'),
        ],
        referenceImageLabels: const [
          'Gate Door',
          'EMO',
          'Side Door 1',
          'MPD Door',
          'Side Door 2',
          'Gas Box Door',
          'EFEM Front',
          '명판',
          'Chamber Side',
          'MPD 내부',
          'EFEM Side',
        ],
      ),
      _tableItem(
        id: 'mp_1_2_imark',
        order: 2,
        title: '1.2 I-Mark 확인 (OK / NG)',
        shortTitle: 'I-Mark 확인',
        description:
            '미 체결, 체결 풀림, 볼트 방치가 없어야 함\n'
            '구동 부, 기초 Bolt, Leveling Bolt, 지진방지 Bracket, 각종 Fitting류 등',
        columns: pmCols,
        rows: [
          _okRow('Chamber Module', '설명 참조'),
          _okRow('Heater Module', '설명 참조'),
          _okRow('Gas Line', '설명 참조'),
          _okRow('Electric', '정 위치'),
        ],
        referenceImageLabels: const [
          'Chamber Rear',
          'Chamber Side 1',
          'Chamber Side 2',
          'Chamber Bottom 1',
          'Chamber Bottom 2',
          'Heater Cylinder',
          'Heater Clamp 1',
          'Heater Clamp 2',
          'M/C Inlet',
          'Door Sensor',
          'M/C Inlet',
          'MCCB Inlet',
          'CP Inlet',
          'EFEM Frame',
          'Ground',
          'Stator',
          'Door Sensor',
          '공압 Tube',
          'Manifold 위',
          'Manifold 아래',
          'Water Leak',
        ],
      ),
      _tableItem(
        id: 'mp_1_3_cover',
        order: 3,
        title: '1.3 Cover류 부착 확인 (OK / NG)',
        shortTitle: 'Cover 부착',
        description:
            '설명) Frame에 고정하는 각 Cover의 고정볼트의 체결상태 확인.\n'
            '1. 고정Tap마모에 의한 체결불량은 없는가?\n'
            '2. 볼트 미 체결로 비어있는 홀은 없는가?\n'
            '3. Check Items: 20ea',
        columns: pmCols,
        rows: [
          _okRow('EFEM', '설명 참조'),
          _okRow('PM', '설명 참조'),
          _okRow('Side Wall', '설명 참조'),
        ],
        referenceImageLabels: const ['사진 1', '사진 2', '사진 3'],
      ),
      _tableItem(
        id: 'mp_1_4_paint',
        order: 4,
        title: '1.4 외관 도색 확인 (OK / NG)',
        shortTitle: '외관 도색',
        description:
            '설명) Frame, Door, Cover Painting상태 확인.\n'
            '1. 오염, 도색 벗겨짐은 없는가?\n'
            '2. Door, Cover open/close시 과도유격 및 끼임은 없는가?\n'
            '3. Door, Cover 고정 볼트 누락된 곳은 없는가?\n'
            '4. Door, Cover 고정용 Tap이 위치에서 벗어나 고정 불가한 곳은 없는가?\n'
            '5. Door, Cover 고정 볼트 Tap이 파손된 곳은 없는가?',
        columns: pmCols,
        rows: [_okRow('EFEM', '설명 참조'), _okRow('PM', '설명 참조')],
        referenceImageLabels: const ['EFEM Front', 'PM Rear', 'PM Side'],
      ),
      _tableItem(
        id: 'mp_1_5_label',
        order: 5,
        title: '1.5 표시 Label 부착 확인 (OK / NG)',
        shortTitle: 'Label 부착',
        description: '설명) 적절한 내용의 Label 부착 확인.',
        columns: pmCols,
        rows: [
          _okRow('CP 공압 Line', '표시 Label 부착'),
          _okRow('Signal Cable', '표시 Label 부착'),
          _okRow('Gas Line', 'Gas명 / Flow 방향'),
          _okRow('압력게이지 눈 관리', '표시 Sticker 부착'),
          _okRow('Spec Label 부착 확인', 'Spec Sticker 부착'),
          _okRow('Fan 동작 눈 관리', '표시 Sticker 부착'),
        ],
        referenceImageLabels: const [
          'CP 공압 Line',
          'MCCB Label',
          'Signal Cable',
          'Gas Line',
          'DP 압력게이지',
          'PT 압력게이지',
          'GN2 Regulator',
          'PCW 유량계',
          'O2/APC Controller',
          'GN2 Flowmeter',
          'Fan',
          'Maglev Controller Fan',
        ],
      ),
      _tableItem(
        id: 'mp_1_6_cable',
        order: 6,
        title: '1.6 Cable 고정상태 확인 (OK / NG)',
        shortTitle: 'Cable 고정',
        description:
            '설명)\n'
            '1. 케이블 지름의 6배 원 이상으로 설치(광케이블의 경우 20배 이상)\n'
            '2. 케이블 묶는 강도의 적정여부 - 난 연성재질(파란색): 고온이나 내압이 요구되는 Cable류\n'
            '3. 강/약전 Cable 분리 정리(약전: AC 48V이하); AC, DC, Signal 별도 분리\n'
            '4. 설비 내 말아놓지 않고 Cable 최적화 적용되어야 함',
        columns: pmCols,
        rows: [
          _okRow('Cable 고정도', '설명 참조'),
          _okRow('Cable 곡률반경', '설명 참조'),
          _okRow('Cable 분리 정리', '설명 참조'),
          _okRow('Cable 길이 최적화 시공', '설명 참조'),
        ],
        referenceImageLabels: const [
          'Cable 고정도',
          '길이 최적화 시공',
          'Cable 곡률반경',
          'Cable 분리 정리',
        ],
      ),
      _tableItem(
        id: 'mp_1_7_processkit',
        order: 7,
        title: '1.7 Process Kit 육안 확인 (OK / NG)',
        shortTitle: 'Process Kit',
        description: '파손, Scratch, 오염 여부를 확인하세요.',
        columns: pmCols,
        rows: [
          _okRow('Edge Ring', '파손 / Scratch / 오염'),
          _okRow('Support Cylinder', '파손 / Scratch / 오염'),
          _okRow('Rotor', '파손 / Scratch / 오염'),
          _okRow('HIR', '파손 / Scratch / 오염'),
          _okRow('Quartz Plate', '파손 / Scratch / 오염'),
          _okRow('Quartz Cover', '파손 / Scratch / 오염'),
        ],
        // 고정 참고사진(Edge Ring PM1/PM2) - 원본 문서 그대로 삽입
        referenceImageUrls: const [
          'assets/reference/atm_edge_ring_pm1.jpg',
          'assets/reference/atm_edge_ring_pm2.jpg',
        ],
        referenceImageLabels: const ['Edge Ring PM1', 'Edge Ring PM2'],
        photos: const ['Edge Ring PM1', 'Edge Ring PM2'],
      ),
      _tableItem(
        id: 'mp_1_8_emo_cover',
        order: 8,
        title: '1.8 EMO Cover 장착 확인 (국내 SEC 미 장착)',
        shortTitle: 'EMO Cover',
        columns: pmCols,
        rows: [_okRow('투명 Acrylic Cover 장착', '설명 참조')],
        referenceImageLabels: const ['EFEM 전면', 'EFEM 측면', 'PM 측면', 'PM 후면'],
      ),
      _tableItem(
        id: 'mp_1_9_lamp_vacpack',
        order: 9,
        title: '1.9 Lamp 진공 포장',
        shortTitle: 'Lamp 진공포장',
        description:
            '설명) 해외 출하 설비는 Lamp 2중 진공 포장, 방습제 적용 (출하 2주 전 Lamp 제조사 전달)',
        columns: pmCols,
        rows: [_okRow('Lamp 진공 포장', '양호 / 불량')],
      ),
      _tableItem(
        id: 'mp_1_10_exhaust_fix',
        order: 10,
        title: '1.10 출하 시 Exhaust Line 고정',
        shortTitle: 'Exhaust Line 고정',
        description: '설명) 출하 시 Exhaust Line 움직이지 않도록 고정',
        columns: pmCols,
        rows: [_okRow('Exhaust Line 고정', '양호 / 불량')],
      ),
      _tableItem(
        id: 'mp_1_11_gasbox_damper',
        order: 11,
        title: '1.11 Gas Box Damper 추가',
        shortTitle: 'Gas Box Damper',
        description: '설명) P2F, P3F, X1, X2 적용',
        columns: pmCols,
        rows: [_okRow('Gas Box Damper 추가', '장착 여부')],
      ),
      _tableItem(
        id: 'mp_1_12_photo5d',
        order: 12,
        title: '1.12 5D 사진 확인',
        shortTitle: '5D 사진',
        description: '각 모듈의 정면·후면·측면·상단·대각선 5방향 사진을 촬영하세요(TM은 설비 구조상 N/A).',
        columns: const ['정면', '후면', '측면', '상단', '대각선'],
        rows: [
          _okRow('EFEM', '사진 참조'),
          _okRow('TM', 'N/A'),
          _okRow('PM', '사진 참조'),
          _okRow('MPD', '사진 참조'),
          _okRow('Gate Valve', '사진 참조'),
        ],
        photos: const [
          'EFEM 정면',
          'EFEM 후면',
          'EFEM 측면',
          'EFEM 상단',
          'EFEM 대각선',
          'PM 정면',
          'PM 후면',
          'PM 측면',
          'PM 상단',
          'PM 대각선',
          'MPD 정면',
          'MPD 후면',
          'MPD 측면',
          'MPD 상단',
          'MPD 대각선',
          'Gate Valve PM1 정면(기준)',
          'Gate Valve PM1 정면(실제)',
          'Gate Valve PM1 안쪽면(기준)',
          'Gate Valve PM1 안쪽면(실제)',
          'Gate Valve PM2 정면(기준)',
          'Gate Valve PM2 정면(실제)',
          'Gate Valve PM2 안쪽면(기준)',
          'Gate Valve PM2 안쪽면(실제)',
        ],
      ),

      // ===== PART II H/W =====
      _tableItem(
        id: 'mp_2_1_chamber_leak',
        order: 13,
        title: '2.1 Chamber Leak Check (Test Value)',
        shortTitle: 'Chamber Leak',
        columns: pmCols,
        rows: [
          _numRow(
            'Initial Pressure 810Torr',
            spec: '≤-50mTorr/min',
            max: -50,
            unit: 'mTorr/min',
            noColor: true,
          ),
        ],
      ),
      _tableItem(
        id: 'mp_2_2_gasbox_leak',
        order: 14,
        title: '2.2 Gas Box Leak Check (Test Value) (Set psig: 40~70)',
        shortTitle: 'Gas Box Leak',
        columns: pmCols,
        rows: [
          _okRow('N2 Purge', 'Set psig±0.5'),
          _okRow('N2 50slm', 'Set psig±0.5'),
          _okRow('N2 20slm', 'Set psig±0.5'),
          _okRow('O2 20slm', 'Set psig±0.5'),
          _okRow('NH3 20slm', 'Set psig±0.5'),
          _okRow('He 15slm', 'Set psig±0.5'),
          _okRow('N2 100slm', 'Set psig±0.5'),
        ],
        referenceImageLabels: const ['PM1 전', 'PM1 후', 'PM2 전', 'PM2 후'],
      ),
      _tableItem(
        id: 'mp_2_3_regulator_leak',
        order: 15,
        title: '2.3 Regulator Leak Check',
        shortTitle: 'Regulator Leak',
        columns: pmCols,
        description:
            '※ SPEC: MFC 0SLM Setting 및 Regulator 압력을 50 psig 설정 후 Manual Valve를 잠그고 '
            'Gui 상 나타난 압력 변화 값(Δ)',
        rows: [
          _numRow('PN2_1(100SLM)', spec: '≤0.3 psig', max: 0.3, unit: 'psig'),
          _numRow('PN2_1(50SLM)', spec: '≤0.3 psig', max: 0.3, unit: 'psig'),
          _numRow('PN2_1(20SLM)', spec: '≤0.3 psig', max: 0.3, unit: 'psig'),
          _numRow('O2(20SLM)', spec: '≤0.3 psig', max: 0.3, unit: 'psig'),
          _numRow('NH3(20SLM)', spec: '≤0.3 psig', max: 0.3, unit: 'psig'),
          _numRow('He(15SLM)', spec: '≤0.3 psig', max: 0.3, unit: 'psig'),
        ],
        gasRowEditable: true,
      ),
      _tableItem(
        id: 'mp_2_4_mfc_flow',
        order: 16,
        title: '2.4 MFC Flow Check (Test Value), Unit: slm',
        shortTitle: 'MFC Flow',
        description:
            'PM1/PM2 각각 0% / 50% / 100% 유량 값을 입력하세요. (Set값 대비 ±1%, 0%는 0±0.5 허용)',
        columns: const [
          'PM1 0%',
          'PM1 50%',
          'PM1 100%',
          'PM2 0%',
          'PM2 50%',
          'PM2 100%',
        ],
        rows: [
          _mpGasFlowRow('PN2_1(100SLM)', 100),
          _mpGasFlowRow('PN2_1(50SLM)', 50),
          _mpGasFlowRow('PN2_1(20SLM)', 20),
          _mpGasFlowRow('O2(20SLM)', 20),
          _mpGasFlowRow('NH3(20SLM)', 20),
          _mpGasFlowRow('He(15SLM)', 15),
        ],
        gasRowEditable: true,
      ),
      _tableItem(
        id: 'mp_2_5_mfc_sn',
        order: 17,
        title: '2.5 MFC Serial Number Check',
        shortTitle: 'MFC S/N',
        checkPointColumnHeader: 'MFC',
        hideSpecColumn: true,
        columns: const ['Maker', 'P/N', 'S/N'],
        rows: [..._mpMfcSnChannelRows('CH#A'), ..._mpMfcSnChannelRows('CH#B')],
      ),
      _tableItem(
        id: 'mp_2_6_pressure_control',
        order: 18,
        title: '2.6 Pressure Control Check (Test Value)',
        shortTitle: 'Pressure Control',
        columns: pmCols,
        rows: [
          _numRow('Fully Open(100%)', spec: '≤3sec', max: 3, unit: 'sec'),
          _numRow('Close(0%)', spec: '≤3sec', max: 3, unit: 'sec'),
          _numRow('50% Open', spec: '≤3sec', max: 3, unit: 'sec'),
          _numRow(
            'Pressure = 780Torr',
            spec: '≤10sec, ±2 Torr',
            min: 778,
            max: 782,
            unit: 'Torr',
          ),
        ],
      ),
      _tableItem(
        id: 'mp_2_7_apc_sn',
        order: 19,
        title: '2.7 APC Serial Number Check',
        shortTitle: 'APC S/N',
        checkPointColumnHeader: 'APC',
        hideSpecColumn: true,
        columns: const ['Maker', 'P/N', 'S/N'],
        rows: [
          _mfcSnRow('CH#A APC'),
          _mfcSnRow('CH#A Controller'),
          _mfcSnRow('CH#B APC'),
          _mfcSnRow('CH#B Controller'),
        ],
      ),
      _tableItem(
        id: 'mp_2_8_baratron_setting',
        order: 20,
        title: '2.8 Baratron Gauge Setting Check (Value)',
        shortTitle: 'Baratron Setting',
        columns: pmCols,
        rows: [_okRow('1000torr', 'Hi:8.2v / Lo:7.1v')],
      ),
      _tableItem(
        id: 'mp_2_9_liftpin',
        order: 21,
        title: '2.9 Lift Pin 동작 Check (Test Value)',
        shortTitle: 'Lift Pin',
        columns: pmCols,
        rows: [
          _numRow(
            'Pin Up position',
            spec: 'Base plate기준 21.5mm±1',
            min: 20.5,
            max: 22.5,
            unit: 'mm',
          ),
          _numRow('Pin Up Time', spec: '≤5sec', max: 5, unit: 'sec'),
          _numRow('Pin Down Time', spec: '≤3sec', max: 3, unit: 'sec'),
          _okRow('Vibration', '없 음'),
          _okRow('Wafer slip', '없 음'),
        ],
      ),
      InspectionItemTemplate(
        id: 'mp_2_10_o2_analyzer',
        order: 22,
        title: '2.10 O2 Analyzer Check',
        shortTitle: 'O2 Analyzer',
        type: InspectionItemType.dataTable,
        tableColumns: pmCols,
        tableRows: [
          _numRow('Sample TEMP', spec: '750℃±3', min: 747, max: 753, unit: '℃'),
          _numRow('Sample LPH', spec: '12LPH±2', min: 10, max: 14, unit: 'LPH'),
          _numRow(
            'Gate Open O2 Sampling Check',
            spec: '>200000ppm',
            min: 200000,
            unit: 'ppm',
          ),
          _okRow('Firmware Ver. Check', '230622 Ver.5'),
        ],
        footnote:
            '※ SKH向 전용 항목(SEC向 작성 시 삭제): O2 CHK Step Peak값 확인(<1500ppm), '
            'O2 Peak Purge Time(0ppm, 30sec)',
        referenceImageUrls: const ['assets/reference/o2_analyzer_display.jpg'],
        ngReasons: const ['이상 있음', '기타'],
      ),
      _tableItem(
        id: 'mp_2_11_orifice',
        order: 23,
        title: '2.11 Orifice 장착 여부 확인 (OK / NG)',
        shortTitle: 'Orifice',
        columns: pmCols,
        rows: [
          _okRow('O2Analyzer Sampling단', 'Φ0.3'),
          _okRow('O2Analyzer Purge단', 'Φ0.5'),
          _okRow('Backside Purge', 'Φ0.6'),
        ],
        // [버그 수정] 원본 PDF(ATM_MP 복사.pdf 25~26페이지)를 직접 대조한
        // 결과, referenceImageUrls가 전혀 설정되지 않아 사진이 화면에
        // 표시되지 않던 버그. 또한 원본 25p의 "O2 Analyzer Purge&
        // Sampling단 VCR(30a)"/"Backside Purge Valve(22a)" 라벨 하단에는
        // 실제 사진이 비어있었고(원본 PDF 자체 누락), 26p에 Orifice
        // Φ0.3/Φ0.5(좌 1장), Φ0.6(우 1장)의 실제 사진 2장만 존재함.
        referenceImageUrls: const [
          'assets/reference/mp_orifice_left.jpg',
          'assets/reference/mp_orifice_right.jpg',
        ],
        referenceImageLabels: const [
          'Orifice Φ0.3 / Φ0.5',
          'Orifice Φ0.6',
        ],
      ),
      _tableItem(
        id: 'mp_2_12_pcw_flow',
        order: 24,
        title: '2.12 PCW Flow Check',
        shortTitle: 'PCW Flow',
        columns: pmCols,
        rows: [
          _numRow('Heater Block', spec: '≥50LPM', min: 50, unit: 'LPM'),
          _numRow('Chamber Wall', spec: '≥20LPM', min: 20, unit: 'LPM'),
          _numRow('Base Plate', spec: '≥10LPM', min: 10, unit: 'LPM'),
          _numRow('Cooler', spec: '≥2LPM', min: 2, unit: 'LPM'),
        ],
      ),
      _tableItem(
        id: 'mp_2_13_eurotherm',
        order: 25,
        title: '2.13 Eurotherm Setting Check (OK / NG)',
        shortTitle: 'Eurotherm Setting',
        columns: pmCols,
        rows: [_okRow('EUROTHERM Address', '1번')],
      ),
      _tableItem(
        id: 'mp_2_14_pt_gauge_zero',
        order: 26,
        title: '2.14 PT Gauge Zero Check',
        shortTitle: 'PT Gauge Zero',
        columns: pmCols,
        rows: [_okRow('N2 Purge', '30~55 psig±0')],
      ),
      _tableItem(
        id: 'mp_2_15_dp_gauge',
        order: 27,
        title: '2.15 DP Gauge Setting Check',
        shortTitle: 'DP Gauge Setting',
        columns: pmCols,
        rows: [
          _okRow('Heater Block (N/O 상태)', 'N/O, >100Pa'),
          _okRow('Chamber (N/O 상태)', 'N/O, >100Pa'),
          _okRow('Gas Box (N/O 상태)', 'N/O, >100Pa'),
          _okRow('Heater Block (GUI 매칭)', 'GUI-Gauge 값 매칭 여부'),
          _okRow('Chamber (GUI 매칭)', 'GUI-Gauge 값 매칭 여부'),
          _okRow('Gas Box (GUI 매칭)', 'GUI-Gauge 값 매칭 여부'),
        ],
      ),
      _tableItem(
        id: 'mp_2_16_heat_jacket',
        order: 28,
        title: '2.16 Heat Jacket 동작 Check',
        shortTitle: 'Heat Jacket',
        footnote: '● Hex Clamp 조립 방향 주의 / 자켓 조립 시 밸크로 최대한 당겨서 조립할 것.',
        columns: pmCols,
        rows: [
          _numRow(
            'Heat Jacket Temp',
            spec: '120℃±10',
            min: 110,
            max: 130,
            unit: '℃',
          ),
          _okRow('Alarm Test', 'Alarm 유/무'),
          _okRow('조립상태', '사진 참조'),
          _okRow('Center ring 적용', '고온 용'),
        ],
      ),
      _tableItem(
        id: 'mp_2_17_nh3_detector',
        order: 29,
        title: '2.17 NH3 Detector Check',
        shortTitle: 'NH3 Detector',
        columns: pmCols,
        rows: [
          _numRow(
            'Alarm Set',
            spec: 'LO: 0.7ppm',
            min: 0.6,
            max: 0.8,
            unit: 'ppm',
          ),
          _okRow('Alarm Test', 'Alarm 유/무'),
        ],
      ),
      _tableItem(
        id: 'mp_2_18_smoke_detector',
        order: 30,
        title: '2.18 Smoke Detector Check',
        shortTitle: 'Smoke Detector',
        columns: pmCols,
        rows: [_okRow('Alarm Test', 'Alarm 유/무')],
      ),
      _tableItem(
        id: 'mp_2_19_maglev',
        order: 31,
        title: '2.19 K-Maglev Check (1) - 기본 항목',
        shortTitle: 'K-Maglev 기본',
        description: 'Maglev Controller/Stator/SCB 기본 신호 및 S/N 확인.',
        labelColumnScale: 1.9,
        columns: pmCols,
        rows: [
          _okRow('Stator Alignment 상태', '측면밀착유/무'),
          _numRow(
            'SCB Signal Check(Analogue)',
            spec: 'DC4.8V~6.9V',
            min: 4.8,
            max: 6.9,
            unit: 'V',
          ),
          _numRow(
            'SCB Signal Check(HA Duty)',
            spec: '50%±2%',
            min: 48,
            max: 52,
            unit: '%',
          ),
          _numRow(
            'SCB Signal Check(HB Duty)',
            spec: '50%±2%',
            min: 48,
            max: 52,
            unit: '%',
          ),
          _numRow(
            'SCB Signal Check(HC Duty)',
            spec: '50%±2%',
            min: 48,
            max: 52,
            unit: '%',
          ),
          _textRow('Controller Serial Number'),
          _textRow('Stator Serial Number'),
          _textRow('SCB Serial Number'),
          _textRow('Firmware Version'),
        ],
        referenceImageUrls: const [
          'assets/reference/maglev_stator_align.jpg',
          'assets/reference/maglev_scb_check.jpg',
        ],
        referenceImageLabels: const [
          'Stator Align',
          'SCB Check',
        ],
      ),
      _tableItem(
        id: 'mp_2_19a_maglev_gain',
        order: 32,
        title: '2.19 K-Maglev Check (2) - Maglev 부상 Gain Check',
        shortTitle: 'K-Maglev Gain',
        description:
            '전용 소프트웨어 Gain 화면(붉은색 텍스트 대조)으로 각 파라미터 값을 확인하세요. '
            '1~14번은 지정 값 일치 여부(OK/NG), 15~20번은 측정값 범위를 확인합니다.',
        columns: pmCols,
        rows: [
          _okRow('Gain Check 1', '2.8'),
          _okRow('Gain Check 2', '0.00005'),
          _okRow('Gain Check 3', '0.5 / 0.25'),
          _okRow('Gain Check 4', '0'),
          _okRow('Gain Check 5', '2.0'),
          _okRow('Gain Check 6', '0.0001'),
          _okRow('Gain Check 7', '160'),
          _okRow('Gain Check 8', '120'),
          _okRow('Gain Check 9', '100'),
          _okRow('Gain Check 10', '110'),
          _okRow('Gain Check 11', '100'),
          _okRow('Gain Check 12', '110'),
          _okRow('Gain Check 13', '8'),
          _okRow('Gain Check 14', '512'),
          _numRow('Gain Check 15', spec: '3200~4000', min: 3200, max: 4000),
          _numRow('Gain Check 16', spec: '3200~4000', min: 3200, max: 4000),
          _numRow('Gain Check 17', spec: '3200~4000', min: 3200, max: 4000),
          _numRow('Gain Check 18', spec: '800~2000', min: 800, max: 2000),
          _numRow('Gain Check 19', spec: '800~2000', min: 800, max: 2000),
          _numRow('Gain Check 20', spec: '800~2000', min: 800, max: 2000),
        ],
        referenceImageUrls: const [
          'assets/reference/maglev_levitation_gain_check.jpg',
        ],
        referenceImageLabels: const [
          'Maglev 부상 Gain Check',
        ],
      ),
      _tableItem(
        id: 'mp_2_19b_maglev_motor_gain',
        order: 33,
        title: '2.19 K-Maglev Check (3) - Maglev Motor Gain Check',
        shortTitle: 'K-Maglev Motor Gain',
        description: '전용 소프트웨어 Motor Gain 화면으로 값 일치 여부를 확인하세요.',
        columns: pmCols,
        rows: [
          _okRow('Motor Gain Check 1', '50'),
          _okRow('Motor Gain Check 2', '50'),
          _okRow('Motor Gain Check 3', '20'),
          _okRow('Motor Gain Check 4', '60'),
          _okRow('Motor Gain Check 5', '1000'),
          _okRow('Motor Gain Check 6', '1000'),
          _okRow('Motor Gain Check 7', '200'),
          _okRow('Motor Gain Check 8', '130000'),
          _okRow('Motor Gain Check 9', '100'),
          _okRow('Maglev Phase Angle set Check', 'Angle 300'),
        ],
        referenceImageUrls: const [
          'assets/reference/maglev_motor_gain_check.jpg',
          'assets/reference/maglev_phase_angle_set_check.jpg',
        ],
        referenceImageLabels: const [
          'Maglev Motor Gain Check',
          'Maglev Phase Angle Set Check',
        ],
      ),
      _tableItem(
        id: 'mp_2_19c_maglev_hall_optimize',
        order: 34,
        title: '2.19 K-Maglev Check (4) - Maglev Hall Optimize Option Check',
        shortTitle: 'K-Maglev Hall Optimize',
        description: '전용 소프트웨어 Hall Optimize Option 화면으로 값 일치 여부를 확인하세요.',
        columns: pmCols,
        rows: [
          _okRow('Hall Optimize 1', '50'),
          _okRow('Hall Optimize 2', '20'),
          _okRow('Hall Optimize 3', '5'),
          _okRow('Hall Optimize 4', '1500'),
          _okRow('Hall Optimize 5', '1600'),
          _okRow('Hall Optimize 6', '13000'),
          _okRow('Hall Optimize 7', '50'),
          _okRow('Hall Optimize 8', '10'),
          _okRow('Hall Optimize 9', '20'),
          _okRow('Hall Optimize 10', '1'),
          _okRow('Hall Optimize 11', '50'),
          _okRow('Hall Optimize 12', '16'),
          _okRow('Hall Optimize 13', '1'),
        ],
        referenceImageUrls: const [
          'assets/reference/maglev_hall_optimize_option.jpg',
        ],
        referenceImageLabels: const [
          'Maglev Hall Optimize Option',
        ],
      ),
      _tableItem(
        id: 'mp_2_19d_maglev_xyz_sensor',
        order: 35,
        title: '2.19 K-Maglev Check (5) - Maglev X,Y,Z Sensor Check',
        shortTitle: 'K-Maglev XYZ Sensor',
        description:
            '설비군별 Rotation 가속 기준: ISSG 12초, LPO 12초, 12LR/LR2 8초, MP 8초 (가감속 명령어 참조)',
        columns: pmCols,
        rows: [
          _okRow('Rotor Direction', 'CCW'),
          _numRow(
            'Rotor Parking(X)',
            spec: '±0.500 이하',
            min: -0.5,
            max: 0.5,
            unit: 'mm',
          ),
          _numRow(
            'Rotor Parking(Y)',
            spec: '±0.500 이하',
            min: -0.5,
            max: 0.5,
            unit: 'mm',
          ),
          _numRow(
            'Rotor Parking(Z)',
            spec: '±0.500 이하',
            min: -0.5,
            max: 0.5,
            unit: 'mm',
          ),
          _numRow(
            'Rotor HOME(X)',
            spec: '±0.030 이하',
            min: -0.03,
            max: 0.03,
            unit: 'mm',
          ),
          _numRow(
            'Rotor HOME(Y)',
            spec: '±0.030 이하',
            min: -0.03,
            max: 0.03,
            unit: 'mm',
          ),
          _numRow(
            'Rotor HOME(Z)',
            spec: '±0.030 이하',
            min: -0.03,
            max: 0.03,
            unit: 'mm',
          ),
          _numRow('Rotor 가속 시간', spec: '8sec', max: 8, unit: 'sec'),
          _numRow('Rotor 정 정지', spec: '6.5sec 이하', max: 6.5, unit: 'sec'),
          _numRow(
            'Rotor RPM',
            spec: '240±1 RPM',
            min: 239,
            max: 241,
            unit: 'RPM',
          ),
        ],
        referenceImageUrls: const [
          'assets/reference/maglev_xyz_sensor_check.jpg',
        ],
        referenceImageLabels: const [
          'Maglev X,Y,Z Sensor Check',
        ],
      ),
      _tableItem(
        id: 'mp_2_19e_maglev_param_setting',
        order: 36,
        title: '2.19 K-Maglev Check (6) - Parameter Setting Check',
        shortTitle: 'K-Maglev Param Setting',
        description: '붉은색 텍스트 값만 대조 확인하세요.',
        columns: pmCols,
        rows: [
          _okRow('부상Parking Para 확인', 'Sf08000,01500,15000,02000,00010;'),
          _okRow(
            '전류제한시간증가확인 (붉은색만 확인)',
            'SI {{00480}},00328,{{03000}},01000,{{00005}},00005,{{00500}},00500;',
          ),
          _okRow(
            'MOSFET 전압 체크 (붉은색만 확인)',
            '{{Sv00800}},{{06000,00010}},04999,04999,04999,05001;',
          ),
        ],
      ),
      _tableItem(
        id: 'mp_2_20_baseplate_wafer',
        order: 37,
        title: '2.20 Base Plate ~ Wafer 높이 확인',
        shortTitle: 'BasePlate~Wafer',
        columns: pmCols,
        rows: [
          _numRow(
            'Base Plate ~ Wafer 높이',
            spec: '5.0±0.2mm',
            min: 4.8,
            max: 5.2,
            unit: 'mm',
          ),
        ],
      ),
      _tableItem(
        id: 'mp_2_21_signal_tower',
        order: 38,
        title: '2.21 Signal Tower Check (OK / NG)',
        shortTitle: 'Signal Tower',
        columns: const ['결과'],
        rows: [
          _okRow('Buzzer', 'Sound 유/무'),
          _okRow('Color 순서', '빨/노/녹(상부부터)'),
          _okRow('점등 여부 확인', 'On/Off'),
        ],
      ),
      _tableItem(
        id: 'mp_2_22_pyro_setting',
        order: 39,
        title: '2.22 Pyrometer Setting Check (OK / NG)',
        shortTitle: 'Pyrometer Setting',
        description: '아래 참고 사진(원본)과 동일하게 설정되어 있는지 확인 후 OK/NG 판정',
        columns: const ['결과'],
        rows: [
          _okRow('Set up 항목', '사진 참조'),
          _okRow('I/O Definitions', '사진 참조'),
          _okRow('Gain Change Temp', '사진 참조'),
        ],
        referenceImageLabels: const ['Pyrometer1', 'Pyrometer2,3&5,7'],
      ),
      _tableItem(
        id: 'mp_2_23_pyro_sn',
        order: 40,
        title: '2.23 Pyrometer Serial Number Check',
        shortTitle: 'Pyrometer S/N',
        footnote: 'Host & Firmware Ver : 1.16.1.23 / 1.16.1.33 (전체 PM 공통)',
        specColumnHeader: 'Pyro. No',
        columns: const ['Serial'],
        labelColumnScale: 0.55,
        specColumnScale: 0.6,
        dataColumnScale: 1.5,
        rows: [
          _textRow2('PM1', '1'),
          _textRow2('PM1', '2&3'),
          _textRow2('PM1', '4(5)&5(7)'),
          _textRow2('PM2', '1'),
          _textRow2('PM2', '2&3'),
          _textRow2('PM2', '4(5)&5(7)'),
        ],
      ),
      _tableItem(
        id: 'mp_2_24_blackbody',
        order: 41,
        title: '2.24 Black Body Calibration Check',
        shortTitle: 'Black Body',
        description: 'Pyro No.1,2,3,5,7. Spec : 900℃±0.5',
        columns: pmCols,
        rows: [
          _numRow(
            'Pyro No.1',
            spec: '900℃±0.5',
            min: 899.5,
            max: 900.5,
            unit: '℃',
          ),
          _numRow(
            'Pyro No.2',
            spec: '900℃±0.5',
            min: 899.5,
            max: 900.5,
            unit: '℃',
          ),
          _numRow(
            'Pyro No.3',
            spec: '900℃±0.5',
            min: 899.5,
            max: 900.5,
            unit: '℃',
          ),
          _numRow(
            'Pyro No.5',
            spec: '900℃±0.5',
            min: 899.5,
            max: 900.5,
            unit: '℃',
          ),
          _numRow(
            'Pyro No.7',
            spec: '900℃±0.5',
            min: 899.5,
            max: 900.5,
            unit: '℃',
          ),
        ],
      ),
      _tableItem(
        id: 'mp_2_25_response_cal',
        order: 42,
        title: '2.25 Response Calibration Check',
        shortTitle: 'Response Cal',
        description:
            'PM1/PM2 × Pyro No.1,2,3,5,7 최초/최종 Emissivity 측정값. Spec : 0.681±0.02\n'
            '※ 최초 측정 시점은 Response Cal. 후, 최종 측정 시점은 Particle Test 시 '
            '마지막 Bare Wafer 기준으로 측정한다.',
        columns: const ['최초 Emissivity', '최종 Emissivity'],
        rows: [
          for (final pm in ['PM1', 'PM2'])
            for (final pyro in ['1', '2', '3', '5', '7'])
              _numRow(
                '$pm Pyro No.$pyro',
                spec: '0.681±0.02',
                min: 0.661,
                max: 0.701,
              ),
        ],
      ),
      _tableItem(
        id: 'mp_2_26_reflection',
        order: 43,
        title: '2.26 Reflection Check',
        shortTitle: 'Reflection',
        description:
            'PM1/PM2 × Pyro No.1,2,3,5,7 Reflection 측정값(Emissivity 1 / 0.681 순).\n'
            'Spec : Emissivity 0.681 Wafer 9000±200 / High Emissivity(ex1) Wafer ≤6200',
        specColumnHeader: 'Pyro. No',
        columns: const ['Reflection(1)', 'Reflection(0.681)'],
        rows: [
          for (final pm in ['PM1', 'PM2'])
            for (final pyro in ['1', '2', '3', '5', '7'])
              _numRow(
                pm,
                spec: pyro,
                cellMin: const [null, 8800],
                cellMax: const [null, 9200],
                extraSpec:
                    'Emissivity 0.681 Wafer: 9000±200 / High Emissivity(ex1) Wafer: ≤6200',
                noColor: true,
              ),
        ],
      ),
      _tableItem(
        id: 'mp_2_27_auto_response',
        order: 44,
        title: '2.27 Auto Response Reflection Check',
        shortTitle: 'Auto Response',
        columns: pmCols,
        rows: [_okRow('Auto Response Cal', 'Auto Response Cal 진행 유/무')],
        referenceImageLabels: const [
          'PM1 Pyro 1',
          'PM1 Pyro2,3',
          'PM1 Pyro5,7',
          'PM2 Pyro 1',
          'PM2 Pyro2,3',
          'PM2 Pyro5,7',
        ],
      ),
      _tableItem(
        id: 'mp_2_28_lamp_pyro_zone',
        order: 45,
        title: '2.28 Lamp Check',
        shortTitle: 'Lamp Check',
        description:
            '설명) Manual Power 12%인가. Pyrometer별 담당 Zone의 Lamp 점등(OK/NG) 확인.',
        specColumnHeader: 'Zone',
        columns: pmCols,
        rows: [
          _okRow('Pyro_1', 'Zn1,Zn2,Zn3'),
          _okRow('Pyro_2', 'Zn4,Zn5,Zn6'),
          _okRow('Pyro_3', 'Zn7,Zn8'),
          _okRow('Pyro_5', 'Zn9,Zn10,Zn11'),
          _okRow('Pyro_7', 'Zn12,Zn13,Zn14,Zn15,Zn16,Zn17'),
        ],
      ),
      _tableItem(
        id: 'mp_2_28_lamp_watt',
        order: 46,
        title: '2.28 Lamp Check - Watt/수량/Lot',
        shortTitle: 'Lamp Watt/Lot',
        hideSpecColumn: true,
        columns: pmCols,
        rows: [
          _textRow('Watt Check [W]', '730W', true, false),
          _textRow('Generation Check [G]', '5GB', true, false),
          _textRow('수량 확인', '290EA', true, false),
          _textRow('Lot Number 확인', '', false, true),
        ],
        referenceImageLabels: const [
          'Lamp',
          'Lamp 방향',
          'PM1 실물 사진',
          'PM2 실물 사진',
        ],
      ),
      _tableItem(
        id: 'mp_2_29_mux_power',
        order: 47,
        title: '2.29 Mux Board Power Set Check',
        shortTitle: 'Mux Power',
        description: '설명) Lamp Power 13% 인가',
        columns: pmCols,
        rows: [
          _numRow('XRMS', spec: '1.29±0.2', min: 1.09, max: 1.49),
          _okRow('IRMS', 'Lamp 2EA 2.5±0.2 / Lamp 4EA 5±0.2'),
        ],
      ),
      _tableItem(
        id: 'mp_2_30_efem_fluorescent',
        order: 48,
        title: '2.30 EFEM 형광등 Type 확인',
        shortTitle: 'EFEM 형광등',
        columns: const ['결과'],
        rows: [
          _okRow('EFEM 내부 형광등 색상', 'YELLOW : 300~380LUX 준수'),
          _okRow('Protection Bar 치수 확인', '510mm, 920mm, 825mm'),
        ],
        referenceImageLabels: const ['Protection Bar', '형광등'],
      ),
      _tableItem(
        id: 'mp_2_31_robot_wafer_sensor',
        order: 49,
        title: '2.31 Robot Wafer Sensor Check',
        shortTitle: 'Robot Wafer Sensor',
        description:
            '설명) Mode를 눌러서 "Pro"로 이동하고 이후 "Pro1"로 이동, 위로 버튼을 누르면 '
            'dely가 나오면 Default 값이 "non"을 -> nod로 바꾸고 300을 설정합니다.',
        columns: const ['결과'],
        rows: [
          _okRow('Pusher 동작'),
          _okRow('Hot Arm Wafer Sensor Value Pro1: 300 확인 (Chattering)'),
          _okRow('AMP Type FX-301 확인'),
        ],
      ),
      _tableItem(
        id: 'mp_2_32_robot_sn',
        order: 50,
        title: '2.32 Robot Serial Number',
        shortTitle: 'Robot S/N',
        columns: const ['P/N', 'S/N'],
        hideSpecColumn: true,
        rows: [_textRow('Rorze Robot'), _textRow('EFEM')],
      ),
      _tableItem(
        id: 'mp_2_33_loadport',
        order: 51,
        title: '2.33 Load Port 동작 Check',
        shortTitle: 'Load Port',
        columns: const ['LP1', 'LP2', 'LP3'],
        rows: [
          _numRow(
            'FOUP Door Opening time(Mapping 포함)',
            spec: '≤20sec',
            max: 20,
            unit: 'sec',
          ),
          _numRow(
            'FOUP Door Closing time',
            spec: '≤10sec',
            max: 10,
            unit: 'sec',
          ),
          _okRow('FOUP Present sensor', 'On/Off'),
          _textRow('Load Port Type, Serial No', 'RV201-F07-001-2K'),
        ],
      ),
      _tableItem(
        id: 'mp_2_34_robot_data',
        order: 52,
        title: '2.34 Robot Data',
        shortTitle: 'Robot Data',
        columns: const ['결과'],
        rows: [
          _numRow('Robot Speed', spec: '60%', min: 55, max: 65, unit: '%'),
          _okRow('Wafer Off Check', 'ARM ORGN'),
          _okRow('Drop Check', 'Slow Stop'),
          _okRow('Standby WID', 'Invalid'),
        ],
        footnote:
            '설명) Rorze Robot Program Parameter 설정 값 확인\n'
            'Setting1: 36.Wafer Off Check / 42.Drop Check\n'
            'Setting2: 38.Standby WID',
        referenceImageLabels: const [
          'LP1',
          'LP2',
          'LP3',
          'PM1',
          'PM2',
          'Cooler1',
          'Cooler2',
          'Cooler3',
          'Dummy1',
          'Dummy2',
        ],
      ),
      _tableItem(
        id: 'mp_2_34b_robot_teaching',
        order: 53,
        title: '2.34 Robot Data - Teaching Data',
        shortTitle: 'Robot Teaching',
        description:
            'LP#1~3/Cooler#1~3/Dummy#1~2 Retry, CH#A/B Arm2 Load Ofst, Wafer Off/Drop Check/Standby WID',
        hideSpecColumn: true,
        columns: const ['결과'],
        rows: [
          _textRow('CH#A Arm2 Load Ofst'),
          _textRow('CH#B Arm2 Load Ofst'),
          _textRow('Cooler#1 Retry'),
          _textRow('Cooler#2 Retry'),
          _textRow('Cooler#3 Retry'),
          _textRow('Dummy#1 Retry'),
          _textRow('Dummy#2 Retry'),
          _textRow('LP#1 Push Wafer'),
          _textRow('LP#2 Push Wafer'),
          _textRow('LP#3 Push Wafer'),
          _okRow('Wafer Off Check'),
          _okRow('Drop Check'),
          _okRow('Standby WID'),
        ],
      ),
      _tableItem(
        id: 'mp_2_35_processed_sn',
        order: 54,
        title: '2.35 가공품 Serial Number Check',
        shortTitle: '가공품 S/N',
        hideSpecColumn: true,
        columns: pmCols,
        rows: [
          _textRow('Heater Block'),
          _textRow('Chamber'),
          _textRow('Gas Injector'),
          _textRow('Base Plate'),
          _textRow('Clamp Ring'),
          _textRow('Edge Ring'),
          _textRow('Support Ring'),
        ],
      ),
      _tableItem(
        id: 'mp_2_36_dsp_firmware',
        order: 55,
        title: '2.36 DSP Firmware Check',
        shortTitle: 'DSP Firmware',
        specColumnHeader: 'Firmware Version',
        columns: const ['결과'],
        footnote:
            'DSP Firmware Ver. Spec: SEC N/A(단종) / SKH M14 170405.0 / SKH M16 170405.0',
        rows: [_okRow('DSP Firmware', '하단 참조')],
      ),
      _tableItem(
        id: 'mp_2_37_heaterblock_gn2',
        order: 56,
        title: '2.37 Heater Block GN2 Check',
        shortTitle: 'Heater Block GN2',
        columns: pmCols,
        rows: [
          _numRow('GN2', spec: '100±5psig', min: 95, max: 105, unit: 'psig'),
        ],
      ),
      _tableItem(
        id: 'mp_2_38_regulator_pt',
        order: 57,
        title: '2.38 Regulator PT Pressure Check',
        shortTitle: 'Regulator PT',
        columns: pmCols,
        rows: [
          _numRow(
            'PT Pressure',
            spec: 'Set psig±0.5',
            min: -0.5,
            max: 0.5,
            unit: 'psig',
            noColor: true,
          ),
        ],
        referenceImageLabels: const [
          'PM1_Pre',
          'PM1_Post',
          'PM2_Pre',
          'PM2_Post',
        ],
      ),
      _tableItem(
        id: 'mp_2_39_o2_analyzer_vv',
        order: 58,
        title: '2.39 O2 Analyzer V/V Check',
        shortTitle: 'O2 Analyzer V/V',
        description:
            '설명) O2 Analyzer 방향으로 Gas가 Flow 되도록 화살표 방향 확인. 설비 내 모든 Valve Gas Flow 방향 확인 必',
        columns: pmCols,
        rows: [_okRow('V/V 방향 확인', '사진 참조')],
        referenceImageLabels: const ['O2 Analyzer Valve'],
      ),
      _tableItem(
        id: 'mp_2_40_gn2_leak',
        order: 59,
        title: '2.40 GN2 Line Leak Check (Initial Pressure: 0.4~0.6MPa)',
        shortTitle: 'GN2 Line Leak',
        columns: pmCols,
        rows: [
          _okRow('H/B Cooling Line Leak 유무', '10분 후 > 0MPa'),
          _okRow('Sol V/V&PCW Line Leak 유무', '10분 후 > 0MPa'),
        ],
        referenceImageLabels: const [
          'H/B Cooling Line 초기',
          'H/B Cooling Line 10분 후',
          'Sol V/V&PCW Purge Line 초기',
          'Sol V/V&PCW Purge Line 10분 후',
        ],
      ),

      // ===== PART III S/W =====
      _tableItem(
        id: 'mp_3_1_sw',
        order: 60,
        title: 'PART III S/W Check',
        shortTitle: 'S/W Check',
        hideSpecColumn: true,
        columns: pmCols,
        rows: [
          _textRow('S/W Version', 'RM.23.1.1_E02_NP'),
          _okRow('Hilscher Card 적용'),
          _okRow('MFC ECID 추가'),
          _okRow('1910 H/W interlock description 수정'),
          _okRow('NH3 Leak 방지 position interlock'),
          _okRow('Auto Purge 추가'),
          _okRow('RCMD 중복 방지'),
          _okRow('DCOP NULL 방지 초기화 기능'),
          _okRow('Rotation Speed Intlk (OL~)'),
          _okRow('EDA PC Setting Check'),
          _okRow('Anti-Virus Inspection'),
          _okRow('Software Set-Up Program Check'),
        ],
      ),

      // ===== PART IIII PROCESS TEST =====
      _tableItem(
        id: 'mp_4_1_hot_cycle',
        order: 61,
        title: '4.1 Hot Cycle Test (100slot / Chamber)',
        shortTitle: 'Hot Cycle Test',
        columns: pmCols,
        rows: [
          _textRow('Recipe', '815℃ 60S'),
          _okRow('Open loop Temp Profile Tune'),
          _okRow('Error 유/무', '무'),
          _numRow('Hot Cycle Wafer', spec: '100매', min: 100, unit: '매'),
        ],
      ),
      _tableItem(
        id: 'mp_4_2_edgering_seasoning',
        order: 62,
        title: '4.2 Edge Ring RTO Seasoning',
        shortTitle: 'Edge Ring Seasoning',
        columns: const ['결과'],
        rows: [
          _numRow('CH#A', spec: '>20매', min: 20, unit: '매'),
          _numRow('CH#B', spec: '>20매', min: 20, unit: '매'),
          _choiceRow('CH#A Type', const ['B', 'W'], 'Type (B or W)'),
          _choiceRow('CH#B Type', const ['B', 'W'], 'Type (B or W)'),
          _textRow('CH#A(Delivery Date)'),
          _textRow('CH#B(Delivery Date)'),
        ],
      ),
      _tableItem(
        id: 'mp_4_3_rto_profile',
        order: 63,
        title: '4.3 RTO Profile (Zero Offset)',
        shortTitle: 'RTO Profile',
        description: 'PM1, PM2 RTO Profile (그래프 참조)',
        columns: const ['결과'],
        rows: [
          TableRowTemplate(
            label: 'RTO Profile 확인',
            specText: '그래프 참조',
            referenceImageUrls: const [
              'assets/reference/rto_matching_chart.jpg',
            ],
            graphInput: true,
          ),
        ],
      ),
      _tableItem(
        id: 'mp_4_4_tool_matching',
        order: 64,
        title: '4.4 Tool Matching',
        shortTitle: 'Tool Matching',
        description: '설명) Pyro Temp, Emiss, Press, MTC, CWTC, BPTC, RMTC, WF',
        columns: pmCols,
        rows: [
          _textRow('Pyro Temp'),
          _textRow('Emissivity'),
          _textRow('Pressure'),
          _textRow('MTC'),
          _textRow('CWTC'),
          _textRow('BPTC'),
          _textRow('RMTC'),
          _textRow('WF (RPM)'),
          _textRow('O2'),
          _textRow('PCW H/T'),
          _textRow('PCW C/B'),
          _textRow('PCW B/P'),
        ],
      ),
      _tableItem(
        id: 'mp_4_5_particle_management',
        order: 65,
        title: '4.5 Particle Management Actions',
        shortTitle: 'Particle Mgmt',
        // 버그 수정(제보: "원본 보면 옆에 설명 엄청 많은데 설명이 다 지워져
        // 있다"): hideSpecColumn:true로 인해 숨겨져 있던 상세 설명(specText)
        // 을 복원하고 Spec 열 폭을 넓힌다.
        specColumnScale: 3.0,
        rows: [
          _okRow(
            '1. Back Bone 반입 시 Cleaning 진행',
            'TM Lid, L/L, FM 내부 N2 Blow 및 Cleaning 진행',
          ),
          _okRow(
            '2. Utility Gas Line N2 Purge 진행',
            'Main Utility Gas Valve Open (5분)',
          ),
          _okRow(
            '3. Utility Gas Line N2 Filter 적용',
            'Utility Gas Line N2 Filter 적용(PM,TM) + Filter 적용 N2 Gun Purge(1분)',
          ),
          _okRow(
            '4. 장비 Process Gas Line 체결 전 N2 Purge 진행',
            'VAC: RTS,MEB 9종/LPRR 8종, ATM: MP 14종/LPO 15종',
          ),
          _okRow(
            '5. Lift Pin Module 조립 전 Cleaning',
            'Guide shaft/Clamp nut/Magnet Tube/중공볼트/Guide bush/Magnet',
          ),
          _okRow('6. 장비 Clean Booth 적용', 'Clean Booth 적용 시점 확인'),
          _okRow(
            '7. Clean Room, Clean Booth Class 관리',
            'Clean Room 3000 Class, Clean Booth 100 Class 확인',
          ),
          _okRow(
            '8. 장비 Set-up 시 Cleaning',
            '1.Function Test(Black Body,Maglev Cal,Lift Pin Setting) 진행 시 Chamber 내부 Cleaning\n'
                '2.Robot Teaching 진행 시 EFEM 내부, TM Lid 및 내부, Load Lock, Aligner, Robot End Effector Cleaning',
          ),
          _okRow(
            '9. Load Lock Partition Check (양산 설비 Test Data 확보 후 지속 관리 여부 협의 예정)',
            '1.Wafer Place Up/Down 5회+Vent/Pumping 10회+TM 방향 Gate Valve Open/Close 5회 진행 후 Particle 측정\n'
                '2.Partition Test 전후 Particle Data 차이 없는지 확인',
          ),
          _okRow(
            '10. Particle Test 전 Cycle Purge 진행',
            '※System Cycle Purge: 각 MFC 최대유량 설정+Line별 Purge 60초 설정 후 12시간 진행 (MP/LPO는 200slm MFC를 50slm으로 진행)\n'
                '※수동 Cycle Purge(미구현시): 1)Vacuum상태 Line별 최대유량 10분씩(1시간) 2)전Line 10slm 설정 Flow(11시간), 총 12시간',
          ),
          _okRow(
            '11. 출하 전 장비 및 Process Kit Cleaning',
            '1.Process Kit 해체 및 Cleaning(Support/Edge Ring은 Dry wiper) '
                '2.Clamp Ring 체결 후 Heater Block Open 후 N2 Gun Purge/Cleaning '
                '3.B급 Quartz Window 해체 및 Clamp Ring,Chamber 내부 N2 Gun Purge/Cleaning '
                '4.Chamber 상부 투명 랩 적용 5.EFEM,TM,LL 내부 N2 Gun purge/Cleaning 진행 '
                '6.설비 외부 N2 Gun Purge 진행',
          ),
        ],
      ),
      _tableItem(
        id: 'mp_4_6_particle_test',
        order: 66,
        title: '4.6 Particle Test (Clean Booth 적용, FFU 미가동)',
        shortTitle: 'Particle Test',
        description: '각 Particle Size에서 <100EA, 각 PM Particle total < 200EA',
        columns: const ['결과'],
        rows: [
          _numRow('PM1 0.060~0.090㎛', spec: '<100EA', max: 100, unit: 'EA'),
          _numRow('PM1 0.090~0.200㎛', spec: '<100EA', max: 100, unit: 'EA'),
          _numRow('PM1 0.200이상㎛', spec: '<100EA', max: 100, unit: 'EA'),
          _numRow('PM2 0.060~0.090㎛', spec: '<100EA', max: 100, unit: 'EA'),
          _numRow('PM2 0.090~0.200㎛', spec: '<100EA', max: 100, unit: 'EA'),
          _numRow('PM2 0.200이상㎛', spec: '<100EA', max: 100, unit: 'EA'),
        ],
      ),

      // ===== PART IIIII WIRE CONNECTION CHECK (압축 재현) =====
      _tableItem(
        id: 'mp_5_wire_connection_check_1',
        order: 67,
        title: 'WIRE CONNECTION CHECK (1)',
        shortTitle: 'Wire Connection Check (1)',
        rows: _mpWireConnectionCheckRows(part: 1),
      ),
      _tableItem(
        id: 'mp_5_wire_connection_check_2',
        order: 68,
        title: 'WIRE CONNECTION CHECK (2)',
        shortTitle: 'Wire Connection Check (2)',
        rows: _mpWireConnectionCheckRows(part: 2),
      ),
    ];
    items.sort((a, b) => a.order.compareTo(b.order));
    return InspectionTemplateSet(
      id: 'tpl_mp',
      groupId: 'grp_mp',
      name: 'MP (KORONA RTP-12MP) SEC 검수 양식',
      items: items,
      revisionHistory: _mpRevisionHistory(),
    );
  }

  static List<RevisionEntry> _mpSkhRevisionHistory() => [
    RevisionEntry(
      revNo: 'Rev. E00',
      content:
          '채번 방식 변경, History 추가, S/W 검수 항목 추가, 항목 명칭 변경, DSP Firmware Ver. Check 기준 삽입',
      date: '2024.03.26',
      author: '송상현',
    ),
    RevisionEntry(
      revNo: 'Rev. E01',
      content: '[Process Test]측에 Particle Test 항목 추가',
      date: '2024.05.07',
      author: '송상현',
    ),
    RevisionEntry(
      revNo: 'Rev. E02',
      content: '일부 Spec SKH向 Matching, RTN 산화, 고반사판 확인 항목 추가',
      date: '2024.07.31',
      author: '송상현',
    ),
    RevisionEntry(
      revNo: 'Rev. E03',
      content: 'H/W 검사 內 He Leak Check 항목 추가(FS요청)(2.2)',
      date: '2024.08.19',
      author: '송상현',
    ),
    RevisionEntry(
      revNo: 'Rev. E04',
      content: 'GN2 Line Leak Check 항목 추가(FS요청)',
      date: '2024.10.22',
      author: '송상현',
    ),
    RevisionEntry(
      revNo: 'Rev. E05',
      content: 'Gate Valve O-Ring 재질 Check 항목 추가(FS요청)',
      date: '2024.11.08',
      author: '송상현',
    ),
    RevisionEntry(
      revNo: 'Rev. E06',
      content: 'Wafer Slip 여부 Check 항목 추가(FS요청, 2.43 항목)',
      date: '2025.01.07',
      author: '송상현',
    ),
    RevisionEntry(
      revNo: 'Rev. E07',
      content:
          'Orifice 적용 부위 추가, EXH DP Gauge Spec 부등호 추가, Maglev 가감속 SW 매칭 검수 '
          '항목 추가, O2 TTTM 평가 내용 추가, Robot Sensor 평가 항목 추가, EFEM MCUL 눈관리 '
          '항목 추가, EFEM Mode Switch Check 항목 추가, 양산 Config 적용 여부 Check 항목 '
          '추가, Hot Cycle 매수 변경(200 -> 100)',
      date: '2025.02.12',
      author: '송상현',
    ),
    RevisionEntry(
      revNo: 'Rev. E08',
      content:
          'Particle Management Actions (4.6 신규 항목 추가) / Particle Test: Clean Booth '
          '적용 명시, SPEC 추가 (4.7 내용 수정)',
      date: '2025.05.27',
      author: '정원우',
    ),
    RevisionEntry(
      revNo: 'Rev. E09',
      content:
          '품질팀 Double Check 6항목 검수 확인란 추가 (Maglev Cal., BlackBody Cal., '
          'Robot Teaching, Response Cal., RTO, Hot Cycle)',
      date: '2025.06.19',
      author: '정원우',
    ),
    RevisionEntry(
      revNo: 'Rev. E10',
      content:
          '4.6 Particle Management Actions 11번 항목: Particle 방지 목적 Cleaning 상세 작업 추가',
      date: '2025.09.08',
      author: '정원우',
    ),
    RevisionEntry(
      revNo: 'Rev. E11',
      content: '1.12 5D 사진: Gate Valve 정면, 측면 사진 추가',
      date: '2025.10.01',
      author: '정원우',
    ),
    RevisionEntry(
      revNo: 'Rev. E12',
      content: '2.4 Regulator Leak Check 항목 추가 / 기존 항목 순번 조정',
      date: '2026.02.04',
      author: '정원우',
    ),
    RevisionEntry(
      revNo: 'Rev. E13',
      content: '2.24 Response Calibration Check Emissivity 최종 측정 항목 추가',
      date: '2026.06.01',
      author: '정원우',
    ),
  ];

  /// MP(ATM, KORONA RTP-12MP) 설비군 SKH 전용 검수 양식 (SEC 양식의
  /// 오버라이드).
  ///
  /// 원본 문서: KORONA RTP-12MP INSPECTION CHECK SHEET (SKH向, Rev.E13/
  /// 2026.06, 83페이지). SEC(mpTemplateSet) 대비 "차이나는 부분만" 반영한다
  /// (요청: "차이나는 부분만 반영해줘"). WIRE CONNECTION CHECK, PART III
  /// S/W는 두 문서가 완전히 동일함을 diff로 확인하여 SEC 항목을 그대로
  /// copyWith로 재사용한다.
  ///
  /// SEC 대비 주요 차이:
  /// - 1.12: Gate Valve 사진 결과값 차이(PM1만 OK, PM2는 N/A) + 1.13
  ///   Gate Valve O-Ring 재질 확인 신규 항목 추가
  /// - 2.2(SEC 없음) He Leak Check 신규 삽입 → 이후 번호 전체 +1
  /// - 2.3(SEC 2.2) Gas Box Leak: 가스 종류 차이(NH3/He 없음, O2 100sccm/
  ///   N2 200slm 추가)
  /// - 2.4(SEC 2.3) Regulator Leak: 가스 종류 차이(O2 100sccm 추가, NH3/He 없음)
  /// - 2.5(SEC 2.4) MFC Flow: 위와 동일 가스 구성 차이
  /// - 2.6(SEC 2.5) MFC S/N: Maker 전부 Horiba, CH#A/B 대신 PM1_/PM2_ 명명,
  ///   가스 종류 차이
  /// - 2.8(SEC 2.7) APC S/N: PM1_APC/PM2_APC 단일 행 구조(SEC는 APC+Controller 2행씩)
  /// - 2.10(SEC 2.9) Lift Pin: Pin Up position spec 22.5mm±1 (SEC 21.5mm±1)
  /// - 2.11(SEC 2.10) O2 Analyzer: 5,6번 행(Peak값/Purge Time) 실제 포함(SEC는 footnote로 제외)
  /// - 2.12(SEC 2.11) Orifice: Backside Purge 대신 Lift/Pyro Purge/Chamber Interlock 3행
  /// - 2.16(SEC 2.16 Heat Jacket), 2.17(SEC NH3 Detector) 미존재 → 삭제
  /// - 2.18(SEC 2.19) K-Maglev 기본: SCB 서버 S/N 등 값만 차이(구조 동일, SEC 재사용)
  /// - 2.18(5) Maglev XYZ: Rotor 정 정지 spec이 "6500sec 이하"로 변경(SEC 6.5sec),
  ///   설명 문구 삭제
  /// - 2.18(6) Parameter Setting: 가감속 SW 확인 행 신규 추가
  /// - 2.24(SEC 2.25) Response Calibration: 최종 Emissivity 열 추가는 SEC와 동일(E13→E12 반영됨)
  /// - 2.29(SEC 2.31) Robot Wafer Sensor: AMP Type FX-501(SEC FX-301) + Idle 감도/
  ///   Wafer 유무 감지/안착 Reading 3개 신규 항목 추가
  /// - 2.33(SEC 없음) EFEM MCUL 눈관리 Check 신규
  /// - 2.34(SEC 없음) EFEM Mode Switch Check 신규
  /// - 2.37(SEC 2.36) DSP Firmware footnote: SEC(단종) 행 제외, SKH M14/M16만
  /// - 2.40(SEC 2.39) O2 Analyzer V/V: "설비 내 모든 Valve 방향 확인 必" 문구 추가(내용 동일)
  /// - 2.41(SEC 없음) 고반사판 가공상태 Check 신규
  /// - 2.43(SEC 없음) Wafer Slip 여부 Check 신규
  /// - 2.44(SEC 없음) 양산 Config 적용 Check 신규
  /// - 4.2(SEC 없음) RTN 산화 Check 신규 → PART IIII 번호 전체 +1(4.3~4.7)
  /// - PART III S/W, WIRE CONNECTION CHECK: SEC와 100% 동일(diff 확인) → 재사용
  static InspectionTemplateSet mpSkhTemplateSet() {
    const pmCols = ['PM1', 'PM2'];
    final sec = {for (final t in mpTemplateSet().items) t.id: t};
    final items = <InspectionItemTemplate>[
      // ===== PART I 외관 검사 (1.1~1.11은 SEC와 동일, id/order만 교체) =====
      sec['mp_1_1_sticker']!.copyWith(id: 'mp_skh_1_1_sticker', order: 1),
      sec['mp_1_2_imark']!.copyWith(id: 'mp_skh_1_2_imark', order: 2),
      sec['mp_1_3_cover']!.copyWith(id: 'mp_skh_1_3_cover', order: 3),
      sec['mp_1_4_paint']!.copyWith(id: 'mp_skh_1_4_paint', order: 4),
      sec['mp_1_5_label']!.copyWith(id: 'mp_skh_1_5_label', order: 5),
      sec['mp_1_6_cable']!.copyWith(
        id: 'mp_skh_1_6_cable',
        order: 6,
        description:
            '설명)\n'
            '1. 케이블 지름의 20배 원으로 설치\n'
            '2. 케이블 묶는 강도의 적정여부 - 난 연성재질(파란색): 고온이나 내압이 요구되는 Cable류\n'
            '3. 강/약전 Cable 분리 정리(약전: AC 48V이하); AC, DC, Signal 별도 분리\n'
            '4. 설비 내 말아놓지 않고 Cable 최적화 적용되어야 함',
      ),
      sec['mp_1_7_processkit']!.copyWith(id: 'mp_skh_1_7_processkit', order: 7),
      sec['mp_1_8_emo_cover']!.copyWith(id: 'mp_skh_1_8_emo_cover', order: 8),
      sec['mp_1_9_lamp_vacpack']!.copyWith(
        id: 'mp_skh_1_9_lamp_vacpack',
        order: 9,
      ),
      sec['mp_1_10_exhaust_fix']!.copyWith(
        id: 'mp_skh_1_10_exhaust_fix',
        order: 10,
      ),
      sec['mp_1_11_gasbox_damper']!.copyWith(
        id: 'mp_skh_1_11_gasbox_damper',
        order: 11,
      ),
      // 1.12: SEC와 거의 동일하나 Gate Valve 결과값(PM1만 OK, 측면도 OK)이 다름
      _tableItem(
        id: 'mp_skh_1_12_photo5d',
        order: 12,
        title: '1.12 5D 사진 확인',
        shortTitle: '5D 사진',
        description: '각 모듈의 정면·후면·측면·상단·대각선 5방향 사진을 촬영하세요(TM은 설비 구조상 N/A).',
        columns: const ['정면', '후면', '측면', '상단', '대각선'],
        rows: [
          _okRow('EFEM', '사진 참조'),
          _okRow('TM', 'N/A'),
          _okRow('PM', '사진 참조'),
          _okRow('MPD', '사진 참조'),
          _okRow('Gate Valve', '사진 참조'),
        ],
        photos: const [
          'EFEM 정면',
          'EFEM 후면',
          'EFEM 측면',
          'EFEM 상단',
          'EFEM 대각선',
          'PM 정면',
          'PM 후면',
          'PM 측면',
          'PM 상단',
          'PM 대각선',
          'MPD 정면',
          'MPD 후면',
          'MPD 측면',
          'MPD 상단',
          'MPD 대각선',
          'Gate Valve PM1 정면',
          'Gate Valve PM1 측면',
          'Gate Valve PM2 정면',
          'Gate Valve PM2 측면',
        ],
      ),
      // 1.13: SKH 전용 신규 항목
      _tableItem(
        id: 'mp_skh_1_13_gatevalve_oring',
        order: 13,
        title: '1.13 Gate Valve O-Ring 재질 확인',
        shortTitle: 'Gate Valve O-Ring',
        description: '설명) Gate Valve의 Door Plate 측 O-Ring 재질이 FFKM인지 확인할 것.',
        columns: pmCols,
        rows: [
          _okRow('Gate Valve Door Plate O-Ring', 'AS568-372-4175-00(FFKM)'),
        ],
        referenceImageLabels: const ['FFKM O-Ring 사진'],
      ),

      // ===== PART II H/W =====
      _tableItem(
        id: 'mp_skh_2_1_chamber_leak',
        order: 14,
        title: '2.1 Chamber Leak Check (Test Value)',
        shortTitle: 'Chamber Leak',
        columns: pmCols,
        rows: [
          _numRow(
            'Initial Pressure 810Torr',
            spec: '≤-50mTorr/min',
            max: -50,
            unit: 'mTorr/min',
            noColor: true,
          ),
        ],
      ),
      // 2.2: SKH 전용 신규 He Leak Check
      _tableItem(
        id: 'mp_skh_2_2_he_leak',
        order: 15,
        title: '2.2 He Leak Check',
        shortTitle: 'He Leak',
        footnote: '※ 각 Point 별 1분동안 He 살포 후 변화가 없어야 됨.',
        columns: const ['PM1', 'PM2', 'PM3'],
        rows: [
          _okRow('Chamber', '이상 유/무'),
          _okRow('Gas Line', '이상 유/무'),
          _okRow('Gas Box', '이상 유/무'),
        ],
        referenceImageLabels: const [
          'Chamber Pre',
          'Chamber Post',
          'PM1',
          'PM2',
        ],
      ),
      _tableItem(
        id: 'mp_skh_2_3_gasbox_leak',
        order: 16,
        title: '2.3 Gas Box Leak Check (Test Value) (Set psig: 40~70)',
        shortTitle: 'Gas Box Leak',
        columns: pmCols,
        rows: [
          _numRow(
            'N2 Purge',
            spec: 'Set psig±0.5',
            min: -0.5,
            max: 0.5,
            unit: 'psig',
            noColor: true,
          ),
          _numRow(
            'N2 50slm',
            spec: 'Set psig±0.5',
            min: -0.5,
            max: 0.5,
            unit: 'psig',
            noColor: true,
          ),
          _numRow(
            'N2 20slm',
            spec: 'Set psig±0.5',
            min: -0.5,
            max: 0.5,
            unit: 'psig',
            noColor: true,
          ),
          _numRow(
            'O2 20slm',
            spec: 'Set psig±0.5',
            min: -0.5,
            max: 0.5,
            unit: 'psig',
            noColor: true,
          ),
          _numRow(
            'O2 100sccm',
            spec: 'Set psig±0.5',
            min: -0.5,
            max: 0.5,
            unit: 'psig',
            noColor: true,
          ),
          _numRow(
            'N2 200slm',
            spec: 'Set psig±0.5',
            min: -0.5,
            max: 0.5,
            unit: 'psig',
            noColor: true,
          ),
        ],
        gasRowEditable: true,
      ),
      _tableItem(
        id: 'mp_skh_2_4_regulator_leak',
        order: 17,
        title: '2.4 Regulator Leak Check',
        shortTitle: 'Regulator Leak',
        description:
            '※ SPEC: MFC 0SLM Setting 및 Regulator 압력을 50 psig 설정 후 Manual Valve를 '
            '잠그고 Gui 상 나타난 압력 변화 값(Δ)',
        columns: pmCols,
        rows: [
          _numRow('PN2_1(200SLM)', spec: '≤0.3 psig', max: 0.3, unit: 'psig'),
          _numRow('PN2_1(50SLM)', spec: '≤0.3 psig', max: 0.3, unit: 'psig'),
          _numRow('PN2_1(20SLM)', spec: '≤0.3 psig', max: 0.3, unit: 'psig'),
          _numRow('O2(20SLM)', spec: '≤0.3 psig', max: 0.3, unit: 'psig'),
          _numRow('O2(100sccm)', spec: '≤0.3 psig', max: 0.3, unit: 'psig'),
          _numRow('PN2_1(200SLM)', spec: '≤0.3 psig', max: 0.3, unit: 'psig'),
        ],
        gasRowEditable: true,
      ),
      _tableItem(
        id: 'mp_skh_2_5_mfc_flow',
        order: 18,
        title: '2.5 MFC Flow Check (Test Value), Unit: slm',
        shortTitle: 'MFC Flow',
        description:
            'PM1/PM2 각각 0% / 50% / 100% 유량 값을 입력하세요. (Set값 대비 ±1%, 0%는 0±0.5 허용)',
        columns: const [
          'PM1 0%',
          'PM1 50%',
          'PM1 100%',
          'PM2 0%',
          'PM2 50%',
          'PM2 100%',
        ],
        rows: [
          _mpGasFlowRow('PN2_1(200SLM)', 200),
          _mpGasFlowRow('PN2_1(50SLM)', 50),
          _mpGasFlowRow('PN2_1(20SLM)', 20),
          _mpGasFlowRow('O2(20SLM)', 20),
          _mpGasFlowRow('O2(100sccm)', 20),
          _mpGasFlowRow('PN2_1(200SLM)', 15),
        ],
        gasRowEditable: true,
      ),
      _tableItem(
        id: 'mp_skh_2_6_mfc_sn',
        order: 19,
        title: '2.6 MFC Serial Number Check',
        shortTitle: 'MFC S/N',
        checkPointColumnHeader: 'MFC',
        hideSpecColumn: true,
        columns: const ['Maker', 'P/N', 'S/N'],
        rows: [
          for (final g in [
            'PN2_1(200SLM)',
            'PN2_1(50SLM)',
            'PN2_1(20SLM)',
            'PN2_1(200SLM)',
            'O2(20SLM)',
            'O2(100sccm)',
          ])
            _mfcSnRow('PM1_$g'),
          for (final g in [
            'PN2_1(200SLM)',
            'PN2_1(50SLM)',
            'PN2_1(20SLM)',
            'PN2_1(200SLM)',
            'O2(20SLM)',
            'O2(100sccm)',
          ])
            _mfcSnRow('PM2_$g'),
        ],
      ),
      _tableItem(
        id: 'mp_skh_2_7_pressure_control',
        order: 20,
        title: '2.7 Pressure Control Check (Test Value)',
        shortTitle: 'Pressure Control',
        columns: pmCols,
        rows: [
          _numRow('Fully Open(100%)', spec: '≤3sec', max: 3, unit: 'sec'),
          _numRow('Close(0%)', spec: '≤3sec', max: 3, unit: 'sec'),
          _numRow('50% Open', spec: '≤3sec', max: 3, unit: 'sec'),
          _numRow(
            'Pressure = 780Torr',
            spec: '≤10sec, ±2 Torr',
            min: 778,
            max: 782,
            unit: 'Torr',
          ),
        ],
      ),
      _tableItem(
        id: 'mp_skh_2_8_apc_sn',
        order: 21,
        title: '2.8 APC Serial Number Check',
        shortTitle: 'APC S/N',
        checkPointColumnHeader: 'APC',
        hideSpecColumn: true,
        columns: const ['Maker', 'P/N', 'S/N'],
        rows: [_mfcSnRow('PM1_APC'), _mfcSnRow('PM2_APC')],
      ),
      sec['mp_2_8_baratron_setting']!.copyWith(
        id: 'mp_skh_2_9_baratron_setting',
        order: 22,
        title: '2.9 Baratron Gauge Setting Check (Value)',
      ),
      // 2.10: Pin Up position spec이 SEC(21.5mm±1)와 다름(22.5mm±1)
      _tableItem(
        id: 'mp_skh_2_10_liftpin',
        order: 23,
        title: '2.10 Lift Pin 동작 Check (Test Value)',
        shortTitle: 'Lift Pin',
        columns: pmCols,
        rows: [
          _numRow(
            'Pin Up position',
            spec: 'Base plate기준 22.5mm±1',
            min: 21.5,
            max: 23.5,
            unit: 'mm',
          ),
          _numRow('Pin Up Time', spec: '≤5sec', max: 5, unit: 'sec'),
          _numRow('Pin Down Time', spec: '≤3sec', max: 3, unit: 'sec'),
          _okRow('Vibration', '없 음'),
          _okRow('Wafer slip', '없 음'),
        ],
      ),
      // 2.11: SEC는 footnote로 5,6번(SKH 전용) 제외했으나 SKH는 실제 포함
      InspectionItemTemplate(
        id: 'mp_skh_2_11_o2_analyzer',
        order: 24,
        title: '2.11 O2 Analyzer Check',
        shortTitle: 'O2 Analyzer',
        type: InspectionItemType.dataTable,
        tableColumns: pmCols,
        tableRows: [
          _numRow('Sample TEMP', spec: '750℃±3', min: 747, max: 753, unit: '℃'),
          _numRow('Sample LPH', spec: '12LPH±2', min: 10, max: 14, unit: 'LPH'),
          _numRow(
            'Gate Open O2 Sampling Check',
            spec: '>200000ppm',
            min: 200000,
            unit: 'ppm',
          ),
          _okRow('Firmware Ver. Check', '230622 Ver.5'),
          _numRow(
            'O2 CHK Step Peak값 확인',
            spec: '<1500ppm',
            max: 1500,
            unit: 'ppm',
          ),
          _okRow('O2 Peak Purge Time', '0ppm, 30sec'),
        ],
        referenceImageUrls: const ['assets/reference/o2_analyzer_display.jpg'],
        ngReasons: const ['이상 있음', '기타'],
      ),
      // 2.12: Orifice 구성이 SEC(Backside Purge)와 다름(Lift/Pyro/Chamber Interlock)
      _tableItem(
        id: 'mp_skh_2_12_orifice',
        order: 25,
        title: '2.12 Orifice 장착 여부 확인 (OK / NG)',
        shortTitle: 'Orifice',
        columns: pmCols,
        rows: [
          _okRow('O2Analyzer Sampling단', 'Φ0.3'),
          _okRow('O2Analyzer Purge단', 'Φ0.5'),
          _okRow('Lift Purge', 'Φ0.3'),
          _okRow('Pyro Purge', 'Φ0.3'),
          _okRow('Chamber Interlock', 'Φ0.3'),
        ],
        // [버그 수정] 원본 PDF(ATM_MP_SKH 복사.pdf 26~27페이지)를 직접
        // 대조한 결과, referenceImageUrls가 전혀 설정되지 않아 사진 4장이
        // 전부 화면에 표시되지 않던 버그였음(제보 사례와 동일한 패턴).
        // 원본은 4개의 사진(각 사진 안에 Orifice Φ 수치가 오버레이됨)으로
        // 구성되며, referenceImageLabels도 7개로 뒤섞여 있던 것을 실제
        // 사진 개수(4개)에 맞춰 바로잡는다.
        referenceImageUrls: const [
          'assets/reference/mp_skh_orifice_o2_vcr.jpg',
          'assets/reference/mp_skh_orifice_lift_purge.jpg',
          'assets/reference/mp_skh_orifice_pyro_purge.jpg',
          'assets/reference/mp_skh_orifice_chamber_interlock.jpg',
        ],
        referenceImageLabels: const [
          'O2 Purge&Sampling단 VCR(30a)',
          'Lift Purge(15a)',
          'Pyro Purge(14a)',
          'Chamber Interlock(25a)',
        ],
      ),
      sec['mp_2_12_pcw_flow']!.copyWith(
        id: 'mp_skh_2_13_pcw_flow',
        order: 26,
        title: '2.13 PCW Flow Check',
      ),
      sec['mp_2_13_eurotherm']!.copyWith(
        id: 'mp_skh_2_14_eurotherm',
        order: 27,
        title: '2.14 Eurotherm Setting Check (OK / NG)',
      ),
      sec['mp_2_14_pt_gauge_zero']!.copyWith(
        id: 'mp_skh_2_15_pt_gauge_zero',
        order: 28,
        title: '2.15 PT Gauge Zero Check',
      ),
      sec['mp_2_15_dp_gauge']!.copyWith(
        id: 'mp_skh_2_16_dp_gauge',
        order: 29,
        title: '2.16 DP Gauge Setting Check',
      ),
      // SEC의 2.16 Heat Jacket / 2.17 NH3 Detector는 SKH 양식에 존재하지 않음(삭제)
      sec['mp_2_18_smoke_detector']!.copyWith(
        id: 'mp_skh_2_17_smoke_detector',
        order: 30,
        title: '2.17 Smoke Detector Check',
      ),
      // 2.18 K-Maglev (1)~(4): SEC와 구조 동일(값만 차이), copyWith 재사용
      sec['mp_2_19_maglev']!.copyWith(
        id: 'mp_skh_2_18_maglev',
        order: 31,
        title: '2.18 K-Maglev Check (1) - 기본 항목',
      ),
      sec['mp_2_19a_maglev_gain']!.copyWith(
        id: 'mp_skh_2_18a_maglev_gain',
        order: 32,
        title: '2.18 K-Maglev Check (2) - Maglev 부상 Gain Check',
      ),
      sec['mp_2_19b_maglev_motor_gain']!.copyWith(
        id: 'mp_skh_2_18b_maglev_motor_gain',
        order: 33,
        title: '2.18 K-Maglev Check (3) - Maglev Motor Gain Check',
      ),
      sec['mp_2_19c_maglev_hall_optimize']!.copyWith(
        id: 'mp_skh_2_18c_maglev_hall_optimize',
        order: 34,
        title: '2.18 K-Maglev Check (4) - Maglev Hall Optimize Option Check',
      ),
      // 2.18(5): Rotor 정 정지 spec이 SEC(6.5sec 이하)와 다름(6500sec 이하 — 원문 그대로 반영)
      _tableItem(
        id: 'mp_skh_2_18d_maglev_xyz_sensor',
        order: 35,
        title: '2.18 K-Maglev Check (5) - Maglev X,Y,Z Sensor Check',
        shortTitle: 'K-Maglev XYZ Sensor',
        columns: pmCols,
        rows: [
          _okRow('Rotor Direction', 'CCW'),
          _numRow(
            'Rotor Parking(X)',
            spec: '±0.500 이하',
            min: -0.5,
            max: 0.5,
            unit: 'mm',
          ),
          _numRow(
            'Rotor Parking(Y)',
            spec: '±0.500 이하',
            min: -0.5,
            max: 0.5,
            unit: 'mm',
          ),
          _numRow(
            'Rotor Parking(Z)',
            spec: '±0.500 이하',
            min: -0.5,
            max: 0.5,
            unit: 'mm',
          ),
          _numRow(
            'Rotor HOME(X)',
            spec: '±0.030 이하',
            min: -0.03,
            max: 0.03,
            unit: 'mm',
          ),
          _numRow(
            'Rotor HOME(Y)',
            spec: '±0.030 이하',
            min: -0.03,
            max: 0.03,
            unit: 'mm',
          ),
          _numRow(
            'Rotor HOME(Z)',
            spec: '±0.030 이하',
            min: -0.03,
            max: 0.03,
            unit: 'mm',
          ),
          _numRow('Rotor 정 정지', spec: '6500sec 이하', max: 6500, unit: 'sec'),
          _numRow(
            'Rotor RPM',
            spec: '240±1 RPM',
            min: 239,
            max: 241,
            unit: 'RPM',
          ),
        ],
        referenceImageUrls: const [
          'assets/reference/maglev_xyz_sensor_check.jpg',
        ],
        referenceImageLabels: const [
          'Maglev X,Y,Z Sensor Check',
        ],
      ),
      // 2.18(6): 가감속 SW 확인 행 신규 추가
      _tableItem(
        id: 'mp_skh_2_18e_maglev_param_setting',
        order: 36,
        title: '2.18 K-Maglev Check (6) - Parameter Setting Check',
        shortTitle: 'K-Maglev Param Setting',
        description: '붉은색 텍스트 값만 대조 확인하세요.',
        columns: pmCols,
        rows: [
          _okRow('부상Parking Para 확인', 'Sf08000,01500,15000,02000,00010;'),
          _okRow(
            '전류제한시간증가확인 (붉은색만 확인)',
            'SI {{00480}},00328,{{03000}},01000,{{00005}},00005,{{00500}},00500;',
          ),
          _okRow(
            'MOSFET 전압 체크 (붉은색만 확인)',
            '{{Sv00800}},{{06000,00010}},04999,04999,04999,05001;',
          ),
          _okRow('가감속 SW 확인', 'Sa00003,00007,00005,00005;'),
        ],
      ),
      sec['mp_2_20_baseplate_wafer']!.copyWith(
        id: 'mp_skh_2_19_baseplate_wafer',
        order: 37,
        title: '2.19 Base Plate ~ Wafer 높이 확인',
      ),
      sec['mp_2_21_signal_tower']!.copyWith(
        id: 'mp_skh_2_20_signal_tower',
        order: 38,
        title: '2.20 Signal Tower Check (OK / NG)',
      ),
      sec['mp_2_22_pyro_setting']!.copyWith(
        id: 'mp_skh_2_21_pyro_setting',
        order: 39,
        title: '2.21 Pyrometer Setting Check (OK / NG)',
      ),
      sec['mp_2_23_pyro_sn']!.copyWith(
        id: 'mp_skh_2_22_pyro_sn',
        order: 40,
        title: '2.22 Pyrometer Serial Number Check',
      ),
      sec['mp_2_24_blackbody']!.copyWith(
        id: 'mp_skh_2_23_blackbody',
        order: 41,
        title: '2.23 Black Body Calibration Check',
      ),
      sec['mp_2_25_response_cal']!.copyWith(
        id: 'mp_skh_2_24_response_cal',
        order: 42,
        title: '2.24 Response Calibration Check',
      ),
      sec['mp_2_26_reflection']!.copyWith(
        id: 'mp_skh_2_25_reflection',
        order: 43,
        title: '2.25 Reflection Check',
      ),
      sec['mp_2_27_auto_response']!.copyWith(
        id: 'mp_skh_2_26_auto_response',
        order: 44,
        title: '2.26 Auto Response Reflection Check',
      ),
      sec['mp_2_28_lamp_pyro_zone']!.copyWith(
        id: 'mp_skh_2_27a_lamp_pyro_zone',
        order: 45,
        title: '2.27 Lamp Check',
      ),
      sec['mp_2_28_lamp_watt']!.copyWith(
        id: 'mp_skh_2_27b_lamp_watt',
        order: 46,
        title: '2.27 Lamp Check - Watt/수량/Lot',
      ),
      sec['mp_2_29_mux_power']!.copyWith(
        id: 'mp_skh_2_28_mux_power',
        order: 47,
        title: '2.28 Mux Board Power Set Check',
      ),
      sec['mp_2_30_efem_fluorescent']!.copyWith(
        id: 'mp_skh_2_29_efem_fluorescent',
        order: 48,
        title: '2.29 EFEM 형광등 Type 확인',
      ),
      // 2.30: AMP Type FX-501(SEC FX-301) + Idle 감도/Wafer 감지/안착 Reading 3개 신규
      _tableItem(
        id: 'mp_skh_2_30_robot_wafer_sensor',
        order: 49,
        title: '2.30 Robot Wafer Sensor Check',
        shortTitle: 'Robot Wafer Sensor',
        description:
            '설명) Mode를 눌러서 "Pro"로 이동하고 이후 "Pro1"로 이동, 위로 버튼을 누르면 '
            'dely가 나오면 Default 값이 "non"을 -> nod로 바꾸고 300을 설정합니다.',
        columns: const ['결과'],
        rows: [
          _okRow('Pusher 동작'),
          _okRow('Hot Arm Wafer Sensor Value Pro1: 300 확인 (Chattering)'),
          _okRow('AMP Type FX-501 확인'),
          _numRow('Idle 상태 감도', spec: '70~120', min: 70, max: 120),
          _numRow('Wafer 유/무 감지 Set Value', spec: '1500', min: 1500, max: 1500),
          _numRow(
            'Wafer 안착 시 감도 Reading 상태',
            spec: '4000',
            min: 4000,
            max: 4000,
          ),
        ],
      ),
      sec['mp_2_32_robot_sn']!.copyWith(
        id: 'mp_skh_2_31_robot_sn',
        order: 50,
        title: '2.31 Robot Serial Number',
      ),
      sec['mp_2_33_loadport']!.copyWith(
        id: 'mp_skh_2_32_loadport',
        order: 51,
        title: '2.32 Load Port 동작 Check',
      ),
      // 2.33: SKH 전용 신규 EFEM MCUL 눈관리 Check
      _tableItem(
        id: 'mp_skh_2_33_efem_mcul',
        order: 52,
        title: '2.33 EFEM MCUL 눈관리 Check',
        shortTitle: 'EFEM MCUL',
        columns: const ['결과'],
        rows: [_okRow('MCUL Spec 확인', 'DP Mode, 0.13~0.36mmaq')],
      ),
      // 2.34: SKH 전용 신규 EFEM Mode Switch Check
      _tableItem(
        id: 'mp_skh_2_34_efem_mode_switch',
        order: 53,
        title: '2.34 EFEM Mode Switch Check',
        shortTitle: 'EFEM Mode Switch',
        description: '설명) Mode Switch의 Position마다 해당 Spec의 동작을 하는지 확인합니다.',
        columns: const ['결과'],
        rows: [
          _okRow('Maint Mode 후 Bypass Check'),
          _okRow('Auto Mode 및 1hr 후 전원 차단 Check'),
          _okRow('Auto Mode 후 Door Open 시, 구동부 전원 차단 Check'),
          _okRow('Stop Mode 시 구동부 전원 차단 Check'),
        ],
        referenceImageLabels: const ['Mode Switch'],
      ),
      sec['mp_2_34_robot_data']!.copyWith(
        id: 'mp_skh_2_35_robot_data',
        order: 54,
        title: '2.35 Robot Data',
      ),
      sec['mp_2_34b_robot_teaching']!.copyWith(
        id: 'mp_skh_2_35b_robot_teaching',
        order: 55,
        title: '2.35 Robot Data - Teaching Data',
      ),
      sec['mp_2_35_processed_sn']!.copyWith(
        id: 'mp_skh_2_36_processed_sn',
        order: 56,
        title: '2.36 가공품 Serial Number Check',
      ),
      // 2.37: DSP Firmware footnote가 SEC(단종 행 포함)와 다름(SKH M14/M16만)
      _tableItem(
        id: 'mp_skh_2_37_dsp_firmware',
        order: 57,
        title: '2.37 DSP Firmware Check',
        shortTitle: 'DSP Firmware',
        specColumnHeader: 'Firmware Version',
        columns: const ['결과'],
        footnote: 'DSP Firmware Ver. Spec: SKH M14 170405.0 / SKH M16 170405.0',
        rows: [_okRow('DSP Firmware', '하단 참조')],
      ),
      sec['mp_2_37_heaterblock_gn2']!.copyWith(
        id: 'mp_skh_2_38_heaterblock_gn2',
        order: 58,
        title: '2.38 Heater Block GN2 Check',
      ),
      sec['mp_2_38_regulator_pt']!.copyWith(
        id: 'mp_skh_2_39_regulator_pt',
        order: 59,
        title: '2.39 Regulator PT Pressure Check',
      ),
      sec['mp_2_39_o2_analyzer_vv']!.copyWith(
        id: 'mp_skh_2_40_o2_analyzer_vv',
        order: 60,
        title: '2.40 O2 Analyzer V/V Check',
        description:
            '설명) O2 Analyzer 방향으로 Gas가 Flow 되도록 화살표 방향 확인. 설비 내 모든 Valve '
            'Gas Flow 방향 확인 必',
      ),
      // 2.41: SKH 전용 신규 고반사판 가공상태 Check
      _tableItem(
        id: 'mp_skh_2_41_reflector',
        order: 61,
        title: '2.41 고반사판 가공상태 Check',
        shortTitle: '고반사판 가공상태',
        columns: pmCols,
        rows: [_okRow('고반사판 가공 Check', '도면 대조 확인')],
        referenceImageLabels: const ['도면 대조 확인 필수 가공품'],
      ),
      sec['mp_2_40_gn2_leak']!.copyWith(
        id: 'mp_skh_2_42_gn2_leak',
        order: 62,
        title: '2.42 GN2 Line Leak Check (Initial Pressure: 0.4~0.6MPa)',
      ),
      // 2.43: SKH 전용 신규 Wafer Slip 여부 Check
      _tableItem(
        id: 'mp_skh_2_43_wafer_slip',
        order: 63,
        title: '2.43 Wafer Slip 여부 Check',
        shortTitle: 'Wafer Slip',
        description: '설명) BlackBody Calibration 이후 Wafer Rotation 시 Slip 여부 확인',
        columns: pmCols,
        rows: [_okRow('Wafer Slip 여부', 'Edge Ring 정중앙부')],
      ),
      // 2.44: SKH 전용 신규 양산 Config 적용 Check
      _tableItem(
        id: 'mp_skh_2_44_production_config',
        order: 64,
        title: '2.44 양산 Config 적용 Check',
        shortTitle: '양산 Config',
        description: '설명) 공정평가 및 TTTM 진행 전 양산 Config 적용 여부 확인',
        columns: pmCols,
        rows: [_okRow('양산 Config 적용 여부 확인', '하기 참조')],
        referenceImageLabels: const [
          'TM Configuration',
          'CM Configuration',
          'General Configuration',
          'Gas Configuration',
          'Pressure Configuration',
          'Heater Configuration',
        ],
      ),

      // ===== PART III S/W (SEC와 100% 동일, copyWith 재사용) =====
      sec['mp_3_1_sw']!.copyWith(id: 'mp_skh_3_1_sw', order: 65),

      // ===== PART IIII PROCESS TEST =====
      sec['mp_4_1_hot_cycle']!.copyWith(id: 'mp_skh_4_1_hot_cycle', order: 66),
      // 4.2: SKH 전용 신규 RTN 산화 Check
      _tableItem(
        id: 'mp_skh_4_2_rtn_oxidation',
        order: 67,
        title: '4.2 RTN 산화 Check',
        shortTitle: 'RTN 산화',
        columns: pmCols,
        rows: [_okRow('820℃ 20S', '< -1.5Å')],
      ),
      sec['mp_4_2_edgering_seasoning']!.copyWith(
        id: 'mp_skh_4_3_edgering_seasoning',
        order: 68,
        title: '4.3 Edge Ring RTO Seasoning',
      ),
      sec['mp_4_3_rto_profile']!.copyWith(
        id: 'mp_skh_4_4_rto_profile',
        order: 69,
        title: '4.4 RTO Profile (Zero Offset)',
      ),
      sec['mp_4_4_tool_matching']!.copyWith(
        id: 'mp_skh_4_5_tool_matching',
        order: 70,
        title: '4.5 Tool Matching',
        description:
            '설명) Pyro Temp, Emiss, Press, MTC, CWTC, BPTC, RMTC, WF\n'
            'O2 농도 Check 시 Sampling Valve Open 조건으로 진행',
      ),
      sec['mp_4_5_particle_management']!.copyWith(
        id: 'mp_skh_4_6_particle_management',
        order: 71,
        title: '4.6 Particle Management Actions',
      ),
      sec['mp_4_6_particle_test']!.copyWith(
        id: 'mp_skh_4_7_particle_test',
        order: 72,
        title: '4.7 Particle Test (Clean Booth 적용, FFU 미가동)',
      ),

      // ===== PART IIIII WIRE CONNECTION CHECK (SEC와 100% 동일, copyWith 재사용) =====
      sec['mp_5_wire_connection_check_1']!.copyWith(
        id: 'mp_skh_5_wire_connection_check_1',
        order: 73,
      ),
      sec['mp_5_wire_connection_check_2']!.copyWith(
        id: 'mp_skh_5_wire_connection_check_2',
        order: 74,
      ),
    ];
    items.sort((a, b) => a.order.compareTo(b.order));
    return InspectionTemplateSet(
      id: 'tpl_mp_skh',
      groupId: 'grp_mp',
      customerId: 'cust_skh',
      name: 'MP (KORONA RTP-12MP) SKH 검수 양식',
      items: items,
      revisionHistory: _mpSkhRevisionHistory(),
    );
  }

  static List<RevisionEntry> _mpnRevisionHistory() => [
    RevisionEntry(
      revNo: 'Rev. E00',
      content:
          '채번 방식 변경, History 추가, S/W 검수 항목 추가, 항목 명칭 변경, DSP Firmware Ver. '
          'Check 기준 삽입',
      date: '2024.03.26',
      author: '송상현',
    ),
    RevisionEntry(
      revNo: 'Rev. E01',
      content: '[Process Test]측에 Particle Test 항목 추가',
      date: '2024.05.07',
      author: '송상현',
    ),
    RevisionEntry(
      revNo: 'Rev. E02',
      content: 'GN2 Line Leak Check 항목 추가(FS요청)',
      date: '2024.10.22',
      author: '송상현',
    ),
    RevisionEntry(
      revNo: 'Rev. E03',
      content: 'Hot Cycle 매수 변경(200 → 100)',
      date: '2025.02.12',
      author: '송상현',
    ),
    RevisionEntry(
      revNo: 'Rev. E04',
      content:
          'Particle Management Action (4.5 신규 항목 추가) / Particle Test: Clean Booth '
          '적용 명시, SPEC 추가 (4.6 내용 수정)',
      date: '2025.05.27',
      author: '정원우',
    ),
    RevisionEntry(
      revNo: 'Rev. E05',
      content:
          '품질팀 Double Check 6항목 검수 확인란 추가 (Maglev Cal., BlackBody Cal., '
          'Robot Teaching, Response Cal., RTO, Hot Cycle)',
      date: '2025.06.19',
      author: '정원우',
    ),
    RevisionEntry(
      revNo: 'Rev. E06',
      content:
          '4.5 Particle Management Actions 11번 항목: Particle 방지 목적 Cleaning 상세 작업 추가',
      date: '2025.09.08',
      author: '정원우',
    ),
    RevisionEntry(
      revNo: 'Rev. E07',
      content: '2.27 Lamp Schematic 추가 및 실물 사진 추가',
      date: '2026.01.06',
      author: '소재훈',
    ),
    RevisionEntry(
      revNo: 'Rev. E08',
      content: '케이블 곡률 반경 내용 수정(20배원 → 6배원 이상) (1.6항목)',
      date: '2026.01.12',
      author: '조성진',
    ),
    RevisionEntry(
      revNo: 'Rev. E09',
      content: '2.2.2 Regulator Leak Check 항목 추가 / 기존 항목 순번 조정',
      date: '2026.02.02',
      author: '정원우',
    ),
    RevisionEntry(
      revNo: 'Rev. E10',
      content: '2.24 Response Calibration Check Emissivity 최종 측정 항목 추가',
      date: '2026.06.04',
      author: '정원우',
    ),
  ];

  /// MPn(ATM, KORONA RTP-12MPn) 설비군 전용 검사 템플릿 세트.
  ///
  /// 원본 문서: KORONA RTP-12MPn INSPECTION CHECK SHEET (SCS X1 Site,
  /// Rev.E10/2026.06, 76페이지). MP(mpTemplateSet) 대비 "차이나는 부분만"
  /// 반영한다. 두 문서를 diff한 결과:
  /// - PM1/PM2 2기 구조, PART I 외관검사(1.1~1.12)는 MP와 100% 동일.
  /// - PART II에서 MP의 "2.2 Gas Box Leak"/"2.3 Regulator Leak"가 MPn에서는
  ///   "2.2.1"/"2.2.2"로 번호만 분리 표기되고 내용은 동일 → 이후 전체 번호가
  ///   MP 대비 -1 shift(MP 2.4→MPn 2.3, ... MP 2.40→MPn 2.39).
  /// - APC Serial Number Check: MP(CH#A/B APC+Controller 4행) 대비 MPn은
  ///   CH#A/B T3BI(MKS T3BIB-34610) 2행 구조로 실질 내용이 다르다(번호
  ///   shift와 무관한 진짜 차이).
  /// - K-Maglev XYZ Sensor Check에 MP의 "Rotor 가속 시간" 행이 존재하지
  ///   않는다(원본에서 확인되지 않음. MP 전용 항목으로 판단해 제외).
  /// - PART III S/W(12항목), PART IIII Process Test(4.1~4.6), WIRE
  ///   CONNECTION CHECK는 MP와 100% 동일(diff로 확인, 헤더 레이블
  ///   "Inspector"/"검수자" 표기 차이만 존재)하여 SEC 항목을 그대로
  ///   copyWith로 재사용한다. PART V/VI(Elec Setting/Jumper)는 원본에
  ///   존재하지 않는다(MP와 동일하게 없음).
  static InspectionTemplateSet mpnTemplateSet() {
    const pmCols = ['PM1', 'PM2'];
    final sec = {for (final t in mpTemplateSet().items) t.id: t};
    final items = <InspectionItemTemplate>[
      // ===== PART I 외관 검사 (MP와 100% 동일, id/order만 교체) =====
      sec['mp_1_1_sticker']!.copyWith(id: 'mpn_1_1_sticker', order: 1),
      sec['mp_1_2_imark']!.copyWith(id: 'mpn_1_2_imark', order: 2),
      sec['mp_1_3_cover']!.copyWith(id: 'mpn_1_3_cover', order: 3),
      sec['mp_1_4_paint']!.copyWith(id: 'mpn_1_4_paint', order: 4),
      sec['mp_1_5_label']!.copyWith(id: 'mpn_1_5_label', order: 5),
      sec['mp_1_6_cable']!.copyWith(id: 'mpn_1_6_cable', order: 6),
      sec['mp_1_7_processkit']!.copyWith(id: 'mpn_1_7_processkit', order: 7),
      sec['mp_1_8_emo_cover']!.copyWith(id: 'mpn_1_8_emo_cover', order: 8),
      sec['mp_1_9_lamp_vacpack']!.copyWith(
        id: 'mpn_1_9_lamp_vacpack',
        order: 9,
      ),
      sec['mp_1_10_exhaust_fix']!.copyWith(
        id: 'mpn_1_10_exhaust_fix',
        order: 10,
      ),
      sec['mp_1_11_gasbox_damper']!.copyWith(
        id: 'mpn_1_11_gasbox_damper',
        order: 11,
      ),
      sec['mp_1_12_photo5d']!.copyWith(id: 'mpn_1_12_photo5d', order: 12),

      // ===== PART II H/W =====
      sec['mp_2_1_chamber_leak']!.copyWith(
        id: 'mpn_2_1_chamber_leak',
        order: 13,
      ),
      // 2.2.1: MP의 "2.2 Gas Box Leak"와 내용 동일, 번호만 분리 표기
      _tableItem(
        id: 'mpn_2_2_1_gasbox_leak',
        order: 14,
        title: '2.2.1 Gas Box Leak Check (Test Value) (Set psig: 40~70)',
        shortTitle: 'Gas Box Leak',
        columns: pmCols,
        rows: [
          _okRow('N2 Purge', 'Set psig±0.5'),
          _okRow('N2 50slm', 'Set psig±0.5'),
          _okRow('N2 20slm', 'Set psig±0.5'),
          _okRow('O2 20slm', 'Set psig±0.5'),
          _okRow('NH3 20slm', 'Set psig±0.5'),
          _okRow('He 15slm', 'Set psig±0.5'),
          _okRow('N2 100slm', 'Set psig±0.5'),
          _okRow('N2 200slm', 'Set psig±0.5'),
        ],
        referenceImageLabels: const ['PM1 전', 'PM1 후', 'PM2 전', 'PM2 후'],
      ),
      // 2.2.2: MP의 "2.3 Regulator Leak"와 동일, N2 200SLM 가스 1종 추가
      _tableItem(
        id: 'mpn_2_2_2_regulator_leak',
        order: 15,
        title: '2.2.2 Regulator Leak Check',
        shortTitle: 'Regulator Leak',
        columns: pmCols,
        description:
            '※ SPEC: MFC 0SLM Setting 및 Regulator 압력을 50 psig 설정 후 Manual Valve를 '
            '잠그고 Gui 상 나타난 압력 변화 값(Δ)',
        rows: [
          _numRow('PN2_1(100SLM)', spec: '≤0.3 psig', max: 0.3, unit: 'psig'),
          _numRow('PN2_1(200SLM)', spec: '≤0.3 psig', max: 0.3, unit: 'psig'),
          _numRow('PN2_1(50SLM)', spec: '≤0.3 psig', max: 0.3, unit: 'psig'),
          _numRow('PN2_1(20SLM)', spec: '≤0.3 psig', max: 0.3, unit: 'psig'),
          _numRow('O2(20SLM)', spec: '≤0.3 psig', max: 0.3, unit: 'psig'),
          _numRow('NH3(20SLM)', spec: '≤0.3 psig', max: 0.3, unit: 'psig'),
          _numRow('He(15SLM)', spec: '≤0.3 psig', max: 0.3, unit: 'psig'),
        ],
        gasRowEditable: true,
      ),
      // 2.3: MP의 2.4 MFC Flow Check와 동일, PN2_1(200SLM) 1종 추가
      _tableItem(
        id: 'mpn_2_3_mfc_flow',
        order: 16,
        title: '2.3 MFC Flow Check (Test Value), Unit: slm',
        shortTitle: 'MFC Flow',
        description:
            'PM1/PM2 각각 0% / 50% / 100% 유량 값을 입력하세요. (Set값 대비 ±1%, 0%는 0±0.5 허용)',
        columns: const [
          'PM1 0%',
          'PM1 50%',
          'PM1 100%',
          'PM2 0%',
          'PM2 50%',
          'PM2 100%',
        ],
        rows: [
          _mpGasFlowRow('PN2_1(100SLM)', 100),
          _mpGasFlowRow('PN2_1(200SLM)', 200),
          _mpGasFlowRow('PN2_1(50SLM)', 50),
          _mpGasFlowRow('PN2_1(20SLM)', 20),
          _mpGasFlowRow('O2(20SLM)', 20),
          _mpGasFlowRow('NH3(20SLM)', 20),
          _mpGasFlowRow('He(15SLM)', 15),
        ],
        gasRowEditable: true,
      ),
      // 2.4: MP의 2.5 MFC S/N Check와 동일 패턴, 가스 7종(200SLM 추가)
      _tableItem(
        id: 'mpn_2_4_mfc_sn',
        order: 17,
        title: '2.4 MFC Serial Number Check',
        shortTitle: 'MFC S/N',
        checkPointColumnHeader: 'MFC',
        hideSpecColumn: true,
        columns: const ['Maker', 'P/N', 'S/N'],
        rows: [
          for (final ch in ['CH#A', 'CH#B'])
            for (final g in [
              'PN2_1(200SLM)',
              'PN2_1(100SLM)',
              'PN2_1(50SLM)',
              'PN2_1(20SLM)',
              'O2(20SLM)',
              'NH3(20SLM)',
              'He(15SLM)',
            ])
              _mfcSnRow('$ch $g'),
        ],
      ),
      sec['mp_2_6_pressure_control']!.copyWith(
        id: 'mpn_2_5_pressure_control',
        order: 18,
        title: '2.5 Pressure Control Check (Test Value)',
      ),
      // 2.6: MP의 2.7 APC S/N Check와 구조가 다름(CH#A/B T3BI 2행)
      _tableItem(
        id: 'mpn_2_6_apc_sn',
        order: 19,
        title: '2.6 APC Serial Number Check',
        shortTitle: 'APC S/N',
        checkPointColumnHeader: 'APC',
        hideSpecColumn: true,
        columns: const ['Maker', 'P/N', 'S/N'],
        rows: [_mfcSnRow('CH#A T3BI'), _mfcSnRow('CH#B T3BI')],
      ),
      sec['mp_2_8_baratron_setting']!.copyWith(
        id: 'mpn_2_7_baratron_setting',
        order: 20,
        title: '2.7 Baratron Gauge Setting Check (Value)',
      ),
      sec['mp_2_9_liftpin']!.copyWith(
        id: 'mpn_2_8_liftpin',
        order: 21,
        title: '2.8 Lift Pin 동작 Check (Test Value)',
      ),
      sec['mp_2_10_o2_analyzer']!.copyWith(
        id: 'mpn_2_9_o2_analyzer',
        order: 22,
        title: '2.9 O2 Analyzer Check',
      ),
      sec['mp_2_11_orifice']!.copyWith(
        id: 'mpn_2_10_orifice',
        order: 23,
        title: '2.10 Orifice 장착 여부 확인 (OK / NG)',
      ),
      sec['mp_2_12_pcw_flow']!.copyWith(
        id: 'mpn_2_11_pcw_flow',
        order: 24,
        title: '2.11 PCW Flow Check',
      ),
      sec['mp_2_13_eurotherm']!.copyWith(
        id: 'mpn_2_12_eurotherm',
        order: 25,
        title: '2.12 Eurotherm Setting Check (OK / NG)',
      ),
      sec['mp_2_14_pt_gauge_zero']!.copyWith(
        id: 'mpn_2_13_pt_gauge_zero',
        order: 26,
        title: '2.13 PT Gauge Zero Check',
      ),
      sec['mp_2_15_dp_gauge']!.copyWith(
        id: 'mpn_2_14_dp_gauge',
        order: 27,
        title: '2.14 DP Gauge Setting Check',
      ),
      sec['mp_2_16_heat_jacket']!.copyWith(
        id: 'mpn_2_15_heat_jacket',
        order: 28,
        title: '2.15 Heat Jacket 동작 Check',
      ),
      sec['mp_2_17_nh3_detector']!.copyWith(
        id: 'mpn_2_16_nh3_detector',
        order: 29,
        title: '2.16 NH3 Detector Check',
      ),
      sec['mp_2_18_smoke_detector']!.copyWith(
        id: 'mpn_2_17_smoke_detector',
        order: 30,
        title: '2.17 Smoke Detector Check',
      ),
      sec['mp_2_19_maglev']!.copyWith(
        id: 'mpn_2_18_maglev',
        order: 31,
        title: '2.18 K-Maglev Check (1) - 기본 항목',
      ),
      sec['mp_2_19a_maglev_gain']!.copyWith(
        id: 'mpn_2_18a_maglev_gain',
        order: 32,
        title: '2.18 K-Maglev Check (2) - Maglev 부상 Gain Check',
      ),
      sec['mp_2_19b_maglev_motor_gain']!.copyWith(
        id: 'mpn_2_18b_maglev_motor_gain',
        order: 33,
        title: '2.18 K-Maglev Check (3) - Maglev Motor Gain Check',
      ),
      sec['mp_2_19c_maglev_hall_optimize']!.copyWith(
        id: 'mpn_2_18c_maglev_hall_optimize',
        order: 34,
        title: '2.18 K-Maglev Check (4) - Maglev Hall Optimize Option Check',
      ),
      // 2.18(5) XYZ Sensor: MP의 "Rotor 가속 시간" 행이 원본에 없어 제외
      _tableItem(
        id: 'mpn_2_18d_maglev_xyz_sensor',
        order: 35,
        title: '2.18 K-Maglev Check (5) - Maglev X,Y,Z Sensor Check',
        shortTitle: 'K-Maglev XYZ Sensor',
        columns: pmCols,
        rows: [
          _okRow('Rotor Direction', 'CCW'),
          _numRow(
            'Rotor Parking(X)',
            spec: '±0.500 이하',
            min: -0.5,
            max: 0.5,
            unit: 'mm',
          ),
          _numRow(
            'Rotor Parking(Y)',
            spec: '±0.500 이하',
            min: -0.5,
            max: 0.5,
            unit: 'mm',
          ),
          _numRow(
            'Rotor Parking(Z)',
            spec: '±0.500 이하',
            min: -0.5,
            max: 0.5,
            unit: 'mm',
          ),
          _numRow(
            'Rotor HOME(X)',
            spec: '±0.030 이하',
            min: -0.03,
            max: 0.03,
            unit: 'mm',
          ),
          _numRow(
            'Rotor HOME(Y)',
            spec: '±0.030 이하',
            min: -0.03,
            max: 0.03,
            unit: 'mm',
          ),
          _numRow(
            'Rotor HOME(Z)',
            spec: '±0.030 이하',
            min: -0.03,
            max: 0.03,
            unit: 'mm',
          ),
          _numRow('Rotor 정 정지', spec: '6.5sec 이하', max: 6.5, unit: 'sec'),
          _numRow(
            'Rotor RPM',
            spec: '240±1 RPM',
            min: 239,
            max: 241,
            unit: 'RPM',
          ),
        ],
      ),
      sec['mp_2_19e_maglev_param_setting']!.copyWith(
        id: 'mpn_2_18e_maglev_param_setting',
        order: 36,
        title: '2.18 K-Maglev Check (6) - Parameter Setting Check',
      ),
      sec['mp_2_20_baseplate_wafer']!.copyWith(
        id: 'mpn_2_19_baseplate_wafer',
        order: 37,
        title: '2.19 Base Plate ~ Wafer 높이 확인',
      ),
      sec['mp_2_21_signal_tower']!.copyWith(
        id: 'mpn_2_20_signal_tower',
        order: 38,
        title: '2.20 Signal Tower Check (OK / NG)',
      ),
      sec['mp_2_22_pyro_setting']!.copyWith(
        id: 'mpn_2_21_pyro_setting',
        order: 39,
        title: '2.21 Pyrometer Setting Check (OK / NG)',
      ),
      sec['mp_2_23_pyro_sn']!.copyWith(
        id: 'mpn_2_22_pyro_sn',
        order: 40,
        title: '2.22 Pyrometer Serial Number Check',
      ),
      sec['mp_2_24_blackbody']!.copyWith(
        id: 'mpn_2_23_blackbody',
        order: 41,
        title: '2.23 Black Body Calibration Check',
      ),
      sec['mp_2_25_response_cal']!.copyWith(
        id: 'mpn_2_24_response_cal',
        order: 42,
        title: '2.24 Response Calibration Check',
      ),
      sec['mp_2_26_reflection']!.copyWith(
        id: 'mpn_2_25_reflection',
        order: 43,
        title: '2.25 Reflection Check',
      ),
      sec['mp_2_27_auto_response']!.copyWith(
        id: 'mpn_2_26_auto_response',
        order: 44,
        title: '2.26 Auto Response Reflection Check',
      ),
      sec['mp_2_28_lamp_pyro_zone']!.copyWith(
        id: 'mpn_2_27_lamp_pyro_zone',
        order: 45,
        title: '2.27 Lamp Check',
      ),
      sec['mp_2_28_lamp_watt']!.copyWith(
        id: 'mpn_2_27_lamp_watt',
        order: 46,
        title: '2.27 Lamp Check - Watt/수량/Lot',
      ),
      sec['mp_2_29_mux_power']!.copyWith(
        id: 'mpn_2_28_mux_power',
        order: 47,
        title: '2.28 Mux Board Power Set Check',
      ),
      sec['mp_2_30_efem_fluorescent']!.copyWith(
        id: 'mpn_2_29_efem_fluorescent',
        order: 48,
        title: '2.29 EFEM 형광등 Type 확인',
      ),
      sec['mp_2_31_robot_wafer_sensor']!.copyWith(
        id: 'mpn_2_30_robot_wafer_sensor',
        order: 49,
        title: '2.30 Robot Wafer Sensor Check',
      ),
      sec['mp_2_32_robot_sn']!.copyWith(
        id: 'mpn_2_31_robot_sn',
        order: 50,
        title: '2.31 Robot Serial Number',
      ),
      sec['mp_2_33_loadport']!.copyWith(
        id: 'mpn_2_32_loadport',
        order: 51,
        title: '2.32 Load Port 동작 Check',
      ),
      sec['mp_2_34_robot_data']!.copyWith(
        id: 'mpn_2_33_robot_data',
        order: 52,
        title: '2.33 Robot Data',
      ),
      sec['mp_2_34b_robot_teaching']!.copyWith(
        id: 'mpn_2_33b_robot_teaching',
        order: 53,
        title: '2.33 Robot Data - Teaching Data',
      ),
      sec['mp_2_35_processed_sn']!.copyWith(
        id: 'mpn_2_34_processed_sn',
        order: 54,
        title: '2.34 가공품 Serial Number Check',
      ),
      sec['mp_2_36_dsp_firmware']!.copyWith(
        id: 'mpn_2_35_dsp_firmware',
        order: 55,
        title: '2.35 DSP Firmware Check',
      ),
      sec['mp_2_37_heaterblock_gn2']!.copyWith(
        id: 'mpn_2_36_heaterblock_gn2',
        order: 56,
        title: '2.36 Heater Block GN2 Check',
      ),
      sec['mp_2_38_regulator_pt']!.copyWith(
        id: 'mpn_2_37_regulator_pt',
        order: 57,
        title: '2.37 Regulator PT Pressure Check',
      ),
      sec['mp_2_39_o2_analyzer_vv']!.copyWith(
        id: 'mpn_2_38_o2_analyzer_vv',
        order: 58,
        title: '2.38 O2 Analyzer V/V Check',
      ),
      sec['mp_2_40_gn2_leak']!.copyWith(
        id: 'mpn_2_39_gn2_leak',
        order: 59,
        title: '2.39 GN2 Line Leak Check (Initial Pressure: 0.4~0.6MPa)',
      ),

      // ===== PART III S/W (MP와 100% 동일) =====
      sec['mp_3_1_sw']!.copyWith(id: 'mpn_3_1_sw', order: 60),

      // ===== PART IIII PROCESS TEST (MP와 100% 동일) =====
      sec['mp_4_1_hot_cycle']!.copyWith(id: 'mpn_4_1_hot_cycle', order: 61),
      sec['mp_4_2_edgering_seasoning']!.copyWith(
        id: 'mpn_4_2_edgering_seasoning',
        order: 62,
      ),
      sec['mp_4_3_rto_profile']!.copyWith(id: 'mpn_4_3_rto_profile', order: 63),
      sec['mp_4_4_tool_matching']!.copyWith(
        id: 'mpn_4_4_tool_matching',
        order: 64,
      ),
      sec['mp_4_5_particle_management']!.copyWith(
        id: 'mpn_4_5_particle_management',
        order: 65,
      ),
      sec['mp_4_6_particle_test']!.copyWith(
        id: 'mpn_4_6_particle_test',
        order: 66,
      ),

      // ===== PART IIIII WIRE CONNECTION CHECK (MP와 100% 동일) =====
      sec['mp_5_wire_connection_check_1']!.copyWith(
        id: 'mpn_5_wire_connection_check_1',
        order: 67,
      ),
      sec['mp_5_wire_connection_check_2']!.copyWith(
        id: 'mpn_5_wire_connection_check_2',
        order: 68,
      ),
    ];
    items.sort((a, b) => a.order.compareTo(b.order));
    return InspectionTemplateSet(
      id: 'tpl_mpn',
      groupId: 'grp_mpn',
      name: 'MPn (KORONA RTP-12MPn) 검수 양식',
      items: items,
      revisionHistory: _mpnRevisionHistory(),
    );
  }

  static List<RevisionEntry> _lpoRevisionHistory() => [
    RevisionEntry(
      revNo: 'Rev. E00',
      content:
          '채번 방식 변경, History 추가, S/W 검수 항목 추가, 항목 명칭 변경, DSP Firmware Ver. '
          'Check 기준 삽입',
      date: '2024.03.26',
      author: '송상현',
    ),
    RevisionEntry(
      revNo: 'Rev. E01',
      content: '[Process Test]측에 Particle Test 항목 추가',
      date: '2024.05.07',
      author: '송상현',
    ),
    RevisionEntry(
      revNo: 'Rev. E02',
      content: 'GN2 Line Leak Check 항목 추가(FS요청)',
      date: '2024.10.22',
      author: '송상현',
    ),
    RevisionEntry(
      revNo: 'Rev. E03',
      content: 'Hot Cycle 매수 변경(200 → 100)',
      date: '2025.02.12',
      author: '송상현',
    ),
    RevisionEntry(
      revNo: 'Rev. E04',
      content:
          'Particle Management Action (4.5 신규 항목 추가) / Particle Test: Clean Booth '
          '적용 명시, SPEC 추가 (4.6 내용 수정)',
      date: '2025.05.27',
      author: '정원우',
    ),
    RevisionEntry(
      revNo: 'Rev. E05',
      content:
          '품질팀 Double Check 6항목 검수 확인란 추가 (Maglev Cal., BlackBody Cal., '
          'Robot Teaching, Response Cal., RTO, Hot Cycle)',
      date: '2025.06.19',
      author: '정원우',
    ),
    RevisionEntry(
      revNo: 'Rev. E06',
      content:
          '4.5 Particle Management Actions 11번 항목: Particle 방지 목적 Cleaning 상세 작업 추가',
      date: '2025.09.08',
      author: '정원우',
    ),
    RevisionEntry(
      revNo: 'Rev. E07',
      content: '2.16 K-Maglev Check: Rotor 가속 시간 항목 추가 Update',
      date: '2025.12.23',
      author: '정원우',
    ),
    RevisionEntry(
      revNo: 'Rev. E08',
      content: '2.25 Lamp Schematic 내용 추가 및 실물 사진 추가',
      date: '2026.01.06',
      author: '소재훈',
    ),
    RevisionEntry(
      revNo: 'Rev. E09',
      content: '케이블 곡률 반경 내용 수정(20배원 → 6배원 이상) (1.6항목)',
      date: '2026.01.12',
      author: '조성진',
    ),
    RevisionEntry(
      revNo: 'Rev. E10',
      content: '2.2.2 Regulator Leak Check 항목 추가 / 기존 항목 순번 조정',
      date: '2026.02.02',
      author: '정원우',
    ),
    RevisionEntry(
      revNo: 'Rev. E11',
      content: '2.22 Response Calibration Check Emissivity 최종 측정 항목 추가',
      date: '2026.06.04',
      author: '정원우',
    ),
  ];

  /// LPO(ATM, KORONA RTP-12LPO) 설비군 전용 검사 템플릿 세트.
  ///
  /// 원본 문서: KORONA RTP-12LPO INSPECTION CHECK SHEET (SCS X1 Site,
  /// Rev.E11/2026.06, 78페이지). MP(mpTemplateSet) 대비 "차이나는 부분만"
  /// 반영한다. 두 문서를 diff한 결과:
  /// - PM1/PM2 2기 구조, PART I 외관검사(1.1~1.12)는 MP와 100% 동일.
  /// - MP의 "2.2 Gas Box Leak"/"2.3 Regulator Leak"가 LPO에서도 "2.2.1"/
  ///   "2.2.2"로 번호만 분리 표기(MPn과 동일 패턴) → 이후 전체 번호가 MP
  ///   대비 -1 shift. 가스 구성이 MP와 달라 7종(N2 100/200/20/50slm,
  ///   O2 20slm/100sccm, He 15slm)이다.
  /// - MFC S/N Check: MP(CH#A/B 접두사) 대비 LPO는 PM1_/PM2_ 접두사 사용.
  /// - APC S/N Check: PM1_APC Valve/PM2_APC Valve 단일 행 구조(MP의
  ///   CH#A/B APC+Controller 4행과 다름).
  /// - Lift Pin 동작 Check: Pin Up position spec이 22.5mm±1(MP는 21.5mm±1).
  /// - K-Maglev XYZ Sensor Check: "Rotor 가속 시간 12sec" 행 존재(MP는
  ///   8sec, 설비군별 Maglev 가속 기준 footnote 참조: LPO 12초/MP 8초).
  /// - DP Gauge Setting Check: MP에 없는 "Gate Valve" 행이 추가되어 있다.
  /// - Load Port 동작 Check: MP에 없는 "N2 Purge 동작 Check" 행이 추가.
  /// - PART III S/W(12항목), PART IIII Process Test(4.1~4.6), WIRE
  ///   CONNECTION CHECK는 MP와 100% 동일(diff로 확인)하여 SEC 항목을
  ///   그대로 copyWith로 재사용한다. PART V/VI(Elec Setting/Jumper)는
  ///   원본에 존재하지 않는다(MP와 동일하게 없음).
  static InspectionTemplateSet lpoTemplateSet() {
    const pmCols = ['PM1', 'PM2'];
    final sec = {for (final t in mpTemplateSet().items) t.id: t};
    final items = <InspectionItemTemplate>[
      // ===== PART I 외관 검사 (MP와 100% 동일, id/order만 교체) =====
      sec['mp_1_1_sticker']!.copyWith(id: 'lpo_1_1_sticker', order: 1),
      sec['mp_1_2_imark']!.copyWith(id: 'lpo_1_2_imark', order: 2),
      sec['mp_1_3_cover']!.copyWith(id: 'lpo_1_3_cover', order: 3),
      sec['mp_1_4_paint']!.copyWith(id: 'lpo_1_4_paint', order: 4),
      sec['mp_1_5_label']!.copyWith(id: 'lpo_1_5_label', order: 5),
      sec['mp_1_6_cable']!.copyWith(id: 'lpo_1_6_cable', order: 6),
      sec['mp_1_7_processkit']!.copyWith(id: 'lpo_1_7_processkit', order: 7),
      sec['mp_1_8_emo_cover']!.copyWith(id: 'lpo_1_8_emo_cover', order: 8),
      sec['mp_1_9_lamp_vacpack']!.copyWith(
        id: 'lpo_1_9_lamp_vacpack',
        order: 9,
      ),
      sec['mp_1_10_exhaust_fix']!.copyWith(
        id: 'lpo_1_10_exhaust_fix',
        order: 10,
      ),
      sec['mp_1_11_gasbox_damper']!.copyWith(
        id: 'lpo_1_11_gasbox_damper',
        order: 11,
      ),
      sec['mp_1_12_photo5d']!.copyWith(id: 'lpo_1_12_photo5d', order: 12),

      // ===== PART II H/W =====
      sec['mp_2_1_chamber_leak']!.copyWith(
        id: 'lpo_2_1_chamber_leak',
        order: 13,
      ),
      // 2.2.1: MP의 "2.2 Gas Box Leak"와 동일 패턴, LPO 고유 가스 구성 7종
      _tableItem(
        id: 'lpo_2_2_1_gasbox_leak',
        order: 14,
        title: '2.2.1 Gas Box Leak Check (Test Value) (Set psig: 40~70)',
        shortTitle: 'Gas Box Leak',
        columns: pmCols,
        rows: [
          _okRow('N2 100slm', 'Set psig±0.5'),
          _okRow('N2 200slm', 'Set psig±0.5'),
          _okRow('N2 20slm', 'Set psig±0.5'),
          _okRow('He 15slm', 'Set psig±0.5'),
          _okRow('N2 50slm', 'Set psig±0.5'),
          _okRow('O2 100sccm', 'Set psig±0.5'),
          _okRow('O2 20slm', 'Set psig±0.5'),
        ],
        referenceImageLabels: const ['PM1 전', 'PM1 후', 'PM2 전', 'PM2 후'],
      ),
      // 2.2.2: MP의 "2.3 Regulator Leak"와 동일 패턴, LPO 고유 가스 구성
      _tableItem(
        id: 'lpo_2_2_2_regulator_leak',
        order: 15,
        title: '2.2.2 Regulator Leak Check',
        shortTitle: 'Regulator Leak',
        columns: pmCols,
        description:
            '※ SPEC: MFC 0SLM Setting 및 Regulator 압력을 50 psig 설정 후 Manual Valve를 '
            '잠그고 Gui 상 나타난 압력 변화 값(Δ)',
        rows: [
          _numRow('PN2_1(200SLM)', spec: '≤0.3 psig', max: 0.3, unit: 'psig'),
          _numRow('PN2_1(200SLM)', spec: '≤0.3 psig', max: 0.3, unit: 'psig'),
          _numRow('PN2_1(50SLM)', spec: '≤0.3 psig', max: 0.3, unit: 'psig'),
          _numRow('PN2_1(20SLM)', spec: '≤0.3 psig', max: 0.3, unit: 'psig'),
          _numRow('O2(20SLM)', spec: '≤0.3 psig', max: 0.3, unit: 'psig'),
          _numRow('O2(100sccm)', spec: '≤0.3 psig', max: 0.3, unit: 'psig'),
          _numRow('He(15SLM)', spec: '≤0.3 psig', max: 0.3, unit: 'psig'),
        ],
        gasRowEditable: true,
      ),
      // 2.3: MP의 2.4 MFC Flow Check와 동일 패턴, LPO 고유 가스 구성
      _tableItem(
        id: 'lpo_2_3_mfc_flow',
        order: 16,
        title: '2.3 MFC Flow Check (Test Value), Unit: slm',
        shortTitle: 'MFC Flow',
        description:
            'PM1/PM2 각각 0% / 50% / 100% 유량 값을 입력하세요. (Set값 대비 ±1%, 0%는 0±0.5 허용)',
        columns: const [
          'PM1 0%',
          'PM1 50%',
          'PM1 100%',
          'PM2 0%',
          'PM2 50%',
          'PM2 100%',
        ],
        rows: [
          _mpGasFlowRow('PN2_1(200SLM) (1)', 200),
          _mpGasFlowRow('PN2_1(200SLM) (2)', 200),
          _mpGasFlowRow('PN2_1(50SLM)', 50),
          _mpGasFlowRow('PN2_1(20SLM)', 20),
          _mpGasFlowRow('O2(20SLM)', 20),
          _mpGasFlowRow('O2(100sccm)', 20),
          _mpGasFlowRow('He(15SLM)', 15),
        ],
        gasRowEditable: true,
      ),
      // 2.4: MFC S/N Check, LPO는 PM1_/PM2_ 접두사 사용(MP는 CH#A/B)
      _tableItem(
        id: 'lpo_2_4_mfc_sn',
        order: 17,
        title: '2.4 MFC Serial Number Check',
        shortTitle: 'MFC S/N',
        checkPointColumnHeader: 'MFC',
        hideSpecColumn: true,
        columns: const ['Maker', 'P/N', 'S/N'],
        rows: [
          for (final pm in ['PM1', 'PM2'])
            for (final g in [
              'N2 200slm (1)',
              'N2 200slm (2)',
              'N2 20slm',
              'He 15slm',
              'N2 50slm',
              'O2 100sccm',
              'O2 20slm',
            ])
              _mfcSnRow('${pm}_$g'),
        ],
      ),
      sec['mp_2_6_pressure_control']!.copyWith(
        id: 'lpo_2_5_pressure_control',
        order: 18,
        title: '2.5 Pressure Control Check (Test Value)',
      ),
      // 2.6: APC S/N Check, LPO는 PM1/PM2_APC Valve 단일 행 구조
      _tableItem(
        id: 'lpo_2_6_apc_sn',
        order: 19,
        title: '2.6 APC Serial Number Check',
        shortTitle: 'APC S/N',
        checkPointColumnHeader: 'APC',
        hideSpecColumn: true,
        columns: const ['Maker', 'P/N', 'S/N'],
        rows: [_mfcSnRow('PM1_APC Valve'), _mfcSnRow('PM2_APC Valve')],
      ),
      sec['mp_2_8_baratron_setting']!.copyWith(
        id: 'lpo_2_7_baratron_setting',
        order: 20,
        title: '2.7 Baratron Gauge Setting Check (Value)',
      ),
      // 2.8: Lift Pin spec이 22.5mm±1(MP는 21.5mm±1)
      _tableItem(
        id: 'lpo_2_8_liftpin',
        order: 21,
        title: '2.8 Lift Pin 동작 Check (Test Value)',
        shortTitle: 'Lift Pin',
        columns: pmCols,
        rows: [
          _numRow(
            'Pin Up position',
            spec: 'Base plate기준 22.5mm±1',
            min: 21.5,
            max: 23.5,
            unit: 'mm',
          ),
          _numRow('Pin Up Time', spec: '≤5sec', max: 5, unit: 'sec'),
          _numRow('Pin Down Time', spec: '≤3sec', max: 3, unit: 'sec'),
          _okRow('Vibration', '없 음'),
          _okRow('Wafer slip', '없 음'),
        ],
      ),
      sec['mp_2_10_o2_analyzer']!.copyWith(
        id: 'lpo_2_9_o2_analyzer',
        order: 22,
        title: '2.9 O2 Analyzer Check',
      ),
      sec['mp_2_11_orifice']!.copyWith(
        id: 'lpo_2_10_orifice',
        order: 23,
        title: '2.10 Orifice 장착 여부 확인 (OK / NG)',
      ),
      sec['mp_2_12_pcw_flow']!.copyWith(
        id: 'lpo_2_11_pcw_flow',
        order: 24,
        title: '2.11 PCW Flow Check',
      ),
      sec['mp_2_13_eurotherm']!.copyWith(
        id: 'lpo_2_12_eurotherm',
        order: 25,
        title: '2.12 Eurotherm Setting Check (OK / NG)',
      ),
      sec['mp_2_14_pt_gauge_zero']!.copyWith(
        id: 'lpo_2_13_pt_gauge_zero',
        order: 26,
        title: '2.13 PT Gauge Zero Check',
      ),
      // 2.14: DP Gauge Setting, MP에 없는 "Gate Valve" 행 추가
      _tableItem(
        id: 'lpo_2_14_dp_gauge',
        order: 27,
        title: '2.14 DP Gauge Setting Check',
        shortTitle: 'DP Gauge Setting',
        columns: pmCols,
        rows: [
          _okRow('Heater Block (N/O 상태)', 'N/O, >100Pa'),
          _okRow('Chamber (N/O 상태)', 'N/O, >100Pa'),
          _okRow('Gas Box (N/O 상태)', 'N/O, >100Pa'),
          _okRow('Gate Valve (N/O 상태)', 'N/O, >100Pa'),
          _okRow('Heater Block (GUI 매칭)', 'GUI-Gauge 값 매칭 여부'),
          _okRow('Chamber (GUI 매칭)', 'GUI-Gauge 값 매칭 여부'),
          _okRow('Gas Box (GUI 매칭)', 'GUI-Gauge 값 매칭 여부'),
          _okRow('Gate Valve (GUI 매칭)', 'GUI-Gauge 값 매칭 여부'),
        ],
      ),
      // 2.15: MP의 2.18 Smoke Detector Check와 동일(NH3 Detector 없음)
      sec['mp_2_18_smoke_detector']!.copyWith(
        id: 'lpo_2_15_smoke_detector',
        order: 28,
        title: '2.15 Smoke Detector Check',
      ),
      sec['mp_2_19_maglev']!.copyWith(
        id: 'lpo_2_16_maglev',
        order: 29,
        title: '2.16 K-Maglev Check (1) - 기본 항목',
      ),
      sec['mp_2_19a_maglev_gain']!.copyWith(
        id: 'lpo_2_16a_maglev_gain',
        order: 30,
        title: '2.16 K-Maglev Check (2) - Maglev 부상 Gain Check',
      ),
      sec['mp_2_19b_maglev_motor_gain']!.copyWith(
        id: 'lpo_2_16b_maglev_motor_gain',
        order: 31,
        title: '2.16 K-Maglev Check (3) - Maglev Motor Gain Check',
      ),
      sec['mp_2_19c_maglev_hall_optimize']!.copyWith(
        id: 'lpo_2_16c_maglev_hall_optimize',
        order: 32,
        title: '2.16 K-Maglev Check (4) - Maglev Hall Optimize Option Check',
      ),
      // 2.16(5) XYZ Sensor: LPO는 Rotor 가속 시간 12sec 행 존재(MP는 8sec)
      _tableItem(
        id: 'lpo_2_16d_maglev_xyz_sensor',
        order: 33,
        title: '2.16 K-Maglev Check (5) - Maglev X,Y,Z Sensor Check',
        shortTitle: 'K-Maglev XYZ Sensor',
        description:
            '설비군별 Rotation 가속 기준: ISSG 12초, LPO 12초, 12LR/LR2 8초, MP 8초 (가감속 명령어 참조)',
        columns: pmCols,
        rows: [
          _okRow('Rotor Direction', 'CCW'),
          _numRow(
            'Rotor Parking(X)',
            spec: '±0.500 이하',
            min: -0.5,
            max: 0.5,
            unit: 'mm',
          ),
          _numRow(
            'Rotor Parking(Y)',
            spec: '±0.500 이하',
            min: -0.5,
            max: 0.5,
            unit: 'mm',
          ),
          _numRow(
            'Rotor Parking(Z)',
            spec: '±0.500 이하',
            min: -0.5,
            max: 0.5,
            unit: 'mm',
          ),
          _numRow(
            'Rotor HOME(X)',
            spec: '±0.030 이하',
            min: -0.03,
            max: 0.03,
            unit: 'mm',
          ),
          _numRow(
            'Rotor HOME(Y)',
            spec: '±0.030 이하',
            min: -0.03,
            max: 0.03,
            unit: 'mm',
          ),
          _numRow(
            'Rotor HOME(Z)',
            spec: '±0.030 이하',
            min: -0.03,
            max: 0.03,
            unit: 'mm',
          ),
          _numRow('Rotor 가속 시간', spec: '12sec', max: 12, unit: 'sec'),
          _numRow('Rotor 정 정지', spec: '6.5sec 이하', max: 6.5, unit: 'sec'),
          _numRow(
            'Rotor RPM',
            spec: '240±1 RPM',
            min: 239,
            max: 241,
            unit: 'RPM',
          ),
        ],
      ),
      sec['mp_2_19e_maglev_param_setting']!.copyWith(
        id: 'lpo_2_16e_maglev_param_setting',
        order: 34,
        title: '2.16 K-Maglev Check (6) - Parameter Setting Check',
      ),
      sec['mp_2_20_baseplate_wafer']!.copyWith(
        id: 'lpo_2_17_baseplate_wafer',
        order: 35,
        title: '2.17 Base Plate ~ Wafer 높이 확인',
      ),
      sec['mp_2_21_signal_tower']!.copyWith(
        id: 'lpo_2_18_signal_tower',
        order: 36,
        title: '2.18 Signal Tower Check (OK / NG)',
      ),
      sec['mp_2_22_pyro_setting']!.copyWith(
        id: 'lpo_2_19_pyro_setting',
        order: 37,
        title: '2.19 Pyrometer Setting Check (OK / NG)',
      ),
      sec['mp_2_23_pyro_sn']!.copyWith(
        id: 'lpo_2_20_pyro_sn',
        order: 38,
        title: '2.20 Pyrometer Serial Number Check',
      ),
      sec['mp_2_24_blackbody']!.copyWith(
        id: 'lpo_2_21_blackbody',
        order: 39,
        title: '2.21 Black Body Calibration Check',
      ),
      sec['mp_2_25_response_cal']!.copyWith(
        id: 'lpo_2_22_response_cal',
        order: 40,
        title: '2.22 Response Calibration Check',
      ),
      sec['mp_2_26_reflection']!.copyWith(
        id: 'lpo_2_23_reflection',
        order: 41,
        title: '2.23 Reflection Check',
      ),
      sec['mp_2_27_auto_response']!.copyWith(
        id: 'lpo_2_24_auto_response',
        order: 42,
        title: '2.24 Auto Response Reflection Check',
      ),
      sec['mp_2_28_lamp_pyro_zone']!.copyWith(
        id: 'lpo_2_25_lamp_pyro_zone',
        order: 43,
        title: '2.25 Lamp Check',
      ),
      sec['mp_2_28_lamp_watt']!.copyWith(
        id: 'lpo_2_25_lamp_watt',
        order: 44,
        title: '2.25 Lamp Check - Watt/수량/Lot',
      ),
      sec['mp_2_29_mux_power']!.copyWith(
        id: 'lpo_2_26_mux_power',
        order: 45,
        title: '2.26 Mux Board Power Set Check',
      ),
      sec['mp_2_30_efem_fluorescent']!.copyWith(
        id: 'lpo_2_27_efem_fluorescent',
        order: 46,
        title: '2.27 EFEM 형광등 Type 확인',
      ),
      sec['mp_2_31_robot_wafer_sensor']!.copyWith(
        id: 'lpo_2_28_robot_wafer_sensor',
        order: 47,
        title: '2.28 Robot Wafer Sensor Check',
      ),
      sec['mp_2_32_robot_sn']!.copyWith(
        id: 'lpo_2_29_robot_sn',
        order: 48,
        title: '2.29 Robot Serial Number',
      ),
      // 2.30: Load Port 동작 Check, MP에 없는 "N2 Purge 동작 Check" 행 추가
      _tableItem(
        id: 'lpo_2_30_loadport',
        order: 49,
        title: '2.30 Load Port 동작 Check',
        shortTitle: 'Load Port',
        columns: const ['LP1', 'LP2', 'LP3'],
        rows: [
          _numRow(
            'FOUP Door Opening time(Mapping 포함)',
            spec: '≤20sec',
            max: 20,
            unit: 'sec',
          ),
          _numRow(
            'FOUP Door Closing time',
            spec: '≤10sec',
            max: 10,
            unit: 'sec',
          ),
          _okRow('FOUP Present sensor', 'On/Off'),
          _textRow('Load Port Type, Serial No', 'RV201-F07-001-2K'),
          _okRow('N2 Purge 동작 Check', 'On/Off'),
        ],
      ),
      sec['mp_2_34_robot_data']!.copyWith(
        id: 'lpo_2_31_robot_data',
        order: 50,
        title: '2.31 Robot Data',
      ),
      sec['mp_2_34b_robot_teaching']!.copyWith(
        id: 'lpo_2_31b_robot_teaching',
        order: 51,
        title: '2.31 Robot Data - Teaching Data',
      ),
      sec['mp_2_35_processed_sn']!.copyWith(
        id: 'lpo_2_32_processed_sn',
        order: 52,
        title: '2.32 가공품 Serial Number Check',
      ),
      sec['mp_2_36_dsp_firmware']!.copyWith(
        id: 'lpo_2_33_dsp_firmware',
        order: 53,
        title: '2.33 DSP Firmware Check',
      ),
      sec['mp_2_37_heaterblock_gn2']!.copyWith(
        id: 'lpo_2_34_heaterblock_gn2',
        order: 54,
        title: '2.34 Heater Block GN2 Check',
      ),
      sec['mp_2_38_regulator_pt']!.copyWith(
        id: 'lpo_2_35_regulator_pt',
        order: 55,
        title: '2.35 Regulator PT Pressure Check',
      ),
      sec['mp_2_39_o2_analyzer_vv']!.copyWith(
        id: 'lpo_2_36_o2_analyzer_vv',
        order: 56,
        title: '2.36 O2 Analyzer V/V Check',
      ),
      sec['mp_2_40_gn2_leak']!.copyWith(
        id: 'lpo_2_37_gn2_leak',
        order: 57,
        title: '2.37 GN2 Line Leak Check (Initial Pressure: 0.4~0.6MPa)',
      ),

      // ===== PART III S/W (MP와 100% 동일) =====
      sec['mp_3_1_sw']!.copyWith(id: 'lpo_3_1_sw', order: 58),

      // ===== PART IIII PROCESS TEST (MP와 100% 동일) =====
      sec['mp_4_1_hot_cycle']!.copyWith(id: 'lpo_4_1_hot_cycle', order: 59),
      sec['mp_4_2_edgering_seasoning']!.copyWith(
        id: 'lpo_4_2_edgering_seasoning',
        order: 60,
      ),
      sec['mp_4_3_rto_profile']!.copyWith(id: 'lpo_4_3_rto_profile', order: 61),
      sec['mp_4_4_tool_matching']!.copyWith(
        id: 'lpo_4_4_tool_matching',
        order: 62,
      ),
      sec['mp_4_5_particle_management']!.copyWith(
        id: 'lpo_4_5_particle_management',
        order: 63,
      ),
      sec['mp_4_6_particle_test']!.copyWith(
        id: 'lpo_4_6_particle_test',
        order: 64,
      ),

      // ===== PART IIIII WIRE CONNECTION CHECK (MP와 100% 동일) =====
      sec['mp_5_wire_connection_check_1']!.copyWith(
        id: 'lpo_5_wire_connection_check_1',
        order: 65,
      ),
      sec['mp_5_wire_connection_check_2']!.copyWith(
        id: 'lpo_5_wire_connection_check_2',
        order: 66,
      ),
    ];
    items.sort((a, b) => a.order.compareTo(b.order));
    return InspectionTemplateSet(
      id: 'tpl_lpo',
      groupId: 'grp_lpo',
      name: 'LPO (KORONA RTP-12LPO) 검수 양식',
      items: items,
      revisionHistory: _lpoRevisionHistory(),
    );
  }

  static List<RevisionEntry> _lpoSkhRevisionHistory() => [
    RevisionEntry(
      revNo: 'Rev. E00',
      content:
          '채번 방식 변경, History 추가, S/W 검수 항목 추가, 항목 명칭 변경, DSP Firmware Ver. '
          'Check 기준 삽입',
      date: '2024.03.26',
      author: '송상현',
    ),
    RevisionEntry(
      revNo: 'Rev. E01',
      content: '[Process Test]측에 Particle Test 항목 추가',
      date: '2024.05.07',
      author: '송상현',
    ),
    RevisionEntry(
      revNo: 'Rev. E02',
      content: '일부 Spec SKH向 Matching, RTN 산화, 고반사판 확인 항목 추가',
      date: '2024.07.31',
      author: '송상현',
    ),
    RevisionEntry(
      revNo: 'Rev. E03',
      content: 'H/W 검사 內 He Leak Check 항목 추가(FS요청)(2.2)',
      date: '2024.08.19',
      author: '송상현',
    ),
    RevisionEntry(
      revNo: 'Rev. E04',
      content: 'GN2 Line Leak Check 항목 추가(FS요청)',
      date: '2024.10.22',
      author: '송상현',
    ),
    RevisionEntry(
      revNo: 'Rev. E05',
      content: 'Gate Valve O-Ring 재질 Check 항목 추가(FS요청)',
      date: '2024.11.07',
      author: '소재훈',
    ),
    RevisionEntry(
      revNo: 'Rev. E06',
      content: 'Wafer Slip 여부 Check 항목 추가(FS요청, 2.40 항목)',
      date: '2025.01.07',
      author: '송상현',
    ),
    RevisionEntry(
      revNo: 'Rev. E07',
      content:
          'Orifice 적용 부위 추가, EXH DP Gauge Spec 부등호 추가, Maglev 가감속 SW 매칭 검수 '
          '항목 추가, O2 TTTM 평가 내용 추가, Robot Sensor 평가 항목 추가, EFEM MCUL 눈관리 '
          '항목 추가, EFEM Mode Switch Check 항목 추가, 양산 Config 적용 여부 Check 항목 '
          '추가, Hot Cycle 매수 변경(200 → 100)',
      date: '2025.02.12',
      author: '송상현',
    ),
    RevisionEntry(
      revNo: 'Rev. E08',
      content:
          'Particle Management Action (4.6 신규 항목 추가), Particle Test: Clean Booth '
          '적용 명시, SPEC 추가 (4.7 내용 수정)',
      date: '2025.05.27',
      author: '정원우',
    ),
    RevisionEntry(
      revNo: 'Rev. E09',
      content:
          '품질팀 Double Check 6항목 검수 확인란 추가(Maglev Cal., BlackBody Cal., Robot '
          'Teaching, Response Cal., RTO, Hot Cycle)',
      date: '2025.06.19',
      author: '정원우',
    ),
    RevisionEntry(
      revNo: 'Rev. E10',
      content:
          '4.6 Particle Management Actions 11번 항목: Particle 방지 목적 Cleaning 상세 '
          '작업 추가',
      date: '2025.09.08',
      author: '정원우',
    ),
    RevisionEntry(
      revNo: 'Rev. E11',
      content: '2.23 Response Calibration Check Emissivity 최종 측정 항목 추가',
      date: '2026.06.04',
      author: '정원우',
    ),
    RevisionEntry(
      revNo: 'Rev. E12',
      content:
          'Regulator Leak Check 항목 추가(SEC/LPO向 Matching), 기존 항목 순번 조정 '
          '(2.3 이후 전체 +1)',
      date: '2026.06.18',
      author: '정원우',
    ),
  ];

  /// LPO SKH(ATM, KORONA RTP-12LPO, SKH向) 설비군 전용 검사 템플릿 세트.
  ///
  /// 원본 문서: KORONA RTP-12LPO INSPECTION CHECK SHEET (SKH SCS X1 Site,
  /// Rev.E11/2026.06, 80페이지). LPO(lpoTemplateSet) 대비 "차이나는 부분만"
  /// 반영한다. 두 문서를 diff한 결과:
  /// - PART I 외관검사(1.1~1.13, Gate Valve O-Ring 포함)는 LPO와 100% 동일.
  /// - 2.2(LPO 없음) He Leak Check 신규 삽입 → 이후 번호 전체 +1.
  ///   [요청 반영] 원본은 PM1/PM2/PM3 3컬럼으로 기재되어 있으나, ATM
  ///   설비군은 기본 2챔버(PM1/PM2) 구조이므로 PM3 컬럼은 구분만 해두고
  ///   값은 N/A로 고정 처리한다(판정 대상에서 제외).
  /// - [요청 반영] Regulator Leak Check: 원본 문서(Rev.E11)에는 해당
  ///   섹션이 실제로 빠져 있으나(2.2 He Leak → 바로 2.3 Gas Box Leak로
  ///   이어짐), LPO의 2.2.2 Regulator Leak Check와 동일한 내용으로 신규
  ///   추가한다(Rev.E12로 개정 이력에 반영) → 이후 번호 전체 +1.
  /// - MFC Serial Number Check: Maker가 전부 HORIBA(LPO는 N2/He/O2
  ///   계열에 AERA 혼용).
  /// - PART III S/W: LPO(12항목)와 달리 6항목(S/W Version~Auto Purge
  ///   추가)만 존재한다(RCMD 중복 방지 이하 6항목은 원본에 없음).
  /// - PART IIII: 4.2(LPO 없음) RTN 산화 Check 신규 삽입 → 이후 번호
  ///   전체 +1(4.3~4.7).
  /// - WIRE CONNECTION CHECK: LPO와 100% 동일(diff로 확인)하여 그대로
  ///   copyWith로 재사용한다.
  static InspectionTemplateSet lpoSkhTemplateSet() {
    const pmCols = ['PM1', 'PM2'];
    final lpo = {for (final t in lpoTemplateSet().items) t.id: t};
    final items = <InspectionItemTemplate>[
      // ===== PART I 외관 검사 (LPO와 100% 동일, id/order만 교체) =====
      lpo['lpo_1_1_sticker']!.copyWith(id: 'lpo_skh_1_1_sticker', order: 1),
      lpo['lpo_1_2_imark']!.copyWith(id: 'lpo_skh_1_2_imark', order: 2),
      lpo['lpo_1_3_cover']!.copyWith(id: 'lpo_skh_1_3_cover', order: 3),
      lpo['lpo_1_4_paint']!.copyWith(id: 'lpo_skh_1_4_paint', order: 4),
      lpo['lpo_1_5_label']!.copyWith(id: 'lpo_skh_1_5_label', order: 5),
      lpo['lpo_1_6_cable']!.copyWith(id: 'lpo_skh_1_6_cable', order: 6),
      lpo['lpo_1_7_processkit']!.copyWith(
        id: 'lpo_skh_1_7_processkit',
        order: 7,
      ),
      lpo['lpo_1_8_emo_cover']!.copyWith(id: 'lpo_skh_1_8_emo_cover', order: 8),
      lpo['lpo_1_9_lamp_vacpack']!.copyWith(
        id: 'lpo_skh_1_9_lamp_vacpack',
        order: 9,
      ),
      lpo['lpo_1_10_exhaust_fix']!.copyWith(
        id: 'lpo_skh_1_10_exhaust_fix',
        order: 10,
      ),
      lpo['lpo_1_11_gasbox_damper']!.copyWith(
        id: 'lpo_skh_1_11_gasbox_damper',
        order: 11,
      ),
      lpo['lpo_1_12_photo5d']!.copyWith(id: 'lpo_skh_1_12_photo5d', order: 12),
      // 1.13: LPO SKH도 LPO와 동일하게 Gate Valve O-Ring 재질 확인 항목 존재
      _tableItem(
        id: 'lpo_skh_1_13_gatevalve_oring',
        order: 13,
        title: '1.13 Gate Valve O-Ring 재질 확인',
        shortTitle: 'Gate Valve O-Ring',
        description: '설명) Gate Valve의 Door Plate 측 O-Ring 재질이 FFKM인지 확인할 것.',
        columns: pmCols,
        rows: [
          _okRow('Gate Valve Door Plate O-Ring', 'AS568-372-4175-00(FFKM)'),
        ],
        referenceImageLabels: const ['FFKM O-Ring 사진'],
      ),

      // ===== PART II H/W =====
      lpo['lpo_2_1_chamber_leak']!.copyWith(
        id: 'lpo_skh_2_1_chamber_leak',
        order: 14,
      ),
      // 2.2: SKH 전용 신규 He Leak Check. [요청 반영] 원본은 PM1/PM2/PM3
      // 3컬럼이나, ATM 설비군은 기본 2챔버이므로 PM3는 N/A로 고정 처리.
      _tableItem(
        id: 'lpo_skh_2_2_he_leak',
        order: 15,
        title: '2.2 He Leak Check',
        shortTitle: 'He Leak',
        description: '※ LPO는 PM1/PM2 2챔버 설비로, PM3 컬럼은 해당 없음(N/A)',
        footnote: '※ 각 Point 별 1분동안 He 살포 후 변화가 없어야 됨.',
        columns: const ['PM1', 'PM2', 'PM3'],
        rows: [
          _okRow('Chamber', '이상 유/무'),
          _okRow('Gas Line', '이상 유/무'),
          _okRow('Gas Box', '이상 유/무'),
        ],
        referenceImageLabels: const [
          'Chamber Pre',
          'Chamber Post',
          'PM1',
          'PM2',
        ],
      ),
      // 2.3: [요청 반영] 원본에는 없으나 LPO의 2.2.2 Regulator Leak Check와
      // 동일 내용으로 신규 추가(Rev.E12로 개정 이력 반영).
      lpo['lpo_2_2_2_regulator_leak']!.copyWith(
        id: 'lpo_skh_2_3_regulator_leak',
        order: 16,
        title: '2.3 Regulator Leak Check',
      ),
      lpo['lpo_2_2_1_gasbox_leak']!.copyWith(
        id: 'lpo_skh_2_4_gasbox_leak',
        order: 17,
        title: '2.4 Gas Box Leak Check (Test Value) (Set psig: 40~70)',
      ),
      lpo['lpo_2_3_mfc_flow']!.copyWith(
        id: 'lpo_skh_2_5_mfc_flow',
        order: 18,
        title: '2.5 MFC Flow Check (Test Value), Unit: slm',
      ),
      // 2.6: MFC S/N Check, LPO SKH는 Maker가 전부 HORIBA(LPO는 AERA 혼용)
      _tableItem(
        id: 'lpo_skh_2_6_mfc_sn',
        order: 19,
        title: '2.6 MFC Serial Number Check',
        shortTitle: 'MFC S/N',
        checkPointColumnHeader: 'MFC',
        hideSpecColumn: true,
        columns: const ['Maker', 'P/N', 'S/N'],
        rows: [
          for (final pm in ['PM1', 'PM2'])
            for (final g in [
              'N2 200slm (1)',
              'N2 200slm (2)',
              'N2 20slm',
              'He 15slm',
              'N2 50slm',
              'O2 100sccm',
              'O2 20slm',
            ])
              _mfcSnRow('${pm}_$g'),
        ],
      ),
      lpo['lpo_2_5_pressure_control']!.copyWith(
        id: 'lpo_skh_2_7_pressure_control',
        order: 20,
        title: '2.7 Pressure Control Check (Test Value)',
      ),
      lpo['lpo_2_6_apc_sn']!.copyWith(
        id: 'lpo_skh_2_8_apc_sn',
        order: 21,
        title: '2.8 APC Serial Number Check',
      ),
      lpo['lpo_2_7_baratron_setting']!.copyWith(
        id: 'lpo_skh_2_9_baratron_setting',
        order: 22,
        title: '2.9 Baratron Gauge Setting Check (Value)',
      ),
      lpo['lpo_2_8_liftpin']!.copyWith(
        id: 'lpo_skh_2_10_liftpin',
        order: 23,
        title: '2.10 Lift Pin 동작 Check (Test Value)',
      ),
      lpo['lpo_2_9_o2_analyzer']!.copyWith(
        id: 'lpo_skh_2_11_o2_analyzer',
        order: 24,
        title: '2.11 O2 Analyzer Check',
      ),
      // [버그 수정] 기존에는 lpo_2_10_orifice(Backside Purge 등 일반 LPO
      // 구성)를 copyWith로 그대로 재사용했으나, 원본 PDF(ATM_LPO_SKH
      // 복사.pdf 25페이지)를 직접 대조한 결과 SKH향은 일반 LPO와 Check
      // Items 구성 자체가 다름(O2Analyzer Sampling/Purge단, Lift Purge,
      // Pyro Purge 4항목 + 사진 4장: O2 Purge&Sampling단 VCR/Lift
      // Purge/Pyro Purge/Chamber Interlock). ATM_MP_SKH의 2.12 Orifice와
      // 동일한 구성이므로 동일 사진을 사용하는 독립 템플릿으로 교체한다.
      _tableItem(
        id: 'lpo_skh_2_12_orifice',
        order: 25,
        title: '2.12 Orifice 장착 여부 확인 (OK / NG)',
        shortTitle: 'Orifice',
        columns: pmCols,
        rows: [
          _okRow('O2Analyzer Sampling단', 'Φ0.3'),
          _okRow('O2Analyzer Purge단', 'Φ0.5'),
          _okRow('Lift Purge', 'Φ0.3'),
          _okRow('Pyro Purge', 'Φ0.3'),
        ],
        referenceImageUrls: const [
          'assets/reference/lpo_skh_orifice_o2_vcr.jpg',
          'assets/reference/lpo_skh_orifice_lift_purge.jpg',
          'assets/reference/lpo_skh_orifice_pyro_purge.jpg',
          'assets/reference/lpo_skh_orifice_chamber_interlock.jpg',
        ],
        referenceImageLabels: const [
          'O2 Purge&Sampling단 VCR(30a)',
          'Lift Purge(15a)',
          'Pyro Purge(14a)',
          'Chamber Interlock(25a)',
        ],
      ),
      lpo['lpo_2_11_pcw_flow']!.copyWith(
        id: 'lpo_skh_2_13_pcw_flow',
        order: 26,
        title: '2.13 PCW Flow Check',
      ),
      lpo['lpo_2_12_eurotherm']!.copyWith(
        id: 'lpo_skh_2_14_eurotherm',
        order: 27,
        title: '2.14 Eurotherm Setting Check (OK / NG)',
      ),
      lpo['lpo_2_13_pt_gauge_zero']!.copyWith(
        id: 'lpo_skh_2_15_pt_gauge_zero',
        order: 28,
        title: '2.15 PT Gauge Zero Check',
      ),
      lpo['lpo_2_14_dp_gauge']!.copyWith(
        id: 'lpo_skh_2_16_dp_gauge',
        order: 29,
        title: '2.16 DP Gauge Setting Check',
      ),
      lpo['lpo_2_15_smoke_detector']!.copyWith(
        id: 'lpo_skh_2_17_smoke_detector',
        order: 30,
        title: '2.17 Smoke Detector Check',
      ),
      lpo['lpo_2_16_maglev']!.copyWith(
        id: 'lpo_skh_2_18_maglev',
        order: 31,
        title: '2.18 K-Maglev Check (1) - 기본 항목',
      ),
      lpo['lpo_2_16a_maglev_gain']!.copyWith(
        id: 'lpo_skh_2_18a_maglev_gain',
        order: 32,
        title: '2.18 K-Maglev Check (2) - Maglev 부상 Gain Check',
      ),
      lpo['lpo_2_16b_maglev_motor_gain']!.copyWith(
        id: 'lpo_skh_2_18b_maglev_motor_gain',
        order: 33,
        title: '2.18 K-Maglev Check (3) - Maglev Motor Gain Check',
      ),
      lpo['lpo_2_16c_maglev_hall_optimize']!.copyWith(
        id: 'lpo_skh_2_18c_maglev_hall_optimize',
        order: 34,
        title: '2.18 K-Maglev Check (4) - Maglev Hall Optimize Option Check',
      ),
      lpo['lpo_2_16d_maglev_xyz_sensor']!.copyWith(
        id: 'lpo_skh_2_18d_maglev_xyz_sensor',
        order: 35,
        title: '2.18 K-Maglev Check (5) - Maglev X,Y,Z Sensor Check',
      ),
      lpo['lpo_2_16e_maglev_param_setting']!.copyWith(
        id: 'lpo_skh_2_18e_maglev_param_setting',
        order: 36,
        title: '2.18 K-Maglev Check (6) - Parameter Setting Check',
      ),
      lpo['lpo_2_17_baseplate_wafer']!.copyWith(
        id: 'lpo_skh_2_19_baseplate_wafer',
        order: 37,
        title: '2.19 Base Plate ~ Wafer 높이 확인',
      ),
      lpo['lpo_2_18_signal_tower']!.copyWith(
        id: 'lpo_skh_2_20_signal_tower',
        order: 38,
        title: '2.20 Signal Tower Check (OK / NG)',
      ),
      lpo['lpo_2_19_pyro_setting']!.copyWith(
        id: 'lpo_skh_2_21_pyro_setting',
        order: 39,
        title: '2.21 Pyrometer Setting Check (OK / NG)',
      ),
      lpo['lpo_2_20_pyro_sn']!.copyWith(
        id: 'lpo_skh_2_22_pyro_sn',
        order: 40,
        title: '2.22 Pyrometer Serial Number Check',
      ),
      lpo['lpo_2_21_blackbody']!.copyWith(
        id: 'lpo_skh_2_23_blackbody',
        order: 41,
        title: '2.23 Black Body Calibration Check',
      ),
      // 2.24: Response Calibration Check, SKH는 Emissivity 최초/최종
      // 측정값이 모두 존재(LPO는 최초만) — LPO 재사용분 그대로 사용해도
      // 동일 UI(최초/최종 두 컬럼)이므로 copyWith만으로 충분.
      lpo['lpo_2_22_response_cal']!.copyWith(
        id: 'lpo_skh_2_24_response_cal',
        order: 42,
        title: '2.24 Response Calibration Check',
      ),
      lpo['lpo_2_23_reflection']!.copyWith(
        id: 'lpo_skh_2_25_reflection',
        order: 43,
        title: '2.25 Reflection Check',
      ),
      lpo['lpo_2_24_auto_response']!.copyWith(
        id: 'lpo_skh_2_26_auto_response',
        order: 44,
        title: '2.26 Auto Response Reflection Check',
      ),
      lpo['lpo_2_25_lamp_pyro_zone']!.copyWith(
        id: 'lpo_skh_2_27_lamp_pyro_zone',
        order: 45,
        title: '2.27 Lamp Check',
      ),
      lpo['lpo_2_25_lamp_watt']!.copyWith(
        id: 'lpo_skh_2_27_lamp_watt',
        order: 46,
        title: '2.27 Lamp Check - Watt/수량/Lot',
      ),
      lpo['lpo_2_26_mux_power']!.copyWith(
        id: 'lpo_skh_2_28_mux_power',
        order: 47,
        title: '2.28 Mux Board Power Set Check',
      ),
      lpo['lpo_2_27_efem_fluorescent']!.copyWith(
        id: 'lpo_skh_2_29_efem_fluorescent',
        order: 48,
        title: '2.29 EFEM 형광등 Type 확인',
      ),
      // 2.30: Robot Wafer Sensor Check, SKH는 Idle 감도/Wafer 유무 감지/
      // 안착 Reading 3개 신규 행 추가(AMP Type은 FX-501로 LPO와 동일)
      _tableItem(
        id: 'lpo_skh_2_30_robot_wafer_sensor',
        order: 49,
        title: '2.30 Robot Wafer Sensor Check',
        shortTitle: 'Robot Wafer Sensor',
        description:
            '설명) Mode를 눌러서 "Pro"로 이동하고 이후 "Pro1"로 이동, 위로 버튼을 누르면 '
            'dely가 나오면 Default 값이 "non"을 -> nod로 바꾸고 300을 설정합니다.',
        columns: const ['결과'],
        rows: [
          _okRow('Pusher 동작'),
          _okRow('Hot Arm Wafer Sensor Value Pro1: 300 확인 (Chattering)'),
          _okRow('AMP Type FX-501 확인'),
          _okRow('Idle 상태 감도 70~120 확인'),
          _okRow('Wafer 유/무 감지 Set Value 1500 확인'),
          _okRow('Wafer 안착 시 감도 4000 Reading 상태 확인'),
        ],
      ),
      lpo['lpo_2_29_robot_sn']!.copyWith(
        id: 'lpo_skh_2_31_robot_sn',
        order: 50,
        title: '2.31 Robot Serial Number',
      ),
      lpo['lpo_2_30_loadport']!.copyWith(
        id: 'lpo_skh_2_32_loadport',
        order: 51,
        title: '2.32 Load Port 동작 Check',
      ),
      // 2.33: SKH 전용 신규 EFEM MCUL 눈관리 Check
      _tableItem(
        id: 'lpo_skh_2_33_efem_mcul',
        order: 52,
        title: '2.33 EFEM MCUL 눈관리 Check',
        shortTitle: 'EFEM MCUL 눈관리',
        columns: const ['결과'],
        rows: [_okRow('MCUL Spec 확인', 'DP Mode, 0.13~0.36mmaq')],
      ),
      // 2.34: SKH 전용 신규 EFEM Mode Switch Check
      _tableItem(
        id: 'lpo_skh_2_34_efem_mode_switch',
        order: 53,
        title: '2.34 EFEM Mode Switch Check',
        shortTitle: 'EFEM Mode Switch',
        description: '설명) Mode Switch의 Position마다 해당 Spec의 동작을 하는지 확인합니다.',
        columns: const ['결과'],
        rows: [
          _okRow('Maint Mode 후 Bypass Check'),
          _okRow('Auto Mode 및 1hr 후 전원 차단 Check'),
          _okRow('Auto Mode 후 Door Open 시, 구동부 전원 차단 Check'),
          _okRow('Stop Mode 시 구동부 전원 차단 Check'),
        ],
        referenceImageLabels: const ['Mode Switch'],
      ),
      lpo['lpo_2_31_robot_data']!.copyWith(
        id: 'lpo_skh_2_35_robot_data',
        order: 54,
        title: '2.35 Robot Data',
      ),
      lpo['lpo_2_31b_robot_teaching']!.copyWith(
        id: 'lpo_skh_2_35b_robot_teaching',
        order: 55,
        title: '2.35 Robot Data - Teaching Data',
      ),
      lpo['lpo_2_32_processed_sn']!.copyWith(
        id: 'lpo_skh_2_36_processed_sn',
        order: 56,
        title: '2.36 가공품 Serial Number Check',
      ),
      lpo['lpo_2_33_dsp_firmware']!.copyWith(
        id: 'lpo_skh_2_37_dsp_firmware',
        order: 57,
        title: '2.37 DSP Firmware Check',
      ),
      lpo['lpo_2_34_heaterblock_gn2']!.copyWith(
        id: 'lpo_skh_2_38_heaterblock_gn2',
        order: 58,
        title: '2.38 Heater Block GN2 Check',
      ),
      lpo['lpo_2_35_regulator_pt']!.copyWith(
        id: 'lpo_skh_2_39_regulator_pt',
        order: 59,
        title: '2.39 Regulator PT Pressure Check',
      ),
      lpo['lpo_2_36_o2_analyzer_vv']!.copyWith(
        id: 'lpo_skh_2_40_o2_analyzer_vv',
        order: 60,
        title: '2.40 O2 Analyzer V/V Check',
      ),
      // 2.41: SKH 전용 신규 고반사판 가공상태 Check
      _tableItem(
        id: 'lpo_skh_2_41_reflector',
        order: 61,
        title: '2.41 고반사판 가공상태 Check',
        shortTitle: '고반사판 가공상태',
        columns: pmCols,
        rows: [_okRow('고반사판 가공 Check', '도면 대조 확인')],
        referenceImageLabels: const ['도면 대조 확인 필수 가공품'],
      ),
      lpo['lpo_2_37_gn2_leak']!.copyWith(
        id: 'lpo_skh_2_42_gn2_leak',
        order: 62,
        title: '2.42 GN2 Line Leak Check (Initial Pressure: 0.4~0.6MPa)',
      ),
      // 2.43: SKH 전용 신규 Wafer Slip 여부 Check
      _tableItem(
        id: 'lpo_skh_2_43_wafer_slip',
        order: 63,
        title: '2.43 Wafer Slip 여부 Check',
        shortTitle: 'Wafer Slip',
        description: '설명) BlackBody Calibration 이후 Wafer Rotation 시 Slip 여부 확인',
        columns: pmCols,
        rows: [_okRow('Wafer Slip 여부', 'Edge Ring 정중앙부')],
      ),
      // 2.44: SKH 전용 신규 양산 Config 적용 Check
      _tableItem(
        id: 'lpo_skh_2_44_production_config',
        order: 64,
        title: '2.44 양산 Config 적용 Check',
        shortTitle: '양산 Config',
        description: '설명) 공정평가 및 TTTM 진행 전 양산 Config 적용 여부 확인',
        columns: pmCols,
        rows: [_okRow('양산 Config 적용 여부 확인', '하기 참조')],
        referenceImageLabels: const [
          'TM Configuration',
          'CM Configuration',
          'General Configuration',
          'Gas Configuration',
          'Pressure Configuration',
          'Heater Configuration',
        ],
      ),

      // ===== PART III S/W (LPO와 달리 6항목만 존재) =====
      _tableItem(
        id: 'lpo_skh_3_1_sw',
        order: 65,
        title: 'PART III S/W Check',
        shortTitle: 'S/W Check',
        hideSpecColumn: true,
        columns: pmCols,
        rows: [
          _textRow('S/W Version', 'RM.23.1.1_E02_NP'),
          _okRow('Hilscher Card 적용'),
          _okRow('MFC ECID 추가'),
          _okRow('1910 H/W interlock description 수정'),
          _okRow('NH3 Leak 방지 position interlock'),
          _okRow('Auto Purge 추가'),
        ],
      ),

      // ===== PART IIII PROCESS TEST =====
      lpo['lpo_4_1_hot_cycle']!.copyWith(
        id: 'lpo_skh_4_1_hot_cycle',
        order: 66,
      ),
      // 4.2: SKH 전용 신규 RTN 산화 Check
      _tableItem(
        id: 'lpo_skh_4_2_rtn_oxidation',
        order: 67,
        title: '4.2 RTN 산화 Check',
        shortTitle: 'RTN 산화',
        columns: pmCols,
        rows: [_okRow('820℃ 20S', '< -1.5Å')],
      ),
      lpo['lpo_4_2_edgering_seasoning']!.copyWith(
        id: 'lpo_skh_4_3_edgering_seasoning',
        order: 68,
        title: '4.3 Edge Ring RTO Seasoning',
      ),
      lpo['lpo_4_3_rto_profile']!.copyWith(
        id: 'lpo_skh_4_4_rto_profile',
        order: 69,
        title: '4.4 RTO Profile (Zero Offset)',
      ),
      lpo['lpo_4_4_tool_matching']!.copyWith(
        id: 'lpo_skh_4_5_tool_matching',
        order: 70,
        title: '4.5 Tool Matching',
        description:
            '설명) Pyro Temp, Emiss, Press, MTC, CWTC, BPTC, RMTC, WF\n'
            'O2 농도 Check 시 Sampling Valve Open 조건으로 진행',
      ),
      lpo['lpo_4_5_particle_management']!.copyWith(
        id: 'lpo_skh_4_6_particle_management',
        order: 71,
        title: '4.6 Particle Management Actions',
      ),
      lpo['lpo_4_6_particle_test']!.copyWith(
        id: 'lpo_skh_4_7_particle_test',
        order: 72,
        title: '4.7 Particle Test (Clean Booth 적용, FFU 미가동)',
      ),

      // ===== PART IIIII WIRE CONNECTION CHECK (LPO와 100% 동일) =====
      lpo['lpo_5_wire_connection_check_1']!.copyWith(
        id: 'lpo_skh_5_wire_connection_check_1',
        order: 73,
      ),
      lpo['lpo_5_wire_connection_check_2']!.copyWith(
        id: 'lpo_skh_5_wire_connection_check_2',
        order: 74,
      ),
    ];
    items.sort((a, b) => a.order.compareTo(b.order));
    return InspectionTemplateSet(
      id: 'tpl_lpo_skh',
      groupId: 'grp_lpo',
      customerId: 'cust_skh',
      name: 'LPO (KORONA RTP-12LPO) SKH 검수 양식',
      items: items,
      revisionHistory: _lpoSkhRevisionHistory(),
    );
  }

  // MP 전용 Gas Flow Test 행: PM1/PM2 x 0%/50%/100% = 6개 컬럼.
  static TableRowTemplate _mpGasFlowRow(String label, double setValue) {
    final zeroMin = -0.5, zeroMax = 0.5;
    final halfMin = setValue * 0.5 * 0.99, halfMax = setValue * 0.5 * 1.01;
    final fullMin = setValue * 0.99, fullMax = setValue * 1.01;
    return TableRowTemplate(
      label: label,
      specText: '≤Set point±1%',
      cellKind: CellKind.number,
      unit: 'slm',
      cellSpecMin: [zeroMin, halfMin, fullMin, zeroMin, halfMin, fullMin],
      cellSpecMax: [zeroMax, halfMax, fullMax, zeroMax, halfMax, fullMax],
    );
  }

  // MP 전용 MFC S/N Check 채널 행 생성기. CH#A/B(=PM1/PM2) 채널당 6종 가스
  // (PN2_1 100/50/20SLM, O2 20SLM, NH3 20SLM, He 15SLM) 순서.
  static List<TableRowTemplate> _mpMfcSnChannelRows(String channelLabel) {
    const gases = [
      'PN2_1(100SLM)',
      'PN2_1(50SLM)',
      'PN2_1(20SLM)',
      'O2(20SLM)',
      'NH3(20SLM)',
      'He(15SLM)',
    ];
    return [for (final g in gases) _mfcSnRow('$channelLabel $g')];
  }

  // ---------------- PART IIIII WIRE CONNECTION CHECK (MP, 압축 재현) ----------------
  // 원본 문서(ATM_MP, Rev.E12) p.61~80. MPD Panel Front/Rear, PM Panel
  // Front/Rear/Side, PM Gas Box, PM Upper Panel, SCR Panel, Chamber 등
  // 10개 패널 구분 아래 총 약 90개 구분(위치) 그룹이 존재한다. LR과는
  // 그룹 구성이 전혀 달라(diff 결과 거의 전부 상이) 재사용이 불가능하므로
  // MP 전용으로 새로 추출했다. 그룹을 쪼개지 않는 선에서 절반으로 나눠
  // "WIRE CONNECTION CHECK(1)", "WIRE CONNECTION CHECK(2)" 두 항목으로
  // 분리해 스크롤을 줄인다.
  static List<TableRowTemplate> _mpWireConnectionCheckRows({int part = 0}) {
    final rows = _mpWireConnectionCheckRowsAll();
    if (part == 0) return rows;
    final splitAt = (rows.length / 2).ceil();
    return part == 1 ? rows.sublist(0, splitAt) : rows.sublist(splitAt);
  }

  static List<TableRowTemplate> _mpWireConnectionCheckRowsAll() {
    final groups = <String, List<String>>{
      // ---- MPD Panel Front ----
      '-1Q1 MCCB': ['부스바 체결상태 확인', '부스바 색상 확인'],
      '-1Z1 Noise Filter': ['부스바 체결상태 확인', '부스바 색상 확인'],
      '-1K1~2 M.C': ['부스바 체결상태 확인', '부스바 색상 확인'],
      '-1F1~5 ELCB': ['부스바 체결상태 확인', '부스바 색상 확인'],
      '-2F1~60 Circuit Protect': [
        '링 터미널 압착상태 확인',
        '발코튜브 색상 및 위치 확인',
        '링 터미널 체결상태 확인',
        '넘버링 확인',
      ],
      '-1XC1~5 Harting Connector': [
        '하팅 터미널 압착상태 확인',
        '하팅 터미널 넘버링 확인',
        '하팅 커넥터 조립상태 확인',
      ],
      '-3F2~3 Circuit Protect': ['링 터미널 압착상태 확인', '링 터미널 체결상태 확인', '넘버링 확인'],
      '-1XT1 OTTA 2.5': ['링 터미널 압착상태 확인', '링 터미널 체결상태 확인', '넘버링 확인'],
      '-3F4 Circuit Protect': [
        '핀 터미널 압착상태 확인',
        '핀 터미널 체결상태 확인',
        '퓨즈 용량 확인(1A)',
        '퓨즈 수량 확인(2개)',
        '넘버링 확인',
      ],
      '-1KA1 Power Vaccine': [
        '핀 터미널 압착상태 확인',
        '핀 터미널 체결상태 확인',
        '설정 값 확인(도면 참조)',
        '넘버링 확인',
      ],
      '-2Q1 MCCB': ['링 터미널 압착상태 확인', '링 터미널 체결상태 확인', '넘버링 확인'],
      '-5F1~4 Circuit Protect': ['링 터미널 압착상태 확인', '링 터미널 체결상태 확인', '넘버링 확인'],
      '-5F4.1 Fuse Terminal': [
        '핀 터미널 압착상태 확인',
        '핀 터미널 체결상태 확인',
        '퓨즈 용량 확인(2A)',
        '퓨즈 수량 확인(2개)',
        '넘버링 확인',
      ],
      '-1G1 DC Power Supply': [
        '링 터미널 압착상태 확인',
        '링 터미널 체결상태 확인',
        '넘버링 확인',
        '접지 확인',
      ],
      '-5F5~6 Circuit Protect': ['링 터미널 압착상태 확인', '링 터미널 체결상태 확인', '넘버링 확인'],
      '-3XT2 Dual Terminal': [
        '핀 터미널 압착상태 확인',
        '핀 터미널 체결상태 확인',
        '쇼트바 체결상태 확인',
        '넘버링 확인',
      ],
      '-5F7~9 Circuit Protect': ['링 터미널 압착상태 확인', '링 터미널 체결상태 확인', '넘버링 확인'],
      '-1Z2,4 Noise Filter': [
        '링 터미널 압착상태 확인',
        '링 터미널 체결상태 확인',
        '넘버링 확인',
        '접지 확인',
      ],
      '-1G3 DC Power Supply': ['링 터미널 압착상태 확인', '링 터미널 체결상태 확인', '넘버링 확인'],
      '-4XT1~4 3N Terminal': ['핀 터미널 압착상태 확인', '핀 터미널 체결상태 확인', '넘버링 확인'],
      '-5XC1~8 Connector Box': ['D-SUB 체결상태 확인', '넘버링 확인'],
      '-1K1~2 M.C Relay': ['핀 터미널 압착상태 확인', '핀 터미널 체결상태 확인', '넘버링 확인'],
      '-2K1~2 M.C Relay': ['핀 터미널 압착상태 확인', '핀 터미널 체결상태 확인', '넘버링 확인'],
      '-3XT5 3N Terminal': ['핀 터미널 압착상태 확인', '핀 터미널 체결상태 확인', '넘버링 확인'],
      'MPD FAN': ['커넥터 핀 압착상태 확인', '커넥터 체결상태 확인', '넘버링 확인'],
      '-1S3 MPD EMO RESET': ['클립 터미널 압착상태 확인', '클립 터미널 체결상태 확인', '넘버링 확인'],
      '-2KA1~2 EMO Relay': ['핀 터미널 압착상태 확인', '핀 터미널 체결상태 확인', '넘버링 확인'],
      '-2S1~2 Push Button': ['링 터미널 압착상태 확인', '링 터미널 체결상태 확인', '넘버링 확인'],
      '-1H1~2 Push Button Lamp': [
        'LAMP 점등 확인(start = heater power on 시 점등)',
        'LAMP 점등 확인(stop = stop botten 누르면 점등, PC 시스템 종료 후 확인 할 것)',
      ],
      '-1F1~5 ELCB SD Trip': ['커넥터 핀 압착상태 확인', '커넥터 체결상태 확인', '넘버링 확인'],
      // ---- MPD Panel Rear ----
      '-3S1 MPD Door Service Mode': [
        '클립 터미널 압착상태 확인',
        '클립 터미널 체결상태 확인',
        '넘버링 확인',
      ],
      '-1Q1 MCCB Trip': ['핀 터미널 압착상태 확인', '핀 터미널 체결상태 확인', '넘버링 확인'],
      '-3S2 MPD DOOR S/W': [
        '핀 터미널 압착상태 확인',
        '핀 터미널 체결상태 확인',
        '넘버링 확인',
        '커넥터 핀 압착상태 확인',
        '커넥터 체결상태 확인',
      ],
      '-3F1 ELCB': ['링 터미널 압착상태 확인', '링 터미널 체결상태 확인', '넘버링 확인'],
      '-6F1~4 Circuit Protect': ['링 터미널 압착상태 확인', '링 터미널 체결상태 확인', '넘버링 확인'],
      '-2W1~5 Busbar': ['링 터미널 압착상태 확인', '링 터미널 체결상태 확인', '넘버링 확인'],
      '-1G6 DC Power Supply': [
        '링 터미널 압착상태 확인',
        '링 터미널 체결상태 확인',
        '넘버링 확인',
        '접지 확인',
      ],
      '-4XT5 3N Terminal': ['핀 터미널 압착상태 확인', '핀 터미널 체결상태 확인', '넘버링 확인'],
      '-1A6 I/O Interface Board': ['핀 터미널 압착상태 확인', '핀 터미널 체결상태 확인', '넘버링 확인'],
      '-1XP1 Contact': ['핀 터미널 압착상태 확인', '핀 터미널 체결상태 확인', '넘버링 확인'],
      '-3S3~4 MPD DOOR S/W': [
        '핀 터미널 압착상태 확인',
        '핀 터미널 체결상태 확인',
        '넘버링 확인',
        '커넥터 핀 압착상태 확인',
        '커넥터 체결상태 확인',
      ],
      // ---- PM Panel Front ----
      '-1G4~5 DC Power Supply': [
        '링 터미널 압착상태 확인',
        '링 터미널 체결상태 확인',
        '넘버링 확인',
        '접지 확인',
      ],
      '-5XC1~10 Connector Box': ['D-SUB 체결상태 확인', '넘버링 확인'],
      '-2F1 Fuse Terminal': [
        '핀 터미널 압착상태 확인',
        '핀 터미널 체결상태 확인',
        '퓨즈 용량 확인(3A)',
        '퓨즈 수량 확인(2개)',
        '넘버링 확인',
      ],
      '-2F2 Fuse Terminal': [
        '핀 터미널 압착상태 확인',
        '핀 터미널 체결상태 확인',
        '퓨즈 용량 확인(4A)',
        '퓨즈 수량 확인(2개)',
        '넘버링 확인',
      ],
      '-2F3 Fuse Terminal': [
        '핀 터미널 압착상태 확인',
        '핀 터미널 체결상태 확인',
        '퓨즈 용량 확인(3A)',
        '퓨즈 수량 확인(2개)',
        '넘버링 확인',
      ],
      '-2F4 Fuse Terminal': [
        '핀 터미널 압착상태 확인',
        '핀 터미널 체결상태 확인',
        '퓨즈 용량 확인(4A)',
        '퓨즈 수량 확인(2개)',
        '넘버링 확인',
      ],
      '-2F5~7 Fuse Terminal': [
        '핀 터미널 압착상태 확인',
        '핀 터미널 체결상태 확인',
        '퓨즈 용량 확인(2A)',
        '퓨즈 수량 확인(2개)',
        '넘버링 확인',
      ],
      '-2XT1~2 Led Terminal': ['핀 터미널 압착상태 확인', '핀 터미널 체결상태 확인', '넘버링 확인'],
      '-2Z1~2 Noise Filter': ['링 터미널 압착상태 확인', '링 터미널 체결상태 확인', '넘버링 확인'],
      '-1A3 Device net Interface Board': [
        '핀 터미널 압착상태 확인',
        '핀 터미널 체결상태 확인',
        '넘버링 확인',
        'PTR 커넥터 체결상태 확인',
      ],
      '-3A1~14 Crevis Module': [
        '핀 터미널 압착상태 확인(12mm 사용)',
        '핀 터미널 체결상태 확인',
        '넘버링 확인',
        'PTR 커넥터 체결상태 확인',
        'ADDRESS 설정 확인(01)',
      ],
      '-1K1~4 Safety Plc Module': [
        '커넥터 체결상태 확인',
        '핀 터미널 압착상태 확인',
        '핀 터미널 체결상태 확인',
        '넘버링 확인',
      ],
      '-1K5~7 Relay': ['핀 터미널 압착상태 확인', '핀 터미널 체결상태 확인', '넘버링 확인'],
      '-4A9 Leak Amp': [
        '핀 터미널 압착상태 확인',
        '핀 터미널 체결상태 확인',
        '넘버링 확인',
        'DIP S/W 설정 확인',
      ],
      '-8A1~8 EUROTHERM': ['핀 터미널 압착상태 확인', '핀 터미널 체결상태 확인', '넘버링 확인'],
      '-1A2 DSP Board': [
        '핀 터미널 압착상태 확인',
        '핀 터미널 체결상태 확인',
        '넘버링 확인',
        '랜 케이블 체결상태 확인',
        '3M커넥터 체결상태 확인',
        'D-SUB 체결상태 확인',
        'PTR 커넥터 체결상태 확인',
        '커버 조립상태 확인',
      ],
      '-2XT3 DSP Fan': ['핀 터미널 압착상태 확인', '핀 터미널 체결상태 확인', '넘버링 확인'],
      '-1A1 PC': [
        'KVM 커넥터 체결상태 확인',
        '전원코드 체결상태 확인',
        'DEVICENET 커넥터 체결상태 확인',
        'DEVICENET 커넥터 저항 체결상태 확인',
        '랜케이블 체결상태 확인(보는방향 왼쪽부터 DPS1/DSP2,3/HUB/EFEM 순서)',
        '멀티포트 케이블 체결상태 확인',
      ],
      // ---- PM Panel Rear ----
      '-5A1 I/O Interface Board': ['핀 터미널 압착상태 확인', '핀 터미널 체결상태 확인', '넘버링 확인'],
      '-6A1 I/O Interface Board': ['핀 터미널 압착상태 확인', '핀 터미널 체결상태 확인', '넘버링 확인'],
      '-5A3~4 GN2 Regulator': ['커넥터 핀 압착상태 확인', '커넥터 체결상태 확인', '넘버링 확인'],
      '-6A5 NH3 Leak Detector': ['링 터미널 사용 확인', '커넥터 핀 압착상태 확인', '커넥터 체결상태 확인'],
      '-6A6 N2 Flow S/W': [
        '커넥터 핀 압착상태 확인',
        '커넥터 체결상태 확인',
        '넘버링 확인',
        '압력 설정 확인(SPEC:150)',
      ],
      // ---- PM Panel Side ----
      '-1A4~5 Device Net Interface Board': [
        '핀 터미널 압착상태 확인',
        '핀 터미널 체결상태 확인',
        '넘버링 확인',
        'PTR 커넥터 체결상태 확인',
      ],
      '-4A1 PT Signal Interface Board': [
        '핀 터미널 압착상태 확인',
        '핀 터미널 체결상태 확인',
        '넘버링 확인',
        'D-SUB 체결상태 확인',
      ],
      '-4A2~8 PT Converter': [
        '핀 터미널 압착상태 확인',
        '핀 터미널 체결상태 확인',
        '넘버링 확인',
        'PT SETTING LABEL 부착 확인',
        'PT NAME LABEL 부착 확인',
      ],
      '-6A2 DP Sensor': ['커넥터 핀 압착상태 확인', '커넥터 체결상태 확인', '넘버링 확인', '차압 설정 확인'],
      '-6A3 DP Sensor': ['커넥터 핀 압착상태 확인', '커넥터 체결상태 확인', '넘버링 확인', '차압 설정 확인'],
      '-6A4 DP Sensor': ['커넥터 핀 압착상태 확인', '커넥터 체결상태 확인', '넘버링 확인', '차압 설정 확인'],
      '-3S5~6 PM DOOR S/W': [
        '핀 터미널 압착상태 확인',
        '핀 터미널 체결상태 확인',
        '넘버링 확인',
        '커넥터 핀 압착상태 확인',
        '커넥터 체결상태 확인',
      ],
      '-1S1 Key S/W': ['핀 터미널 압착상태 확인', '핀 터미널 체결상태 확인', '넘버링 확인'],
      '-2S1 PM EMO S/W': ['링 터미널 압착상태 확인', '링 터미널 체결상태 확인', '넘버링 확인'],
      // ---- PM Gas box ----
      '-2A2~7 MFC': ['커넥터 체결상태 확인'],
      '-4A2.1~8.1 PT Sensor': [
        '커넥터 체결상태 확인',
        '핀 터미널 압착상태 확인',
        '핀 터미널 체결상태 확인',
        '넘버링 확인',
      ],
      '-5A5 GASBOX Door S/W': [
        '핀 터미널 압착상태 확인',
        '핀 터미널 체결상태 확인',
        '넘버링 확인',
        '커넥터 핀 압착상태 확인',
        '커넥터 체결상태 확인',
      ],
      '-10A3 K-MAGLEV Controller': [
        '전원 커넥터 체결상태 확인',
        'D-SUB 커넥터 체결상태 확인',
        '원형 커넥터 체결상태 확인',
      ],
      // ---- PM Upper Panel ----
      '-1T1~3 Transformer': [
        '핀 터미널 압착상태 확인',
        '핀 터미널 체결상태 확인',
        '콘덴서 수축상태 확인',
        '넘버링 확인',
        '접지 확인',
      ],
      '-4F1~3 Fuse Terminal': [
        '핀 터미널 압착상태 확인',
        '핀 터미널 체결상태 확인',
        '퓨즈 용량 확인(3A)',
        '퓨즈 수량 확인(2개)',
        '넘버링 확인',
      ],
      '-2XT1~3 Dual Terminal': [
        '핀 터미널 압착상태 확인',
        '핀 터미널 체결상태 확인',
        '쇼트바 체결상태 확인',
        '넘버링 확인',
      ],
      '-1Z3 Noise Filter': [
        '링 터미널 압착상태 확인',
        '링 터미널 체결상태 확인',
        '넘버링 확인',
        '접지 확인',
      ],
      '-1G2 DC Power Supply': [
        '링 터미널 압착상태 확인',
        '링 터미널 체결상태 확인',
        '넘버링 확인',
        '접지 확인',
      ],
      '-3XT3 OTTA 2.5': ['링 터미널 압착상태 확인', '링 터미널 체결상태 확인', '넘버링 확인'],
      '-3XT4 3N Terminal': ['핀 터미널 압착상태 확인', '핀 터미널 체결상태 확인', '넘버링 확인'],
      '-2G1 DC Power Supply': [
        '링 터미널 압착상태 확인',
        '링 터미널 체결상태 확인',
        '넘버링 확인',
        '접지 확인',
      ],
      '-7F1~9 Circuit Protect': ['링 터미널 압착상태 확인', '링 터미널 체결상태 확인', '넘버링 확인'],
      '-4XT6 Dual Terminal': ['핀 터미널 압착상태 확인', '핀 터미널 체결상태 확인', '넘버링 확인'],
      '-1A1 MUX Board': [
        'D-SUB 체결상태 확인',
        '넘버링 확인',
        '납땜상태 확인',
        '핀 터미널 압착상태 확인',
        '핀 터미널 체결상태 확인',
        'PTR 커넥터 체결상태 확인',
      ],
      '-1A2.1 DC Power Distribution Board': [
        '핀 터미널 압착상태 확인',
        '핀 터미널 체결상태 확인',
        '넘버링 확인',
        '퓨즈 장착 확인(2A)',
        'PTR 커넥터 체결상태 확인',
      ],
      '-1A3 CAN Board': [
        '핀 터미널 압착상태 확인',
        '핀 터미널 체결상태 확인',
        '넘버링 확인',
        '랜 케이블 체결상태 확인',
        'RJ12 케이블 체결상태 확인',
      ],
      '-7A9 HUB': ['전원 커넥터 체결상태 확인', 'LAN 케이블 체결상태 확인'],
      '-9A6 RS232 Panel': ['D-SUB 커넥터 체결상태 확인', 'D-SUB 커넥터 체결순서 확인'],
      'FRONT FAN': ['커넥터 핀 압착상태 확인', '커넥터 체결상태 확인', '넘버링 확인'],
      'CENTER FAN': ['커넥터 핀 압착상태 확인', '커넥터 체결상태 확인', '넘버링 확인'],
      'REAR FAN': ['커넥터 핀 압착상태 확인', '커넥터 체결상태 확인', '넘버링 확인'],
      '-1A4 LED BAR': ['커넥터 핀 압착상태 확인', '커넥터 체결상태 확인', '넘버링 확인'],
      '-2A1~5 SUB RACK': [
        '핀 터미널 압착상태 확인',
        '핀 터미널 체결상태 확인',
        '넘버링 확인',
        'RJ12 케이블 체결상태 확인',
        'D-SUB 체결상태 확인',
        '커버 조립상태 확인',
      ],
      '-5A2 APC Controller': ['D-SUB 체결상태 확인', '전원코드 체결상태 확인'],
      '-5A10 Smoke Sensor': [
        '핀 터미널 압착상태 확인',
        '핀 터미널 체결상태 확인',
        '넘버링 확인',
        '커넥터 핀 압착상태 확인',
        '커넥터 체결상태 확인',
      ],
      '-6A6.1 RS232-485 Converter': [
        'D-SUB 체결상태 확인',
        '핀 터미널 압착상태 확인',
        '핀 터미널 체결상태 확인',
        '넘버링 확인',
        '커넥터 체결상태 확인',
      ],
      '-4A2.1 EURO Converter': [
        'D-SUB 커넥터 체결상태 확인',
        '커넥터 체결상태 확인',
        '핀 터미널 압착상태 확인',
        '핀 터미널 체결상태 확인',
        '넘버링 확인',
      ],
      '-9A2 O2 Indicator': ['D-SUB 커넥터 체결상태 확인', '전원코드 체결상태 확인'],
      'SIGNAL TOWER': [
        '커넥터 핀 압착상태 확인',
        '커넥터 체결상태 확인',
        '커넥터 메인트성 확인',
        'EFEM D-SUB 체결상태 확인',
      ],
      // ---- SCR Panel ----
      '-V1~60 SCR': [
        '링 터미널 압착상태 확인',
        'VARISTOR 링 터미널 압착상태 확인',
        '클립 터미널 압착상태 확인',
        '클립 터미널 체결상태 확인',
        '넘버링 확인',
      ],
      '-3A1~5 CT Board': [
        'D-SUB 체결상태 확인',
        'CT 케이블 FLOW 방향 확인',
        'CT 납땜상태 확인',
        '핀 터미널 압착상태 확인',
        '핀 터미널 체결상태 확인',
        '넘버링 확인',
      ],
      '-2XC1~5 Harting Connector': [
        '하팅 터미널 압착상태 확인',
        '하팅 터미널 넘버링 확인',
        '하팅 커넥터 조립상태 확인',
      ],
      // ---- Chamber ----
      '-3XC1~5 Harting Connector': [
        '하팅 터미널 압착상태 확인',
        '하팅 터미널 넘버링 확인',
        '하팅 커넥터 조립상태 확인',
      ],
      'HEATER BLOCK': [
        '하팅 터미널 압착상태 확인',
        '하팅 터미널 넘버링 확인',
        '하팅 커넥터 조립상태 확인',
        '연장커넥터 체결상태 확인(2 IN 1)',
      ],
      '-1A5 HEATING JACKET': ['커넥터 핀 압착상태 확인', '커넥터 체결상태 확인', '넘버링 확인'],
      '-5A2.1 1000torr BARATRON': [
        '커넥터 체결상태 확인',
        '핀 터미널 압착상태 확인',
        '핀 터미널 체결상태 확인',
        '넘버링 확인',
      ],
      '-5A2.2 APC VALVE': ['D-SUB 체결상태 확인'],
      '-5A6 HTR OPEN S/W': ['커넥터 핀 압착상태 확인', '커넥터 체결상태 확인', '넘버링 확인'],
      '-7A14 Cooler PCW Flow Meter': [
        '커넥터 핀 압착상태 확인',
        '커넥터 체결상태 확인',
        '넘버링 확인',
        '유량 설정 확인(SPEC 2L미만 알람)',
      ],
      'LEAK Sensor CABLE1~2': ['커넥터 체결상태 확인', '커넥터 핀 압착상태 확인', '넘버링 확인'],
      '-6A5 GATE VALVE': ['D-SUB 체결상태 확인'],
      '-6A7 PIN MOTOR DRIVER': [
        '커넥터 핀 압착상태 확인',
        '커넥터 체결상태 확인',
        '넘버링 확인',
        'DRIVER DIP S/W 설정상태 확인',
      ],
      '-6A8 UP LIMIT Sensor': [
        '커넥터 핀 압착상태 확인',
        '커넥터 체결상태 확인',
        '넘버링 확인',
        '케이블 색상확인(RED,BLK)',
      ],
      '-6A9 DOWN LIMIT Sensor': [
        '커넥터 핀 압착상태 확인',
        '커넥터 체결상태 확인',
        '넘버링 확인',
        '케이블 색상확인(BLU,BLK)',
      ],
      '-6A10 HOME SENSOR': ['커넥터 핀 압착상태 확인', '커넥터 체결상태 확인', '넘버링 확인'],
      '-6A11 UP SENSOR': ['커넥터 핀 압착상태 확인', '커넥터 체결상태 확인', '넘버링 확인'],
      '-1M1 PIN MOTOR': ['커넥터 핀 압착상태 확인', '커넥터 체결상태 확인', '넘버링 확인'],
      '-6A12 PCW FLOW Meter': ['커넥터 핀 압착상태 확인', '커넥터 체결상태 확인', '넘버링 확인'],
      '-6A13 PCW FLOW Meter': ['커넥터 핀 압착상태 확인', '커넥터 체결상태 확인', '넘버링 확인'],
      '-6A14 PCW FLOW Meter': ['커넥터 핀 압착상태 확인', '커넥터 체결상태 확인', '넘버링 확인'],
      '-6A16 PCW FLOW Meter': ['커넥터 핀 압착상태 확인', '커넥터 체결상태 확인', '넘버링 확인'],
      '-7A1 PYRO Signal Interface Board': [
        '핀 터미널 압착상태 확인',
        '핀 터미널 체결상태 확인',
        '넘버링 확인',
        '3M 커넥터 체결상태 확인',
      ],
      '-7A2 SINGLE PYRO': [
        'D-SUB 커넥터 체결상태 확인',
        'PYRO CAL 케이블 포설상태 확인',
        'PYRO CAL 케이블 통신상태 확인',
        'LAN 케이블 체결상태 확인',
        '원형 커넥터 체결상태 확인',
        'PYRO MODULE 조립 위치 확인',
      ],
      '-7A3 DUAL PYRO': [
        'D-SUB 커넥터 체결상태 확인',
        'PYRO CAL 케이블 포설상태 확인',
        'PYRO CAL 케이블 통신상태 확인',
        'LAN 케이블 체결상태 확인',
        '원형 커넥터 체결상태 확인',
        'PYRO MODULE 조립 위치 확인',
      ],
      '-7A4 DUAL PYRO': [
        'D-SUB 커넥터 체결상태 확인',
        'PYRO CAL 케이블 포설상태 확인',
        'PYRO CAL 케이블 통신상태 확인',
        'LAN 케이블 체결상태 확인',
        '원형 커넥터 체결상태 확인',
        'PYRO MODULE 조립 위치 확인',
      ],
      '-TC1': ['커넥터 체결상태 확인', 'R 타입 커넥터사용 확인', 'R 타입 케이블사용 확인'],
      '-TC2~4': ['커넥터 체결상태 확인', 'K 타입 커넥터사용 확인', 'K 타입 케이블사용 확인'],
      '-9A1 MINI BARATRON 1000 torr': ['D-SUB 커넥터 체결상태 확인'],
      '-9A3 O2 SENSOR': ['D-SUB 커넥터 체결상태 확인', '전원코드 체결상태 확인'],
      '-9A4 CP VALVE': [
        'DEVICE NET 커넥터 체결상태 확인',
        '전원 커넥터 체결상태 확인',
        'DIP S/W 설정상태 확인(02)',
      ],
      '-9A5 CP VALVE': [
        'DEVICE NET 커넥터 체결상태 확인',
        '전원 커넥터 체결상태 확인',
        'DIP S/W 설정상태 확인(03)',
      ],
      '-10A4 STATOR': ['원형 커넥터 체결상태 확인', 'D-SUB 커넥터 체결상태 확인'],
      '-10A5 SCB': ['D-SUB 커넥터 체결상태 확인'],
      '-11A1 EFEM COOLER INTERFACE BOARD': [
        '핀 터미널 압착상태 확인',
        '핀 터미널 체결상태 확인',
        '넘버링 확인',
      ],
      '-5A7~-5A8 PCW PLATE SOL Valve': [
        'PCW단 커넥터 Y형 터미널 사용 확인',
        '커넥터 체결상태 확인',
        '커넥터 핀 압착상태 확인',
        '커넥터 체결상태 확인',
      ],
    };
    final rows = <TableRowTemplate>[];
    for (final entry in groups.entries) {
      for (var i = 0; i < entry.value.length; i++) {
        rows.add(_okRow('${entry.key}: ${i + 1}.${entry.value[i]}', 'OK'));
      }
    }
    return rows;
  }

  static List<InspectionItemTemplate> allCommonItems() => commonItems();

  // ---------------- dataTable 생성 헬퍼 ----------------
  static TableRowTemplate _okRow(
    String label, [
    String spec = '',
    bool merged = false,
  ]) => TableRowTemplate(label: label, specText: spec, merged: merged);

  static TableRowTemplate _numRow(
    String label, {
    String spec = '',
    double? min,
    double? max,
    String unit = '',
    List<double?>? cellMin,
    List<double?>? cellMax,
    String extraSpec = '',
    bool noColor = false,
    int? pmIndex,
    List<int>? fixedOkCellIndexes,
  }) => TableRowTemplate(
    label: label,
    specText: spec,
    cellKind: CellKind.number,
    specMin: min,
    specMax: max,
    unit: unit,
    cellSpecMin: cellMin,
    cellSpecMax: cellMax,
    extraSpecText: extraSpec,
    noOutOfSpecColoring: noColor,
    pmIndex: pmIndex,
    fixedOkCellIndexes: fixedOkCellIndexes ?? const [],
  );

  static TableRowTemplate _textRow(
    String label, [
    String spec = '',
    bool bulkFill = false,
    bool inlineEdit = false,
    int? pmIndex,
  ]) => TableRowTemplate(
    label: label,
    specText: spec,
    cellKind: CellKind.text,
    bulkFillRow: bulkFill,
    inlineTextEdit: inlineEdit,
    pmIndex: pmIndex,
  );

  // 정해진 옵션 중 하나를 선택하는 행 (예: I / Fork, Original / Point
  // Contact, K / W). 자유 텍스트 입력(_textRow)과 달리 선택 버튼 UI로
  // 표시되어 오탈자 없이 빠르게 입력할 수 있다.
  static TableRowTemplate _choiceRow(
    String label,
    List<String> options, [
    String spec = '',
  ]) => TableRowTemplate(
    label: label,
    specText: spec,
    cellKind: CellKind.choice,
    choiceOptions: options,
  );

  // Pyrometer S/N Check 등: label=PM 그룹, spec=Pyro No (specColumnHeader로
  // 열 제목을 "Pyro. No"로 표시), Serial/Host&Firmware Ver 2개 텍스트 컬럼 입력.
  static TableRowTemplate _textRow2(String pm, String pyroNo, [int? pmIndex]) =>
      TableRowTemplate(
        label: pm,
        specText: pyroNo,
        cellKind: CellKind.text,
        pmIndex: pmIndex,
      );

  // Gas Flow Test 행: PM1/PM2/PM3 x 0%/50%/100% = 9개 컬럼, 컬럼별 개별 spec 적용
  // (0%는 0±0.5slm 허용, 50%/100%는 Set값 대비 ±1%)
  static TableRowTemplate _gasFlowRow(String label, double setValue) {
    final zeroMin = -0.5, zeroMax = 0.5;
    final halfMin = setValue * 0.5 * 0.99, halfMax = setValue * 0.5 * 1.01;
    final fullMin = setValue * 0.99, fullMax = setValue * 1.01;
    return TableRowTemplate(
      label: label,
      specText: '<Set±1%',
      cellKind: CellKind.number,
      unit: 'slm',
      cellSpecMin: [
        zeroMin, halfMin, fullMin, // PM1
        zeroMin, halfMin, fullMin, // PM2
        zeroMin, halfMin, fullMin, // PM3
      ],
      cellSpecMax: [
        zeroMax,
        halfMax,
        fullMax,
        zeroMax,
        halfMax,
        fullMax,
        zeroMax,
        halfMax,
        fullMax,
      ],
    );
  }

  // MFC S/N Check용 Maker/P·N/S·N 3필드 입력 행 (CH#A=PM1, CH#B=PM2, CH#C=PM3)
  static TableRowTemplate _mfcSnRow(
    String label, {
    String? groupKey,
    int? pmIndex,
  }) => TableRowTemplate(
    label: label,
    cellKind: CellKind.text,
    makerPnSn: true,
    merged: true,
    groupKey: groupKey,
    pmIndex: pmIndex,
  );

  // CH#A/B/C(=PM1/2/3)를 채널 단위로 묶어, 각 채널 안에서 원본 문서 순서
  // (N2 50SLM N/O → N2 50SLM → N2 30SLM → O2 50SLM → O2 3SLM → N2 30SLM →
  // H2 30SLM → H2 1SLM → N2 50SLM) 그대로 9개 가스 행을 생성한다.
  // groupKey는 채널과 무관하게 "동일 가스 종류"를 기준으로 매칭되어야
  // Maker/P·N 일괄적용 기능이 그대로 동작한다.
  static List<TableRowTemplate> _mfcSnChannelRows(
    String channelLabel,
    int pmIndex,
  ) {
    const gases = <List<String>>[
      ['N2 (50SLM) N/O', 'grp_n2_50_no'],
      ['N2 (50SLM)', 'grp_n2_50a'],
      ['N2 (30SLM)', 'grp_n2_30a'],
      ['O2 (50SLM)', 'grp_o2_50'],
      ['O2 (3SLM)', 'grp_o2_3'],
      ['N2 (30SLM)', 'grp_n2_30b'],
      ['H2 (30SLM)', 'grp_h2_30'],
      ['H2 (1SLM)', 'grp_h2_1'],
      ['N2 (50SLM)', 'grp_n2_50b'],
    ];
    return [
      for (final g in gases)
        _mfcSnRow('$channelLabel ${g[0]}', groupKey: g[1], pmIndex: pmIndex),
    ];
  }

  // LR(KORONA RTP-12LR) 전용 MFC S/N Check 채널 행 생성기. LPRR과 달리
  // LR은 채널당 9종이 아닌 6종 가스(N2 50SLM N/O → N2 50SLM → N2 31SLM →
  // O2 50SLM → N2 30SLM → N2 50SLM, 원본 2.7 MFC Serial Number Check
  // p.24 순서 그대로)만 존재한다.
  static List<TableRowTemplate> _lrMfcSnChannelRows(
    String channelLabel,
    int pmIndex,
  ) {
    const gases = <List<String>>[
      ['N2 (50SLM) N/O', 'lr_grp_n2_50_no'],
      ['N2 (50SLM)', 'lr_grp_n2_50a'],
      ['N2 (31SLM)', 'lr_grp_n2_31'],
      ['O2 (50SLM)', 'lr_grp_o2_50'],
      ['N2 (30SLM)', 'lr_grp_n2_30'],
      ['N2 (50SLM)', 'lr_grp_n2_50b'],
    ];
    return [
      for (final g in gases)
        _mfcSnRow('$channelLabel ${g[0]}', groupKey: g[1], pmIndex: pmIndex),
    ];
  }

  static InspectionItemTemplate _tableItem({
    required String id,
    required int order,
    required String title,
    required String shortTitle,
    String description = '',
    List<String> columns = const ['PM1', 'PM2', 'PM3'],
    required List<TableRowTemplate> rows,
    List<String> photos = const [],
    String specColumnHeader = 'Spec',
    bool hideSpecColumn = false,
    String checkPointColumnHeader = 'Check Point',
    String footnote = '',
    double labelColumnScale = 1.0,
    double specColumnScale = 1.0,
    double dataColumnScale = 1.0,
    double referenceImageScale = 1.0,
    // 항목(섹션) 전체 하단에 표시되는 고정 참고 사진. 원본 문서에서 표
    // (Check Point) 아래에 "사진 참조)" 텍스트 헤딩과 함께 배치된, 특정
    // 행에 속하지 않는 사진들(예: 1.1 Sticker 부착 확인 하단 7장)을
    // 표현한다. 표의 행(TableRowTemplate)과는 무관하므로 OK/NG 버튼이나
    // displayOnly 처리 없이 테이블 아래에 사진 그리드로만 표시된다.
    List<String> referenceImageUrls = const [],
    List<String> referenceImageLabels = const [],
    // 요청(가스 종류는 설비군/고객사 사양서에 따라 달라질 수 있음): true면
    // 검수 실행 화면에서 현장 검수자가 가스 행을 추가/삭제하고 가스명·Spec을
    // 직접 수정할 수 있다(Gas Flow Test, Regulator Leak Check 등 전용).
    bool gasRowEditable = false,
  }) => InspectionItemTemplate(
    id: id,
    order: order,
    title: title,
    shortTitle: shortTitle,
    type: InspectionItemType.dataTable,
    description: description,
    specColumnHeader: specColumnHeader,
    hideSpecColumn: hideSpecColumn,
    checkPointColumnHeader: checkPointColumnHeader,
    tableColumns: columns,
    tableRows: rows,
    photoSlotLabels: photos,
    referenceImageUrls: referenceImageUrls,
    itemReferenceImageLabels: referenceImageLabels,
    ngReasons: const ['이상 있음', '기타'],
    footnote: footnote,
    labelColumnScale: labelColumnScale,
    specColumnScale: specColumnScale,
    dataColumnScale: dataColumnScale,
    referenceImageScale: referenceImageScale,
    gasRowEditable: gasRowEditable,
  );

  // ---------------- PART IIIII WIRE CONNECTION CHECK (압축 재현) ----------------
  // 원본 문서 p.44~57. 구분(위치) 그룹별로 Check Point가 여러 개 존재하며,
  // 전 항목 결과는 OK/OK/OK, Inspector는 전부 배민영. 화면에서는 1개
  // InspectionItemTemplate으로 압축 표시하되, tableRows에는 원본의 모든
  // 개별 Check Point를 "구분: N.체크포인트" 형태의 label로 인코딩하여
  // PDF/Word 출력 시 100% 전체 노출을 보장한다.
  // 요청(스크롤 제거): WIRE CONNECTION CHECK는 원본 구분 그룹이 121개,
  // 개별 Check Point가 427개에 달해 2~3열 가로 배치를 적용해도 한 화면
  // 안에 다 담기지 않고 세로 스크롤이 발생했다. 그룹을 쪼개지 않는 선에서
  // 전체 그룹을 절반(part=1: 그룹 1~63, part=2: 그룹 64~121)으로 나눠
  // "WIRE CONNECTION CHECK(1)", "WIRE CONNECTION CHECK(2)" 두 개의 검사
  // 항목으로 분리, 각 항목이 스크롤 없이 한 화면에 들어오도록 한다.
  static List<TableRowTemplate> _wireConnectionCheckRows({int part = 0}) {
    final rows = _wireConnectionCheckRowsAll();
    if (part == 0) return rows;
    const splitAt = 218; // part 1: 그룹 누적 행 수 218개(그룹 1~63)
    return part == 1 ? rows.sublist(0, splitAt) : rows.sublist(splitAt);
  }

  static List<TableRowTemplate> _wireConnectionCheckRowsAll() {
    // 구분 그룹명과 그 안의 Check Point 목록을 정의.
    final groups = <String, List<String>>{
      '-1Q1': ['부스바 체결상태 확인', '부스바 색상 확인'],
      '-1Z1': ['부스바 체결상태 확인', '부스바 색상 확인'],
      '-1K1~2': ['부스바 체결상태 확인', '부스바 색상 확인', 'varistor 장착유무 확인'],
      '-1F1~5': ['부스바 체결상태 확인', '부스바 색상 확인'],
      '-2F1~60': [
        '링 터미널 압착상태 확인',
        '발코튜브 색상 및 위치 확인',
        '링 터미널 체결상태 확인',
        '넘버링 확인',
      ],
      '-V1~60': [
        '링 터미널 압착 및 체결상태 확인',
        'VARISTOR 링 터미널 압착상태 확인',
        '클립 터미널 압착 및 체결상태 확인',
        '넘버링 확인',
      ],
      '-4A1~5': [
        'D-SUB 체결상태 확인',
        'CT 케이블 FLOW 방향 확인',
        'CT 납땜상태 확인',
        '핀 터미널 압착상태 확인',
        '핀 터미널 체결상태 확인',
        '넘버링 확인',
      ],
      '-2XC1~5': ['하팅 터미널 압착상태 확인', '하팅 터미널 넘버링 확인', '하팅 커넥터 조립상태 확인'],
      '-3XC1~5': [
        '하팅 터미널 압착상태 확인',
        '하팅 터미널 넘버링 확인',
        '하팅 커넥터 조립상태 확인',
        '케이블 고정상태 확인',
      ],
      'HEATER BLOCK': [
        '하팅 터미널 압착상태 확인',
        '하팅 터미널 넘버링 확인',
        '하팅 커넥터 조립상태 확인',
        '연장커넥터 체결상태 확인(2 IN 1)',
      ],
      '-3F1~4': ['링 터미널 압착상태 확인', '링 터미널 체결상태 확인', '넘버링 확인'],
      '-1XP1(MPD,PM)': [
        '핀 터미널 압착상태 확인',
        '핀 터미널 체결상태 확인',
        '넘버링 확인',
        '접지 확인',
        'FUSE 용량 확인',
      ],
      '-1T1~3': [
        '핀 터미널 압착상태 확인',
        '핀 터미널 체결상태 확인',
        '콘덴서 수축상태 확인',
        '넘버링 확인',
        '접지 확인',
      ],
      '-4F1~3': [
        '핀 터미널 압착상태 확인',
        '핀 터미널 체결상태 확인',
        '퓨즈 용량 확인(2A)',
        '퓨즈 수량 확인(2개)',
        '넘버링 확인',
      ],
      '-1XT1~3': ['핀 터미널 압착상태 확인', '핀 터미널 체결상태 확인', '쇼트바 체결상태 확인', '넘버링 확인'],
      '-3F5': [
        '핀 터미널 압착상태 확인',
        '핀 터미널 체결상태 확인',
        '퓨즈 용량 확인(1A)',
        '퓨즈 수량 확인(2개)',
        '넘버링 확인',
      ],
      '-1KA1': [
        '핀 터미널 압착상태 확인',
        '핀 터미널 체결상태 확인',
        '설정값 확인(도면참조)',
        '넘버링 확인',
        '점퍼 확인',
      ],
      '-1G3': ['링 터미널 압착상태 확인', '링 터미널 체결상태 확인', '넘버링 확인', '접지 확인'],
      '-2XT1~2': ['핀 터미널 압착상태 확인', '핀 터미널 체결상태 확인', '넘버링 확인'],
      '-4K1~4': ['링 터미널 압착상태 확인', '링 터미널 체결상태 확인', '넘버링 확인'],
      '-2Q1': [
        '링 터미널 압착상태 확인',
        '링 터미널 체결상태 확인',
        '넘버링 확인',
        '상부 back cover 장착 확인',
      ],
      '-5F1~9': ['링 터미널 압착상태 확인', '링 터미널 체결상태 확인', '넘버링 확인'],
      '-1G1': ['링 터미널 압착상태 확인', '링 터미널 체결상태 확인', '넘버링 확인', '접지 확인'],
      '-5F7.1': ['핀 터미널 압착 및 체결상태 확인', '넘버링 확인'],
      '-3XT1': ['핀 터미널 압착상태 확인', '핀 터미널 체결상태 확인', '쇼트바 체결상태 확인', '넘버링 확인'],
      '-1Z2~3': ['링 터미널 압착상태 확인', '링 터미널 체결상태 확인', '넘버링 확인', '접지 확인'],
      '-6F1~2': ['링 터미널 압착상태 확인', '링 터미널 체결상태 확인', '넘버링 확인'],
      '-1G2': ['링 터미널 압착상태 확인', '링 터미널 체결상태 확인', '넘버링 확인', '접지 확인'],
      '-7F1~4': ['링 터미널 압착상태 확인', '링 터미널 체결상태 확인', '넘버링 확인'],
      '-5XC17': ['하팅 터미널 압착상태 확인', '하팅 터미널 넘버링 확인', '하팅 커넥터 조립상태 확인', '접지 확인'],
      '-EFEM PC': ['커넥터 체결상태 확인'],
      'POWER(NET-24-3P)': ['체결상태 확인', '포설 확인', '넘버링 확인'],
      '-7F5~9': ['링 터미널 압착상태 확인', '링 터미널 체결상태 확인', '넘버링 확인'],
      '-2XP1~4': ['핀 터미널 압착상태 확인', '핀 터미널 체결상태 확인', '넘버링 확인', '접지 확인'],
      '-EFEM상부': ['포설상태 확인', '체결상태 확인', '넘버링 확인'],
      '-1G4~5': ['링 터미널 압착상태 확인', '링 터미널 체결상태 확인', '넘버링 확인', '접지 확인'],
      '-3XT2': ['핀 터미널 압착상태 확인', '핀 터미널 체결상태 확인', '넘버링 확인'],
      '-1S3/EMO RESET': ['클립 터미널 압착상태 확인', '클립 터미널 체결상태 확인', '넘버링 확인'],
      '-2KA1~3': ['핀 터미널 압착상태 확인', '핀 터미널 체결상태 확인', '넘버링 확인'],
      '-4XT1~2': ['핀 터미널 압착상태 확인', '핀 터미널 체결상태 확인', '넘버링 확인'],
      '-4XC1~5': ['D-SUB 체결상태 확인', '넘버링 확인'],
      '-1S1(MPD EMO)': ['터미널 압착상태 확인', '터미널 체결상태 확인', '넘버링 확인'],
      '-1H1~2': ['LAMP 점등 확인(Start/Stop 조건 확인)'],
      '-2S1~2': ['핀 터미널 압착상태 확인', '핀 터미널 체결상태 확인', '넘버링 확인'],
      '-2K1~2': ['핀 터미널 압착상태 확인', '핀 터미널 체결상태 확인', '넘버링 확인'],
      '-3K1~2': ['핀 터미널 압착상태 확인', '핀 터미널 체결상태 확인', '넘버링 확인'],
      '-1F1~5 SD TRIP': ['커넥터 핀 압착상태 확인', '커넥터 체결상태 확인', '넘버링 확인'],
      '-5XT3': ['핀 터미널 압착상태 확인', '핀 터미널 체결상태 확인', '넘버링 확인'],
      '-3S2~8(Door sensor)': ['케이블 포설 루트 확인', '커넥터 체결상태 확인', '넘버링 확인'],
      '-2K3~4': ['링 터미널 압착상태 확인', '링 터미널 체결상태 확인', '넘버링 확인'],
      '-LED BAR': ['커넥터 핀 압착상태 확인', '체결상태 확인', '고정상태 확인', '케이블 포설 루트 확인'],
      '-8F1~5': ['링 터미널 압착상태 확인', '링 터미널 체결상태 확인', '넘버링 확인'],
      '-5XT1': ['핀 터미널 압착상태 확인', '핀 터미널 체결상태 확인', '넘버링 확인'],
      '-1A1 MUX BOARD': [
        'D-SUB 체결상태 확인',
        '넘버링 확인',
        '납땜상태 확인',
        '핀 터미널 압착상태 확인',
        '핀 터미널 체결상태 확인',
        'PTR 커넥터 체결상태 확인',
      ],
      '-4XT5': ['핀 터미널 압착상태 확인', '핀 터미널 체결상태 확인', '넘버링 확인'],
      '-1A2 CAN BOARD': [
        '핀 터미널 압착상태 확인',
        '핀 터미널 체결상태 확인',
        '넘버링 확인',
        '랜 케이블 체결상태 확인',
        'RJ12 케이블 체결상태 확인(순서주의)',
      ],
      '-1A3 SMOKE': [
        '핀 터미널 압착상태 확인',
        '핀 터미널 체결상태 확인',
        '넘버링 확인',
        '커넥터 체결상태 확인',
        '커넥터 핀 압착상태 확인',
      ],
      '-4XT6(MPD SERVICE MODE)': ['핀 터미널 압착상태 확인', '핀 터미널 체결상태 확인', '넘버링 확인'],
      '-5XT2': ['핀 터미널 압착상태 확인', '핀 터미널 체결상태 확인', '넘버링 확인'],
      '-1A4': ['핀 터미널 압착상태 확인', '핀 터미널 체결상태 확인', '넘버링 확인'],
      '-3S1 SERVICE MODE': ['클립 터미널 압착상태 확인', '클립 터미널 체결상태 확인', '넘버링 확인'],
      '-1Q1(TRIP)': ['핀 터미널 압착상태 확인', '핀 터미널 체결상태 확인', '넘버링 확인'],
      '-2A1~5 SUB RACK': [
        '핀 터미널 압착상태 확인',
        '핀 터미널 체결상태 확인',
        '넘버링 확인',
        'RJ12 케이블 체결상태 확인',
        'D-SUB 체결상태 확인',
        '커버 조립상태 확인',
      ],
      '-1A1 PC': [
        'KVM 커넥터 체결상태 확인',
        '전원코드 체결상태 확인',
        'DEVICENET 커넥터 체결상태 확인',
        'DEVICENET 커넥터 저항 체결상태 확인',
        '랜케이블 체결상태 확인',
        '멀티포트 케이블 체결상태 확인',
      ],
      '-1A2 DSP BOARD': [
        '핀 터미널 압착상태 확인',
        '핀 터미널 체결상태 확인',
        '넘버링 확인',
        '랜 케이블 체결상태 확인',
        '3M커넥터 체결상태 확인',
        'D-SUB 체결상태 확인',
        'PTR 커넥터 체결상태 확인',
        '커버 조립상태 확인',
      ],
      'DSP FAN': ['핀 터미널 압착상태 확인', '핀 터미널 체결상태 확인', '넘버링 확인'],
      '-5XC9,11~12': ['랜케이블 체결상태 확인', '랜 커플러 체결상태 확인', '넘버링 확인'],
      '-3G1': ['링 터미널 압착상태 확인', '링 터미널 체결상태 확인', '넘버링 확인', '접지 확인'],
      '-1F1': [
        '핀 터미널 압착상태 확인',
        '핀 터미널 체결상태 확인',
        '퓨즈 용량 확인(7A)',
        '퓨즈 수량 확인(2개)',
        '넘버링 확인',
      ],
      '-1F2': [
        '핀 터미널 압착상태 확인',
        '핀 터미널 체결상태 확인',
        '퓨즈 용량 확인(3A)',
        '퓨즈 수량 확인(2개)',
        '넘버링 확인',
      ],
      '-1F3': [
        '핀 터미널 압착상태 확인',
        '핀 터미널 체결상태 확인',
        '퓨즈 용량 확인(4A)',
        '퓨즈 수량 확인(2개)',
        '넘버링 확인',
      ],
      '-1F4': [
        '핀 터미널 압착상태 확인',
        '핀 터미널 체결상태 확인',
        '퓨즈 용량 확인(3A)',
        '퓨즈 수량 확인(2개)',
        '넘버링 확인',
      ],
      '-1F5': [
        '핀 터미널 압착상태 확인',
        '핀 터미널 체결상태 확인',
        '퓨즈 용량 확인(4A)',
        '퓨즈 수량 확인(2개)',
        '넘버링 확인',
      ],
      '-1F6~8': [
        '핀 터미널 압착상태 확인',
        '핀 터미널 체결상태 확인',
        '퓨즈 용량 확인(3A)',
        '퓨즈 수량 확인(2개)',
        '넘버링 확인',
      ],
      '-1XT1(2차)': ['핀 터미널 압착상태 확인', '핀 터미널 체결상태 확인', '넘버링 확인'],
      '-5XC1': ['D-sub 체결상태 확인', 'hood 조립상태 확인', '넘버링 확인'],
      '-1A3,4 DEVICE NET INTERFACE BOARD': [
        '핀 터미널 압착상태 확인',
        '핀 터미널 체결상태 확인',
        '넘버링 확인',
        'PTR 커넥터 체결상태 확인',
        '미사용 부분 커넥터로 마감 처리 확인',
      ],
      '-2A1~ MFC': ['커넥터 체결상태 확인', 'DIP S/W setting 확인(도면참조)'],
      '-3A1~14 CREVIS MODULE': [
        '핀 터미널 압착상태 확인(12mm 사용)',
        '핀 터미널 체결상태 확인',
        '넘버링 확인',
        'PTR 커넥터 체결상태 확인',
        'ADDRESS 설정 확인(01)',
      ],
      '-4A11(QBM81-3) 차압계': [
        '핀 터미널 압착상태 확인',
        '핀 터미널 체결상태 확인',
        '넘버링 확인',
        '차압 점퍼 원복 확인',
      ],
      '-4A13': [
        '핀 터미널 압착상태 확인',
        '핀 터미널 체결상태 확인',
        '넘버링 확인',
        'PT100 체결상태 확인',
        '접지 확인',
      ],
      '-TC1~4': ['커넥터 체결상태 확인', '케이블 포설 루트 확인', '케이블 포설 간섭 확인', '넘버링 확인'],
      '-1S1 SIS RESET': ['클립 터미널 압착상태 확인', '클립 터미널 체결상태 확인', '넘버링 확인'],
      '-1K1~3 SAFETY PLC MODULE': [
        '커넥터 체결상태 확인',
        '핀 터미널 압착상태 확인',
        '핀 터미널 체결상태 확인',
        '넘버링 확인',
      ],
      '-5XC3,5': ['D-sub 체결상태 확인', 'hood 조립상태 확인', '넘버링 확인'],
      '-1K6~13': ['핀 터미널 압착상태 확인', '핀 터미널 체결상태 확인', '넘버링 확인'],
      '-4A9 LEAK AMP': [
        '핀 터미널 압착상태 확인',
        '핀 터미널 체결상태 확인',
        '넘버링 확인',
        'DIP S/W 설정 확인',
      ],
      '-4A10,11': ['핀 터미널 압착상태 확인', '핀 터미널 체결상태 확인', '넘버링 확인', 'D-sub 체결상태 확인'],
      '-5XC10': ['D-sub 체결상태 확인', 'hood 조립상태 확인', '넘버링 확인'],
      '-6A1 I/O TERMINAL BOARD#1': ['핀 터미널 압착상태 확인', '핀 터미널 체결상태 확인', '넘버링 확인'],
      '-6A3 H2 LEAK DETECTOR': ['링 터미널 사용 확인', '커넥터 핀 압착상태 확인', '커넥터 체결상태 확인'],
      '-6A11 DP 40T Gauge': [
        '핀 터미널 압착상태 확인',
        '핀 터미널 체결상태 확인',
        'D-sub 체결상태 확인',
        'hood 조립상태 확인',
      ],
      '-7A9 150T switch': ['D-sub 체결상태 확인', 'hood 조립상태 확인', '넘버링 확인'],
      '-7A2 T3B': [
        '커넥터 체결상태 확인',
        'D-sub 체결상태 확인',
        '넘버링 확인',
        'DIP S/W setting 확인',
      ],
      '-7A2.1~2 BARATRON GAUGE': [
        '핀 터미널 압착상태 확인',
        '핀 터미널 체결상태 확인',
        '넘버링 확인',
        '커넥터 체결상태 확인',
      ],
      '-7A3~4 MINI BARATRON GAGUE': ['D-sub 체결상태 확인', 'hood 조립상태 확인', '넘버링 확인'],
      '-7A1 I/O TERMINAL BOARD#1': ['핀 터미널 압착상태 확인', '핀 터미널 체결상태 확인', '넘버링 확인'],
      '-7A13~15 WATER FLOW METER': [
        '커넥터 핀 압착상태 확인',
        '커넥터 체결상태 확인',
        '넘버링 확인',
        '보호커버 확인',
      ],
      '-6A4~6 ATM S/W': ['커넥터 핀 압착상태 확인', '커넥터 체결상태 확인', '넘버링 확인'],
      '-6A7 G2 FLOW S/W': [
        '커넥터 핀 압착상태 확인',
        '커넥터 체결상태 확인',
        '넘버링 확인',
        '압력 설정 확인(SPEC:2.00)',
      ],
      '-6A8,9 CONVECTRON GAUGE': ['D-SUB 체결상태 확인', '넘버링 확인'],
      '-6A10 LEAK CHECK BARATRON GAUGE': ['D-SUB 체결상태 확인', '넘버링 확인'],
      '-7A10~11 H2H,L VALVE': ['커넥터 핀 압착상태 확인', '커넥터 체결상태 확인', '넘버링 확인'],
      '-7A12 PM FAN': ['커넥터 핀 압착상태 확인', '커넥터 체결상태 확인', '넘버링 확인', 'AIR 방향 확인'],
      'Leak sensing band': ['커넥터 핀 압착상태 확인', '커넥터 체결상태 확인', '넘버링 확인'],
      '-6A12~16': ['커넥터 핀 압착상태 확인', '커넥터 체결상태 확인', '넘버링 확인'],
      '-2XT1': ['커넥터 핀 압착상태 확인', '커넥터 체결상태 확인', '넘버링 확인'],
      '-7A2~4(2차)': [
        '전원 커넥터 체결상태 확인',
        'D-sub 체결상태 확인',
        'LAN 케이블 고정상태 확인',
        '232 케이블 포설상태 확인',
      ],
      '-8A8 LAN HUB': ['LAN 케이블 고정상태 확인', 'LAN 케이블 포설상태 확인', '넘버링 확인'],
      '-9A1 232 multi port': ['D-sub 체결상태 확인', '넘버링 확인'],
      '-8A1 PYRO INTERFACE BOARD': [
        '핀 터미널 압착상태 확인',
        '핀 터미널 체결상태 확인',
        '넘버링 확인',
        '3M 커넥터 체결상태 확인',
      ],
      '-9A1.2 RS485 to RS232': [
        'D-SUB 커넥터 체결상태 확인',
        '전원 커넥터 체결상태 확인',
        'LAN 케이블 체결상태 확인',
      ],
      '-9A2 Pin motor driver': ['커넥터 체결상태 확인', 'LAN 케이블 고정상태 확인'],
      '-5XC15 LAN커플러': ['커넥터 체결상태 확인', '커넥터 고정상태 확인'],
      '-9A3~6 Lift pin sensor': [
        '커넥터 핀 압착상태 확인',
        '커넥터 핀 체결상태 확인',
        '커넥터 체결상태 확인',
        '넘버링 확인',
      ],
      '-1M1 Lift pin motor': [
        '커넥터 체결상태 확인',
        '커넥터 고정상태 확인',
        '넘버링 확인',
        '케이블 포설상태 확인',
      ],
      '-10A1 Sol valve': ['커넥터 체결상태 확인', 'DIP S/W setting 확인', '넘버링 확인'],
      '-10A3 K-MAGLEV CONTROLLER': [
        '전원 커넥터 체결상태 확인',
        '넘버링 확인',
        '원형 커넥터 체결상태 확인',
        '접지 확인',
      ],
      '-10A4 STATOR': ['원형 커넥터 체결상태 확인', 'D-SUB 커넥터 체결상태 확인'],
      '-10A5 SCB': ['D-SUB 커넥터 체결상태 확인'],
      '-12A4 Heater pump': [
        '커넥터 핀 압착상태 확인',
        'D-sub bolt mm type 확인',
        'hood 조립상태 확인',
        '넘버링 확인',
      ],
      '-12A1 Chamber pump': [
        'D-sub 조립상태 확인',
        'hood 조립상태 확인',
        '넘버링 확인',
        'ALARM 점퍼 원복 확인',
      ],
    };
    final rows = <TableRowTemplate>[];
    for (final entry in groups.entries) {
      for (var i = 0; i < entry.value.length; i++) {
        rows.add(_okRow('${entry.key}: ${i + 1}.${entry.value[i]}', 'OK'));
      }
    }
    return rows;
  }

  // ---------------- PART IIIIII ELEC SETTING / JUMPER CONNECTOR CHECK (압축 재현) ----------------
  // 원본 문서 p.58~61. MPD 관련 설정값 및 Jumper Connector 점검 전체 항목.
  // Check Result는 PM1/PM2/PM3 모두 OK(일부 행은 PM1만 N/A)로 기록되는 구조이며,
  // Setting Value(다이얼 값, 숫자 스펙 등)는 참고용 Spec 텍스트일 뿐 자유 입력
  // 대상이 아니다. v60: 대부분의 행이 자유 텍스트(_textRow)로 잘못 구현되어
  // 있던 것을 원본 대조 후 OK/NG(_okRow)로 전환(요청: "데이터 수기 입력하는게
  // 아니라 OK, NG가 대부분").
  static List<TableRowTemplate> _elecSettingJumperRows() {
    return [
      _okRow('-1Q1 GPS MCCB: 설정값', 'lo:630 lr:1 lsd:7'),
      TableRowTemplate(
        label: '-1KA1 POWER VACCINE: 다이얼 설정 확인',
        specText: '사진 참조',
        referenceImageUrls: const [
          'assets/reference/elec_power_vaccine_dial.jpg',
        ],
      ),
      // 원본 문서: UPS MCCB는 PM1에만 장착되어 PM1만 결과가 존재하고
      // PM2/PM3는 측정 대상 자체가 아니다(disabledCellIndexes로 N/A 고정).
      TableRowTemplate(
        label: '-2Q1 UPS MCCB: 설정값',
        specText: 'lr:63',
        disabledCellIndexes: const [1, 2],
      ),
      TableRowTemplate(
        label: '-2KA1 PNOZ s4: 다이얼 설정 확인',
        specText: '사진 참조',
        referenceImageUrls: const ['assets/reference/elec_pnoz_s4_dial.jpg'],
      ),
      TableRowTemplate(
        label: '-2KA3 PNOZ s3: 다이얼 설정 확인',
        specText: '사진 참조',
        referenceImageUrls: const ['assets/reference/elec_pnoz_s3_dial.jpg'],
      ),
      // 원본 문서: -1A3 SMOKE SENSOR는 경계/행동/화재1/화재2/공기흡입량 4종
      // 하위 Setting Value가 한 Check Point 밑에 묶여 있다. 긴 라벨을 매
      // 행마다 반복하면 "..."으로 잘려 보이므로, 동일 라벨
      // ("-1A3 SMOKE SENSOR")로 묶어 Check Point 열에는 한 번만 표시하고
      // (그룹 반복 생략 로직 재사용), 하위 구분값은 Spec 열에 표기한다.
      _okRow('-1A3 SMOKE SENSOR', '경계(ALERT): 0.08% / 10초'),
      _okRow('-1A3 SMOKE SENSOR', '행동(ACTION): 0.3% / 10초'),
      _okRow('-1A3 SMOKE SENSOR', '화재1(FIRE1): 0.5% / 20초'),
      _okRow('-1A3 SMOKE SENSOR', '화재2(FIRE2): 1% / 10초'),
      _okRow('-1A3 SMOKE SENSOR', '공기흡입량(매우많음): 150'),
      _okRow('-1A3 SMOKE SENSOR', '공기흡입량(조금많음): 140'),
      _okRow('-1A3 SMOKE SENSOR', '공기흡입량(조금적음): 60'),
      _okRow('-1A3 SMOKE SENSOR', '공기흡입량(매우적음): 50'),
      // 버그 수정(제보: "DSP OMAP부터 Water Flow Meter까지 PM1도 PM2/PM3처럼
      // OK/NG/N/A 버튼이어야 하는데 PM1만 N/A로 고정돼 있다"): v61에서
      // "PM1에는 해당 장비가 없다"는 가정으로 disabledCellIndexes:[0]을
      // 적용해 PM1 열을 회색 고정 N/A로 비활성화했었다. 그러나 원본 PDF를
      // 직접 이미지로 변환해 픽셀 단위로 열 정렬을 대조한 결과 DSP OMAP
      // 행에는 PM1/PM2/PM3/Inspector 4개 열 모두에 값(N/A, OK, OK, OK)이
      // 있었고, Inspector 열에 이름 대신 OK가 하나 더 들어간 것은 원본
      // 문서 자체의 기재 누락으로 보인다. 즉 "PM1=N/A 고정"은 과잉 해석이었음.
      // v63: disabledCellIndexes 제거, PM1도 PM2/PM3와 동일하게 OK/NG/N/A
      // 버튼으로 직접 선택 가능하도록 되돌림(기본 cellKind=okNg 사용).
      TableRowTemplate(
        label: '-1A2 DSP OMAP: 설정값',
        specText: 'DIP S/W 1번 4번 ON',
      ),
      TableRowTemplate(
        label: '-4A9 WATER LEAK AMP: 설정값',
        specText: 'DIP S/W 1번 4번 ON',
      ),
      TableRowTemplate(
        label: '-6A11 DP 40T GAUGE: 설정값',
        specText: 'A TRIP:-9.8V / B TRIP:9.8V',
      ),
      TableRowTemplate(
        label: '-7A2.1 BARATRON GAUGE(1000T): 설정값',
        specText: 'RLY A SET:7.2V / RLY B SET:8.2V',
      ),
      TableRowTemplate(
        label: '-7A2.2 BARATRON GAUGE(20T): 설정값',
        specText: 'RLY A SET:10V / RLY B SET:2.5V',
      ),
      TableRowTemplate(
        label: '-7A13 WATER FLOW METER(HTR): 설정값',
        specText:
            'rAn:100 ou1:HYS ou2:HYS 1ot:1_P 2ot:2_P P_1:40L/min P_2:40L/min '
            'H_1:0 H_2:0 CoL:SOG',
      ),
      _okRow(
        '-7A14 WATER FLOW METER(CMB): 설정값',
        'P_1:20L/min P_2:20L/min (기타 설정 동일)',
      ),
      _okRow(
        '-7A15 WATER FLOW METER(BASE): 설정값',
        'P_1:10L/min P_2:10L/min (기타 설정 동일)',
      ),
      _okRow('-6A4 ATM SWITCH(CMB): 설정값', 'n_1:-30 H_1:0 CoL:SOG 단위:Torr'),
      _okRow('-6A5 ATM SWITCH(HB): 설정값', 'n_1:-30 H_1:0 CoL:SOG 단위:Torr'),
      _okRow('-6A6 ATM SWITCH(READING): 설정값', 'CoL:SOG 단위:Torr'),
      _okRow('-6A7 GN2 FLOW SWITCH: 설정값', '단위:bar SP:2bar CoL:G-ON'),
      _okRow(
        '-6A8 CHAMBER CONVECTRON GAUGE: 설정값',
        'ATM 상태일 때의 값과 동일하게 setting',
      ),
      _okRow(
        '-6A9 HEATER BLOCK CONVECTRON GAUGE: 설정값',
        'ATM 상태일 때의 값과 동일하게 setting',
      ),
      _okRow('-TA1 WATER LEAK AMP: 설정값', 'DIP S/W 1번 4번 ON'),
      TableRowTemplate(
        label: '-12A2 CHAMBER PUMP: TEST시 JUMPER CONNECTOR 사용 확인',
        specText: '사진 참조',
        referenceImageUrls: const [
          'assets/reference/elec_chamber_pump_jumper.jpg',
        ],
      ),
      TableRowTemplate(
        label: '-4A11 QBM81-3: TEST시 JUMPER CONNECTOR 사용 확인',
        specText: '사진 참조',
        referenceImageUrls: const ['assets/reference/elec_qbm81_3_jumper.jpg'],
      ),
    ];
  }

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
          _okRow('EFEM', '정 위치', true),
          _okRow('TM', '정 위치', true),
          _okRow('PM', '정 위치'),
          _okRow('Gas Box', '정 위치'),
          _okRow('MPD', '정 위치'),
        ],
        referenceImageUrls: const [
          'assets/reference/sticker_efem_front.jpg',
          'assets/reference/sticker_efem_side.jpg',
          'assets/reference/sticker_pm_gasbox.jpg',
          'assets/reference/sticker_pm_front.jpg',
          'assets/reference/sticker_mpd_front.jpg',
          'assets/reference/sticker_mpd_side.jpg',
          'assets/reference/sticker_nameplate.jpg',
        ],
        referenceImageLabels: const [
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
        referenceImageUrls: const [
          'assets/reference/imark_heater_side.jpg',
          'assets/reference/imark_chamber_bottom1.jpg',
          'assets/reference/imark_chamber_bottom2.jpg',
          'assets/reference/imark_ground.jpg',
          'assets/reference/imark_cp_inlet.jpg',
          'assets/reference/imark_heater_cylinder.jpg',
          'assets/reference/imark_heater_clamp1.jpg',
          'assets/reference/imark_heater_clamp2.jpg',
          'assets/reference/imark_mc_inlet1.jpg',
          'assets/reference/imark_door_sensor1.jpg',
          'assets/reference/imark_mc_inlet2.jpg',
          'assets/reference/imark_mccb_inlet.jpg',
          'assets/reference/imark_stator.jpg',
          'assets/reference/imark_door_sensor2.jpg',
          'assets/reference/imark_pneumatic_tube.jpg',
        ],
        referenceImageLabels: const [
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
          _okRow('EFEM', '설명 참조', true),
          _okRow('TM', '설명 참조', true),
          _okRow('PM', '설명 참조'),
          _okRow('MPD', '설명 참조'),
        ],
        // [원본 PDF 재확인] LR과 동일한 사진 자료를 공유하며, 사진 순서는
        // EFEM/TM/PM/MPD/Gas Box 순서로 되어 있어 체크 항목과 일치하도록
        // 라벨을 수정한다.
        referenceImageUrls: const [
          'assets/reference/cover_efem.jpg',
          'assets/reference/cover_pm1.jpg',
          'assets/reference/cover_tm.jpg',
          'assets/reference/cover_pm2.jpg',
          'assets/reference/cover_mpd.jpg',
        ],
        referenceImageLabels: const [
          'EFEM',
          'TM',
          'PM',
          'MPD',
          'Gas Box',
        ],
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
          _okRow('EFEM', '설명 참조', true),
          _okRow('TM', '설명 참조', true),
          _okRow('PM', '설명 참조'),
          _okRow('MPD', '설명 참조'),
        ],
        referenceImageUrls: const [
          'assets/reference/paint_pm_front.jpg',
          'assets/reference/paint_pm_side.jpg',
          'assets/reference/paint_mpd_front.jpg',
        ],
        referenceImageLabels: const ['PM Front', 'PM Side', 'MPD Front'],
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
        referenceImageUrls: const [
          'assets/reference/label_cp_line.jpg',
          'assets/reference/label_signal_cable.jpg',
          'assets/reference/label_gn2_flowmeter.jpg',
          'assets/reference/label_gas_line.jpg',
          'assets/reference/label_pcw_flowmeter.jpg',
          'assets/reference/label_fan.jpg',
        ],
        referenceImageLabels: const [
          'CP 공압 Line',
          'Signal Cable',
          'GN2 Flowmeter',
          'Gas Line',
          'PCW 유량계',
          'Fan',
        ],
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
        referenceImageUrls: const [
          'assets/reference/cable_fixation.jpg',
          'assets/reference/cable_length_optimize.jpg',
          'assets/reference/cable_bend_radius.jpg',
          'assets/reference/cable_separation.jpg',
        ],
        referenceImageLabels: const [
          'Cable 고정도',
          '길이 최적화 시공',
          'Cable 곡률반경',
          'Cable 분리 정리',
        ],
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
        // 고정 참고사진(합격 시편) - 원본 그대로 삽입, 촬영 슬롯 아님
        referenceImageUrls: const [
          'assets/reference/processkit_edge_ring_pass_1.jpg',
          'assets/reference/processkit_edge_ring_pass_2.jpg',
        ],
        referenceImageLabels: const ['합격 시편', '합격 시편'],
        // Edge Ring 실측 촬영 슬롯 (PM1/PM2/PM3)
        photos: const ['Edge Ring PM1', 'Edge Ring PM2', 'Edge Ring PM3'],
      ),
      InspectionItemTemplate(
        id: 'rtp_1_8_heaterblock',
        order: 8,
        title: '1.8 Heater Block 가공 측정 확인 (OK / NG)',
        shortTitle: 'Heater Block',
        type: InspectionItemType.measurement,
        description:
            '①~⑫ 12개 포인트를 순서대로 측정하여 입력하세요. '
            '측정 결과지를 사진으로 첨부하면 숫자를 자동으로 인식하여 '
            '입력을 도와줍니다 (모바일 앱에서만 지원, Web 미리보기는 미지원).',
        measurementTabs: [
          MeasurementTabTemplate(
            tabName: 'PM1',
            pointCount: 12,
            specMin: 15.75,
            specMax: 15.80,
            specLabel: 'Spec : 15.8mm (0/-0.05mm) (15.75mm~15.80mm)',
            referenceImageUrl: 'assets/reference/heater_block_pm1.jpg',
          ),
          MeasurementTabTemplate(
            tabName: 'PM2',
            pointCount: 12,
            specMin: 15.75,
            specMax: 15.80,
            specLabel: 'Spec : 15.8mm (0/-0.05mm) (15.75mm~15.80mm)',
            referenceImageUrl: 'assets/reference/heater_block_pm2.jpg',
          ),
          MeasurementTabTemplate(
            tabName: 'PM3',
            pointCount: 12,
            specMin: 15.75,
            specMax: 15.80,
            specLabel: 'Spec : 15.8mm (0/-0.05mm) (15.75mm~15.80mm)',
            referenceImageUrl: 'assets/reference/heater_block_pm3.jpg',
          ),
        ],
      ),
      InspectionItemTemplate(
        id: 'rtp_1_9_clampring',
        order: 9,
        title: '1.9 Clamp Ring 가공 측정 확인 (OK/NG)',
        shortTitle: 'Clamp Ring 측정',
        type: InspectionItemType.measurement,
        description: '①~⑫ 12개 포인트를 순서대로 측정하여 입력하세요.',
        measurementTabs: [
          MeasurementTabTemplate(
            tabName: 'PM1',
            pointCount: 12,
            specMin: 14.95,
            specMax: 15.00,
            specLabel: 'Spec : 14.9mm +0.1 +0.05 (14.95mm~15.00mm)',
            referenceImageUrl: 'assets/reference/clampring_pm1.jpg',
          ),
          MeasurementTabTemplate(
            tabName: 'PM2',
            pointCount: 12,
            specMin: 14.95,
            specMax: 15.00,
            specLabel: 'Spec : 14.9mm +0.1 +0.05 (14.95mm~15.00mm)',
            referenceImageUrl: 'assets/reference/clampring_pm2.jpg',
          ),
          MeasurementTabTemplate(
            tabName: 'PM3',
            pointCount: 12,
            specMin: 14.95,
            specMax: 15.00,
            specLabel: 'Spec : 14.9mm +0.1 +0.05 (14.95mm~15.00mm)',
            referenceImageUrl: 'assets/reference/clampring_pm3.jpg',
          ),
        ],
      ),
      _tableItem(
        id: 'rtp_1_10_lamp',
        order: 10,
        title: '1.10 Lamp 진공 포장 Check',
        shortTitle: 'Lamp 진공포장',
        description: '해외 출고 설비는 Lamp 2중 진공 포장, 방습제 적용 (출하 2주 전 Lamp 제조사 전달)',
        rows: [_okRow('Lamp 진공 포장', '양호 / 불량')],
      ),
      _tableItem(
        id: 'rtp_1_11_photo5d',
        order: 11,
        title: '1.11 5D 사진 확인',
        shortTitle: '5D 사진',
        description: 'EFEM/TM/PM/MPD 각 모듈의 정면·후면·측면·상단·대각선 5방향 사진을 촬영하세요.',
        columns: const ['정면', '후면', '측면', '상단', '대각선'],
        rows: [
          _okRow('EFEM', '사진 참조'),
          _okRow('TM', '사진 참조'),
          _okRow('PM', '사진 참조'),
          _okRow('MPD', '사진 참조'),
        ],
        photos: const [
          'EFEM 정면',
          'EFEM 후면',
          'EFEM 측면',
          'EFEM 상단',
          'EFEM 대각선',
          'TM 정면',
          'TM 후면',
          'TM 측면',
          'TM 상단',
          'TM 대각선',
          'PM 정면',
          'PM 후면',
          'PM 측면',
          'PM 상단',
          'PM 대각선',
          'MPD 정면',
          'MPD 후면',
          'MPD 측면',
          'MPD 상단',
          'MPD 대각선',
        ],
      ),

      // ===== PART II H/W =====
      _tableItem(
        id: 'rtp_2_1_pressure',
        order: 12,
        title: '2.1 Pressure Control Test (Vacuum Mode), Unit: Torr',
        shortTitle: 'Pressure Control',
        rows: [
          _numRow(
            'Foreline Pressure',
            spec: '<9.00e-3 Torr',
            max: 9.00e-3,
            unit: 'Torr',
          ),
          _numRow(
            '5 Torr',
            spec: '<±0.1 Torr',
            min: 4.9,
            max: 5.1,
            unit: 'Torr',
          ),
          _numRow(
            '10 Torr',
            spec: '<±0.1 Torr',
            min: 9.9,
            max: 10.1,
            unit: 'Torr',
          ),
          _numRow(
            '760 Torr',
            spec: '<±0.1 Torr',
            min: 759.9,
            max: 760.1,
            unit: 'Torr',
          ),
          _numRow('CH Base Pressure', spec: '<15mTorr', max: 15, unit: 'mTorr'),
          _numRow(
            'Heater Base Pressure',
            spec: '<1.5e-1Torr',
            max: 1.5e-1,
            unit: 'Torr',
          ),
        ],
      ),
      _tableItem(
        id: 'rtp_2_2_heleak',
        order: 13,
        title: '2.2 He Leak Check',
        shortTitle: 'He Leak',
        description:
            '각 Check Point를 OK/NG/N-A로 판정하고, 아래 표에 PM1/PM2/PM3의 '
            'Pre(작업 전)·Post(작업 후) 사진을 각각 첨부하세요.',
        footnote: '※ 각 Point 별 1분동안 He 살포 후 변화가 없어야 됨.',
        rows: [
          _okRow('Heater Block', '이상 유/무'),
          _okRow('Chamber', '이상 유/무'),
          _okRow('Gas Line', '이상 유/무'),
          _okRow('Gas Box', '이상 유/무'),
          _okRow('Foreline', '이상 유/무'),
        ],
        photos: const [
          'PM1 Pre',
          'PM1 Post',
          'PM2 Pre',
          'PM2 Post',
          'PM3 Pre',
          'PM3 Post',
        ],
      ),
      _tableItem(
        id: 'rtp_2_3_pmgasboxleak',
        order: 14,
        title: '2.3 PM & Gas Box Leak Check, Unit: mTorr',
        shortTitle: 'PM/GasBox Leak',
        rows: [
          _numRow(
            'Heater (Vac)',
            spec: '≤100mTorr/min',
            max: 100,
            unit: 'mTorr/min',
          ),
          _numRow(
            'Chamber (Vac)',
            spec: '≤2mTorr/min',
            max: 2,
            unit: 'mTorr/min',
          ),
          _numRow(
            'Chamber (ATM)',
            spec: '≥50mTorr/min',
            min: 50,
            unit: 'mTorr/min',
          ),
          // 원본 문서 스펙 "≤CH Leak Rate"는 같은 표의 'Chamber (Vac)' 행에서
          // 측정한 값(스펙 상한 2mTorr/min) 이하여야 한다는 상대 기준이며,
          // 현재 데이터 모델은 행 간 참조를 지원하지 않아 절대값으로 표현할 수
          // 없다. 실사용 시 판정이 항상 미판정(공백)으로 남는 문제를 막기 위해
          // 'Chamber (Vac)' 스펙 상한(2mTorr/min)을 대체 기준으로 적용한다.
          // 표시 문구(specText)는 원본 그대로 "≤CH Leak Rate"를 유지한다.
          _numRow('Gas Box', spec: '≤CH Leak Rate', max: 2, unit: 'mTorr/min'),
          _numRow(
            'N2 (50SLM) N/O',
            spec: '≤CH Leak Rate',
            max: 2,
            unit: 'mTorr/min',
          ),
          _numRow(
            'N2 (50SLM)',
            spec: '≤CH Leak Rate',
            max: 2,
            unit: 'mTorr/min',
          ),
          _numRow(
            'N2 (30SLM)',
            spec: '≤CH Leak Rate',
            max: 2,
            unit: 'mTorr/min',
          ),
          _numRow(
            'O2 (50SLM)',
            spec: '≤CH Leak Rate',
            max: 2,
            unit: 'mTorr/min',
          ),
          _numRow(
            'O2 (3SLM)',
            spec: '≤CH Leak Rate',
            max: 2,
            unit: 'mTorr/min',
          ),
          _numRow(
            'N2 (30SLM)',
            spec: '≤CH Leak Rate',
            max: 2,
            unit: 'mTorr/min',
          ),
          _numRow(
            'H2 (30SLM)',
            spec: '≤CH Leak Rate',
            max: 2,
            unit: 'mTorr/min',
          ),
          _numRow(
            'H2 (5.5SLM)',
            spec: '≤CH Leak Rate',
            max: 2,
            unit: 'mTorr/min',
          ),
          _numRow(
            'N2 (50SLM)',
            spec: '≤CH Leak Rate',
            max: 2,
            unit: 'mTorr/min',
          ),
        ],
      ),
      // [원본 재확인 반영] VAC_LPRR_CXMT 원본 PDF(History Rev.E11, Summary
      // 표, 상세 p.23)에 모두 존재하는 항목이 코드에는 빠져 있었다
      // (LR에는 lr_2_4_regulator_leak으로 이미 있음). LR과 Spec 구조
      // (≤0.3 psig)는 동일하되 가스 종류/개수는 LPRR(CXMT) 전용 구성
      // (9행: N2/O2/H2 혼합, LR은 6행)으로 원본 그대로 추가한다.
      _tableItem(
        id: 'rtp_2_4_regulator_leak',
        order: 15,
        title: '2.4 Regulator Leak Check',
        shortTitle: 'Regulator Leak',
        description:
            'SPEC: MFC 0SLM Setting 및 Regulator 압력을 50 psig 설정 후 Manual Valve를 잠그고 '
            'Gui 상 나타난 압력 변화 값(Δ)',
        rows: [
          _numRow('N2 (50SLM) N/O', spec: '≤0.3 psig', max: 0.3, unit: 'psig'),
          _numRow('N2 (50SLM)', spec: '≤0.3 psig', max: 0.3, unit: 'psig'),
          _numRow('O2 (50SLM)', spec: '≤0.3 psig', max: 0.3, unit: 'psig'),
          _numRow('O2 (3SLM)', spec: '≤0.3 psig', max: 0.3, unit: 'psig'),
          _numRow('N2 (30SLM)', spec: '≤0.3 psig', max: 0.3, unit: 'psig'),
          _numRow('H2 (30SLM)', spec: '≤0.3 psig', max: 0.3, unit: 'psig'),
          _numRow('H2 (5.5SLM)', spec: '≤0.3 psig', max: 0.3, unit: 'psig'),
          _numRow('N2 (50SLM)', spec: '≤0.3 psig', max: 0.3, unit: 'psig'),
          _numRow('N2 (30SLM)', spec: '≤0.3 psig', max: 0.3, unit: 'psig'),
        ],
        gasRowEditable: true,
      ),
      _tableItem(
        id: 'rtp_2_4_tmll',
        order: 16,
        title: '2.5 TM & LL Leak Test, Unit: mTorr',
        shortTitle: 'TM/LL Leak',
        columns: const ['TM', 'LLA', 'LLB'],
        rows: [
          _numRow('TM & LL', spec: '≤2mTorr/min', max: 2, unit: 'mTorr/min'),
        ],
      ),
      _tableItem(
        id: 'rtp_2_5_gasflow',
        order: 17,
        title: '2.6 Gas Flow Test, Unit: slm',
        shortTitle: 'Gas Flow',
        description:
            'PM1/PM2/PM3 각각 0% / 50% / 100% 유량 값을 입력하세요. (Set값 대비 ±1%, 0%는 0±0.5 허용)',
        columns: const [
          'PM1 0%',
          'PM1 50%',
          'PM1 100%',
          'PM2 0%',
          'PM2 50%',
          'PM2 100%',
          'PM3 0%',
          'PM3 50%',
          'PM3 100%',
        ],
        // 원본 확인 결과 9행: N2(30SLM)과 N2(50SLM)이 각각 2회씩 등장한다
        // (서로 다른 실제 MFC 채널의 유량 검사이며 값 자체는 동일 Set값
        // 기준 ±1% 스펙). 개수를 원본과 동일하게 유지한다(#11).
        rows: [
          _gasFlowRow('N2 (50SLM) N/O', 50),
          _gasFlowRow('N2 (50SLM)', 50),
          _gasFlowRow('N2 (30SLM)', 30),
          _gasFlowRow('O2 (50SLM)', 50),
          _gasFlowRow('O2 (3SLM)', 3),
          _gasFlowRow('N2 (30SLM)', 30),
          _gasFlowRow('H2 (30SLM)', 30),
          _gasFlowRow('H2 (1SLM)', 1),
          _gasFlowRow('N2 (50SLM)', 50),
        ],
        gasRowEditable: true,
      ),
      // [원본 재확인 반영] 원본 PDF(History Rev.E03, Summary 표 2.7, 상세
      // p.24)에 존재하는 LPRR(CXMT) 전용 항목. MKP MFC 리얼타임 Gas Test
      // 작업 여부 확인(0slm→MAX값/MAX값→0slm 응답 속도 측정, < 0.8sec).
      _tableItem(
        id: 'rtp_2_6a_gas_rear_time',
        order: 18,
        title: '2.7 Gas Real Time Flow Test',
        shortTitle: 'Gas Real Time Flow',
        description:
            'PM1/PM2/PM3 각 가스별 0slm→MAX값, MAX값→0slm 응답 시간을 확인하세요. (< 0.8sec)',
        columns: const [
          'PM1 0→MAX',
          'PM1 MAX→0',
          'PM2 0→MAX',
          'PM2 MAX→0',
          'PM3 0→MAX',
          'PM3 MAX→0',
        ],
        rows: [
          _numRow('N2 (50SLM) N/O', spec: '< 0.8sec', max: 0.8, unit: 'sec'),
          _numRow('N2 (50SLM)', spec: '< 0.8sec', max: 0.8, unit: 'sec'),
          _numRow('N2 (30SLM)', spec: '< 0.8sec', max: 0.8, unit: 'sec'),
          _numRow('O2 (50SLM)', spec: '< 0.8sec', max: 0.8, unit: 'sec'),
          _numRow('O2 (3SLM)', spec: '< 0.8sec', max: 0.8, unit: 'sec'),
          _numRow('N2 (30SLM)', spec: '< 0.8sec', max: 0.8, unit: 'sec'),
          _numRow('H2 (30SLM)', spec: '< 0.8sec', max: 0.8, unit: 'sec'),
          _numRow('H2 (5.5SLM)', spec: '< 0.8sec', max: 0.8, unit: 'sec'),
          _numRow('N2 (50SLM)', spec: '< 0.8sec', max: 0.8, unit: 'sec'),
        ],
        gasRowEditable: true,
      ),
      _tableItem(
        id: 'rtp_2_6_mfc_sn',
        order: 19,
        title: '2.8 MFC Serial Number Check',
        shortTitle: 'MFC S/N',
        checkPointColumnHeader: 'MFC',
        hideSpecColumn: true,
        columns: const ['Maker', 'P/N', 'S/N'],
        rows: [
          // L/L, TM 라인은 PM 구분 없이 설비 공통 1개 행 (원본 순서 그대로).
          // Maker/P·N/S·N을 각각 별도 필드로 입력해야 하므로 CH#A/B/C와
          // 동일하게 makerPnSn 3필드 입력 행으로 생성한다(단일 행이라
          // groupKey/pmIndex는 지정하지 않음 = 일괄적용 대상 없음).
          _mfcSnRow('L/L N2 (50SLM)'),
          _mfcSnRow('TM N2 (30SLM)'),
          // 원본 문서는 CH#A(PM1) 전체 9개 가스 → CH#B(PM2) 전체 9개 →
          // CH#C(PM3) 전체 9개 순서로 채널 단위 그룹핑되어 있다.
          // 각 채널 안에서 동일 가스 종류(N2 30SLM, N2 50SLM)가 2회씩
          // 등장하는 것도 원본과 동일하게 유지한다(서로 다른 실제 MFC).
          ..._mfcSnChannelRows('CH#A', 0),
          ..._mfcSnChannelRows('CH#B', 1),
          ..._mfcSnChannelRows('CH#C', 2),
        ],
      ),
      _tableItem(
        id: 'rtp_2_6b_mfc_flow_match',
        order: 20,
        title: '2.9 MFC 유량 매칭 여부 확인',
        shortTitle: 'MFC 유량매칭',
        rows: [_okRow('MFC 유량 매칭 여부', 'Horiba MFC')],
      ),
      _tableItem(
        id: 'rtp_2_7_pcw_gn2',
        order: 21,
        title: '2.10 PCW / GN2 Turn-On & Flowrate Check',
        shortTitle: 'PCW/GN2',
        rows: [
          _numRow('Heat', spec: '30~50LPM', min: 30, max: 50, unit: 'LPM'),
          _numRow(
            'Chamber Wall',
            spec: '10~30LPM',
            min: 10,
            max: 30,
            unit: 'LPM',
          ),
          _numRow(
            'Base Plate',
            spec: '10~20LPM',
            min: 10,
            max: 20,
            unit: 'LPM',
          ),
          _numRow('GN2', spec: '≥4bar', min: 4, unit: 'bar'),
        ],
      ),
      _tableItem(
        id: 'rtp_2_8_lifter',
        order: 22,
        title: '2.11 Wafer Lifter Up/Down Test',
        shortTitle: 'Wafer Lifter',
        rows: [
          _okRow('Pin Up position', 'Base plate 기준 22.5±1mm'),
          _numRow('Pin Up', spec: '≤5sec', max: 5, unit: 'sec'),
          _numRow('Pin Down', spec: '≤3sec', max: 3, unit: 'sec'),
          _okRow('Vibration', '없 음'),
          _okRow('Wafer Slip', '없 음'),
          _okRow('Up/Down Test', '10회'),
          TableRowTemplate(
            label: 'Lift Pin Type',
            specText: 'S05802P-0018H',
            merged: true,
          ),
        ],
      ),
      _tableItem(
        id: 'rtp_2_9_orifice',
        order: 23,
        title: '2.12 Orifice 적용 유무 확인',
        shortTitle: 'Orifice',
        rows: [
          TableRowTemplate(
            label: 'Maglev Purge',
            specText: 'Φ0.3 / 2ea',
            referenceImageUrls: const [
              'assets/reference/orifice_maglev_purge.jpg',
            ],
          ),
          TableRowTemplate(
            label: 'Gas Injector',
            specText: 'Φ0.6 / 1ea',
            referenceImageUrls: const [
              'assets/reference/orifice_final_valve.jpg',
            ],
          ),
          TableRowTemplate(
            label: 'Heater Exhaust',
            specText: 'Φ2 / 2ea',
            referenceImageUrls: const [
              'assets/reference/orifice_heater_exhaust.jpg',
            ],
          ),
          TableRowTemplate(
            label: 'O2 Analyzer (Option 항목/ VCR Type)',
            specText: 'Φ0.3 / 1ea',
            referenceImageUrls: const [
              'assets/reference/orifice_o2_analyzer.jpg',
            ],
          ),
        ],
      ),
      _tableItem(
        id: 'rtp_2_10_apc_sn',
        order: 24,
        title: '2.13 APC Serial Number Check',
        shortTitle: 'APC S/N',
        hideSpecColumn: true,
        rows: [
          TableRowTemplate(
            label: 'APC VALVE',
            cellKind: CellKind.text,
            makerLabel: 'MKS',
            modelLabel: 'T3BIB-34610',
          ),
        ],
      ),
      _tableItem(
        id: 'rtp_2_11_maglev',
        order: 25,
        title: '2.14 K-Maglev Check (1) - 기본 항목',
        shortTitle: 'K-Maglev 기본',
        description: 'Maglev Controller/Stator/SCB 기본 신호 및 S/N 확인.',
        // 요청: Check Point 항목명(예: "SCB Signal Check (Analogue)")이
        // 두 줄로 줄바꿈되지 않고 한 줄에 다 보이도록 라벨 열 폭을 넓힌다.
        labelColumnScale: 1.9,
        rows: [
          _okRow('Stator Alignment 상태', '측면 밀착 유/무'),
          _numRow(
            'SCB Signal Check (Analogue)',
            spec: 'DC 4.8V~6.9V',
            min: 4.8,
            max: 6.9,
            unit: 'V',
          ),
          _numRow(
            'SCB Signal Check (HA Duty)',
            spec: '50%±2%',
            min: 48,
            max: 52,
            unit: '%',
          ),
          _numRow(
            'SCB Signal Check (HB Duty)',
            spec: '50%±2%',
            min: 48,
            max: 52,
            unit: '%',
          ),
          _numRow(
            'SCB Signal Check (HC Duty)',
            spec: '50%±2%',
            min: 48,
            max: 52,
            unit: '%',
          ),
          _textRow('Controller Serial Number'),
          _textRow('Stator Serial Number'),
          _textRow('SCB Serial Number'),
          _textRow('Firmware Version'),
        ],
      ),
      _tableItem(
        id: 'rtp_2_11a_maglev_gain_check',
        order: 26,
        title: '2.14 K-Maglev Check (2) - Maglev 부상 Gain Check',
        shortTitle: 'K-Maglev Gain',
        description:
            '전용 소프트웨어 Gain 화면(붉은색 텍스트 대조)으로 각 파라미터 값을 확인하세요. '
            '1~14번은 지정 값 일치 여부(OK/NG), 15~20번은 측정값 범위를 확인합니다.',
        rows: [
          _okRow('Gain Check 1', '2.8'),
          _okRow('Gain Check 2', '0.00005'),
          _okRow('Gain Check 3', '0.5 / 0.25'),
          _okRow('Gain Check 4', '0'),
          _okRow('Gain Check 5', '2.0'),
          _okRow('Gain Check 6', '0.0001'),
          _okRow('Gain Check 7', '160'),
          _okRow('Gain Check 8', '120'),
          _okRow('Gain Check 9', '100'),
          _okRow('Gain Check 10', '110'),
          _okRow('Gain Check 11', '100'),
          _okRow('Gain Check 12', '110'),
          _okRow('Gain Check 13', '8'),
          _okRow('Gain Check 14', '512'),
          _numRow('Gain Check 15', spec: '3200~4000', min: 3200, max: 4000),
          _numRow('Gain Check 16', spec: '3200~4000', min: 3200, max: 4000),
          _numRow('Gain Check 17', spec: '3200~4000', min: 3200, max: 4000),
          _numRow('Gain Check 18', spec: '800~2000', min: 800, max: 2000),
          _numRow('Gain Check 19', spec: '800~2000', min: 800, max: 2000),
          _numRow('Gain Check 20', spec: '800~2000', min: 800, max: 2000),
        ],
      ),
      _tableItem(
        id: 'rtp_2_11b_maglev_motor_gain',
        order: 27,
        title: '2.14 K-Maglev Check (3) - Maglev Motor Gain Check',
        shortTitle: 'K-Maglev Motor Gain',
        description: '전용 소프트웨어 Motor Gain 화면으로 값 일치 여부를 확인하세요.',
        rows: [
          _okRow('Motor Gain Check 1', '50'),
          _okRow('Motor Gain Check 2', '50'),
          _okRow('Motor Gain Check 3', '20'),
          _okRow('Motor Gain Check 4', '60'),
          _okRow('Motor Gain Check 5', '1000'),
          _okRow('Motor Gain Check 6', '1000'),
          _okRow('Motor Gain Check 7', '200'),
          _okRow('Motor Gain Check 8', '130000'),
          _okRow('Motor Gain Check 9', '100'),
          _okRow('Maglev Phase Angle set Check', 'Angle 300'),
        ],
      ),
      _tableItem(
        id: 'rtp_2_11c_maglev_hall_optimize',
        order: 28,
        title: '2.14 K-Maglev Check (4) - Maglev Hall Optimize Option Check',
        shortTitle: 'K-Maglev Hall Optimize',
        description: '전용 소프트웨어 Hall Optimize Option 화면으로 값 일치 여부를 확인하세요.',
        rows: [
          _okRow('Hall Optimize 1', '50'),
          _okRow('Hall Optimize 2', '20'),
          _okRow('Hall Optimize 3', '5'),
          _okRow('Hall Optimize 4', '1500'),
          _okRow('Hall Optimize 5', '1600'),
          _okRow('Hall Optimize 6', '13000'),
          _okRow('Hall Optimize 7', '50'),
          _okRow('Hall Optimize 8', '10'),
          _okRow('Hall Optimize 9', '20'),
          _okRow('Hall Optimize 10', '1'),
          _okRow('Hall Optimize 11', '50'),
          _okRow('Hall Optimize 12', '16'),
          _okRow('Hall Optimize 13', '1'),
        ],
      ),
      _tableItem(
        id: 'rtp_2_11d_maglev_xyz_sensor',
        order: 29,
        title: '2.14 K-Maglev Check (5) - Maglev X,Y,Z Sensor Check',
        shortTitle: 'K-Maglev XYZ Sensor',
        rows: [
          _okRow('Rotor Direction', 'CCW'),
          _numRow(
            'Rotor Parking (X)',
            spec: '±0.500 이하',
            min: -0.5,
            max: 0.5,
            unit: 'mm',
          ),
          _numRow(
            'Rotor Parking (Y)',
            spec: '±0.500 이하',
            min: -0.5,
            max: 0.5,
            unit: 'mm',
          ),
          _numRow(
            'Rotor Parking (Z)',
            spec: '±0.500 이하',
            min: -0.5,
            max: 0.5,
            unit: 'mm',
          ),
          _numRow(
            'Rotor HOME (X)',
            spec: '±0.030 이하',
            min: -0.03,
            max: 0.03,
            unit: 'mm',
          ),
          _numRow(
            'Rotor HOME (Y)',
            spec: '±0.030 이하',
            min: -0.03,
            max: 0.03,
            unit: 'mm',
          ),
          _numRow(
            'Rotor HOME (Z)',
            spec: '±0.030 이하',
            min: -0.03,
            max: 0.03,
            unit: 'mm',
          ),
          _numRow('Rotor 정 정지', spec: '6sec 이하', max: 6, unit: 'sec'),
          _okRow('Rotor RPM', '240RPM'),
          _numRow('Rotor 240RPM 도달시간', spec: '12sec', max: 12, unit: 'sec'),
        ],
      ),
      _tableItem(
        id: 'rtp_2_11e_maglev_param_setting',
        order: 30,
        title: '2.14 K-Maglev Check (6) - Parameter Setting Check',
        shortTitle: 'K-Maglev Param Setting',
        description: '붉은색 텍스트 값만 대조 확인하세요.',
        rows: [
          _okRow('부상Parking Para 확인', 'Sf04000,01500,15000,02000,00010;'),
          // 요청 #15: 원본 PDF를 PyMuPDF로 분석한 결과, 이 항목(페이지 24)의
          // "전류제한시간증가확인"/"MOSFET 전압 체크" 두 행에서만 SPEC 텍스트
          // 중 특정 숫자 세그먼트가 빨간색(RGB 255,0,0)으로 강조되어 있었다.
          // `{{...}}` 마커로 감싼 부분만 렌더러(PDF/Word/화면)에서 빨간색으로
          // 표시한다(lib/utils/spec_red_text.dart 참고).
          _okRow(
            '전류제한시간증가확인 (붉은색만 확인)',
            'SI {{00480}},00328,{{03000}},01000,{{00005}},00005,{{00500}},00500;',
          ),
          _okRow(
            'MOSFET 전압 체크 (붉은색만 확인)',
            '{{Sv00800}},{{06000,00010}},04999,04999,04999,05001;',
          ),
        ],
        referenceImageUrls: const [
          'assets/reference/maglev_stator_align.jpg',
          'assets/reference/maglev_scb_check.jpg',
          'assets/reference/maglev_levitation_gain_check.jpg',
          'assets/reference/maglev_motor_gain_check.jpg',
          'assets/reference/maglev_phase_angle_set_check.jpg',
          'assets/reference/maglev_hall_optimize_option.jpg',
          'assets/reference/maglev_xyz_sensor_check.jpg',
          'assets/reference/maglev_parking_para.jpg',
          'assets/reference/maglev_current_limit_time_increase.jpg',
        ],
        referenceImageLabels: const [
          'Stator Align',
          'SCB Check',
          'Maglev 부상 Gain Check',
          'Maglev Motor Gain Check',
          'Maglev Phase Angle Set Check',
          'Maglev Hall Optimize Option',
          'Maglev X,Y,Z Sensor Check',
          '부상 Parking Para',
          '전류제한시간증가',
        ],
      ),
      _tableItem(
        id: 'rtp_2_12_baseplate',
        order: 31,
        title: '2.15 Base Plate ~ Wafer 높이 확인',
        shortTitle: 'BasePlate~Wafer',
        rows: [
          _numRow(
            'Base Plate ~ Wafer 높이',
            spec: '5.0±0.2mm',
            min: 4.8,
            max: 5.2,
            unit: 'mm',
          ),
        ],
      ),
      _tableItem(
        id: 'rtp_2_13_pyro_setting',
        order: 32,
        title: '2.16 Pyrometer Setting Check (OK / NG)',
        shortTitle: 'Pyrometer Setting',
        description: '아래 참고 사진(원본)과 동일하게 설정되어 있는지 확인 후 OK/NG 판정',
        rows: [
          TableRowTemplate(
            label: 'Set up 항목',
            specText: '사진 참조',
            referenceImageUrls: const [
              'assets/reference/pyro_nickname_pm1.jpg',
              'assets/reference/pyro_setup_pyrometer1.jpg',
              'assets/reference/pyro_setup_pyrometer2_3.jpg',
              'assets/reference/pyro_setup_pyrometer5_7.jpg',
              'assets/reference/pyro_setting_advanced.jpg',
            ],
          ),
          TableRowTemplate(
            label: 'I/O Definitions',
            specText: '사진 참조',
            referenceImageUrls: const [
              'assets/reference/pyro_io_pyrometer1.jpg',
              'assets/reference/pyro_io_pyrometer235.jpg',
            ],
          ),
          TableRowTemplate(
            label: 'Cavity Factor Table',
            specText: '사진 참조',
            referenceImageUrls: const [
              'assets/reference/pyro_cavity_factor_table.jpg',
            ],
            imageNote:
                '※ 각 Pyrometer Cavity factor table을 복사하여 Excel sheet에 순서대로 '
                '붙여넣기. Excel sheet 첫 칸이 <Re-Calibration → OK>로 전환되면 Cavity '
                'factor table 정상.',
          ),
          TableRowTemplate(
            label: 'Gain Options',
            specText: '사진 참조',
            referenceImageUrls: const [
              'assets/reference/pyro_gain_options.jpg',
            ],
            imageNote:
                '※ 12MP RTN 설비의 경우, 700℃ 이하에서 가장 높은 값 설정 (예: 654℃) / '
                '12LR RTS 설비의 경우, 전체에서 가장 높은 값으로 설정 (예: 828℃)',
          ),
        ],
      ),
      _tableItem(
        id: 'rtp_2_14_pyro_sn',
        order: 33,
        title: '2.17 Pyrometer Serial Number Check',
        shortTitle: 'Pyrometer S/N',
        footnote: 'Host & Firmware Ver : 1.20.20.54 / 1.19.8.03 (전체 PM 공통)',
        specColumnHeader: 'Pyro. No',
        columns: ['Serial', 'Host&Firmware Ver.'],
        // Check Point(PM)/Pyro. No 열은 좁혀서 Serial/Host&Firmware Ver.
        // 열에 더 넓은 공간을 확보한다.
        labelColumnScale: 0.55,
        specColumnScale: 0.6,
        dataColumnScale: 1.5,
        // 요청(전면 수정: 표가 세로로 길어 스크롤해야 하는 항목들에
        // PM1/PM2/PM3 탭 전환 적용): pmIndex로 PM 그룹을 지정하면
        // _pmRowsTabbedBody()가 탭으로 묶어 한 화면에 들어오게 한다.
        rows: [
          _textRow2('PM1', '1', 0),
          _textRow2('PM1', '2&3', 0),
          _textRow2('PM1', '4(5)&5(7)', 0),
          _textRow2('PM2', '1', 1),
          _textRow2('PM2', '2&3', 1),
          _textRow2('PM2', '4(5)&5(7)', 1),
          _textRow2('PM3', '1', 2),
          _textRow2('PM3', '2&3', 2),
          _textRow2('PM3', '4(5)&5(7)', 2),
        ],
      ),
      _tableItem(
        id: 'rtp_2_15_blackbody',
        order: 34,
        title: '2.18 Black Body Calibration Check',
        shortTitle: 'Black Body',
        description: 'Pyro No.1~5 (Rapid Match Plus). Spec : 900℃±0.5',
        rows: [
          _numRow(
            'Pyro No.1',
            spec: '900℃±0.5',
            min: 899.5,
            max: 900.5,
            unit: '℃',
          ),
          _numRow(
            'Pyro No.2',
            spec: '900℃±0.5',
            min: 899.5,
            max: 900.5,
            unit: '℃',
          ),
          _numRow(
            'Pyro No.3',
            spec: '900℃±0.5',
            min: 899.5,
            max: 900.5,
            unit: '℃',
          ),
          _numRow(
            'Pyro No.4',
            spec: '900℃±0.5',
            min: 899.5,
            max: 900.5,
            unit: '℃',
          ),
          _numRow(
            'Pyro No.5',
            spec: '900℃±0.5',
            min: 899.5,
            max: 900.5,
            unit: '℃',
          ),
        ],
      ),
      _tableItem(
        id: 'rtp_2_16_response_cal',
        order: 35,
        title: '2.19 Response Calibration Check',
        shortTitle: 'Response Cal',
        description:
            'PM1/PM2/PM3 × Pyro No.1~5 Emissivity 측정값. Spec : 0.681±0.02',
        columns: const ['Emissivity'],
        // 요청(전면 수정): PM1/PM2/PM3 탭 전환으로 한 화면에 들어오게 함.
        rows: [
          _numRow(
            'PM1 Pyro No.1',
            spec: '0.681±0.02',
            min: 0.661,
            max: 0.701,
            pmIndex: 0,
          ),
          _numRow(
            'PM1 Pyro No.2',
            spec: '0.681±0.02',
            min: 0.661,
            max: 0.701,
            pmIndex: 0,
          ),
          _numRow(
            'PM1 Pyro No.3',
            spec: '0.681±0.02',
            min: 0.661,
            max: 0.701,
            pmIndex: 0,
          ),
          _numRow(
            'PM1 Pyro No.4',
            spec: '0.681±0.02',
            min: 0.661,
            max: 0.701,
            pmIndex: 0,
          ),
          _numRow(
            'PM1 Pyro No.5',
            spec: '0.681±0.02',
            min: 0.661,
            max: 0.701,
            pmIndex: 0,
          ),
          _numRow(
            'PM2 Pyro No.1',
            spec: '0.681±0.02',
            min: 0.661,
            max: 0.701,
            pmIndex: 1,
          ),
          _numRow(
            'PM2 Pyro No.2',
            spec: '0.681±0.02',
            min: 0.661,
            max: 0.701,
            pmIndex: 1,
          ),
          _numRow(
            'PM2 Pyro No.3',
            spec: '0.681±0.02',
            min: 0.661,
            max: 0.701,
            pmIndex: 1,
          ),
          _numRow(
            'PM2 Pyro No.4',
            spec: '0.681±0.02',
            min: 0.661,
            max: 0.701,
            pmIndex: 1,
          ),
          _numRow(
            'PM2 Pyro No.5',
            spec: '0.681±0.02',
            min: 0.661,
            max: 0.701,
            pmIndex: 1,
          ),
          _numRow(
            'PM3 Pyro No.1',
            spec: '0.681±0.02',
            min: 0.661,
            max: 0.701,
            pmIndex: 2,
          ),
          _numRow(
            'PM3 Pyro No.2',
            spec: '0.681±0.02',
            min: 0.661,
            max: 0.701,
            pmIndex: 2,
          ),
          _numRow(
            'PM3 Pyro No.3',
            spec: '0.681±0.02',
            min: 0.661,
            max: 0.701,
            pmIndex: 2,
          ),
          _numRow(
            'PM3 Pyro No.4',
            spec: '0.681±0.02',
            min: 0.661,
            max: 0.701,
            pmIndex: 2,
          ),
          _numRow(
            'PM3 Pyro No.5',
            spec: '0.681±0.02',
            min: 0.661,
            max: 0.701,
            pmIndex: 2,
          ),
        ],
      ),
      _tableItem(
        id: 'rtp_2_17_reflection',
        order: 36,
        title: '2.20 Reflection Check',
        shortTitle: 'Reflection',
        description:
            'PM1/PM2/PM3 × Pyro No.1~5 Reflection 측정값(3개 열: 0.968 / 0.681 / 0.225 순).\n'
            'Spec : Emissivity 0.681 Wafer 9000±200 / High Emissivity(ex1) Wafer ≤6200',
        // 원본: Check Point(PM1/PM2/PM3, 세로 병합) / Pyro. No(1~5) 2열이
        // 분리되어 있고, 값 3열은 "Reflection(0.968 / 0.681 / 0.225)"로
        // 표시된다. specColumnHeader로 Pyro No 열을 별도 표시.
        specColumnHeader: 'Pyro. No',
        columns: const [
          'Reflection 0.968',
          'Reflection 0.681',
          'Reflection 0.225',
        ],
        // 원본 문서(2.17 Reflection check) 확인 결과 컬럼별 스펙이 다름
        // (실측값 범위로 대조 확인: 1열 ≈5300~6200대, 2열 ≈8800~9200대,
        // 3열 ≈14000~15000대):
        // - '0.968' 열: "High Emissivity(ex1) Wafer: ≤6200" → 상한 6200만 존재
        // - '0.681' 열: "Emissivity 0.681 Wafer: 9000±200" → 8800~9200
        // - '0.225' 열: 원본에 스펙 명시 없음 (참고 기록값, 자동 판정 없음)
        // 버그 수정(제보: "0.968, 0.681은 SPEC이 있으니 그 기준으로 판정
        // 되어야 한다"): 이전에는 스펙이 반대 열에 매핑되어 있었고
        // noColor:true로 자동 NG 판정(빨강/초록)까지 꺼져 있었다. 이제
        // 올바른 열에 cellSpecMin/Max를 매핑하고 자동 판정을 켜서 Spec을
        // 벗어나면 빨강으로 표시되도록 한다.
        rows: [
          _numRow(
            'PM1',
            spec: '1',
            cellMin: const [null, 8800, null],
            cellMax: const [6200, 9200, null],
            fixedOkCellIndexes: const [2],
            extraSpec:
                'Emissivity 0.681 Wafer: 9000±200 / High Emissivity(ex1) Wafer: ≤6200',
            pmIndex: 0,
          ),
          _numRow(
            'PM1',
            spec: '2',
            cellMin: const [null, 8800, null],
            cellMax: const [6200, 9200, null],
            fixedOkCellIndexes: const [2],
            extraSpec:
                'Emissivity 0.681 Wafer: 9000±200 / High Emissivity(ex1) Wafer: ≤6200',
            pmIndex: 0,
          ),
          _numRow(
            'PM1',
            spec: '3',
            cellMin: const [null, 8800, null],
            cellMax: const [6200, 9200, null],
            fixedOkCellIndexes: const [2],
            extraSpec:
                'Emissivity 0.681 Wafer: 9000±200 / High Emissivity(ex1) Wafer: ≤6200',
            pmIndex: 0,
          ),
          _numRow(
            'PM1',
            spec: '4',
            cellMin: const [null, 8800, null],
            cellMax: const [6200, 9200, null],
            fixedOkCellIndexes: const [2],
            extraSpec:
                'Emissivity 0.681 Wafer: 9000±200 / High Emissivity(ex1) Wafer: ≤6200',
            pmIndex: 0,
          ),
          _numRow(
            'PM1',
            spec: '5',
            cellMin: const [null, 8800, null],
            cellMax: const [6200, 9200, null],
            fixedOkCellIndexes: const [2],
            extraSpec:
                'Emissivity 0.681 Wafer: 9000±200 / High Emissivity(ex1) Wafer: ≤6200',
            pmIndex: 0,
          ),
          _numRow(
            'PM2',
            spec: '1',
            cellMin: const [null, 8800, null],
            cellMax: const [6200, 9200, null],
            fixedOkCellIndexes: const [2],
            extraSpec:
                'Emissivity 0.681 Wafer: 9000±200 / High Emissivity(ex1) Wafer: ≤6200',
            pmIndex: 1,
          ),
          _numRow(
            'PM2',
            spec: '2',
            cellMin: const [null, 8800, null],
            cellMax: const [6200, 9200, null],
            fixedOkCellIndexes: const [2],
            extraSpec:
                'Emissivity 0.681 Wafer: 9000±200 / High Emissivity(ex1) Wafer: ≤6200',
            pmIndex: 1,
          ),
          _numRow(
            'PM2',
            spec: '3',
            cellMin: const [null, 8800, null],
            cellMax: const [6200, 9200, null],
            fixedOkCellIndexes: const [2],
            extraSpec:
                'Emissivity 0.681 Wafer: 9000±200 / High Emissivity(ex1) Wafer: ≤6200',
            pmIndex: 1,
          ),
          _numRow(
            'PM2',
            spec: '4',
            cellMin: const [null, 8800, null],
            cellMax: const [6200, 9200, null],
            fixedOkCellIndexes: const [2],
            extraSpec:
                'Emissivity 0.681 Wafer: 9000±200 / High Emissivity(ex1) Wafer: ≤6200',
            pmIndex: 1,
          ),
          _numRow(
            'PM2',
            spec: '5',
            cellMin: const [null, 8800, null],
            cellMax: const [6200, 9200, null],
            fixedOkCellIndexes: const [2],
            extraSpec:
                'Emissivity 0.681 Wafer: 9000±200 / High Emissivity(ex1) Wafer: ≤6200',
            pmIndex: 1,
          ),
          _numRow(
            'PM3',
            spec: '1',
            cellMin: const [null, 8800, null],
            cellMax: const [6200, 9200, null],
            fixedOkCellIndexes: const [2],
            extraSpec:
                'Emissivity 0.681 Wafer: 9000±200 / High Emissivity(ex1) Wafer: ≤6200',
            pmIndex: 2,
          ),
          _numRow(
            'PM3',
            spec: '2',
            cellMin: const [null, 8800, null],
            cellMax: const [6200, 9200, null],
            fixedOkCellIndexes: const [2],
            extraSpec:
                'Emissivity 0.681 Wafer: 9000±200 / High Emissivity(ex1) Wafer: ≤6200',
            pmIndex: 2,
          ),
          _numRow(
            'PM3',
            spec: '3',
            cellMin: const [null, 8800, null],
            cellMax: const [6200, 9200, null],
            fixedOkCellIndexes: const [2],
            extraSpec:
                'Emissivity 0.681 Wafer: 9000±200 / High Emissivity(ex1) Wafer: ≤6200',
            pmIndex: 2,
          ),
          _numRow(
            'PM3',
            spec: '4',
            cellMin: const [null, 8800, null],
            cellMax: const [6200, 9200, null],
            fixedOkCellIndexes: const [2],
            extraSpec:
                'Emissivity 0.681 Wafer: 9000±200 / High Emissivity(ex1) Wafer: ≤6200',
            pmIndex: 2,
          ),
          _numRow(
            'PM3',
            spec: '5',
            cellMin: const [null, 8800, null],
            cellMax: const [6200, 9200, null],
            fixedOkCellIndexes: const [2],
            extraSpec:
                'Emissivity 0.681 Wafer: 9000±200 / High Emissivity(ex1) Wafer: ≤6200',
            pmIndex: 2,
          ),
        ],
      ),
      _tableItem(
        id: 'rtp_2_18_lamp_pyro_zone',
        order: 37,
        title: '2.21 Lamp Check',
        // 요청: 좌측 목록에 표시되는 shortTitle이 title("2.18 Lamp Check")과
        // 다르게 "Lamp-Pyro Zone"으로 남아있어 혼동을 준다는 지적에 따라
        // title과 통일한다.
        shortTitle: 'Lamp Check',
        description:
            '설명) Manual Power 12%인가. Pyrometer별 담당 Zone의 Lamp 점등(OK/NG) 확인.',
        specColumnHeader: 'Zone',
        // 원본: Pyro_1/2/3/5/7 (4,6 없음) + 각 Pyrometer가 담당하는 Zone 번호.
        rows: [
          _okRow('Pyro_1', 'Zn1,Zn2,Zn3'),
          _okRow('Pyro_2', 'Zn4,Zn5,Zn6'),
          _okRow('Pyro_3', 'Zn7,Zn8'),
          _okRow('Pyro_5', 'Zn9,Zn10,Zn11'),
          _okRow('Pyro_7', 'Zn12,Zn13,Zn14,Zn15,Zn16,Zn17'),
        ],
      ),
      _tableItem(
        id: 'rtp_2_18_lamp_watt',
        order: 38,
        title: '2.21 Lamp Check - Watt/수량/Lot',
        shortTitle: 'Lamp Watt/Lot',
        hideSpecColumn: true,
        footnote: '※ RTS전용 설비 : 615W, 수량 290ea / ISSG전용 설비 : 730W, 수량 290ea',
        // 요청: Watt/Generation/수량은 PM1~3이 대부분 동일한 값이므로
        // 첫 컬럼 입력 후 버튼 한 번으로 나머지 컬럼에 일괄 적용
        // (bulkFillRow). Lot Number/개수 확인은 내용이 길어 팝업 대신 표
        // 안에서 바로 여러 줄 입력 가능하도록 인라인 편집(inlineTextEdit).
        rows: [
          _textRow('Watt Check [W]', '', true, false),
          _textRow('Generation Check [G]', '', true, false),
          _textRow('수량 확인', '', true, false),
          _textRow('Lot Number/개수 확인', '', false, true),
        ],
      ),
      _tableItem(
        id: 'rtp_2_19_mux_power',
        order: 39,
        title: '2.22 Mux Board Power Set Check',
        shortTitle: 'Mux Power',
        description: 'Lamp Power 13% 인가',
        // 요청: "Power Control Board" 참고사진 안내 행 삭제(실제 점검 항목이
        // 아니므로 제거). _removeMaglevStatorScbRows()가 기존 세션에서도
        // 동일 라벨 행을 제거한다.
        // 버그 수정(제보: "Mux Board Power Set Check 참고 사진 누락"): 위
        // 더미 행을 제거하면서 원본 문서의 "Power Control Boards
        // Information" 참고 사진까지 함께 사라졌다. 항목 레벨
        // referenceImageUrls로 사진을 복원(lprr_2_19_mux_power는 이 템플릿을
        // copyWith로 상속하므로 함께 반영됨).
        referenceImageUrls: const [
          'assets/reference/mux_power_control_boards.jpg',
        ],
        referenceImageLabels: const ['Power Control Boards Information'],
        rows: [_okRow('XRMS DROP', '≥0.970'), _okRow('XRMS Hunting', '≤0.030')],
      ),
      _tableItem(
        id: 'rtp_2_20_h2_detector',
        order: 40,
        title: '2.23 H2 Detector Check',
        shortTitle: 'H2 Detector',
        rows: [
          _okRow('Alarm Test', 'Alarm 유/무'),
          _okRow('Alarm Set point', '120ppm'),
        ],
      ),
      _tableItem(
        id: 'rtp_2_21_efem_fluorescent',
        order: 41,
        title: '2.24 EFEM 형광등 Type 확인',
        shortTitle: 'EFEM 형광등',
        columns: const ['결과'],
        rows: [_okRow('EFEM 내부 형광등 색상', 'YELLOW : 300~380LUX 준수')],
        // 요청("표 아래에 보면 빨간 박스 이거도 없애줘"): "형광등 | 사진
        // 참조 | -" 비활성 더미 행을 표에서 제거하되, 하단 참고 사진은
        // item-level referenceImageUrls로 이전해 그대로 유지한다.
        referenceImageLabels: const ['형광등'],
        referenceImageUrls: const ['assets/reference/efem_fluorescent.jpg'],
      ),
      _tableItem(
        id: 'rtp_2_22_tm_robot_sn',
        order: 42,
        title: '2.25 TM & Robot Serial Number',
        shortTitle: 'TM/Robot S/N',
        columns: const ['P/N', 'S/N'],
        hideSpecColumn: true,
        rows: [
          _textRow('EFEM Serial Number(Brooks)'),
          _textRow('TM Serial Number(Brooks)'),
          _textRow('ATM Robot Serial Number(Brooks)'),
          _textRow('TM Robot Serial Number(Brooks)'),
          _textRow('TM APC Valve(MKS)'),
        ],
      ),
      _tableItem(
        id: 'rtp_2_25a_t3bi_param',
        order: 43,
        title: '2.26 TM T3BI Parameter Check',
        shortTitle: 'TM T3BI Param',
        rows: [
          _okRow('T3BI Lead', 'Set 값: 10'),
          _okRow('T3BI Gain', 'Set 값: 100'),
        ],
      ),
      _tableItem(
        id: 'rtp_2_23_loadport',
        order: 44,
        title: '2.27 Load Port 동작 Check',
        shortTitle: 'Load Port',
        columns: const ['LP1', 'LP2', 'LP3'],
        rows: [
          _numRow(
            'FOUP Door Opening time(Mapping 포함)',
            spec: '≤20sec',
            max: 20,
            unit: 'sec',
          ),
          _numRow(
            'FOUP Door Closing time',
            spec: '≤10sec',
            max: 10,
            unit: 'sec',
          ),
          _okRow('FOUP Present sensor', 'On/Off'),
        ],
      ),
      _tableItem(
        id: 'rtp_2_24_teaching_atm',
        order: 45,
        title: '2.28 Teaching Data - Brooks Robot (ATM)',
        shortTitle: 'Teaching ATM',
        description: 'Module 별 Z-Axis / Y / X Teaching 값',
        columns: const ['Z-Axis', 'Y', 'X'],
        hideSpecColumn: true,
        rows: [
          _textRow('CM1'),
          _textRow('CM2'),
          _textRow('CM3'),
          _textRow('Aligner'),
          _textRow('LLA'),
          _textRow('LLB'),
        ],
      ),
      _tableItem(
        id: 'rtp_2_24_teaching_tm',
        order: 46,
        title: '2.28 Teaching Data - Brooks Robot (TM)',
        shortTitle: 'Teaching TM',
        description: 'Module/Arm 별 R / T / BTO / Lower Teaching 값',
        columns: const ['R', 'T', 'BTO', 'Lower'],
        hideSpecColumn: true,
        // 요청(전면 수정): PM1/PM2/PM3 Arm 행만 탭으로 묶고, LL A/B Arm
        // 행은 공통(commonRows)으로 항상 표시한다(_mfcSnTabbedBody()와
        // 동일 패턴).
        rows: [
          _textRow('PM1(Position3) A arm', '', false, false, 0),
          _textRow('PM1(Position3) B arm', '', false, false, 0),
          _textRow('PM2(Position4) A arm', '', false, false, 1),
          _textRow('PM2(Position4) B arm', '', false, false, 1),
          _textRow('PM3(Position5) A arm', '', false, false, 2),
          _textRow('PM3(Position5) B arm', '', false, false, 2),
          _textRow('LLA A arm'),
          _textRow('LLA B arm'),
          _textRow('LLB A arm'),
          _textRow('LLB B arm'),
        ],
      ),
      _tableItem(
        id: 'rtp_2_25_signal_tower',
        order: 47,
        title: '2.29 Signal Tower Check (OK / NG)',
        shortTitle: 'Signal Tower',
        columns: const ['결과'],
        rows: [
          _okRow('Buzzer', 'Sound 유/무'),
          _okRow('Color 순서', '빨/흰/녹/파(상부부터)'),
          _okRow('점등 여부 확인', 'On/Off'),
          TableRowTemplate(
            label: 'Half/Bar Type 확인',
            specText: 'Bar(봉)',
            referenceImageUrls: const [
              'assets/reference/signal_tower_half.jpg',
              'assets/reference/signal_tower_bar.jpg',
            ],
            referenceImageLabels: const ['Half', 'Bar'],
          ),
        ],
      ),
      _tableItem(
        id: 'rtp_2_26_slow_rough_valve',
        order: 48,
        title: '2.30 Slow Rough Valve Check',
        shortTitle: 'Slow Rough Valve',
        columns: const ['결과(sec)'],
        rows: [
          _numRow('L/L A', spec: '8sec±2', min: 6, max: 10, unit: 'sec'),
          TableRowTemplate(
            label: 'L/L B',
            specText: '8sec±2',
            cellKind: CellKind.number,
            specMin: 6,
            specMax: 10,
            unit: 'sec',
            referenceImageUrls: const ['assets/reference/rough_valve_nut.jpg'],
          ),
        ],
      ),
      _tableItem(
        id: 'rtp_2_27_gasbox_dp',
        order: 49,
        title: '2.31 Gas Box DP Check',
        shortTitle: 'Gas Box DP',
        columns: const ['결과'],
        // 버그 수정: PM1 Alarm 행과 GUI-Gauge 값 매칭 여부(PM1~3) 행 3개가
        // 누락되어 원본 문서(6개 Check Point)와 달리 PM2/PM3 Alarm 2개만
        // 표시되고 있었다. lr_2_27_gasbox_dp와 동일한 6행 구성으로 복원.
        rows: [
          _okRow('PM1 Alarm 동작 유무', 'Alarm 동작 유무'),
          _okRow('PM2 Alarm 동작 유무', 'Alarm 동작 유무'),
          _okRow('PM3 Alarm 동작 유무', 'Alarm 동작 유무'),
          _okRow('PM1 GUI-Gauge 값 매칭 여부', 'GUI-Gauge 값 매칭 여부'),
          _okRow('PM2 GUI-Gauge 값 매칭 여부', 'GUI-Gauge 값 매칭 여부'),
          _okRow('PM3 GUI-Gauge 값 매칭 여부', 'GUI-Gauge 값 매칭 여부'),
        ],
      ),
      _tableItem(
        id: 'rtp_2_28_processed_sn',
        order: 50,
        title: '2.32 가공품 Serial Number Check',
        shortTitle: '가공품 S/N',
        description: '※ AGI : Adjustable Gas Injector',
        hideSpecColumn: true,
        rows: [
          _textRow('Heater block'),
          _textRow('Chamber'),
          _textRow('Base Plate'),
          _textRow('AGI'),
          _textRow('AGI 번호'),
          _textRow('Clamp Ring'),
        ],
      ),
      _tableItem(
        id: 'rtp_2_29_dsp_firmware',
        order: 51,
        title: '2.33 DSP Firmware Version Check',
        shortTitle: 'DSP Firmware',
        specColumnHeader: 'Firmware Version',
        columns: const ['결과'],
        // 버그 수정("DSP Firmware version 은 OK, NG, N/A로 적혀야 돼"):
        // 원본 문서는 Firmware Version(Spec 열, 기준값 참고용)과 별개로
        // Check Result 열에 OK/NG(/N/A)만 기록한다. 자유 텍스트 입력이
        // 아니라 OK/NG/N/A 중 선택하는 choice 셀로 전환한다.
        rows: [
          _choiceRow('PM1', const ['OK', 'NG', 'N/A'], '33220320.0'),
          _choiceRow('PM2', const ['OK', 'NG', 'N/A'], '33220320.0'),
          _choiceRow('PM3', const ['OK', 'NG', 'N/A'], '33220320.0'),
        ],
      ),
      _tableItem(
        id: 'rtp_2_30_tm_pcw',
        order: 52,
        title: '2.34 TM PCW Flow Check',
        shortTitle: 'TM PCW',
        columns: const ['결과(L)'],
        rows: [_numRow('TM PCW', spec: '12~15L', min: 12, max: 15, unit: 'L')],
      ),
      _tableItem(
        id: 'rtp_2_31_tm_blade',
        order: 53,
        title: '2.35 TM Robot Blade Type',
        shortTitle: 'TM Blade Type',
        columns: const ['결과'],
        rows: [
          _choiceRow('Quartz Blade', const ['I', 'Fork'], 'I or Fork'),
        ],
      ),
      _tableItem(
        id: 'rtp_2_32_loadlock_shelf',
        order: 54,
        title: '2.36 Load Lock Shelf Type',
        shortTitle: 'L/L Shelf Type',
        footnote: '• RTS : Original\n• ISSG : Point Contact',
        columns: const ['결과'],
        rows: [
          _choiceRow('Load Lock A', const [
            'Original',
            'Point Contact',
          ], 'Original/Point Contact'),
          _choiceRow('Load Lock B', const [
            'Original',
            'Point Contact',
          ], 'Original/Point Contact'),
        ],
      ),
      _tableItem(
        id: 'rtp_2_33_loadlock_vent',
        order: 55,
        title: '2.37 Load Lock Vent Valve Orifice 장착 여부 (Only ISSG)',
        shortTitle: 'L/L Vent Orifice',
        description: '※ N2 Main 압력 24.7 psig',
        columns: const ['결과'],
        rows: [
          _okRow('Load Lock A', 'Slow 0.5Ø, Fast 1.0Ø'),
          _okRow('Load Lock B', 'Slow 0.5Ø, Fast 1.0Ø'),
          _okRow('Load Lock A N2 Flow', 'Slow 4±0.2slm / Fast 10±0.2slm'),
          _okRow('Load Lock B N2 Flow', 'Slow 4±0.2slm / Fast 10±0.2slm'),
        ],
      ),
      _tableItem(
        id: 'rtp_2_34_maglev_cover',
        order: 56,
        title: '2.38 Maglev Controller 아크릴 Cover 적용',
        shortTitle: 'Maglev Cover',
        rows: [
          TableRowTemplate(
            label: 'Maglev Controller 아크릴 Cover 적용',
            specText: '적용 유/무',
            referenceImageUrls: const [
              'assets/reference/maglev_controller_cover.jpg',
            ],
          ),
        ],
      ),
      _tableItem(
        id: 'rtp_2_35_tm_wafer_sensor',
        order: 57,
        title: '2.39 TM Wafer Sensor Position Check (Only ISSG)',
        shortTitle: 'TM Wafer Sensor',
        // 요청(원본과 다름, 수정): 예전에 Station별 Left/Right Sensor Num을
        // 실제 입력 가능한 OK/NG·숫자 표로 잘못 만들었던 것을 원복한다.
        // 원본 문서는 검수 표(Check Point/Spec/Check Result)에 "TM Wafer
        // Sensor Position Patch파일 적용" 1행만 있고(Spec: "그림 참조"),
        // Station별 Left/Right Sensor Num 표와 I/Fork Type 다이어그램은
        // 그 아래 "사진 참조)" 섹션에 참고용으로만 배치되어 실제 입력 대상이
        // 아니다. columns를 단일 '결과' 열로 되돌리고, Station 표는 이미지로
        // 만들어 항목 레벨 참고 사진(referenceImageUrls)으로 다이어그램
        // 2장과 함께 표시한다(원본과 동일 순서: Station 표 → I Type → Fork
        // Type).
        columns: const ['결과'],
        rows: [_okRow('TM Wafer Sensor Position Patch파일 적용', '그림 참조')],
        referenceImageUrls: const [
          'assets/reference/tm_wafer_sensor_station_table.jpg',
          'assets/reference/tm_wafer_sensor_position1.jpg',
          'assets/reference/tm_wafer_sensor_position2.jpg',
        ],
        referenceImageLabels: const ['', 'I Type 설정', 'Fork Type 설정'],
      ),
      _tableItem(
        id: 'rtp_2_35a_tm_robot_param',
        order: 58,
        title: '2.40 TM Robot Parameter Check',
        shortTitle: 'TM Robot Param',
        description:
            'Waf_Cen Off SET_CORR 1개 그룹 하에 LLA/LLB/PM1/PM2/PM3 5개 모듈별 '
            '파라미터 값을 확인하세요.',
        columns: const ['LLA', 'LLB', 'PM1', 'PM2', 'PM3'],
        hideSpecColumn: true,
        rows: [
          _textRow('Enable'),
          _textRow('Wa Size'),
          _textRow('AUTO NOTCH'),
          _textRow('CK ON Pick'),
          _textRow('Off SET_CORR'),
          _textRow('Right Sensor'),
          _textRow('Left Sensor'),
          _textRow('LOCATE SENSORS'),
          _textRow('OPEN_EXT'),
        ],
      ),
      _tableItem(
        id: 'rtp_2_36_efem_light_curtain',
        order: 59,
        title: '2.41 EFEM Light Curtain Check (Only 중국向)',
        shortTitle: 'EFEM Light Curtain',
        columns: const ['결과'],
        rows: [
          TableRowTemplate(
            label: 'EFEM Light Curtain 적용',
            specText: '그림 참조',
            referenceImageUrls: const [
              'assets/reference/efem_light_curtain.jpg',
            ],
          ),
        ],
      ),
      _tableItem(
        id: 'rtp_2_36a_o2_analyzer_vv',
        order: 60,
        title: '2.42 O2 Analyzer V/V Check',
        shortTitle: 'O2 Analyzer V/V',
        description:
            '설비 내 모든 Valve Gas Flow 방향 확인 必 - O2 Analyzer 방향으로 Gas가 '
            'Flow 되도록 화살표 방향 확인',
        rows: [_okRow('V/V 방향 확인', '사진 참조')],
        referenceImageUrls: const ['assets/reference/o2_analyzer_valve.jpg'],
      ),
      _tableItem(
        id: 'rtp_3_1_sw_ctc',
        order: 61,
        title: 'PART III S/W Check (1) - CTC 설정',
        shortTitle: 'S/W CTC 설정',
        hideSpecColumn: true,
        columns: const ['결과'],
        rows: [
          _okRow('1. 방화벽 해제'),
          _okRow('2. 가상드라이버 설정'),
          _okRow('3. Host 연결 테스트'),
          _okRow('4. Pump 통신 테스트'),
          _okRow('5. FFU 동작 확인'),
          _okRow('6. Signal Tower 설치'),
          _okRow('7. Touch Screen 테스트'),
          _okRow('8. Device Net 통신 테스트'),
          _okRow('9. PIO 신호 테스트'),
          _okRow('10. MS Office 설치'),
          _okRow('11. Chamber Interlock 설정'),
          _okRow('12. Easycluster engine update'),
          _okRow('13. CTC Scheduler option 변경'),
          _okRow('14. CTC Config 항목 변경'),
          _okRow('15. LP의 MID읽기 Format을 ASCII로 설정'),
          _okRow('16. FTP Server 설치'),
          _okRow('17. Zlib1.dll 파일 복사'),
          _okRow('18. 프로그램 version 및 patch list 확인'),
          _okRow('19. 프로그램 Back up'),
          _okRow('20. HDD 이미지 백업'),
        ],
      ),
      _tableItem(
        id: 'rtp_3_2_sw_process',
        order: 62,
        title: 'PART III S/W Check (2) - Process PM 설정',
        shortTitle: 'S/W Process 설정',
        hideSpecColumn: true,
        rows: [
          _okRow('1. Process 시간 검증'),
          _okRow('2. 컴퓨터 이름 설정'),
          _okRow('3. 방화벽 해제'),
          _okRow('4. Device Net 통신 테스트'),
          _okRow('5. Easycluster Runtime License'),
          _okRow('6. Pin up sensor 설정'),
          _okRow('7. K-Maglev 프로그램 설치'),
          _okRow('8. 프로그램 Back up'),
          _okRow('9. HDD 이미지 Back up'),
          _okRow('10. Opti-Temp/NTM program version 저장 여부 확인'),
          _okRow('11. Anti-Virus Inspection'),
          _okRow('12. Software Set-Up Program Check'),
        ],
      ),
      _tableItem(
        id: 'rtp_4_1_hot_cycle',
        order: 63,
        title: '4.1 Hot Cycle Test (100 wafers / Chamber)',
        shortTitle: 'Hot Cycle Test',
        // 버그 수정: lr_4_1_hot_cycle과 동일한 PM 접두어 중복 문제.
        // columns(PM1/PM2/PM3)가 이미 열을 나누므로 행 라벨에서 PM
        // 접두어를 제거하고 공통 Check Point 5행으로 축소.
        // 버그 수정(제보: "AP24B Position 행 제목이 빠져있다"): 원본
        // 문서(VAC_LPRR/CXMT)에는 Heater Pressure와 Hot Cycle Wafer
        // 사이에 "T3B Position(Soak:34~38%)" 측정값 열이 하나 더 있었는데
        // 누락되어 있었음.
        rows: [
          _textRow('Recipe', '1000℃ 30S'),
          _numRow(
            'Heater Pressure(Soak : 3~5Torr)',
            spec: '3~5Torr',
            min: 3,
            max: 5,
            unit: 'Torr',
          ),
          _numRow(
            'T3B Position(Soak:34~38%)',
            spec: '34~38%',
            min: 34,
            max: 38,
            unit: '%',
          ),
          _numRow('Hot Cycle Wafer', spec: '100매', min: 100, unit: '매'),
          _okRow('Error 발생 유/무', '무'),
        ],
      ),
      _tableItem(
        id: 'rtp_4_2_rto_profile',
        order: 64,
        title: '4.2 RTO Profile (Zero Offset)',
        shortTitle: 'RTO Profile',
        description: 'PM1, PM2, PM3 RTO Profile (그래프 참조)',
        columns: const ['결과'],
        rows: [
          TableRowTemplate(
            label: 'RTO Profile 확인',
            specText: '그래프 참조',
            referenceImageUrls: const [
              'assets/reference/rto_matching_chart.jpg',
            ],
            graphInput: true,
          ),
        ],
      ),
      _tableItem(
        id: 'rtp_4_3_edge_ring_seasoning',
        order: 65,
        title: '4.3 Edge Ring RTO Seasoning',
        shortTitle: 'Edge Ring Seasoning',
        columns: const ['결과'],
        rows: [
          _numRow('CH#A', spec: '>20매', min: 20, unit: '매'),
          _numRow('CH#B', spec: '>20매', min: 20, unit: '매'),
          _numRow('CH#C', spec: '>20매', min: 20, unit: '매'),
          _choiceRow('CH#A', const ['K', 'W'], 'Type (K or W)'),
          _choiceRow('CH#B', const ['K', 'W'], 'Type (K or W)'),
          _choiceRow('CH#C', const ['K', 'W'], 'Type (K or W)'),
        ],
      ),
      // v60: 실제 양산 두께값(113Å/64Å/50Å/35Å/24.5Å, 기존 100Å/61Å/50Å/
      // 40Å/18Å에서 갱신)으로 교체. 113Å(Flat RTO Tuning)은 이미지 참조
      // 결과 상하한 1Å 이내(±0.5Å)로 들어와야 하므로 graphDefaultTolerance
      // 기본값을 채워 넣고, 나머지 4개는 상하한 없이 데이터만 입력하되
      // 필요시 검사자가 직접 상하한을 입력하면 그래프에 표시되게 한다
      // (graphDefaultTolerance=null → 입력 전까지 상하한선 숨김).
      _tableItem(
        id: 'rtp_4_4_process_profile',
        order: 66,
        title: '4.4 Process Profile Check',
        shortTitle: 'Process Profile',
        description: 'Profile 명칭 및 수량은 고객사 사양에 맞게 수정할 것. (PM1, PM2, PM3)',
        columns: const ['결과'],
        rows: [
          TableRowTemplate(
            label: '113Å Profile',
            specText: 'PM1,PM2,PM3',
            graphInput: true,
            graphTargetValue: 113,
            graphDefaultTolerance: 0.5,
            graphTitle: 'PM1,2,3_113Å Flat RTO',
          ),
          TableRowTemplate(
            label: '64Å Profile',
            specText: 'PM1,PM2,PM3',
            graphInput: true,
            graphTargetValue: 64,
            graphTitle: '64Å Target',
          ),
          TableRowTemplate(
            label: '50Å Profile',
            specText: 'PM1,PM2,PM3',
            graphInput: true,
            graphTargetValue: 50,
            graphTitle: '50Å Target',
          ),
          TableRowTemplate(
            label: '35Å Profile',
            specText: 'PM1,PM2,PM3',
            graphInput: true,
            graphTargetValue: 35,
            graphTitle: '35Å Target',
          ),
          TableRowTemplate(
            label: '24.5Å Profile',
            specText: 'PM1,PM2,PM3',
            graphInput: true,
            graphTargetValue: 24.5,
            graphTitle: '24.5Å Target',
          ),
        ],
      ),
      _tableItem(
        id: 'rtp_4_5_particle_management',
        order: 67,
        title: '4.5 Particle Management Action',
        shortTitle: 'Particle Mgmt',
        // 버그 수정(제보: "원본 보면 옆에 설명 엄청 많은데 설명이 다 지워져
        // 있다"): hideSpecColumn:true로 인해 숨겨져 있던 상세 설명(specText)
        // 을 복원하고 Spec 열 폭을 넓힌다.
        specColumnScale: 3.0,
        rows: [
          _okRow(
            '1. Back Bone 반입 시 Cleaning 진행',
            'TM Lid, L/L, FM 내부 N2 Blow 및 Cleaning 진행',
          ),
          _okRow(
            '2. Utility Gas Line N2 Purge 진행',
            'Main Utility Gas Valve Open (5분)',
          ),
          _okRow(
            '3. Utility Gas Line N2 Filter 적용',
            'Filter 적용(PM,TM) + Filter N2 Gun Purge(1분)',
          ),
          _okRow(
            '4. 장비 Process Gas Line 체결 전 N2 Purge 진행',
            'VAC: RTS,MEB 9종/LPRR 8종, ATM: MP 14종/LPO 15종',
          ),
          _okRow(
            '5. Lift Pin Module 조립 전 Cleaning',
            'Guide shaft/Clamp nut/Magnet Tube/중공볼트/Guide bush/Magnet',
          ),
          _okRow('6. 장비 Clean Booth 적용', 'Clean Booth 적용 시점 확인'),
          _okRow(
            '7. Clean Room, Clean Booth Class 관리',
            'Clean Room 3000 Class, Clean Booth 100 Class 확인',
          ),
          _okRow(
            '8. 장비 Set-up 시 Cleaning',
            'Function Test/Robot Teaching 진행 시 내부 Cleaning',
          ),
          _okRow(
            '9. Load Lock Partition Check',
            'Wafer Up/Down 5회+Vent/Pumping 10회+Gate Valve 5회 후 Particle 측정',
          ),
          _okRow(
            '10. Particle Test 전 Cycle Purge 진행',
            'System/수동 Cycle Purge 총 12시간',
          ),
          _okRow(
            '11. 출하 전 장비 및 Process Kit Cleaning',
            'Process Kit 해체/Cleaning, Chamber 내부 N2 Gun Purge, 투명 랩 적용 등',
          ),
        ],
      ),
      _tableItem(
        id: 'rtp_4_6_particle_test',
        order: 68,
        title: '4.6 Particle Test (Clean Booth 적용, FFU 미가동)',
        shortTitle: 'Particle Test',
        description: '각 Particle Size에서 <100EA, 각 PM Particle total < 200EA',
        columns: const ['결과'],
        rows: [
          _numRow('PM1 0.060~0.090㎛', spec: '<100EA', max: 100, unit: 'EA'),
          _numRow('PM1 0.090~0.200㎛', spec: '<100EA', max: 100, unit: 'EA'),
          _numRow('PM1 0.200이상㎛', spec: '<100EA', max: 100, unit: 'EA'),
          _numRow('PM2 0.060~0.090㎛', spec: '<100EA', max: 100, unit: 'EA'),
          _numRow('PM2 0.090~0.200㎛', spec: '<100EA', max: 100, unit: 'EA'),
          _numRow('PM2 0.200이상㎛', spec: '<100EA', max: 100, unit: 'EA'),
          _numRow('PM3 0.060~0.090㎛', spec: '<100EA', max: 100, unit: 'EA'),
          _numRow('PM3 0.090~0.200㎛', spec: '<100EA', max: 100, unit: 'EA'),
          _numRow('PM3 0.200이상㎛', spec: '<100EA', max: 100, unit: 'EA'),
        ],
      ),
      // 요청(스크롤 제거): 원본 1개 항목(427개 Check Point)을 그룹 단위로
      // 쪼개 "WIRE CONNECTION CHECK(1)"/"(2)" 두 개의 검사 항목으로 분리.
      _tableItem(
        id: 'rtp_5_wire_connection_check_1',
        order: 69,
        title: 'WIRE CONNECTION CHECK (1)',
        shortTitle: 'Wire Connection Check (1)',
        rows: _wireConnectionCheckRows(part: 1),
      ),
      _tableItem(
        id: 'rtp_5_wire_connection_check_2',
        order: 70,
        title: 'WIRE CONNECTION CHECK (2)',
        shortTitle: 'Wire Connection Check (2)',
        rows: _wireConnectionCheckRows(part: 2),
      ),
      _tableItem(
        id: 'rtp_6_elec_setting_jumper',
        order: 71,
        title: 'ELEC SETTING / JUMPER CONNECTOR CHECK',
        shortTitle: 'ELEC Setting/Jumper',
        // 버그 수정(v61): 원본 문서는 Check Result가 PM1/PM2/PM3 3개 열로
        // 구분되어 각각 독립적으로 OK/NG를 판정하는데, 예전 코드는
        // columns를 단일 열(['설정값/결과'])로 잘못 지정해 PM 구분이 사라져
        // 있었다. 기본값(PM1/PM2/PM3)을 그대로 써도록 columns 지정을 제거.
        rows: _elecSettingJumperRows(),
        // 요청: 표 하단 참고 사진(다이얼 설정/Jumper Connector 사진)이 다른
        // 항목보다 크게 느껴진다는 피드백에 따라 70% 크기로 축소.
        referenceImageScale: 0.7,
      ),
    ];
    // 주의: 원본 문서(CXMT LPRR Inspection Check Sheet)에는 "ESD Label 부착 확인"
    // 항목이 존재하지 않는다 (원본 전체 62페이지 검색 결과 "ESD" 문자열 0건).
    // 따라서 여기서는 commonItems()(ESD Label 공통 항목)를 추가하지 않는다.
    // PART IIIIII (ELEC SETTING / JUMPER CONNECTOR CHECK)는 위 rtp_6_elec_setting_jumper
    // 항목이 이미 원본 내용을 정확히 대표하고 있다.
    items.sort((a, b) => a.order.compareTo(b.order));
    return InspectionTemplateSet(
      id: 'tpl_lprr_cxmt',
      groupId: 'grp_lprr',
      customerId: 'cust_cxmt',
      name: 'LPRR (KORONA RTP-12LPRR) CXMT 검수 양식',
      items: items,
      revisionHistory: _lprrCxmtRevisionHistory(),
    );
  }

  /// LPRR(CXMT, KORONA RTP-12LPRR) 원본 문서 2페이지 History 표(Rev.
  /// E00~E13, 2026.06 기준) 그대로 반영.
  static List<RevisionEntry> _lprrCxmtRevisionHistory() => [
    RevisionEntry(
      revNo: 'Rev. E00',
      content: '채번 방식 변경, History 추가, S/W 검수 항목 추가, 항목 명칭 변경',
      date: '2024.03.26',
      author: '송상현',
    ),
    RevisionEntry(
      revNo: 'Rev. E01',
      content: '[Process Test]측에 Particle Test 항목 추가',
      date: '2024.05.07',
      author: '송상현',
    ),
    RevisionEntry(
      revNo: 'Rev. E02',
      content: 'MKP MFC 유량 개선 작업 여부 확인 항목 추가(CXMT 전용)(2.8항목)',
      date: '2024.11.19',
      author: '송상현',
    ),
    RevisionEntry(
      revNo: 'Rev. E03',
      content: 'MKP MFC 리얼타임 GAS Test 작업 여부 확인 항목 추가 및 Edge Ring 육안 확인 추가',
      date: '2024.12.19',
      author: '소재훈',
    ),
    RevisionEntry(
      revNo: 'Rev. E04',
      content: 'TM T3bI Parameter 확인 작업 추가',
      date: '2025.01.23',
      author: '소재훈',
    ),
    RevisionEntry(
      revNo: 'Rev. E05',
      content: 'Process 항목 內 Cold Cycle 항목 삭제(미실시 항목), Hot Cycle 매수 변경(200 -> 100)',
      date: '2025.02.12',
      author: '송상현',
    ),
    RevisionEntry(
      revNo: 'Rev. E06',
      content: '2.39 TM Robot Parameter Check 추가',
      date: '2025.03.19',
      author: '소재훈',
    ),
    RevisionEntry(
      revNo: 'Rev. E07',
      content: '2.39 TM Robot Parameter Check 내부 Ref. 값 입력 Update',
      date: '2025.03.21',
      author: '정원우',
    ),
    RevisionEntry(
      revNo: 'Rev. E08',
      content:
          'Particle Management Action (4.5 신규 항목 추가) / Particle Test: Clean Booth 적용 명시, SPEC 추가 (4.6 내용 수정)',
      date: '2025.05.27',
      author: '정원우',
    ),
    RevisionEntry(
      revNo: 'Rev. E09',
      content:
          '품질팀 Double Check 6항목 검수 확인란 추가 (Maglev Cal., BlackBody Cal., Robot Teaching, Response Cal., RTO, Hot Cycle)',
      date: '2025.06.19',
      author: '정원우',
    ),
    RevisionEntry(
      revNo: 'Rev. E10',
      content: '4.5 Particle Management Actions 11번 항목: Particle 방지 목적 Cleaning 상세 작업 추가',
      date: '2025.09.08',
      author: '정원우',
    ),
    RevisionEntry(
      revNo: 'Rev. E11',
      content: '2.4 Regulator Leak Check 항목 추가 / 기존 항목 순번 조정',
      date: '2026.02.02',
      author: '정원우',
    ),
    RevisionEntry(
      revNo: 'Rev. E12',
      content: '2.2 He Leak Spec 추가/기존 항목 강화',
      date: '2026.04.02',
      author: '소재훈',
    ),
    RevisionEntry(
      revNo: 'Rev. E13',
      content: '2.18 Response Calibration Check Emissivity 최종 측정 항목 추가',
      date: '2026.06.04',
      author: '정원우',
    ),
  ];

  static InspectionTemplateSet lprrTemplateSet() {
    // rtpTemplateSet()(LPRR_CXMT 전용양식)을 베이스로, CXMT 전용 3항목(Gas Rear
    // Time Flow Test/MFC 유량 매칭 여부 확인/TM T3BI Parameter Check)을 제외하고
    // 번호를 재부여한 LPRR 공통양식(신규). 각 항목 내용(rows 등)은 CXMT와 100%
    // 동일하므로 copyWith로 id/order/title만 교체하여 재사용한다.
    final rtp = {for (final t in rtpTemplateSet().items) t.id: t};
    final items = <InspectionItemTemplate>[
      rtp['rtp_1_1_sticker']!.copyWith(id: 'lprr_1_1_sticker', order: 1),
      rtp['rtp_1_2_imark']!.copyWith(id: 'lprr_1_2_imark', order: 2),
      rtp['rtp_1_3_cover']!.copyWith(id: 'lprr_1_3_cover', order: 3),
      rtp['rtp_1_4_paint']!.copyWith(id: 'lprr_1_4_paint', order: 4),
      rtp['rtp_1_5_label']!.copyWith(id: 'lprr_1_5_label', order: 5),
      rtp['rtp_1_6_cable']!.copyWith(id: 'lprr_1_6_cable', order: 6),
      rtp['rtp_1_7_processkit']!.copyWith(id: 'lprr_1_7_processkit', order: 7),
      rtp['rtp_1_8_heaterblock']!.copyWith(
        id: 'lprr_1_8_heaterblock',
        order: 8,
      ),
      rtp['rtp_1_9_clampring']!.copyWith(id: 'lprr_1_9_clampring', order: 9),
      rtp['rtp_1_10_lamp']!.copyWith(id: 'lprr_1_10_lamp', order: 10),
      rtp['rtp_1_11_photo5d']!.copyWith(id: 'lprr_1_11_photo5d', order: 11),
      rtp['rtp_2_1_pressure']!.copyWith(id: 'lprr_2_1_pressure', order: 12),
      rtp['rtp_2_2_heleak']!.copyWith(id: 'lprr_2_2_heleak', order: 13),
      rtp['rtp_2_3_pmgasboxleak']!.copyWith(
        id: 'lprr_2_3_pmgasboxleak',
        order: 14,
      ),
      rtp['rtp_2_4_regulator_leak']!.copyWith(
        id: 'lprr_2_4_regulator_leak',
        order: 15,
      ),
      rtp['rtp_2_4_tmll']!.copyWith(id: 'lprr_2_4_tmll', order: 16),
      rtp['rtp_2_5_gasflow']!.copyWith(id: 'lprr_2_5_gasflow', order: 17),
      rtp['rtp_2_6_mfc_sn']!.copyWith(
        id: 'lprr_2_6_mfc_sn',
        order: 18,
        title: '2.7 MFC Serial Number Check',
      ),
      rtp['rtp_2_7_pcw_gn2']!.copyWith(
        id: 'lprr_2_7_pcw_gn2',
        order: 19,
        title: '2.8 PCW / GN2 Turn-On & Flowrate Check',
      ),
      rtp['rtp_2_8_lifter']!.copyWith(
        id: 'lprr_2_8_lifter',
        order: 20,
        title: '2.9 Wafer Lifter Up/Down Test',
      ),
      // [수정] 이전에는 rtp['rtp_2_9_orifice']!.copyWith(...)로 RTP의 4행
      // (Maglev Purge/Gas Injector/Heater Exhaust/O2 Analyzer) 템플릿과
      // 사진을 그대로 복사해 썼으나, LPRR 전용 원본 PDF("VAC_LPRR 복사.pdf"
      // 26페이지)를 직접 대조한 결과 LPRR의 Orifice 섹션은 Maglev Purge,
      // Heater Exhaust 2행만 존재함(Gas Injector, O2 Analyzer 항목 자체가
      // 없음). LPRR 전용 사진 2장을 사용하는 독립 템플릿으로 교체한다.
      _tableItem(
        id: 'lprr_2_9_orifice',
        order: 21,
        title: '2.10 Orifice 적용 유무 확인',
        shortTitle: 'Orifice',
        rows: [
          TableRowTemplate(
            label: 'Maglev Purge',
            specText: 'Φ0.3 / 2ea',
            referenceImageUrls: const [
              'assets/reference/orifice_lprr_maglev_purge.png',
            ],
          ),
          TableRowTemplate(
            label: 'Heater Exhaust',
            specText: 'Φ2 / 2ea',
            referenceImageUrls: const [
              'assets/reference/orifice_lprr_heater_exhaust.png',
            ],
          ),
        ],
      ),
      rtp['rtp_2_10_apc_sn']!.copyWith(
        id: 'lprr_2_10_apc_sn',
        order: 22,
        title: '2.11 APC Serial Number Check',
      ),
      rtp['rtp_2_11_maglev']!.copyWith(
        id: 'lprr_2_11_maglev',
        order: 23,
        title: '2.12 K-Maglev Check (1) - 기본 항목',
      ),
      rtp['rtp_2_11a_maglev_gain_check']!.copyWith(
        id: 'lprr_2_11a_maglev_gain_check',
        order: 24,
        title: '2.12 K-Maglev Check (2) - Maglev 부상 Gain Check',
      ),
      rtp['rtp_2_11b_maglev_motor_gain']!.copyWith(
        id: 'lprr_2_11b_maglev_motor_gain',
        order: 25,
        title: '2.12 K-Maglev Check (3) - Maglev Motor Gain Check',
      ),
      rtp['rtp_2_11c_maglev_hall_optimize']!.copyWith(
        id: 'lprr_2_11c_maglev_hall_optimize',
        order: 26,
        title: '2.12 K-Maglev Check (4) - Maglev Hall Optimize Option Check',
      ),
      rtp['rtp_2_11d_maglev_xyz_sensor']!.copyWith(
        id: 'lprr_2_11d_maglev_xyz_sensor',
        order: 27,
        title: '2.12 K-Maglev Check (5) - Maglev X,Y,Z Sensor Check',
      ),
      rtp['rtp_2_11e_maglev_param_setting']!.copyWith(
        id: 'lprr_2_11e_maglev_param_setting',
        order: 28,
        title: '2.12 K-Maglev Check (6) - Parameter Setting Check',
      ),
      rtp['rtp_2_12_baseplate']!.copyWith(
        id: 'lprr_2_12_baseplate',
        order: 29,
        title: '2.13 Base Plate ~ Wafer 높이 확인',
      ),
      rtp['rtp_2_13_pyro_setting']!.copyWith(
        id: 'lprr_2_13_pyro_setting',
        order: 30,
        title: '2.14 Pyrometer Setting Check (OK / NG)',
      ),
      rtp['rtp_2_14_pyro_sn']!.copyWith(
        id: 'lprr_2_14_pyro_sn',
        order: 31,
        title: '2.15 Pyrometer Serial Number Check',
      ),
      rtp['rtp_2_15_blackbody']!.copyWith(
        id: 'lprr_2_15_blackbody',
        order: 32,
        title: '2.16 Black Body Calibration Check',
      ),
      rtp['rtp_2_16_response_cal']!.copyWith(
        id: 'lprr_2_16_response_cal',
        order: 33,
        title: '2.17 Response Calibration Check',
      ),
      rtp['rtp_2_17_reflection']!.copyWith(
        id: 'lprr_2_17_reflection',
        order: 34,
        title: '2.18 Reflection Check',
      ),
      rtp['rtp_2_18_lamp_pyro_zone']!.copyWith(
        id: 'lprr_2_18_lamp_pyro_zone',
        order: 35,
        title: '2.19 Lamp Check',
      ),
      rtp['rtp_2_18_lamp_watt']!.copyWith(
        id: 'lprr_2_18_lamp_watt',
        order: 36,
        title: '2.19 Lamp Check - Watt/수량/Lot',
      ),
      rtp['rtp_2_19_mux_power']!.copyWith(
        id: 'lprr_2_19_mux_power',
        order: 37,
        title: '2.20 Mux Board Power Set Check',
      ),
      rtp['rtp_2_20_h2_detector']!.copyWith(
        id: 'lprr_2_20_h2_detector',
        order: 38,
        title: '2.21 H2 Detector Check',
      ),
      rtp['rtp_2_21_efem_fluorescent']!.copyWith(
        id: 'lprr_2_21_efem_fluorescent',
        order: 39,
        title: '2.22 EFEM 형광등 Type 확인',
      ),
      rtp['rtp_2_22_tm_robot_sn']!.copyWith(
        id: 'lprr_2_22_tm_robot_sn',
        order: 40,
        title: '2.23 TM & Robot Serial Number',
      ),
      rtp['rtp_2_23_loadport']!.copyWith(
        id: 'lprr_2_23_loadport',
        order: 41,
        title: '2.24 Load Port 동작 Check',
      ),
      rtp['rtp_2_24_teaching_atm']!.copyWith(
        id: 'lprr_2_24_teaching_atm',
        order: 42,
        title: '2.25 Teaching Data - Brooks Robot (ATM)',
      ),
      rtp['rtp_2_24_teaching_tm']!.copyWith(
        id: 'lprr_2_24_teaching_tm',
        order: 43,
        title: '2.25 Teaching Data - Brooks Robot (TM)',
      ),
      rtp['rtp_2_25_signal_tower']!.copyWith(
        id: 'lprr_2_25_signal_tower',
        order: 44,
        title: '2.26 Signal Tower Check (OK / NG)',
      ),
      rtp['rtp_2_26_slow_rough_valve']!.copyWith(
        id: 'lprr_2_26_slow_rough_valve',
        order: 45,
        title: '2.27 Slow Rough Valve Check',
      ),
      rtp['rtp_2_27_gasbox_dp']!.copyWith(
        id: 'lprr_2_27_gasbox_dp',
        order: 46,
        title: '2.28 Gas Box DP Check',
      ),
      rtp['rtp_2_28_processed_sn']!.copyWith(
        id: 'lprr_2_28_processed_sn',
        order: 47,
        title: '2.29 가공품 Serial Number Check',
      ),
      rtp['rtp_2_29_dsp_firmware']!.copyWith(
        id: 'lprr_2_29_dsp_firmware',
        order: 48,
        title: '2.30 DSP Firmware Version Check',
      ),
      rtp['rtp_2_30_tm_pcw']!.copyWith(
        id: 'lprr_2_30_tm_pcw',
        order: 49,
        title: '2.31 TM PCW Flow Check',
      ),
      rtp['rtp_2_31_tm_blade']!.copyWith(
        id: 'lprr_2_31_tm_blade',
        order: 50,
        title: '2.32 TM Robot Blade Type',
      ),
      rtp['rtp_2_32_loadlock_shelf']!.copyWith(
        id: 'lprr_2_32_loadlock_shelf',
        order: 51,
        title: '2.33 Load Lock Shelf Type',
      ),
      rtp['rtp_2_33_loadlock_vent']!.copyWith(
        id: 'lprr_2_33_loadlock_vent',
        order: 52,
        title: '2.34 Load Lock Vent Valve Orifice 장착 여부 (Only ISSG)',
      ),
      rtp['rtp_2_34_maglev_cover']!.copyWith(
        id: 'lprr_2_34_maglev_cover',
        order: 53,
        title: '2.35 Maglev Controller 아크릴 Cover 적용',
      ),
      rtp['rtp_2_35_tm_wafer_sensor']!.copyWith(
        id: 'lprr_2_35_tm_wafer_sensor',
        order: 54,
        title: '2.36 TM Wafer Sensor Position Check (Only ISSG)',
      ),
      rtp['rtp_2_35a_tm_robot_param']!.copyWith(
        id: 'lprr_2_35a_tm_robot_param',
        order: 55,
        title: '2.37 TM Robot Parameter Check',
      ),
      rtp['rtp_2_36_efem_light_curtain']!.copyWith(
        id: 'lprr_2_36_efem_light_curtain',
        order: 56,
        title: '2.38 EFEM Light Curtain Check (Only 중국向)',
      ),
      rtp['rtp_2_36a_o2_analyzer_vv']!.copyWith(
        id: 'lprr_2_36a_o2_analyzer_vv',
        order: 57,
        title: '2.39 O2 Analyzer V/V Check',
      ),
      rtp['rtp_3_1_sw_ctc']!.copyWith(id: 'lprr_3_1_sw_ctc', order: 58),
      rtp['rtp_3_2_sw_process']!.copyWith(id: 'lprr_3_2_sw_process', order: 59),
      rtp['rtp_4_1_hot_cycle']!.copyWith(id: 'lprr_4_1_hot_cycle', order: 60),
      rtp['rtp_4_2_rto_profile']!.copyWith(
        id: 'lprr_4_2_rto_profile',
        order: 61,
      ),
      rtp['rtp_4_3_edge_ring_seasoning']!.copyWith(
        id: 'lprr_4_3_edge_ring_seasoning',
        order: 62,
      ),
      rtp['rtp_4_4_process_profile']!.copyWith(
        id: 'lprr_4_4_process_profile',
        order: 63,
      ),
      rtp['rtp_4_5_particle_management']!.copyWith(
        id: 'lprr_4_5_particle_management',
        order: 64,
      ),
      rtp['rtp_4_6_particle_test']!.copyWith(
        id: 'lprr_4_6_particle_test',
        order: 65,
      ),
      rtp['rtp_5_wire_connection_check_1']!.copyWith(
        id: 'lprr_5_wire_connection_check_1',
        order: 66,
      ),
      rtp['rtp_5_wire_connection_check_2']!.copyWith(
        id: 'lprr_5_wire_connection_check_2',
        order: 67,
      ),
      rtp['rtp_6_elec_setting_jumper']!.copyWith(
        id: 'lprr_6_elec_setting_jumper',
        order: 68,
      ),
    ];
    items.sort((a, b) => a.order.compareTo(b.order));
    return InspectionTemplateSet(
      id: 'tpl_lprr',
      groupId: 'grp_lprr',
      name: 'LPRR (KORONA RTP-12LPRR) 검수 양식',
      items: items,
      revisionHistory: _lprrRevisionHistory(),
    );
  }

  /// LPRR(공통, KORONA RTP-12LPRR) 원본 문서 2페이지 History 표(Rev.
  /// E00~E13, 2026.06 기준) 그대로 반영.
  static List<RevisionEntry> _lprrRevisionHistory() => [
    RevisionEntry(
      revNo: 'Rev. E00',
      content: '채번 방식 변경, History 추가, S/W 검수 항목 추가, 항목 명칭 변경',
      date: '2024.03.26',
      author: '송상현',
    ),
    RevisionEntry(
      revNo: 'Rev. E01',
      content: '[Process Test]측에 Particle Test 항목 추가',
      date: '2024.05.07',
      author: '송상현',
    ),
    RevisionEntry(
      revNo: 'Rev. E02',
      content: 'Process 항목 內 Cold Cycle 항목 제거(미실시 항목), Hot Cycle 매수 변경(200 -> 100)',
      date: '2025.02.12',
      author: '송상현',
    ),
    RevisionEntry(
      revNo: 'Rev. E03',
      content: '2.36 TM Robot Parameter Check',
      date: '2025.03.19',
      author: '소재훈',
    ),
    RevisionEntry(
      revNo: 'Rev. E04',
      content: '2.36 TM Robot Parameter Check 내부 Ref. 값 입력 Update',
      date: '2025.03.21',
      author: '정원우',
    ),
    RevisionEntry(
      revNo: 'Rev. E05',
      content:
          'Particle Management Action (4.5 신규 항목 추가) / Particle Test: Clean Booth 적용 명시, SPEC 추가 (4.6 내용 수정)',
      date: '2025.05.27',
      author: '정원우',
    ),
    RevisionEntry(
      revNo: 'Rev. E06',
      content:
          '품질팀 Double Check 6항목 검수 확인란 추가 (Maglev Cal., BlackBody Cal., Robot Teaching, Response Cal., RTO, Hot Cycle)',
      date: '2025.06.19',
      author: '정원우',
    ),
    RevisionEntry(
      revNo: 'Rev. E07',
      content: '4.5 Particle Management Actions 11번 항목: Particle 방지 목적 Cleaning 상세 작업 추가',
      date: '2025.09.08',
      author: '정원우',
    ),
    RevisionEntry(
      revNo: 'Rev. E08',
      content: '2.11 K-Maglev Check: Rotor 가속 시간 항목 추가 Update',
      date: '2025.12.23',
      author: '정원우',
    ),
    RevisionEntry(
      revNo: 'Rev. E09',
      content: '2.18 Lamp Schematic 항목 추가 및 실물 사진 추가 Update',
      date: '2026.01.06',
      author: '소재훈',
    ),
    RevisionEntry(
      revNo: 'Rev. E10',
      content: '케이블 곡률 반경 내용 수정(20배원->6배원 이상) (1.6항목)',
      date: '2026.01.12',
      author: '조성진',
    ),
    RevisionEntry(
      revNo: 'Rev. E11',
      content: '2.5 Regulator Leak Check 항목 추가 / 기존 항목 순번 조정',
      date: '2026.02.02',
      author: '정원우',
    ),
    RevisionEntry(
      revNo: 'Rev. E12',
      content: '2.2 He Leak Spec 추가/기존 항목 강화',
      date: '2026.04.02',
      author: '소재훈',
    ),
    RevisionEntry(
      revNo: 'Rev. E13',
      content: '2.17 Response Calibration Check Emissivity 최종 측정 항목 추가',
      date: '2026.06.04',
      author: '정원우',
    ),
  ];

  /// RPNA 국내(KORONA RTP-12RPNA, Eugene Site) 설비군 전용 검사 템플릿 세트
  ///
  /// 원본 문서: KORONA RTP-12RPNA INSPECTION CHECK SHEET (Eugene Site,
  /// Rev.E11/2026.06, 59페이지). LR과 달리 EFEM·TM BackBone이 없는 구조로
  /// EFEM/TM 관련 17개 항목이 전부 빠지고, PM 모듈도 2개(PM1/PM2)만 존재한다
  /// (단, Particle Test만 PM3까지 측정). LR 코드와 100% 동일한 항목은
  /// copyWith로 재사용하고, RPNA 고유 구조(PM1/PM2 2열, 신규 4항목 등)가
  /// 있는 항목만 새로 작성한다.
  static InspectionTemplateSet rpnaKrTemplateSet() {
    final lr = {for (final t in SeedData.lrTemplateSet().items) t.id: t};
    const pmCols2 = ['PM1', 'PM2'];
    final items = <InspectionItemTemplate>[
      // ===== PART I 외관 검사 (EFEM/TM 없음 → PM/Gas Box/MPD만) =====
      _tableItem(
        id: 'rpna_kr_1_1_sticker',
        order: 1,
        title: '1.1 Sticker 부착 확인 (OK / NG)',
        shortTitle: 'Sticker 확인',
        description: '각 모듈 명판/Sticker의 정위치 부착 여부를 확인하세요.',
        columns: pmCols2,
        rows: [
          _okRow('PM', '정 위치'),
          _okRow('Gas Box', '정 위치'),
          _okRow('MPD', '정 위치'),
        ],
        // [RPNA 실제 PDF 기준 교체] VAC_RPNA(국내) 체크시트 4~5페이지
        // 참고 사진을 정밀 크롭하여 반영(LR/LPRR 사진 아님, RPNA 고유 사진).
        referenceImageUrls: const [
          'assets/reference/rpna_sticker_pm_gasbox.jpg',
          'assets/reference/rpna_sticker_pm_front.jpg',
          'assets/reference/rpna_sticker_mpd_front.jpg',
          'assets/reference/rpna_sticker_mpd_side.jpg',
          'assets/reference/rpna_sticker_nameplate.jpg',
          'assets/reference/rpna_sticker_skh_door.jpg',
        ],
        referenceImageLabels: const [
          'PM Gas Box',
          'PM Front',
          'MPD Front',
          'MPD Side',
          '명판',
          'SKH용 도어인터락 금지',
        ],
      ),
      _tableItem(
        id: 'rpna_kr_1_2_imark',
        order: 2,
        title: '1.2 I-Mark 확인 (OK / NG)',
        shortTitle: 'I-Mark 확인',
        description:
            '미 체결, 체결 풀림, 볼트 방치가 없어야 함\n'
            '구동 부, 기초 Bolt, Leveling Bolt, 지진방지 Bracket, 각종 Fitting류 등',
        columns: pmCols2,
        rows: [
          _okRow('Chamber Module', '설명 참조'),
          _okRow('Heater Module', '설명 참조'),
          _okRow('Gas Line', '설명 참조'),
          _okRow('Electric', '정 위치'),
        ],
        // [RPNA 실제 PDF 기준 교체] VAC_RPNA(국내) 체크시트 6~7페이지
        // 참고 사진을 정밀 크롭하여 반영(LR/LPRR 사진 아님, RPNA 고유 사진).
        referenceImageUrls: const [
          'assets/reference/rpna_imark_heater_side.jpg',
          'assets/reference/rpna_imark_chamber_bottom1.jpg',
          'assets/reference/rpna_imark_chamber_bottom2.jpg',
          'assets/reference/rpna_imark_ground.jpg',
          'assets/reference/rpna_imark_cp_inlet.jpg',
          'assets/reference/rpna_imark_heater_cylinder.jpg',
          'assets/reference/rpna_imark_heater_clamp1.jpg',
          'assets/reference/rpna_imark_heater_clamp2.jpg',
          'assets/reference/rpna_imark_mc_inlet1.jpg',
          'assets/reference/rpna_imark_door_sensor1.jpg',
          'assets/reference/rpna_imark_mc_inlet2.jpg',
          'assets/reference/rpna_imark_mccb_inlet.jpg',
          'assets/reference/rpna_imark_stator.jpg',
          'assets/reference/rpna_imark_door_sensor2.jpg',
          'assets/reference/rpna_imark_pneumatic_tube.jpg',
        ],
        referenceImageLabels: const [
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
        id: 'rpna_kr_1_3_cover',
        order: 3,
        title: '1.3 Cover류 부착 확인 (OK / NG)',
        shortTitle: 'Cover 부착',
        description:
            'Frame에 고정하는 각 Cover의 고정볼트의 체결상태 확인.\n'
            '1. 고정Tap마모에 의한 체결불량은 없는가?\n'
            '2. 볼트 미 체결로 비어있는 홀은 없는가?',
        columns: pmCols2,
        rows: [_okRow('PM', '설명 참조')],
        // [RPNA 실제 PDF 기준 교체] VAC_RPNA(국내) 체크시트 8페이지
        // 참고 사진 3장(사진_1/2/3)을 정밀 크롭하여 반영.
        referenceImageUrls: const [
          'assets/reference/rpna_cover_pm1.jpg',
          'assets/reference/rpna_cover_pm2.jpg',
          'assets/reference/rpna_cover_pm3.jpg',
        ],
        referenceImageLabels: const ['PM_1', 'PM_2', 'PM_3'],
      ),
      _tableItem(
        id: 'rpna_kr_1_4_paint',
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
        columns: pmCols2,
        rows: [_okRow('PM', '설명 참조'), _okRow('MPD', '설명 참조')],
        // [RPNA 실제 PDF 기준 교체] VAC_RPNA(국내) 체크시트 9페이지
        // 참고 사진을 정밀 크롭하여 반영.
        referenceImageUrls: const [
          'assets/reference/rpna_paint_pm_front.jpg',
          'assets/reference/rpna_paint_pm_side.jpg',
          'assets/reference/rpna_paint_mpd_front.jpg',
        ],
        referenceImageLabels: const ['PM Front', 'PM Side', 'MPD Front'],
      ),
      _tableItem(
        id: 'rpna_kr_1_5_label',
        order: 5,
        title: '1.5 표시 Label 부착 확인 (OK / NG)',
        shortTitle: 'Label 부착',
        description: '적절한 내용의 Label 부착 확인.',
        columns: pmCols2,
        rows: [
          _okRow('CP 공압 Line', '표시 Label 부착'),
          _okRow('Signal Cable', '표시 Label 부착'),
          _okRow('Gas Line', 'Gas명 / Flow 방향'),
          _okRow('압력게이지 눈 관리', '표시 Sticker 부착'),
          _okRow('Fan 동작 눈 관리', '표시 Sticker 부착'),
          _okRow('Gas 원소기호 표기', '대소문자 구분'),
          _okRow('SPEC 라벨 부착', '글자크기, 위치통일'),
        ],
        // [RPNA 실제 PDF 기준 교체] VAC_RPNA(국내) 체크시트 9~10페이지
        // 참고 사진을 정밀 크롭하여 반영(SPEC 라벨 1장 신규 추가).
        referenceImageUrls: const [
          'assets/reference/rpna_label_cp_line.jpg',
          'assets/reference/rpna_label_signal_cable.jpg',
          'assets/reference/rpna_label_gn2_flowmeter.jpg',
          'assets/reference/rpna_label_gas_line_new.jpg',
          'assets/reference/rpna_label_pcw_flowmeter_new.jpg',
          'assets/reference/rpna_label_fan.jpg',
          'assets/reference/rpna_label_spec.jpg',
          'assets/reference/rpna_label_maglev_controller_fan.jpg',
        ],
        referenceImageLabels: const [
          'CP 공압 Line',
          'Signal Cable',
          'GN2 Flowmeter',
          'Gas Line',
          'PCW 유량계',
          'Fan',
          'SPEC 라벨',
          'Maglev Controller Fan',
        ],
      ),
      _tableItem(
        id: 'rpna_kr_1_6_cable',
        order: 6,
        title: '1.6 Cable 고정상태 확인 (OK / NG)',
        shortTitle: 'Cable 고정',
        description:
            '설명)\n'
            '1. 케이블 지름의 6배원 이상으로 설치(광케이블의 경우 20배 이상)\n'
            '2. 케이블 묶는 강도의 적정여부 - 난 연성재질(파란색): 고온이나 내압이 요구되는 Cable류\n'
            '3. 강/약전 Cable 분리 정리(약전: AC 48V이하); AC, DC, Signal 별도 분리\n'
            '4. 설비 내 말아놓지 않고 Cable 최적화 적용되어야 함',
        columns: pmCols2,
        rows: [
          _okRow('Cable 고정도', '설명 참조'),
          _okRow('Cable 곡률반경', '설명 참조'),
          _okRow('Cable 분리 정리', '설명 참조'),
          _okRow('Cable 길이 최적화 시공', '설명 참조'),
        ],
        // [RPNA 실제 PDF 기준 교체] VAC_RPNA(국내) 체크시트 11페이지
        // 참고 사진을 정밀 크롭하여 반영.
        referenceImageUrls: const [
          'assets/reference/rpna_cable_fix_degree.jpg',
          'assets/reference/rpna_cable_length_optimize.jpg',
          'assets/reference/rpna_cable_bend_radius.jpg',
          'assets/reference/rpna_cable_separation.jpg',
        ],
        referenceImageLabels: const [
          'Cable 고정도',
          '길이 최적화 시공',
          'Cable 곡률반경',
          'Cable 분리 정리',
        ],
      ),
      lr['lr_1_7_processkit']!.copyWith(
        id: 'rpna_kr_1_7_processkit',
        order: 7,
        title: '1.7 Process Kit 육안 확인 (OK / NG)',
      ),
      InspectionItemTemplate(
        id: 'rpna_kr_1_8_heaterblock',
        order: 8,
        title: '1.8 Heater Block 가공 측정 확인 (OK / NG)',
        shortTitle: 'Heater Block',
        type: InspectionItemType.measurement,
        description:
            '①~⑫ 12개 포인트를 순서대로 측정하여 입력하세요. '
            '측정 결과지를 사진으로 첨부하면 숫자를 자동으로 인식하여 '
            '입력을 도와줍니다 (모바일 앱에서만 지원, Web 미리보기는 미지원).',
        measurementTabs: [
          MeasurementTabTemplate(
            tabName: 'PM1',
            pointCount: 12,
            specMin: 15.75,
            specMax: 15.80,
            specLabel: 'Spec : 15.8mm (0/-0.05mm) (15.75mm~15.80mm)',
            referenceImageUrl: 'assets/reference/heater_block_pm1.jpg',
          ),
          MeasurementTabTemplate(
            tabName: 'PM2',
            pointCount: 12,
            specMin: 15.75,
            specMax: 15.80,
            specLabel: 'Spec : 15.8mm (0/-0.05mm) (15.75mm~15.80mm)',
            referenceImageUrl: 'assets/reference/heater_block_pm2.jpg',
          ),
        ],
      ),
      InspectionItemTemplate(
        id: 'rpna_kr_1_9_clampring',
        order: 9,
        title: '1.9 Clamp Ring 가공 측정 확인 (OK/NG)',
        shortTitle: 'Clamp Ring 측정',
        type: InspectionItemType.measurement,
        description: '①~⑫ 12개 포인트를 순서대로 측정하여 입력하세요.',
        measurementTabs: [
          MeasurementTabTemplate(
            tabName: 'PM1',
            pointCount: 12,
            specMin: 14.95,
            specMax: 15.00,
            specLabel: 'Spec : 14.9mm +0.1 +0.05 (14.95mm~15.00mm)',
            referenceImageUrl: 'assets/reference/clampring_pm1.jpg',
          ),
          MeasurementTabTemplate(
            tabName: 'PM2',
            pointCount: 12,
            specMin: 14.95,
            specMax: 15.00,
            specLabel: 'Spec : 14.9mm +0.1 +0.05 (14.95mm~15.00mm)',
            referenceImageUrl: 'assets/reference/clampring_pm2.jpg',
          ),
        ],
      ),
      _tableItem(
        id: 'rpna_kr_1_10_photo5d',
        order: 10,
        title: '1.10 5D 사진 확인',
        shortTitle: '5D 사진',
        description: 'PM/MPD 각 모듈의 정면·후면·측면·상단·대각선 5방향 사진을 촬영하세요.',
        columns: const ['정면', '후면', '측면', '상단', '대각선'],
        rows: [_okRow('PM', '사진 참조'), _okRow('MPD', '사진 참조')],
        photos: const [
          'PM 정면',
          'PM 후면',
          'PM 측면',
          'PM 상단',
          'PM 대각선',
          'MPD 정면',
          'MPD 후면',
          'MPD 측면',
          'MPD 상단',
          'MPD 대각선',
        ],
      ),

      // ===== PART II H/W =====
      _tableItem(
        id: 'rpna_kr_2_1_pressure',
        order: 11,
        title: '2.1 Pressure Control Test (Vacuum Mode), Unit: Torr',
        shortTitle: 'Pressure Control',
        columns: pmCols2,
        rows: [
          _numRow(
            'Foreline Pressure',
            spec: '<9.00e-3 Torr',
            max: 9.00e-3,
            unit: 'Torr',
          ),
          _numRow(
            '5 Torr',
            spec: '<±0.1 Torr',
            min: 4.9,
            max: 5.1,
            unit: 'Torr',
          ),
          _numRow(
            '10 Torr',
            spec: '<±0.1 Torr',
            min: 9.9,
            max: 10.1,
            unit: 'Torr',
          ),
          _numRow(
            '760 Torr',
            spec: '<±0.1 Torr',
            min: 759.9,
            max: 760.1,
            unit: 'Torr',
          ),
          _numRow('CH Base Pressure', spec: '<15mTorr', max: 15, unit: 'mTorr'),
          _numRow(
            'Heater Base Pressure',
            spec: '<1.5e-1Torr',
            max: 1.5e-1,
            unit: 'Torr',
          ),
        ],
      ),
      _tableItem(
        id: 'rpna_kr_2_2_heleak',
        order: 12,
        title: '2.2 He Leak Check',
        shortTitle: 'He Leak',
        description:
            '각 Check Point를 OK/NG/N-A로 판정하고, 아래 표에 PM1/PM2의 '
            'Pre(작업 전)·Post(작업 후) 사진을 각각 첨부하세요.',
        footnote: '※ 각 Point 별 1분동안 He 살포 후 변화가 없어야 됨.',
        columns: pmCols2,
        rows: [
          _okRow('Heater Block', '≥ 1x10E-8 Pa·m3/s'),
          _okRow('Chamber', '≥ 1x10E-8 Pa·m3/s'),
          _okRow('Gas Line', '≥ 1x10E-8 Pa·m3/s'),
          _okRow('Gas Box', '≥ 1x10E-8 Pa·m3/s'),
          _okRow('Foreline', '≥ 1x10E-8 Pa·m3/s'),
        ],
        photos: const ['PM1 Pre', 'PM1 Post', 'PM2 Pre', 'PM2 Post'],
      ),
      _tableItem(
        id: 'rpna_kr_2_3_pmgasboxleak',
        order: 13,
        title: '2.3 PM & Gas Box Leak Check, Unit: mTorr',
        shortTitle: 'PM/GasBox Leak',
        columns: pmCols2,
        rows: [
          _numRow(
            'Heater (Vac)',
            spec: '≤100mTorr/min',
            max: 100,
            unit: 'mTorr/min',
          ),
          _numRow(
            'Chamber (Vac)',
            spec: '≤2mTorr/min',
            max: 2,
            unit: 'mTorr/min',
          ),
          _numRow(
            'Chamber (ATM)',
            spec: '≥50mTorr/min',
            min: 50,
            unit: 'mTorr/min',
          ),
          _numRow('Gas Box', spec: '≤CH Leak Rate', max: 2, unit: 'mTorr/min'),
          _numRow(
            'PN2_N/O (50SLM)',
            spec: '≤CH Leak Rate',
            max: 2,
            unit: 'mTorr/min',
          ),
          _numRow(
            'PN2_1 (50SLM)',
            spec: '≤CH Leak Rate',
            max: 2,
            unit: 'mTorr/min',
          ),
          _numRow(
            'O2 (50SLM)',
            spec: '≤CH Leak Rate',
            max: 2,
            unit: 'mTorr/min',
          ),
          _numRow(
            'O2 (3SLM)',
            spec: '≤CH Leak Rate',
            max: 2,
            unit: 'mTorr/min',
          ),
          _numRow(
            'PN2_3 (50SLM)',
            spec: '≤CH Leak Rate',
            max: 2,
            unit: 'mTorr/min',
          ),
          _numRow(
            'PN2_4 (30SLM)',
            spec: '≤CH Leak Rate',
            max: 2,
            unit: 'mTorr/min',
          ),
          _numRow(
            'PN2_2 (25SLM)',
            spec: '≤Heater Leak Rate',
            max: 2,
            unit: 'mTorr/min',
          ),
        ],
      ),
      _tableItem(
        id: 'rpna_kr_2_4_regulator_leak',
        order: 14,
        title: '2.4 Regulator Leak Check',
        shortTitle: 'Regulator Leak',
        description:
            'SPEC: MFC 0SLM Setting 및 Regulator 압력을 50 psig 설정 후 Manual Valve를 잠그고 '
            'Gui 상 나타난 압력 변화 값(Δ)',
        columns: pmCols2,
        rows: [
          _numRow('PN2_N/O (50SLM)', spec: '≤0.3 psig', max: 0.3, unit: 'psig'),
          _numRow('PN2_1 (50SLM)', spec: '≤0.3 psig', max: 0.3, unit: 'psig'),
          _numRow('PN2_2 (25SLM)', spec: '≤0.3 psig', max: 0.3, unit: 'psig'),
          _numRow('O2 (50SLM)', spec: '≤0.3 psig', max: 0.3, unit: 'psig'),
          _numRow('O2 (3SLM)', spec: '≤0.3 psig', max: 0.3, unit: 'psig'),
          _numRow('PN2_3 (50SLM)', spec: '≤0.3 psig', max: 0.3, unit: 'psig'),
          _numRow('PN2_4 (30.1SLM)', spec: '≤0.3 psig', max: 0.3, unit: 'psig'),
        ],
        gasRowEditable: true,
      ),
      _tableItem(
        id: 'rpna_kr_2_5_gasflow',
        order: 15,
        title: '2.5 Gas Flow Test, Unit: slm',
        shortTitle: 'Gas Flow',
        description: 'PM1/PM2 각각 0% / 50% / 100% 유량 값을 입력하세요. (Set값 대비 ±1%)',
        columns: const [
          'PM1 0%',
          'PM1 50%',
          'PM1 100%',
          'PM2 0%',
          'PM2 50%',
          'PM2 100%',
        ],
        rows: [
          _rpnaGasFlowRow('PN2_N/O (50SLM)', 50),
          _rpnaGasFlowRow('PN2_1 (50SLM)', 50),
          _rpnaGasFlowRow('PN2_2 (25SLM)', 25),
          _rpnaGasFlowRow('O2 (50SLM)', 50),
          _rpnaGasFlowRow('O2 (3SLM)', 3),
          _rpnaGasFlowRow('PN2_3 (50SLM)', 50),
          _rpnaGasFlowRow('PN2_4 (30.1SLM)', 30.1),
        ],
        gasRowEditable: true,
      ),
      _tableItem(
        id: 'rpna_kr_2_6_mfc_sn',
        order: 16,
        title: '2.6 MFC Serial Number Check',
        shortTitle: 'MFC S/N',
        checkPointColumnHeader: 'MFC',
        hideSpecColumn: true,
        columns: const ['Maker', 'P/N', 'S/N'],
        rows: [
          ..._rpnaMfcSnChannelRows('CH#A', 0),
          ..._rpnaMfcSnChannelRows('CH#B', 1),
        ],
      ),
      _tableItem(
        id: 'rpna_kr_2_7_pcw_gn2',
        order: 17,
        title: '2.7 PCW / GN2 Turn-On & Flowrate Check',
        shortTitle: 'PCW/GN2',
        columns: pmCols2,
        rows: [
          _numRow('Heat', spec: '30~50LPM', min: 30, max: 50, unit: 'LPM'),
          _numRow(
            'Chamber Wall',
            spec: '10~30LPM',
            min: 10,
            max: 30,
            unit: 'LPM',
          ),
          _numRow(
            'Base Plate',
            spec: '10~20LPM',
            min: 10,
            max: 20,
            unit: 'LPM',
          ),
          _numRow('GN2', spec: '≥4bar', min: 4, unit: 'bar'),
        ],
      ),
      _tableItem(
        id: 'rpna_kr_2_8_lifter',
        order: 18,
        title: '2.8 Wafer Lifter Up/Down Test',
        shortTitle: 'Wafer Lifter',
        columns: pmCols2,
        rows: [
          _okRow('Pin Up position', 'Base plate 기준 22.5±1mm'),
          _numRow('Pin Up', spec: '≤5sec', max: 5, unit: 'sec'),
          _numRow('Pin Down', spec: '≤3sec', max: 3, unit: 'sec'),
          _okRow('Vibration', '없 음'),
          _okRow('Wafer Slip', '없 음'),
          _okRow('Up/Down Test', '10회'),
          TableRowTemplate(
            label: 'Lift Pin Type',
            specText: 'S05802P-0018C',
            merged: true,
          ),
        ],
      ),
      _tableItem(
        id: 'rpna_kr_2_9_orifice',
        order: 19,
        title: '2.9 Orifice 적용 유무 확인',
        shortTitle: 'Orifice',
        columns: pmCols2,
        // [버그 수정] 기존에는 LR 공유 사진을 재사용했으나, VAC_RPNA(국내)
        // 원본 PDF 21페이지를 직접 정밀 대조한 결과 RPNA 고유의 별도
        // 촬영 사진이 존재함(유사하지만 다른 설비, 특히 Final Valve는
        // 외형이 LR과 명확히 다름). 원본과 동일하게 RPNA 전용 사진으로 교체.
        rows: [
          TableRowTemplate(
            label: 'Maglev Purge',
            specText: 'Φ0.3/3ea',
            referenceImageUrls: const [
              'assets/reference/rpna_orifice_maglev_purge.jpg',
            ],
          ),
          TableRowTemplate(
            label: 'Gas Injector',
            specText: 'Φ0.6/1ea',
            referenceImageUrls: const [
              'assets/reference/rpna_orifice_final_valve.jpg',
            ],
          ),
          TableRowTemplate(
            label: 'Heater Exhaust',
            specText: 'Φ2/2ea',
            referenceImageUrls: const [
              'assets/reference/rpna_orifice_heater_exhaust.jpg',
            ],
          ),
        ],
      ),
      _tableItem(
        id: 'rpna_kr_2_10_apc_sn',
        order: 20,
        title: '2.10 APC Serial Number Check',
        shortTitle: 'APC S/N',
        hideSpecColumn: true,
        columns: pmCols2,
        rows: [
          TableRowTemplate(
            label: 'APC VALVE',
            cellKind: CellKind.text,
            // [수정] RPNA(국내/해외 공용 — rpnaOsTemplateSet()이
            // rpnaKrTemplateSet()을 그대로 복제하므로 여기만 고치면 둘 다
            // 반영됨) 원본 문서의 Model이 T2BA-35723으로 확인되어 수정.
            // Maker/Model 모두 이 값이 기본값으로 입력란에 채워지며,
            // 검수자가 필요 시 직접 수정할 수 있다.
            makerLabel: 'MKS',
            modelLabel: 'T2BA-35723',
          ),
        ],
      ),
      _tableItem(
        id: 'rpna_kr_2_11_maglev',
        order: 21,
        title: '2.11 K-Maglev Check (1) - 기본 항목',
        shortTitle: 'K-Maglev 기본',
        description: 'Maglev Controller/Stator/SCB 기본 신호 및 S/N 확인.',
        labelColumnScale: 1.9,
        columns: pmCols2,
        rows: [
          _okRow('Stator Alignment 상태', '측면 밀착 유/무'),
          _numRow(
            'SCB Signal Check (Analogue)',
            spec: 'DC 4.8V~6.9V',
            min: 4.8,
            max: 6.9,
            unit: 'V',
          ),
          _numRow(
            'SCB Signal Check (HA Duty)',
            spec: '50%±2%',
            min: 48,
            max: 52,
            unit: '%',
          ),
          _numRow(
            'SCB Signal Check (HB Duty)',
            spec: '50%±2%',
            min: 48,
            max: 52,
            unit: '%',
          ),
          _numRow(
            'SCB Signal Check (HC Duty)',
            spec: '50%±2%',
            min: 48,
            max: 52,
            unit: '%',
          ),
          _textRow('Controller Serial Number'),
          _textRow('Stator Serial Number'),
          _textRow('SCB Serial Number'),
          _textRow('Firmware Version'),
        ],
        referenceImageUrls: const [
          'assets/reference/maglev_stator_align.jpg',
          'assets/reference/maglev_scb_check.jpg',
        ],
        referenceImageLabels: const [
          'Stator Align',
          'SCB Check',
        ],
      ),
      lr['lr_2_11a_maglev_gain_check']!.copyWith(
        id: 'rpna_kr_2_11a_maglev_gain_check',
        order: 22,
        tableColumns: pmCols2,
      ),
      lr['lr_2_11b_maglev_motor_gain']!.copyWith(
        id: 'rpna_kr_2_11b_maglev_motor_gain',
        order: 23,
        tableColumns: pmCols2,
      ),
      lr['lr_2_11c_maglev_hall_optimize']!.copyWith(
        id: 'rpna_kr_2_11c_maglev_hall_optimize',
        order: 24,
        tableColumns: pmCols2,
      ),
      // [수정] RPNA 전용 원본 PDF("VAC_RPNA(국내) 복사.pdf" 23~24페이지)를
      // 직접 대조한 결과, LR의 해당 항목과 섞여서는 안 되는 차이가 있었다:
      // LR에는 있는 "Rotor 가속 시간"(8sec) 행이 RPNA에는 없고, LR에는 없는
      // "Rotor 240RPM 도달시간" 행도 RPNA에는 존재하지 않는다(= RPNA는
      // Rotor Direction~HOME(Z) 다음 바로 정 정지/RPM으로 끝남). 과거 LR
      // 템플릿을 그대로 copyWith 재사용하면서 LPRR 전용 내용(Rotor 240RPM
      // 도달시간 등)이 LR/RPNA 양쪽에 잘못 섞여 들어간 것으로 확인되어,
      // RPNA 전용 독립 템플릿으로 교체한다.
      _tableItem(
        id: 'rpna_kr_2_11d_maglev_xyz_sensor',
        order: 25,
        title: '2.12 K-Maglev Check (5) - Maglev X,Y,Z Sensor Check',
        shortTitle: 'K-Maglev XYZ Sensor',
        columns: pmCols2,
        rows: [
          _okRow('Rotor Direction', 'CCW'),
          _numRow(
            'Rotor Parking (X)',
            spec: '±0.500 이하',
            min: -0.5,
            max: 0.5,
            unit: 'mm',
          ),
          _numRow(
            'Rotor Parking (Y)',
            spec: '±0.500 이하',
            min: -0.5,
            max: 0.5,
            unit: 'mm',
          ),
          _numRow(
            'Rotor Parking (Z)',
            spec: '±0.500 이하',
            min: -0.5,
            max: 0.5,
            unit: 'mm',
          ),
          _numRow(
            'Rotor HOME (X)',
            spec: '±0.030 이하',
            min: -0.03,
            max: 0.03,
            unit: 'mm',
          ),
          _numRow(
            'Rotor HOME (Y)',
            spec: '±0.030 이하',
            min: -0.03,
            max: 0.03,
            unit: 'mm',
          ),
          _numRow(
            'Rotor HOME (Z)',
            spec: '±0.030 이하',
            min: -0.03,
            max: 0.03,
            unit: 'mm',
          ),
          _numRow('Rotor 정 정지', spec: '6.5sec 이하', max: 6.5, unit: 'sec'),
          _okRow('Rotor RPM', '240RPM'),
        ],
        referenceImageUrls: const [
          'assets/reference/maglev_xyz_sensor_check.jpg',
        ],
        referenceImageLabels: const [
          'Maglev X,Y,Z Sensor Check',
        ],
      ),
      // [수정] RPNA 전용 원본(24페이지)에는 LR/LPRR에 없는 "가감속 SW 확인"
      // 행이 추가로 존재함(값 입력란 없이 명령어 텍스트만 표기). LR
      // 템플릿을 그대로 재사용하면 이 행이 누락되므로 RPNA 전용으로 분리.
      _tableItem(
        id: 'rpna_kr_2_11e_maglev_param_setting',
        order: 26,
        title: '2.12 K-Maglev Check (6) - Parameter Setting Check',
        shortTitle: 'K-Maglev Param Setting',
        description: '붉은색 텍스트 값만 대조 확인하세요.',
        columns: pmCols2,
        rows: [
          _okRow('부상Parking Para 확인', 'Sf04000,01500,15000,02000,00010;'),
          _okRow(
            '전류제한시간증가확인 (붉은색만 확인)',
            'SI {{00480}},00328,{{03000}},01000,{{00005}},00005,{{00500}},00500;',
          ),
          _okRow(
            'MOSFET 전압 체크 (붉은색만 확인)',
            '{{Sv00800}},{{06000,00010}},04999,04999,04999,05001;',
          ),
          _okRow('가감속 SW 확인', 'Sa00003,00007,00005,00005;'),
        ],
        referenceImageUrls: const [
          'assets/reference/maglev_parking_para.jpg',
          'assets/reference/maglev_current_limit_time_increase.jpg',
        ],
        referenceImageLabels: const [
          '부상 Parking Para',
          '전류제한시간증가',
        ],
      ),
      _tableItem(
        id: 'rpna_kr_2_12_baseplate',
        order: 27,
        title: '2.12 Base Plate ~ Wafer 높이 확인',
        shortTitle: 'BasePlate~Wafer',
        columns: pmCols2,
        rows: [
          _numRow(
            'Base Plate ~ Wafer 높이',
            spec: '5.0±0.2mm',
            min: 4.8,
            max: 5.2,
            unit: 'mm',
          ),
        ],
      ),
      lr['lr_2_13_pyro_setting']!.copyWith(
        id: 'rpna_kr_2_13_pyro_setting',
        order: 28,
        tableColumns: pmCols2,
      ),
      // 2.14 Pyrometer Serial Number & IP Check: RPNA 전용 신규 항목
      // (LR에는 S/N Check만 있고 IP Check가 없음, PM1/PM2만 존재)
      _tableItem(
        id: 'rpna_kr_2_14_pyro_sn_ip',
        order: 29,
        title: '2.14 Pyrometer Serial Number & IP Check',
        shortTitle: 'Pyrometer S/N&IP',
        footnote:
            'Host & Firmware Ver : 1.18.0.2 / 1.18.1.14 (전체 PM 공통) / '
            'Gateway IP : 192.168.5.2',
        specColumnHeader: 'Pyro. No',
        columns: const ['Serial', 'Host&Firmware Ver.', 'IP & Current Address'],
        labelColumnScale: 0.55,
        specColumnScale: 0.6,
        dataColumnScale: 1.5,
        rows: [
          _textRow2('PM1', '1', 0),
          _textRow2('PM1', '2&3', 0),
          _textRow2('PM1', '4(5)&5(7)', 0),
          _textRow2('PM2', '1', 1),
          _textRow2('PM2', '2&3', 1),
          _textRow2('PM2', '4(5)&5(7)', 1),
        ],
      ),
      lr['lr_2_15_blackbody']!.copyWith(
        id: 'rpna_kr_2_15_blackbody',
        order: 30,
        tableColumns: pmCols2,
      ),
      lr['lr_2_16_response_cal']!.copyWith(
        id: 'rpna_kr_2_16_response_cal',
        order: 31,
        description:
            'PM1/PM2 × Pyro No.1,2,3,5,7 최초/최종 Emissivity 측정값. '
            'Spec : 0.681±0.02\n'
            '※ 최초 측정 시점은 Response Cal. 후, 최종 측정 시점은 Particle Test 시 '
            '마지막 Bare Wafer 기준으로 측정한다.',
        tableRows: [
          for (final pm in [0, 1])
            for (final pyro in ['1', '2', '3', '5', '7'])
              _numRow(
                'PM${pm + 1} Pyro No.$pyro',
                spec: '0.681±0.02',
                min: 0.661,
                max: 0.701,
                pmIndex: pm,
              ),
        ],
      ),
      lr['lr_2_17_reflection']!.copyWith(
        id: 'rpna_kr_2_17_reflection',
        order: 32,
        tableRows: [
          for (final rows in lr['lr_2_17_reflection']!.tableRows.sublist(0, 10))
            rows,
        ],
      ),
      // [수정] RPNA 전용 원본("VAC_RPNA(국내) 복사.pdf" 31페이지) 재대조
      // 결과, Pyro_7이 담당하는 Zone 개수가 LR(Zn12~Zn17, 6개)과 다르게
      // Zn12~Zn19(8개)로 확인되어 LR 템플릿을 그대로 재사용하면 안 됨.
      // RPNA 전용 독립 템플릿으로 분리한다.
      _tableItem(
        id: 'rpna_kr_2_18_lamp_pyro_zone',
        order: 33,
        title: '2.19 Lamp Check',
        shortTitle: 'Lamp Check',
        description:
            '설명) Manual Power 12%인가. Pyrometer별 담당 Zone의 Lamp 점등(OK/NG) 확인.',
        specColumnHeader: 'Zone',
        columns: pmCols2,
        rows: [
          _okRow('Pyro_1', 'Zn1,Zn2,Zn3'),
          _okRow('Pyro_2', 'Zn4,Zn5,Zn6'),
          _okRow('Pyro_3', 'Zn7,Zn8'),
          _okRow('Pyro_5', 'Zn9,Zn10,Zn11'),
          _okRow('Pyro_7', 'Zn12,Zn13,Zn14,Zn15,Zn16,Zn17,Zn18,Zn19'),
        ],
      ),
      // [수정] RPNA 전용 원본에서 Watt/Generation 값이 LR(615W/XG)과 다르게
      // 730W/5Gb로 확인되어(ISSG 전용 설비 스펙과 일치) RPNA 전용 독립
      // 템플릿으로 분리한다.
      _tableItem(
        id: 'rpna_kr_2_18_lamp_watt',
        order: 34,
        title: '2.19 Lamp Check - Watt/수량/Lot',
        shortTitle: 'Lamp Watt/Lot',
        hideSpecColumn: true,
        footnote: '※ RTS전용 설비 : 615W, 수량 290ea / ISSG전용 설비 : 730W, 수량 290ea',
        columns: pmCols2,
        rows: [
          _textRow('Watt Check [W]', '', true, false),
          _textRow('Generation Check [G]', '', true, false),
          _textRow('수량 확인', '', true, false),
          _textRow('Lot Number/개수 확인', '', false, true),
        ],
      ),
      lr['lr_2_19_mux_power']!.copyWith(
        id: 'rpna_kr_2_19_mux_power',
        order: 35,
        description: 'Lamp Power 10% 인가',
        tableColumns: pmCols2,
      ),
      lr['lr_2_20_h2_detector']!.copyWith(
        id: 'rpna_kr_2_20_smoke_detector',
        order: 36,
        title: '2.20 Smoke Detector Check',
        shortTitle: 'Smoke Detector',
        tableColumns: pmCols2,
        tableRows: [_okRow('Alarm Test', 'Alarm 유/무')],
      ),
      _tableItem(
        id: 'rpna_kr_2_21_processed_sn',
        order: 37,
        title: '2.21 가공품 Serial Number Check',
        shortTitle: '가공품 S/N',
        hideSpecColumn: true,
        columns: pmCols2,
        rows: [
          _textRow('Heater block'),
          _textRow('Chamber'),
          _textRow('Base Plate'),
          _textRow('Process Gas Injector'),
          _textRow('Clamp Ring'),
          _textRow('Edge Ring'),
          _textRow('Support Ring'),
        ],
      ),
      _tableItem(
        id: 'rpna_kr_2_22_maglev_cover',
        order: 38,
        title: '2.22 Maglev Controller 아크릴 Cover 적용',
        shortTitle: 'Maglev Cover',
        columns: pmCols2,
        // [RPNA 실제 PDF 기준 교체] VAC_RPNA(국내) 체크시트 34페이지
        // 참고 사진을 정밀 크롭하여 반영.
        rows: [
          TableRowTemplate(
            label: 'Maglev Controller 아크릴 Cover적용',
            specText: '적용 유/무',
            referenceImageUrls: const [
              'assets/reference/rpna_maglev_cover.jpg',
            ],
          ),
        ],
      ),
      _tableItem(
        id: 'rpna_kr_2_23_dsp_firmware',
        order: 39,
        title: '2.23 DSP Firmware Version Check',
        shortTitle: 'DSP Firmware',
        specColumnHeader: 'Firmware Version',
        columns: pmCols2,
        footnote: 'DSP Firmware Ver. Spec (SKH 기준) : M14/M16/Wuxi 공통 220204.4',
        rows: [_okRow('PM', '하단 참조')],
      ),
      // 2.24 Baratron Gauge Check: RPNA 전용 신규 항목
      _tableItem(
        id: 'rpna_kr_2_24_baratron_gauge',
        order: 40,
        title: '2.24 Baratron Gauge Check',
        shortTitle: 'Baratron Gauge',
        columns: pmCols2,
        rows: [_okRow('10 torr 적용', 'OK')],
      ),
      // 2.25 Wafer Slip 여부 Check: RPNA 전용 신규 항목
      _tableItem(
        id: 'rpna_kr_2_25_wafer_slip',
        order: 41,
        title: '2.25 Wafer Slip 여부 Check',
        shortTitle: 'Wafer Slip',
        description: '설명) BlackBody Calibration 이후 Wafer Rotation 시 Slip 여부 확인',
        columns: pmCols2,
        rows: [_okRow('Wafer Slip 여부', 'Edge Ring 정중앙부')],
      ),
      // 2.26 양산 Config 적용 Check: RPNA 전용 신규 항목
      _tableItem(
        id: 'rpna_kr_2_26_production_config',
        order: 42,
        title: '2.26 양산 Config 적용 Check',
        shortTitle: '양산 Config',
        description: '설명) 공정평가 및 TTTM 진행 전 양산 Config 적용 여부 확인',
        columns: pmCols2,
        rows: [_okRow('양산 Config 적용 여부 확인', '하기 참조')],
        referenceImageLabels: const [
          'General Configuration',
          'Gas Configuration',
        ],
      ),

      // ===== PART III S/W (단일 테이블, CTC 섹션 없음, PM3는 전부 N/A) =====
      _tableItem(
        id: 'rpna_kr_3_1_sw',
        order: 43,
        title: 'PART III S/W',
        shortTitle: 'S/W',
        hideSpecColumn: true,
        columns: const ['PM1', 'PM2', 'PM3'],
        rows: [
          _okRow('1. Process 시간 검증'),
          _okRow('2. 컴퓨터 이름 설정'),
          _okRow('3. 방화벽 해제'),
          _okRow('4. Device Net 통신 테스트'),
          _okRow('5. Easycluster Runtime License'),
          _okRow('6. Pin up sensor 설정'),
          _okRow('7. K-Maglev 프로그램 설치'),
          _okRow('8. 프로그램 Back up'),
          _okRow('9. HDD 이미지 Back up'),
          _okRow('10. Opti-Temp, NTM program version 저장 여부 확인'),
          _okRow('11. Software Set-Up Program Check'),
          _okRow('12. Anti-Malware Inspection'),
        ],
      ),

      // ===== PART IIII PROCESS TEST =====
      // 4.1 Hot Cycle Test: PM1/PM2만 존재, Recipe 800℃15S (LR은 600℃30S)
      // 버그 수정: columns(pmCols2=PM1/PM2)가 이미 열을 나누므로 행
      // 라벨에서 PM 접두어를 제거하고 공통 Check Point 3행으로 축소.
      _tableItem(
        id: 'rpna_kr_4_1_hot_cycle',
        order: 44,
        title: '4.1 Hot Cycle Test (>100 wafers / Chamber)',
        shortTitle: 'Hot Cycle Test',
        columns: pmCols2,
        rows: [
          _textRow('Recipe', '800℃ 15S'),
          _okRow('200 Wafers 유/무', '유/무'),
          _numRow('Hot Cycle Wafer', spec: '100매', min: 100, unit: '매'),
          _okRow('Error 발생 유/무', '무'),
        ],
      ),
      // 4.2 RTO Profile: 라벨만 존재(PM1,PM2,PM3), 체크 항목 없음
      // [RPNA 실제 PDF 기준 교체] VAC_RPNA(국내) 체크시트 38페이지
      // "유진 RPNA_Wuxi #2_PM 간 RTO Matching_Pyro1~5번" 실측 그래프를
      // 정밀 크롭하여 반영(기존에는 CXMT ISSG#1호기 그래프가 잘못 들어가 있었음).
      _tableItem(
        id: 'rpna_kr_4_2_rto_profile',
        order: 45,
        title: '4.2 RTO Profile (Zero Offset)',
        shortTitle: 'RTO Profile',
        description: 'PM1, PM2, PM3 RTO Profile (그래프 참조)',
        columns: const ['결과'],
        rows: [
          TableRowTemplate(
            label: 'RTO Profile 확인',
            specText: '그래프 참조',
            referenceImageUrls: const [
              'assets/reference/rpna_rto_profile.jpg',
            ],
            graphInput: true,
          ),
        ],
      ),
      // 4.3 Edge Ring RTO Seasoning: CH#A/B 2채널만 (CH#C 없음)
      _tableItem(
        id: 'rpna_kr_4_3_edge_ring_seasoning',
        order: 46,
        title: '4.3 Edge Ring RTO Seasoning',
        shortTitle: 'Edge Ring Seasoning',
        columns: const ['결과'],
        rows: [
          _numRow('CH#A', spec: '>20매', min: 20, unit: '매'),
          _numRow('CH#B', spec: '>20매', min: 20, unit: '매'),
          _choiceRow('CH#A', const ['K', 'W'], 'Type (K or W)'),
          _choiceRow('CH#B', const ['K', 'W'], 'Type (K or W)'),
        ],
      ),
      // 4.4 Particle Management Action: LR과 100% 동일(copyWith 재사용)
      lr['lr_4_4_particle_management']!.copyWith(
        id: 'rpna_kr_4_4_particle_management',
        order: 47,
      ),
      // 4.5 Particle Test: RPNA는 PM1/PM2 2모듈만 출하되므로 PM3 없음
      // (원본 문서 상세 섹션에 남은 PM3 'OK' 값은 Inspector 이름 누락 등
      // LR 3모듈 템플릿의 미정리 잔존물이며, Summary 집계표에서는 PM3가
      // 일관되게 N/A로 명시되어 있어 실제 존재하지 않음을 확인함)
      _tableItem(
        id: 'rpna_kr_4_5_particle_test',
        order: 48,
        title: '4.5 Particle Test (Clean Booth 적용, FFU 미가동)',
        shortTitle: 'Particle Test',
        description: '각 Particle Size에서 <100EA, 각 PM Particle total < 200EA',
        columns: const ['결과'],
        rows: [
          _numRow('PM1 0.060~0.090㎛', spec: '<100EA', max: 100, unit: 'EA'),
          _numRow('PM1 0.090~0.200㎛', spec: '<100EA', max: 100, unit: 'EA'),
          _numRow('PM1 0.200이상㎛', spec: '<100EA', max: 100, unit: 'EA'),
          _numRow('PM2 0.060~0.090㎛', spec: '<100EA', max: 100, unit: 'EA'),
          _numRow('PM2 0.090~0.200㎛', spec: '<100EA', max: 100, unit: 'EA'),
          _numRow('PM2 0.200이상㎛', spec: '<100EA', max: 100, unit: 'EA'),
        ],
      ),

      // ===== PART IIIII WIRE CONNECTION CHECK (LR과 100% 동일 구성 그룹,
      // -EFEM PC/-EFEM상부 2개 그룹만 제외, 나머지 115개 그룹 동일) =====
      _tableItem(
        id: 'rpna_kr_5_wire_connection_check_1',
        order: 49,
        title: 'WIRE CONNECTION CHECK (1)',
        shortTitle: 'Wire Connection Check (1)',
        rows: _rpnaWireConnectionCheckRows(part: 1),
      ),
      _tableItem(
        id: 'rpna_kr_5_wire_connection_check_2',
        order: 50,
        title: 'WIRE CONNECTION CHECK (2)',
        shortTitle: 'Wire Connection Check (2)',
        rows: _rpnaWireConnectionCheckRows(part: 2),
      ),
      // ===== PART IIIIII ELEC SETTING / JUMPER CONNECTOR CHECK (LR과 동일) =====
      lr['lr_6_elec_setting_jumper']!.copyWith(
        id: 'rpna_kr_6_elec_setting_jumper',
        order: 51,
      ),
    ];
    items.sort((a, b) => a.order.compareTo(b.order));
    // [중요] groupId는 반드시 실제 EquipGroup.id(= _groupId('RPNA') =
    // 'grp_rpna')와 일치해야 화면(설비군 목록/검수 세션)에 노출된다.
    // customerId: null 이므로 SEC 등 RPNA를 쓰는 모든 고객사의 공통/기본
    // 양식이며, SKH 등 해외향은 rpnaOsTemplateSet()이 동일 groupId +
    // customerId: 'cust_skh' 오버라이드로 등록된다(mpTemplateSet() /
    // mpSkhTemplateSet() 패턴과 동일).
    return InspectionTemplateSet(
      id: 'tpl_rpna_kr',
      groupId: 'grp_rpna',
      name: 'RPNA 국내 (KORONA RTP-12RPNA) 검수 양식',
      items: items,
      revisionHistory: _rpnaKrRevisionHistory(),
    );
  }

  /// RPNA 국내(KORONA RTP-12RPNA) 원본 문서 2페이지 History 표(Rev.
  /// E00~E11, 2026.06 기준) 그대로 반영.
  static List<RevisionEntry> _rpnaKrRevisionHistory() => [
    RevisionEntry(
      revNo: 'Rev. E00',
      content:
          '채번 방식 변경, History 추가, S/W 검수 항목 추가, 항목 명칭 변경, DSP Firmware Ver. Check 기준 삽입',
      date: '2024.03.26',
      author: '송상현',
    ),
    RevisionEntry(
      revNo: 'Rev. E01',
      content: '[Process Test]측에 Particle Test 항목 추가',
      date: '2024.05.07',
      author: '송상현',
    ),
    RevisionEntry(
      revNo: 'Rev. E02',
      content: 'Wafer Slip 여부 Check 항목 추가(FS요청, 2.24 항목)',
      date: '2025.01.07',
      author: '송상현',
    ),
    RevisionEntry(
      revNo: 'Rev. E03',
      content:
          'Maglev 가감속 SW 매칭, maglev Controller 눈관리, 양산 Config 적용 추가, Process 측 Cold Cycle Test 제거(미실시 항목), Hot Cycle 매수 변경(200 -> 100)',
      date: '2025.02.12',
      author: '송상현',
    ),
    RevisionEntry(
      revNo: 'Rev. E04',
      content:
          'Particle Management Action (4.4 신규 항목 추가) / Particle Test: Clean Booth 적용 명시, SPEC 추가 (4.5 내용 수정)',
      date: '2025.05.27',
      author: '정원우',
    ),
    RevisionEntry(
      revNo: 'Rev. E05',
      content:
          '품질팀 Double Check 6항목 검수 확인란 추가 (Maglev Cal., BlackBody Cal., Robot Teaching, Response Cal., RTO, Hot Cycle)',
      date: '2025.06.19',
      author: '정원우',
    ),
    RevisionEntry(
      revNo: 'Rev. E06',
      content: '4.4 Particle Management Actions 11번 항목: Particle 방지 목적 Cleaning 상세 작업 추가',
      date: '2025.09.08',
      author: '정원우',
    ),
    RevisionEntry(
      revNo: 'Rev. E07',
      content: '2.17 Lamp Schematic 추가 및 Lamp 실물 사진 추가',
      date: '2026.01.06',
      author: '소재훈',
    ),
    RevisionEntry(
      revNo: 'Rev. E08',
      content: '케이블 곡률 반경 내용 수정(20배원->6배원 이상) (1.6항목)',
      date: '2026.01.12',
      author: '조성진',
    ),
    RevisionEntry(
      revNo: 'Rev. E09',
      content: '2.4 Regulator Leak Check 항목 추가 / 기존 항목 순번 조정',
      date: '2026.02.02',
      author: '정원우',
    ),
    RevisionEntry(
      revNo: 'Rev. E10',
      content: '2.2 He Leak Spec 추가/기존 항목 강화',
      date: '2026.04.02',
      author: '소재훈',
    ),
    RevisionEntry(
      revNo: 'Rev. E11',
      content: '2.16 Response Calibration Check Emissivity 최종 측정 항목 추가',
      date: '2026.06.04',
      author: '정원우',
    ),
  ];

  /// RPNA 해외(KORONA RTP-12RPNA, SKH 등 해외향) 검수 양식.
  /// 원본 문서(VAC_RPNA_overseas.txt)를 국내판(VAC_RPNA_domestic.txt)과
  /// 전수 대조한 결과, 섹션 번호/제목/Spec/측정값/Wire Connection 그룹
  /// (109개 동일)/ELEC Setting 등 모든 내용이 100% 동일하며(PDF 추출 시
  /// 줄바꿈 위치/공백/장비번호/담당자 이름 등 비본질적 차이만 존재), PM3
  /// 부재(Summary 집계표 N/A) 문제도 국내판과 완전히 동일한 패턴으로
  /// 확인됨. 따라서 rpnaKrTemplateSet()을 그대로 재사용하고 id만
  /// rpna_kr_ -> rpna_os_ 로 치환한다. 단, 제목 표기가 미세하게 다른
  /// 2곳(2.7 Flowrate->Flow Rate, 2.22 Cover 적용->Cover적용)은 해외판
  /// 원본 표기에 맞춰 보정한다.
  /// groupId는 rpnaKrTemplateSet()과 동일한 'grp_rpna'를 쓰고
  /// customerId: 'cust_skh'로 등록해, SKH 설비호기 조회 시 이 양식이
  /// 국내(customerId: null) 양식을 오버라이드하도록 한다.
  /// [버그 수정: "SKH면 전부 해외"가 아니다] 사용자 확인: RPNA는 SKH
  /// 고객사 전체가 아니라 SKH의 Wuxi 사이트(사이트 코드 'C2'/'C2F')에서만
  /// 해외판이 적용되고, SKH의 나머지 사이트(M14/M16/R4/M15X 등)는 국내판을
  /// 그대로 쓴다. siteCodes를 지정해 DataService.templateSetFor()가 사이트
  /// 코드까지 확인하도록 한다(siteCodes가 null이면 기존처럼 고객사 전체에
  /// 적용되는 다른 설비군의 전용 양식 동작은 그대로 유지된다).
  static InspectionTemplateSet rpnaOsTemplateSet() {
    final krItems = rpnaKrTemplateSet().items;
    final items = krItems.map((t) {
      var title = t.title;
      if (t.id == 'rpna_kr_2_7_pcw_gn2') {
        title = '2.7 PCW / GN2 Turn-On & Flow Rate Check';
      } else if (t.id == 'rpna_kr_2_22_maglev_cover') {
        title = '2.22 Maglev Controller 아크릴 Cover적용';
      }
      return t.copyWith(
        id: t.id.replaceFirst('rpna_kr_', 'rpna_os_'),
        title: title,
      );
    }).toList();
    return InspectionTemplateSet(
      id: 'tpl_rpna_os',
      groupId: 'grp_rpna',
      customerId: 'cust_skh',
      name: 'RPNA 해외 (KORONA RTP-12RPNA) SKH 검수 양식',
      items: items,
      revisionHistory: _rpnaOsRevisionHistory(),
      siteCodes: const ['C2', 'C2F'],
    );
  }

  /// RPNA 해외(KORONA RTP-12RPNA, SKH) 원본 문서 2페이지 History 표(Rev.
  /// E00~E11, 2026.06 기준) 그대로 반영.
  static List<RevisionEntry> _rpnaOsRevisionHistory() => [
    RevisionEntry(
      revNo: 'Rev. E00',
      content:
          '채번 방식 변경, History 추가, S/W 검수 항목 추가, 항목 명칭 변경, DSP Firmware Ver. Check 기준 삽입',
      date: '2024.03.26',
      author: '송상현',
    ),
    RevisionEntry(
      revNo: 'Rev. E01',
      content: '[Process Test]측에 Particle Test 항목 추가',
      date: '2024.05.07',
      author: '송상현',
    ),
    RevisionEntry(
      revNo: 'Rev. E02',
      content: 'Wafer Slip 여부 Check 항목 추가(FS요청, 2.24 항목)',
      date: '2025.01.07',
      author: '송상현',
    ),
    RevisionEntry(
      revNo: 'Rev. E03',
      content:
          'Maglev 가감속 SW 매칭, maglev Controller 눈관리, 양산 Config 적용 추가, Process 측 Cold Cycle Test 제거(미실시 항목), Hot Cycle 매수 변경(200 -> 100)',
      date: '2025.02.12',
      author: '송상현',
    ),
    RevisionEntry(
      revNo: 'Rev. E04',
      content:
          'Particle Management Action (4.4 신규 항목 추가) / Particle Test: Clean Booth 적용 명시, SPEC 추가 (4.5 내용 수정)',
      date: '2025.05.27',
      author: '정원우',
    ),
    RevisionEntry(
      revNo: 'Rev. E05',
      content:
          '품질팀 Double Check 6항목 검수 확인란 추가 (Maglev Cal., BlackBody Cal., Robot Teaching, Response Cal., RTO, Hot Cycle)',
      date: '2025.06.19',
      author: '정원우',
    ),
    RevisionEntry(
      revNo: 'Rev. E06',
      content: '4.4 Particle Management Actions 11번 항목: Particle 방지 목적 Cleaning 상세 작업 추가',
      date: '2025.09.08',
      author: '정원우',
    ),
    RevisionEntry(
      revNo: 'Rev. E07',
      content: '2.17 Lamp Schematic 추가 및 실물 사진 추가',
      date: '2026.01.06',
      author: '소재훈',
    ),
    RevisionEntry(
      revNo: 'Rev. E08',
      content: '케이블 곡률 반경 내용 수정(20배원->6배원 이상) (1.6항목)',
      date: '2026.01.12',
      author: '조성진',
    ),
    RevisionEntry(
      revNo: 'Rev. E09',
      content: '2.4 Regulator Leak Check 항목 추가/ 기존 항목 순번 조정',
      date: '2026.02.02',
      author: '정원우',
    ),
    RevisionEntry(
      revNo: 'Rev. E10',
      content: '2.2 He Leak Spec 추가/ 기존 항목 강화',
      date: '2026.04.02',
      author: '소재훈',
    ),
    RevisionEntry(
      revNo: 'Rev. E11',
      content: '2.16 Response Calibration Check Emissivity 최종 측정 항목 추가',
      date: '2026.06.04',
      author: '정원우',
    ),
  ];

  // RPNA 전용 Gas Flow 행: PM1/PM2 x 0%/50%/100% = 6개 컬럼
  static TableRowTemplate _rpnaGasFlowRow(String label, double setValue) {
    final zeroMin = -0.5, zeroMax = 0.5;
    final halfMin = setValue * 0.5 * 0.99, halfMax = setValue * 0.5 * 1.01;
    final fullMin = setValue * 0.99, fullMax = setValue * 1.01;
    return TableRowTemplate(
      label: label,
      specText: '<Set±1%',
      cellKind: CellKind.number,
      unit: 'slm',
      cellSpecMin: [zeroMin, halfMin, fullMin, zeroMin, halfMin, fullMin],
      cellSpecMax: [zeroMax, halfMax, fullMax, zeroMax, halfMax, fullMax],
    );
  }

  // RPNA 전용 MFC S/N Check 채널 행 생성기. LR과 동일 패턴이나 CH#A/B
  // 2채널만 존재하고, 가스 종류도 7종(N2_N/O, N2_1, N2_2, O2_50, O2_3,
  // N2_3, N2_4)으로 LR(6종)과 다르다.
  static List<TableRowTemplate> _rpnaMfcSnChannelRows(
    String channelLabel,
    int pmIndex,
  ) {
    const gases = <List<String>>[
      ['PN2_N/O (50SLM)', 'rpna_grp_n2_50_no'],
      ['PN2_1 (50SLM)', 'rpna_grp_n2_50a'],
      ['PN2_2 (25SLM)', 'rpna_grp_n2_25'],
      ['O2 (50SLM)', 'rpna_grp_o2_50'],
      ['O2 (3SLM)', 'rpna_grp_o2_3'],
      ['PN2_3 (50SLM)', 'rpna_grp_n2_50b'],
      ['PN2_4 (30.1SLM)', 'rpna_grp_n2_30'],
    ];
    return [
      for (final g in gases)
        _mfcSnRow('$channelLabel ${g[0]}', groupKey: g[1], pmIndex: pmIndex),
    ];
  }

  // RPNA Wire Connection Check: LR과 동일 그룹 세트에서 EFEM 관련 2개
  // 그룹(-EFEM PC, -EFEM상부)만 제외(EFEM BackBone 부재).
  static List<TableRowTemplate> _rpnaWireConnectionCheckRows({int part = 0}) {
    final rows = _wireConnectionCheckRowsAll()
        .where(
          (r) =>
              !r.label.startsWith('-EFEM PC') && !r.label.startsWith('-EFEM상부'),
        )
        .toList();
    if (part == 0) return rows;
    final splitAt = (rows.length / 2).ceil();
    return part == 1 ? rows.sublist(0, splitAt) : rows.sublist(splitAt);
  }

  // ---------------- VAC 공통 Pool 초기 시드 ----------------
  //
  // [요청 반영] "LR/LPRR/LPRR_CXMT/RPNA_KR/RPNA_OS 5개 VAC 양식 전체에서
  // PM 챔버 개수 차이만 예외로 허용하고 나머지는 엄격 비교했을 때 완전히
  // 동일한 항목"을 조사한 결과(InspectionItemTemplate.contentEqualsIgnoringPmCount
  // 기준, test/vac_pm_count_aware_common_items_test.dart로 고정값 검증됨)
  // 아래 17개 항목이 확정되었다. 이 항목들을 CommonInspectionItem(VAC Pool)
  // 으로 최초 1회 등록해, 이후 Pool에서 하나를 수정하면 "전체 반영" 선택 시
  // 5개 양식 모두에 자동으로 동일하게 반영되도록 한다(DataService.
  // saveCommonPoolItem 참고).
  //
  // 각 항목의 실제 InspectionItemTemplate.id는 양식마다 다르므로(예: LR은
  // 'lr_1_7_processkit', RPNA 국내는 'rpna_kr_1_7_processkit'),
  // [CommonInspectionItem.setItemIds]에 "양식(TemplateSet.id) → 그 양식에서
  // 실제 쓰이는 item id" 매핑을 미리 채워 넣어, 전파 로직이 이 항목을
  // "이미 그 양식에 반영되어 있던 항목"으로 정확히 인식하게 한다(그래야
  // order가 보존되고 중복 생성도 되지 않는다 — _propagateCommonItemToSet 참고).
  //
  // [id 접두사 주의] LPRR_CXMT 양식(tpl_lprr_cxmt)은 역사적으로
  // rtpTemplateSet()에서 파생되어 item id가 'lr_..'/'lprr_..'가 아닌
  // 'rtp_..' 접두사를 쓴다(예: 'rtp_1_7_processkit').
  //
  // Pool 원본 item은 5개 양식 중 PM 개수가 가장 많은 LR 쪽 내용을 그대로
  // 사용한다(PM3까지 포함). RPNA 계열(PM1/PM2, 2챔버)로 전파될 때는
  // DataService._withPreservedPmColumns가 자동으로 그 양식의 기존 PM 개수
  // (tableColumns 길이)를 보존하므로, Pool 원본에 PM3가 있어도 RPNA 쪽
  // 데이터가 훼손되지 않는다.
  static List<Map<String, String>> _vacCommonPoolSpecs() => const [
    {
      'id': 'common_vac_processkit',
      'lrId': 'lr_1_7_processkit',
      'lprrId': 'lprr_1_7_processkit',
      'cxmtId': 'rtp_1_7_processkit',
      'rpnaKrId': 'rpna_kr_1_7_processkit',
      'rpnaOsId': 'rpna_os_1_7_processkit',
    },
    {
      'id': 'common_vac_pressure',
      'lrId': 'lr_2_1_pressure',
      'lprrId': 'lprr_2_1_pressure',
      'cxmtId': 'rtp_2_1_pressure',
      'rpnaKrId': 'rpna_kr_2_1_pressure',
      'rpnaOsId': 'rpna_os_2_1_pressure',
    },
    {
      'id': 'common_vac_apc_sn',
      'lrId': 'lr_2_10_apc_sn',
      'lprrId': 'lprr_2_10_apc_sn',
      'cxmtId': 'rtp_2_10_apc_sn',
      'rpnaKrId': 'rpna_kr_2_10_apc_sn',
      'rpnaOsId': 'rpna_os_2_10_apc_sn',
    },
    {
      'id': 'common_vac_maglev1',
      'lrId': 'lr_2_11_maglev',
      'lprrId': 'lprr_2_11_maglev',
      'cxmtId': 'rtp_2_11_maglev',
      'rpnaKrId': 'rpna_kr_2_11_maglev',
      'rpnaOsId': 'rpna_os_2_11_maglev',
    },
    {
      'id': 'common_vac_maglev2',
      'lrId': 'lr_2_11a_maglev_gain_check',
      'lprrId': 'lprr_2_11a_maglev_gain_check',
      'cxmtId': 'rtp_2_11a_maglev_gain_check',
      'rpnaKrId': 'rpna_kr_2_11a_maglev_gain_check',
      'rpnaOsId': 'rpna_os_2_11a_maglev_gain_check',
    },
    {
      'id': 'common_vac_maglev3',
      'lrId': 'lr_2_11b_maglev_motor_gain',
      'lprrId': 'lprr_2_11b_maglev_motor_gain',
      'cxmtId': 'rtp_2_11b_maglev_motor_gain',
      'rpnaKrId': 'rpna_kr_2_11b_maglev_motor_gain',
      'rpnaOsId': 'rpna_os_2_11b_maglev_motor_gain',
    },
    {
      'id': 'common_vac_maglev4',
      'lrId': 'lr_2_11c_maglev_hall_optimize',
      'lprrId': 'lprr_2_11c_maglev_hall_optimize',
      'cxmtId': 'rtp_2_11c_maglev_hall_optimize',
      'rpnaKrId': 'rpna_kr_2_11c_maglev_hall_optimize',
      'rpnaOsId': 'rpna_os_2_11c_maglev_hall_optimize',
    },
    // [제거됨] common_vac_maglev5(Maglev X,Y,Z Sensor Check)/
    // common_vac_maglev6(Parameter Setting Check): 과거 "5개 양식 완전
    // 동일"로 잘못 판단해 Pool에 등록했으나, 원본 PDF 재대조 결과 실제로는
    // LR(Rotor 가속 시간 8sec 有/240RPM 도달시간 無)과 LPRR·LPRR_CXMT
    // (Rotor 가속 시간 無/240RPM 도달시간 有, 정 정지 6sec)과 RPNA(Rotor
    // 가속 시간 無/240RPM 도달시간 無, 정 정지 6.5sec, 가감속 SW 확인 행
    // 추가)가 서로 다른 내용이었다. Pool에 남겨두면 한 설비군에서 수정 시
    // 다른 설비군에 그 내용이 그대로 전파되어 버리므로, 설비군별 독립
    // 템플릿으로 분리하고 Pool에서는 제외한다.
    {
      'id': 'common_vac_baseplate',
      'lrId': 'lr_2_12_baseplate',
      'lprrId': 'lprr_2_12_baseplate',
      'cxmtId': 'rtp_2_12_baseplate',
      'rpnaKrId': 'rpna_kr_2_12_baseplate',
      'rpnaOsId': 'rpna_os_2_12_baseplate',
    },
    {
      'id': 'common_vac_pyro_setting',
      'lrId': 'lr_2_13_pyro_setting',
      'lprrId': 'lprr_2_13_pyro_setting',
      'cxmtId': 'rtp_2_13_pyro_setting',
      'rpnaKrId': 'rpna_kr_2_13_pyro_setting',
      'rpnaOsId': 'rpna_os_2_13_pyro_setting',
    },
    {
      'id': 'common_vac_blackbody',
      'lrId': 'lr_2_15_blackbody',
      'lprrId': 'lprr_2_15_blackbody',
      'cxmtId': 'rtp_2_15_blackbody',
      'rpnaKrId': 'rpna_kr_2_15_blackbody',
      'rpnaOsId': 'rpna_os_2_15_blackbody',
    },
    // [제거됨] common_vac_lamp_pyro_zone/common_vac_lamp_watt: 원본 PDF
    // 재대조 결과 Pyro_7 담당 Zone 개수가 LR(6개)/LPRR·CXMT(4개)/
    // RPNA(8개)로 전부 다르고, Lamp Watt/Generation 값도 LR(615W/XG)과
    // RPNA(730W/5Gb)가 달라 "5개 양식 완전 동일"이 아니었다. 설비군별
    // 독립 템플릿으로 분리하고 Pool에서는 제외한다.
    {
      'id': 'common_vac_particle_management',
      'lrId': 'lr_4_4_particle_management',
      'lprrId': 'lprr_4_5_particle_management',
      'cxmtId': 'rtp_4_5_particle_management',
      'rpnaKrId': 'rpna_kr_4_4_particle_management',
      'rpnaOsId': 'rpna_os_4_4_particle_management',
    },
    {
      'id': 'common_vac_wire_connection_check_2',
      'lrId': 'lr_5_wire_connection_check_2',
      'lprrId': 'lprr_5_wire_connection_check_2',
      'cxmtId': 'rtp_5_wire_connection_check_2',
      'rpnaKrId': 'rpna_kr_5_wire_connection_check_2',
      'rpnaOsId': 'rpna_os_5_wire_connection_check_2',
    },
    {
      'id': 'common_vac_elec_setting_jumper',
      'lrId': 'lr_6_elec_setting_jumper',
      'lprrId': 'lprr_6_elec_setting_jumper',
      'cxmtId': 'rtp_6_elec_setting_jumper',
      'rpnaKrId': 'rpna_kr_6_elec_setting_jumper',
      'rpnaOsId': 'rpna_os_6_elec_setting_jumper',
    },
  ];

  /// VAC 공통 Pool 초기 시드 데이터 17건을 생성한다. [lr]/[lprr]/[lprrCxmt]/
  /// [rpnaKr]/[rpnaOs]는 이미 생성된 5개 양식(InspectionTemplateSet)을 그대로
  /// 전달받아, 그 안에서 실제 item을 찾아 Pool 원본(item)과 setItemIds를
  /// 구성한다(양식 쪽 코드를 중복 작성하지 않기 위함).
  static List<CommonInspectionItem> vacCommonPoolItems({
    required InspectionTemplateSet lr,
    required InspectionTemplateSet lprr,
    required InspectionTemplateSet lprrCxmt,
    required InspectionTemplateSet rpnaKr,
    required InspectionTemplateSet rpnaOs,
  }) {
    InspectionItemTemplate findIn(InspectionTemplateSet set, String id) =>
        set.items.firstWhere((it) => it.id == id);

    return _vacCommonPoolSpecs().map((spec) {
      final lrItem = findIn(lr, spec['lrId']!);
      return CommonInspectionItem(
        id: spec['id']!,
        poolId: CommonPoolId.vac,
        // Pool 원본은 LR(PM 개수가 가장 많은 쪽) 내용을 기준으로 저장한다.
        // RPNA 계열 전파 시에는 DataService._withPreservedPmColumns가 그
        // 양식의 기존 PM 개수를 보존하므로 데이터 손상이 없다.
        item: lrItem.copyWith(id: spec['id']!),
        linkedGroupIds: const ['grp_lr', 'grp_lprr', 'grp_rpna'],
        setItemIds: {
          lr.id: spec['lrId']!,
          lprr.id: spec['lprrId']!,
          lprrCxmt.id: spec['cxmtId']!,
          rpnaKr.id: spec['rpnaKrId']!,
          rpnaOs.id: spec['rpnaOsId']!,
        },
      );
    }).toList();
  }

  /// ATM 공통 Pool 스펙(48건). MP(SEC)/MP_SKH/MPn/LPO/LPO_SKH 5개 양식 전체에서
  /// InspectionItemTemplate.contentEqualsIgnoringPmCount 기준(제목 번호를 뺀
  /// 나머지 전체 필드 완전 동일, ATM은 전 설비군이 PM1/PM2 2챔버로 PM 개수
  /// 차이 자체가 없음)으로 비교해 "완전히 동일하다"고 확정된 48개 항목이다.
  /// Pool 원본은 MP(SEC) 내용을 기준으로 저장한다.
  static List<Map<String, String>> _atmCommonPoolSpecs() => const [
    {
      'id': 'common_atm_sticker',
      // title: Sticker 부착 확인 (OK / NG)
      'mpId': 'mp_1_1_sticker',
      'mpSkhId': 'mp_skh_1_1_sticker',
      'mpnId': 'mpn_1_1_sticker',
      'lpoId': 'lpo_1_1_sticker',
      'lpoSkhId': 'lpo_skh_1_1_sticker',
    },
    {
      'id': 'common_atm_imark',
      // title: I-Mark 확인 (OK / NG)
      'mpId': 'mp_1_2_imark',
      'mpSkhId': 'mp_skh_1_2_imark',
      'mpnId': 'mpn_1_2_imark',
      'lpoId': 'lpo_1_2_imark',
      'lpoSkhId': 'lpo_skh_1_2_imark',
    },
    {
      'id': 'common_atm_cover',
      // title: Cover류 부착 확인 (OK / NG)
      'mpId': 'mp_1_3_cover',
      'mpSkhId': 'mp_skh_1_3_cover',
      'mpnId': 'mpn_1_3_cover',
      'lpoId': 'lpo_1_3_cover',
      'lpoSkhId': 'lpo_skh_1_3_cover',
    },
    {
      'id': 'common_atm_paint',
      // title: 외관 도색 확인 (OK / NG)
      'mpId': 'mp_1_4_paint',
      'mpSkhId': 'mp_skh_1_4_paint',
      'mpnId': 'mpn_1_4_paint',
      'lpoId': 'lpo_1_4_paint',
      'lpoSkhId': 'lpo_skh_1_4_paint',
    },
    {
      'id': 'common_atm_label',
      // title: 표시 Label 부착 확인 (OK / NG)
      'mpId': 'mp_1_5_label',
      'mpSkhId': 'mp_skh_1_5_label',
      'mpnId': 'mpn_1_5_label',
      'lpoId': 'lpo_1_5_label',
      'lpoSkhId': 'lpo_skh_1_5_label',
    },
    {
      'id': 'common_atm_processkit',
      // title: Process Kit 육안 확인 (OK / NG)
      'mpId': 'mp_1_7_processkit',
      'mpSkhId': 'mp_skh_1_7_processkit',
      'mpnId': 'mpn_1_7_processkit',
      'lpoId': 'lpo_1_7_processkit',
      'lpoSkhId': 'lpo_skh_1_7_processkit',
    },
    {
      'id': 'common_atm_emo_cover',
      // title: EMO Cover 장착 확인 (국내 SEC 미 장착)
      'mpId': 'mp_1_8_emo_cover',
      'mpSkhId': 'mp_skh_1_8_emo_cover',
      'mpnId': 'mpn_1_8_emo_cover',
      'lpoId': 'lpo_1_8_emo_cover',
      'lpoSkhId': 'lpo_skh_1_8_emo_cover',
    },
    {
      'id': 'common_atm_lamp_vacpack',
      // title: Lamp 진공 포장
      'mpId': 'mp_1_9_lamp_vacpack',
      'mpSkhId': 'mp_skh_1_9_lamp_vacpack',
      'mpnId': 'mpn_1_9_lamp_vacpack',
      'lpoId': 'lpo_1_9_lamp_vacpack',
      'lpoSkhId': 'lpo_skh_1_9_lamp_vacpack',
    },
    {
      'id': 'common_atm_exhaust_fix',
      // title: 출하 시 Exhaust Line 고정
      'mpId': 'mp_1_10_exhaust_fix',
      'mpSkhId': 'mp_skh_1_10_exhaust_fix',
      'mpnId': 'mpn_1_10_exhaust_fix',
      'lpoId': 'lpo_1_10_exhaust_fix',
      'lpoSkhId': 'lpo_skh_1_10_exhaust_fix',
    },
    {
      'id': 'common_atm_gasbox_damper',
      // title: Gas Box Damper 추가
      'mpId': 'mp_1_11_gasbox_damper',
      'mpSkhId': 'mp_skh_1_11_gasbox_damper',
      'mpnId': 'mpn_1_11_gasbox_damper',
      'lpoId': 'lpo_1_11_gasbox_damper',
      'lpoSkhId': 'lpo_skh_1_11_gasbox_damper',
    },
    {
      'id': 'common_atm_chamber_leak',
      // title: Chamber Leak Check (Test Value)
      'mpId': 'mp_2_1_chamber_leak',
      'mpSkhId': 'mp_skh_2_1_chamber_leak',
      'mpnId': 'mpn_2_1_chamber_leak',
      'lpoId': 'lpo_2_1_chamber_leak',
      'lpoSkhId': 'lpo_skh_2_1_chamber_leak',
    },
    {
      'id': 'common_atm_pressure_control',
      // title: Pressure Control Check (Test Value)
      'mpId': 'mp_2_6_pressure_control',
      'mpSkhId': 'mp_skh_2_7_pressure_control',
      'mpnId': 'mpn_2_5_pressure_control',
      'lpoId': 'lpo_2_5_pressure_control',
      'lpoSkhId': 'lpo_skh_2_7_pressure_control',
    },
    {
      'id': 'common_atm_baratron_setting',
      // title: Baratron Gauge Setting Check (Value)
      'mpId': 'mp_2_8_baratron_setting',
      'mpSkhId': 'mp_skh_2_9_baratron_setting',
      'mpnId': 'mpn_2_7_baratron_setting',
      'lpoId': 'lpo_2_7_baratron_setting',
      'lpoSkhId': 'lpo_skh_2_9_baratron_setting',
    },
    {
      'id': 'common_atm_pcw_flow',
      // title: PCW Flow Check
      'mpId': 'mp_2_12_pcw_flow',
      'mpSkhId': 'mp_skh_2_13_pcw_flow',
      'mpnId': 'mpn_2_11_pcw_flow',
      'lpoId': 'lpo_2_11_pcw_flow',
      'lpoSkhId': 'lpo_skh_2_13_pcw_flow',
    },
    {
      'id': 'common_atm_eurotherm',
      // title: Eurotherm Setting Check (OK / NG)
      'mpId': 'mp_2_13_eurotherm',
      'mpSkhId': 'mp_skh_2_14_eurotherm',
      'mpnId': 'mpn_2_12_eurotherm',
      'lpoId': 'lpo_2_12_eurotherm',
      'lpoSkhId': 'lpo_skh_2_14_eurotherm',
    },
    {
      'id': 'common_atm_pt_gauge_zero',
      // title: PT Gauge Zero Check
      'mpId': 'mp_2_14_pt_gauge_zero',
      'mpSkhId': 'mp_skh_2_15_pt_gauge_zero',
      'mpnId': 'mpn_2_13_pt_gauge_zero',
      'lpoId': 'lpo_2_13_pt_gauge_zero',
      'lpoSkhId': 'lpo_skh_2_15_pt_gauge_zero',
    },
    {
      'id': 'common_atm_smoke_detector',
      // title: Smoke Detector Check
      'mpId': 'mp_2_18_smoke_detector',
      'mpSkhId': 'mp_skh_2_17_smoke_detector',
      'mpnId': 'mpn_2_17_smoke_detector',
      'lpoId': 'lpo_2_15_smoke_detector',
      'lpoSkhId': 'lpo_skh_2_17_smoke_detector',
    },
    {
      'id': 'common_atm_maglev1',
      // title: K-Maglev Check (1) - 기본 항목
      'mpId': 'mp_2_19_maglev',
      'mpSkhId': 'mp_skh_2_18_maglev',
      'mpnId': 'mpn_2_18_maglev',
      'lpoId': 'lpo_2_16_maglev',
      'lpoSkhId': 'lpo_skh_2_18_maglev',
    },
    {
      'id': 'common_atm_maglev2',
      // title: K-Maglev Check (2) - Maglev 부상 Gain Check
      'mpId': 'mp_2_19a_maglev_gain',
      'mpSkhId': 'mp_skh_2_18a_maglev_gain',
      'mpnId': 'mpn_2_18a_maglev_gain',
      'lpoId': 'lpo_2_16a_maglev_gain',
      'lpoSkhId': 'lpo_skh_2_18a_maglev_gain',
    },
    {
      'id': 'common_atm_maglev3',
      // title: K-Maglev Check (3) - Maglev Motor Gain Check
      'mpId': 'mp_2_19b_maglev_motor_gain',
      'mpSkhId': 'mp_skh_2_18b_maglev_motor_gain',
      'mpnId': 'mpn_2_18b_maglev_motor_gain',
      'lpoId': 'lpo_2_16b_maglev_motor_gain',
      'lpoSkhId': 'lpo_skh_2_18b_maglev_motor_gain',
    },
    {
      'id': 'common_atm_maglev4',
      // title: K-Maglev Check (4) - Maglev Hall Optimize Option Check
      'mpId': 'mp_2_19c_maglev_hall_optimize',
      'mpSkhId': 'mp_skh_2_18c_maglev_hall_optimize',
      'mpnId': 'mpn_2_18c_maglev_hall_optimize',
      'lpoId': 'lpo_2_16c_maglev_hall_optimize',
      'lpoSkhId': 'lpo_skh_2_18c_maglev_hall_optimize',
    },
    {
      'id': 'common_atm_baseplate',
      // title: Base Plate ~ Wafer 높이 확인
      'mpId': 'mp_2_20_baseplate_wafer',
      'mpSkhId': 'mp_skh_2_19_baseplate_wafer',
      'mpnId': 'mpn_2_19_baseplate_wafer',
      'lpoId': 'lpo_2_17_baseplate_wafer',
      'lpoSkhId': 'lpo_skh_2_19_baseplate_wafer',
    },
    {
      'id': 'common_atm_signal_tower',
      // title: Signal Tower Check (OK / NG)
      'mpId': 'mp_2_21_signal_tower',
      'mpSkhId': 'mp_skh_2_20_signal_tower',
      'mpnId': 'mpn_2_20_signal_tower',
      'lpoId': 'lpo_2_18_signal_tower',
      'lpoSkhId': 'lpo_skh_2_20_signal_tower',
    },
    {
      'id': 'common_atm_pyro_setting',
      // title: Pyrometer Setting Check (OK / NG)
      'mpId': 'mp_2_22_pyro_setting',
      'mpSkhId': 'mp_skh_2_21_pyro_setting',
      'mpnId': 'mpn_2_21_pyro_setting',
      'lpoId': 'lpo_2_19_pyro_setting',
      'lpoSkhId': 'lpo_skh_2_21_pyro_setting',
    },
    {
      'id': 'common_atm_pyro_sn',
      // title: Pyrometer Serial Number Check
      'mpId': 'mp_2_23_pyro_sn',
      'mpSkhId': 'mp_skh_2_22_pyro_sn',
      'mpnId': 'mpn_2_22_pyro_sn',
      'lpoId': 'lpo_2_20_pyro_sn',
      'lpoSkhId': 'lpo_skh_2_22_pyro_sn',
    },
    {
      'id': 'common_atm_blackbody',
      // title: Black Body Calibration Check
      'mpId': 'mp_2_24_blackbody',
      'mpSkhId': 'mp_skh_2_23_blackbody',
      'mpnId': 'mpn_2_23_blackbody',
      'lpoId': 'lpo_2_21_blackbody',
      'lpoSkhId': 'lpo_skh_2_23_blackbody',
    },
    {
      'id': 'common_atm_response_cal',
      // title: Response Calibration Check
      'mpId': 'mp_2_25_response_cal',
      'mpSkhId': 'mp_skh_2_24_response_cal',
      'mpnId': 'mpn_2_24_response_cal',
      'lpoId': 'lpo_2_22_response_cal',
      'lpoSkhId': 'lpo_skh_2_24_response_cal',
    },
    {
      'id': 'common_atm_reflection',
      // title: Reflection Check
      'mpId': 'mp_2_26_reflection',
      'mpSkhId': 'mp_skh_2_25_reflection',
      'mpnId': 'mpn_2_25_reflection',
      'lpoId': 'lpo_2_23_reflection',
      'lpoSkhId': 'lpo_skh_2_25_reflection',
    },
    {
      'id': 'common_atm_auto_response',
      // title: Auto Response Reflection Check
      'mpId': 'mp_2_27_auto_response',
      'mpSkhId': 'mp_skh_2_26_auto_response',
      'mpnId': 'mpn_2_26_auto_response',
      'lpoId': 'lpo_2_24_auto_response',
      'lpoSkhId': 'lpo_skh_2_26_auto_response',
    },
    {
      'id': 'common_atm_lamp_pyro_zone',
      // title: Lamp Check
      'mpId': 'mp_2_28_lamp_pyro_zone',
      'mpSkhId': 'mp_skh_2_27a_lamp_pyro_zone',
      'mpnId': 'mpn_2_27_lamp_pyro_zone',
      'lpoId': 'lpo_2_25_lamp_pyro_zone',
      'lpoSkhId': 'lpo_skh_2_27_lamp_pyro_zone',
    },
    {
      'id': 'common_atm_lamp_watt',
      // title: Lamp Check - Watt/수량/Lot
      'mpId': 'mp_2_28_lamp_watt',
      'mpSkhId': 'mp_skh_2_27b_lamp_watt',
      'mpnId': 'mpn_2_27_lamp_watt',
      'lpoId': 'lpo_2_25_lamp_watt',
      'lpoSkhId': 'lpo_skh_2_27_lamp_watt',
    },
    {
      'id': 'common_atm_mux_power',
      // title: Mux Board Power Set Check
      'mpId': 'mp_2_29_mux_power',
      'mpSkhId': 'mp_skh_2_28_mux_power',
      'mpnId': 'mpn_2_28_mux_power',
      'lpoId': 'lpo_2_26_mux_power',
      'lpoSkhId': 'lpo_skh_2_28_mux_power',
    },
    {
      'id': 'common_atm_efem_fluorescent',
      // title: EFEM 형광등 Type 확인
      'mpId': 'mp_2_30_efem_fluorescent',
      'mpSkhId': 'mp_skh_2_29_efem_fluorescent',
      'mpnId': 'mpn_2_29_efem_fluorescent',
      'lpoId': 'lpo_2_27_efem_fluorescent',
      'lpoSkhId': 'lpo_skh_2_29_efem_fluorescent',
    },
    {
      'id': 'common_atm_robot_sn',
      // title: Robot Serial Number
      'mpId': 'mp_2_32_robot_sn',
      'mpSkhId': 'mp_skh_2_31_robot_sn',
      'mpnId': 'mpn_2_31_robot_sn',
      'lpoId': 'lpo_2_29_robot_sn',
      'lpoSkhId': 'lpo_skh_2_31_robot_sn',
    },
    {
      'id': 'common_atm_robot_data',
      // title: Robot Data
      'mpId': 'mp_2_34_robot_data',
      'mpSkhId': 'mp_skh_2_35_robot_data',
      'mpnId': 'mpn_2_33_robot_data',
      'lpoId': 'lpo_2_31_robot_data',
      'lpoSkhId': 'lpo_skh_2_35_robot_data',
    },
    {
      'id': 'common_atm_robot_teaching',
      // title: Robot Data - Teaching Data
      'mpId': 'mp_2_34b_robot_teaching',
      'mpSkhId': 'mp_skh_2_35b_robot_teaching',
      'mpnId': 'mpn_2_33b_robot_teaching',
      'lpoId': 'lpo_2_31b_robot_teaching',
      'lpoSkhId': 'lpo_skh_2_35b_robot_teaching',
    },
    {
      'id': 'common_atm_processed_sn',
      // title: 가공품 Serial Number Check
      'mpId': 'mp_2_35_processed_sn',
      'mpSkhId': 'mp_skh_2_36_processed_sn',
      'mpnId': 'mpn_2_34_processed_sn',
      'lpoId': 'lpo_2_32_processed_sn',
      'lpoSkhId': 'lpo_skh_2_36_processed_sn',
    },
    {
      'id': 'common_atm_heaterblock_gn2',
      // title: Heater Block GN2 Check
      'mpId': 'mp_2_37_heaterblock_gn2',
      'mpSkhId': 'mp_skh_2_38_heaterblock_gn2',
      'mpnId': 'mpn_2_36_heaterblock_gn2',
      'lpoId': 'lpo_2_34_heaterblock_gn2',
      'lpoSkhId': 'lpo_skh_2_38_heaterblock_gn2',
    },
    {
      'id': 'common_atm_regulator_pt',
      // title: Regulator PT Pressure Check
      'mpId': 'mp_2_38_regulator_pt',
      'mpSkhId': 'mp_skh_2_39_regulator_pt',
      'mpnId': 'mpn_2_37_regulator_pt',
      'lpoId': 'lpo_2_35_regulator_pt',
      'lpoSkhId': 'lpo_skh_2_39_regulator_pt',
    },
    {
      'id': 'common_atm_o2_analyzer_vv',
      // title: O2 Analyzer V/V Check
      'mpId': 'mp_2_39_o2_analyzer_vv',
      'mpSkhId': 'mp_skh_2_40_o2_analyzer_vv',
      'mpnId': 'mpn_2_38_o2_analyzer_vv',
      'lpoId': 'lpo_2_36_o2_analyzer_vv',
      'lpoSkhId': 'lpo_skh_2_40_o2_analyzer_vv',
    },
    {
      'id': 'common_atm_gn2_leak',
      // title: GN2 Line Leak Check (Initial Pressure: 0.4~0.6MPa)
      'mpId': 'mp_2_40_gn2_leak',
      'mpSkhId': 'mp_skh_2_42_gn2_leak',
      'mpnId': 'mpn_2_39_gn2_leak',
      'lpoId': 'lpo_2_37_gn2_leak',
      'lpoSkhId': 'lpo_skh_2_42_gn2_leak',
    },
    {
      'id': 'common_atm_hot_cycle',
      // title: Hot Cycle Test (100slot / Chamber)
      'mpId': 'mp_4_1_hot_cycle',
      'mpSkhId': 'mp_skh_4_1_hot_cycle',
      'mpnId': 'mpn_4_1_hot_cycle',
      'lpoId': 'lpo_4_1_hot_cycle',
      'lpoSkhId': 'lpo_skh_4_1_hot_cycle',
    },
    {
      'id': 'common_atm_edgering_seasoning',
      // title: Edge Ring RTO Seasoning
      'mpId': 'mp_4_2_edgering_seasoning',
      'mpSkhId': 'mp_skh_4_3_edgering_seasoning',
      'mpnId': 'mpn_4_2_edgering_seasoning',
      'lpoId': 'lpo_4_2_edgering_seasoning',
      'lpoSkhId': 'lpo_skh_4_3_edgering_seasoning',
    },
    {
      'id': 'common_atm_rto_profile',
      // title: RTO Profile (Zero Offset)
      'mpId': 'mp_4_3_rto_profile',
      'mpSkhId': 'mp_skh_4_4_rto_profile',
      'mpnId': 'mpn_4_3_rto_profile',
      'lpoId': 'lpo_4_3_rto_profile',
      'lpoSkhId': 'lpo_skh_4_4_rto_profile',
    },
    {
      'id': 'common_atm_particle_management',
      // title: Particle Management Actions
      'mpId': 'mp_4_5_particle_management',
      'mpSkhId': 'mp_skh_4_6_particle_management',
      'mpnId': 'mpn_4_5_particle_management',
      'lpoId': 'lpo_4_5_particle_management',
      'lpoSkhId': 'lpo_skh_4_6_particle_management',
    },
    {
      'id': 'common_atm_particle_test',
      // title: Particle Test (Clean Booth 적용, FFU 미가동)
      'mpId': 'mp_4_6_particle_test',
      'mpSkhId': 'mp_skh_4_7_particle_test',
      'mpnId': 'mpn_4_6_particle_test',
      'lpoId': 'lpo_4_6_particle_test',
      'lpoSkhId': 'lpo_skh_4_7_particle_test',
    },
    {
      'id': 'common_atm_wire_connection_check_1',
      // title: WIRE CONNECTION CHECK (1)
      'mpId': 'mp_5_wire_connection_check_1',
      'mpSkhId': 'mp_skh_5_wire_connection_check_1',
      'mpnId': 'mpn_5_wire_connection_check_1',
      'lpoId': 'lpo_5_wire_connection_check_1',
      'lpoSkhId': 'lpo_skh_5_wire_connection_check_1',
    },
    {
      'id': 'common_atm_wire_connection_check_2',
      // title: WIRE CONNECTION CHECK (2)
      'mpId': 'mp_5_wire_connection_check_2',
      'mpSkhId': 'mp_skh_5_wire_connection_check_2',
      'mpnId': 'mpn_5_wire_connection_check_2',
      'lpoId': 'lpo_5_wire_connection_check_2',
      'lpoSkhId': 'lpo_skh_5_wire_connection_check_2',
    },
  ];

  /// ATM 공통 Pool 초기 시드 데이터 48건을 생성한다. [mp]/[mpSkh]/[mpn]/[lpo]/
  /// [lpoSkh]는 이미 생성된 5개 양식(InspectionTemplateSet)을 그대로 전달받아,
  /// 그 안에서 실제 item을 찾아 Pool 원본(item)과 setItemIds를 구성한다
  /// (vacCommonPoolItems()와 동일한 패턴).
  static List<CommonInspectionItem> atmCommonPoolItems({
    required InspectionTemplateSet mp,
    required InspectionTemplateSet mpSkh,
    required InspectionTemplateSet mpn,
    required InspectionTemplateSet lpo,
    required InspectionTemplateSet lpoSkh,
  }) {
    InspectionItemTemplate findIn(InspectionTemplateSet set, String id) =>
        set.items.firstWhere((it) => it.id == id);

    return _atmCommonPoolSpecs().map((spec) {
      final mpItem = findIn(mp, spec['mpId']!);
      return CommonInspectionItem(
        id: spec['id']!,
        poolId: CommonPoolId.atm,
        // Pool 원본은 MP(SEC) 내용을 기준으로 저장한다.
        item: mpItem.copyWith(id: spec['id']!),
        linkedGroupIds: const ['grp_mp', 'grp_mpn', 'grp_lpo'],
        setItemIds: {
          mp.id: spec['mpId']!,
          mpSkh.id: spec['mpSkhId']!,
          mpn.id: spec['mpnId']!,
          lpo.id: spec['lpoId']!,
          lpoSkh.id: spec['lpoSkhId']!,
        },
      );
    }).toList();
  }
}
