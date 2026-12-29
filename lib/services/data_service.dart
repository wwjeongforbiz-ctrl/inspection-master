import 'package:flutter/foundation.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:uuid/uuid.dart';

import '../models/customer.dart';
import '../models/site.dart';
import '../models/equip.dart';
import '../models/inspection_item_template.dart';
import '../models/inspection_result.dart';
import '../models/common_inspection_item.dart';
import '../data/seed_data.dart';
import '../utils/customer_order.dart';
import '../utils/common_pool.dart';

/// Hive 기반 로컬 데이터 서비스 (앱 전체 상태의 단일 소스)
class DataService extends ChangeNotifier {
  static const _boxCustomers = 'customers';
  static const _boxSites = 'sites';
  static const _boxGroups = 'equip_groups';
  static const _boxUnits = 'equip_units';
  static const _boxTemplates = 'template_sets';
  static const _boxCommonItems = 'common_items';
  // [요청 반영] ATM/VAC 공통 검수 항목 Pool 전용 Hive 박스. 기존
  // _boxCommonItems('공통 항목(모든 설비군 공통, 예: ESD Label)')와는 완전히
  // 별개 저장소이며, 혼동 방지를 위해 'common_pool_items'로 명명한다.
  static const _boxCommonPoolItems = 'common_pool_items';
  static const _boxSessions = 'inspection_sessions';
  static const _boxMeta = 'meta';

  late Box _customersBox;
  late Box _sitesBox;
  late Box _groupsBox;
  late Box _unitsBox;
  late Box _templatesBox;
  late Box _commonItemsBox;
  late Box _commonPoolItemsBox;
  late Box _sessionsBox;
  late Box _metaBox;

  final _uuid = const Uuid();

  List<Customer> customers = [];
  List<Site> sites = [];
  List<EquipGroup> groups = [];
  List<EquipUnit> units = [];
  List<InspectionTemplateSet> templateSets = [];
  List<InspectionItemTemplate> commonItems = [];
  List<CommonInspectionItem> commonPoolItems = [];
  List<InspectionSession> sessions = [];

  Future<void> init() async {
    await Hive.initFlutter();
    _customersBox = await Hive.openBox(_boxCustomers);
    _sitesBox = await Hive.openBox(_boxSites);
    _groupsBox = await Hive.openBox(_boxGroups);
    _unitsBox = await Hive.openBox(_boxUnits);
    _templatesBox = await Hive.openBox(_boxTemplates);
    _commonItemsBox = await Hive.openBox(_boxCommonItems);
    _commonPoolItemsBox = await Hive.openBox(_boxCommonPoolItems);
    _sessionsBox = await Hive.openBox(_boxSessions);
    _metaBox = await Hive.openBox(_boxMeta);

    // 시드 데이터 스키마/내용이 바뀔 때마다 이 버전을 올리면 기존 로컬 데이터를
    // 지우고 새 템플릿(예: 실제 문서 기반 RTP600 재구성)으로 다시 시딩한다.
    // 단, 이미 진행 중인 검사 세션(inspection_sessions)은 보존한다.
    // v9: 2.5 Gas Flow Test Check Point 9행(N2 30SLM/50SLM 각 2회 등장)이
    // 코드에는 반영되어 있었으나 seedVersion이 올라가지 않아 이미 시딩된
    // 기기/브라우저에는 예전 데이터(행 누락)가 그대로 남아있던 문제 수정.
    // v10: 2.6 MFC Serial Number Check 행 순서를 "가스 종류별 그룹(N/O →
    // 각 가스별 CH#A/B/C)"에서 원본 문서와 동일한 "채널별 그룹(CH#A 9개 →
    // CH#B 9개 → CH#C 9개)"으로 변경.
    // v11: [버그 수정] v10 이후(2.11 K-Maglev Check photos→referenceImageUrls
    // 전환, aa08a15/dfd301b)에서 seedVersion을 올리지 않아, 이미 seedVersion
    // 10으로 시딩된 기기/브라우저는 _templatesBox(템플릿 저장소)가 전혀
    // 재시딩되지 않고 예전 템플릿(참고사진 행 없음, photoSlotLabels만 있는
    // 버전)이 그대로 남아있었다. 그 결과 _resyncMaglevReferenceRows()가
    // 참조하는 templateSets 자체가 구버전이라 아무 것도 복원하지 못했고,
    // 새로 만드는 세션도 구버전 템플릿으로 생성되어 "미촬영" 슬롯이 계속
    // 보였다. seedVersion을 올려 _templatesBox를 강제로 재시딩한다(세션은
    // 여전히 보존됨).
    // v12: 2.13 Pyrometer Setting Check의 통합 item.footnote(Excel 붙여넣기/
    // Re-Calibration→OK + 654℃/828℃ 설명)를 Cavity Factor Table / Gain
    // Options 각 행의 imageNote로 분리(TableRowTemplate.imageNote 신규
    // 필드 추가)했으므로 _templatesBox를 재시딩해야 새 필드가 반영된다.
    // v13: [버그 수정] 4.4 Edge Ring RTO Seasoning의 Check Point 라벨에
    // Spec 값까지 섞여 있던 것("CH#A >20매", specText="20")을 분리
    // (label="CH#A", specText=">20매")했으나 seedVersion을 올리지 않아
    // 이미 v12로 시딩된 브라우저는 _templatesBox 자체가 재시딩되지 않고
    // 예전 라벨/Spec이 그대로 남아있던 문제 수정. seedVersion을 올려
    // _templatesBox를 재시딩하고, _resyncEdgeRingSeasoningLabels()로 기존
    // 세션의 라벨/Spec도 위치 기준으로 최신화한다.
    // v14: 2.35 TM Wafer Sensor / 2.36 EFEM Light Curtain / 6 ELEC SETTING·
    // JUMPER CONNECTOR CHECK 항목에 원본 문서에는 없는 항목 레벨 촬영 슬롯
    // (photos: 'I Type 설정'/'Fork Type 설정', 'EFEM Light Curtain',
    // 'POWER VACCINE 다이얼' 등 4종)이 참고사진(referenceImageUrls)과 별개로
    // 중복 남아있어 화면에 불필요한 "미촬영" 슬롯이 추가로 표시되던 문제
    // 수정. 원본 대조 결과 해당 사진들은 모두 고정 참고사진일 뿐 검사자가
    // 별도로 촬영하는 항목이 아니므로 photos 필드를 제거(2.35는 I/Fork Type
    // 캡션을 referenceImageLabels로 이전). _resyncItemPhotoSlots()가 이미
    // _loadAll()에서 호출되므로 기존 세션의 item.photoSlots도 빈 배열로
    // 자동 정리된다. seedVersion을 올려 _templatesBox를 재시딩한다.
    // v15: [버그 수정] 4.4 Edge Ring RTO Seasoning의 Check Result가 원본
    // 문서(실제 매수/Type 값을 입력)와 다르게 cellKind가 okNg(OK/NG 토글)로
    // 되어 있어 결과가 OK/NG로만 표시되던 문제 수정. CH#A/B/C 매수 행을
    // number(specMin:20, unit:'매'), Type 행을 text로 변경. seedVersion을
    // 올려 _templatesBox를 재시딩하고, _resyncEdgeRingSeasoningLabels()로
    // 기존 세션의 cellKindStr/specMin/specMax/unit도 함께 최신화하며 기존
    // okNg judge 값은 의미가 달라 새 종류에 맞는 빈 셀로 초기화한다.
    // v16: [버그 수정] 2.35 TM Wafer Sensor Position Check에 원본 문서의
    // "Station | Left Sensor Num | Right Sensor Num" 데이터 표(Load Lock
    // A/B, Chamber A/B/C 5행)가 빠져 있어, 화면/PDF/Word에 참고 사진(I
    // Type/Fork Type 다이어그램)만 나오고 실제 데이터 표는 전혀 나오지
    // 않던 문제 수정. columns를 ['결과'] 1열에서 ['Left Sensor Num',
    // 'Right Sensor Num'] 2열로 바꾸고 Station 5행을 추가했으므로(표 구조
    // 자체가 바뀜) 위치/개수 기준 부분 동기화가 아니라 _templatesBox
    // 재시딩만 수행한다. 이미 완료되어 저장된 과거 세션은 원본 스냅샷을
    // 그대로 보존하고(과거 기록 임의 변경 금지 원칙), 이 항목을 아직
    // 진행하지 않은 세션과 새로 생성되는 세션부터 새 표 구조가 적용된다.
    // v17: [기능 구현] CellKind.choice(정해진 옵션 중 선택)가 데이터
    // 모델에만 정의되어 있고 화면/PDF/Word 어디에도 실제 렌더링 로직이
    // 없어 완전히 미사용 상태였던 문제 수정. 화면에 선택 버튼(바텀시트)
    // UI를 추가하고 PDF/Word는 text와 동일하게 textValue를 표시하도록
    // 구현했다. 동시에 원래 "정해진 옵션 중 선택"해야 했지만 자유
    // 텍스트(text)로 잘못 만들어져 있던 2.31 TM Robot Blade Type
    // (Quartz Blade: I/Fork), 2.32 Load Lock Shelf Type(Load Lock A/B:
    // Original/Point Contact), 4.4 Edge Ring RTO Seasoning(CH#A/B/C
    // Type: K/W) 3개 항목을 choice로 전환했다. seedVersion을 올려
    // _templatesBox를 재시딩하고, _resyncItemTextFromTemplates()/
    // _resyncEdgeRingSeasoningLabels()로 기존 세션의 cellKindStr/
    // choiceOptions도 함께 최신화하며(라벨/행 개수는 그대로이므로 위치
    // 매칭), cellKind가 바뀐 행은 기존 자유 텍스트 입력값이 새 선택지와
    // 정확히 일치한다는 보장이 없어 빈 셀로 초기화한다.
    // v18: [요청 수정] PART III S/W Check (1) CTC 설정 / (2) Process PM
    // 설정 항목이 Check Point에 대한 OK/NG 결과만 필요한데도 Spec 열이
    // 표시되고 있었고(모든 행이 spec='-'인 무의미한 열), 제목 아래에
    // 설비/시트마다 담당자가 달라 의미 없는 특정 담당자 이름("이혜린
    // 확인 항목")이 description으로 고정 노출되고 있던 문제 수정.
    // hideSpecColumn: true로 Spec 열을 숨기고 description을 제거했다.
    // seedVersion을 올려 _templatesBox를 재시딩하고,
    // _resyncItemTextFromTemplates()가 이미 description/hideSpecColumn을
    // 동기화하므로 기존 세션도 자동으로 최신 상태로 갱신된다.
    // v19: [요청 수정] 1.1 Sticker 부착 확인 항목의 촬영 슬롯에서 원본
    // 문서(6페이지) 대비 마지막 "명판" 사진란이 누락되어 있던 문제 수정.
    // 과거 커밋(dc7fa0e)에서 "3+3 고정 배열을 맞추기 위해" 원본에 없는
    // 슬롯이라 판단해 제거했었으나, 원본 PDF를 pdftoppm으로 직접 렌더링해
    // 재확인한 결과 명판 사진은 6장(3+3) 배치 뒤 다음 페이지 상단에 단독
    // 1장으로 실제 존재함을 확인함(총 7장이 맞음). photos 배열 마지막에
    // '명판'을 복원했다. _resyncItemPhotoSlots()가 photoSlotLabels 기준으로
    // 기존 세션의 photoSlots를 자동 동기화(라벨 매칭으로 기존 사진 보존,
    // 신규 라벨은 빈 슬롯 추가)하므로 별도 마이그레이션 로직은 불필요하다.
    // v20: [요청 반영] 고객사/사이트/설비군 매핑 스프레드시트(48개 조합)를
    // seed_data.dart에 반영. 고객사 4곳(SCS, ATST, CHJS, K社) 및 사이트
    // 28개, 설비군 11개(LR3, RPA2, SP, RPNA(1CH), RPNA(2CH), DGS,
    // RTH2(1CH), RTP600 등)를 신규 추가했다. 기존 site_sec_p3(P3라인)는
    // 매핑표상 SEC/P3D에 대응하여 site_sec_p3d로 재구성했고, 기존
    // eq_1/eq_2(LR, SEC)·eq_3(MP, SKH)·eq_4(LPRR, CXMT, 테스트/관리자
    // 데모 세션에서 하드코딩 참조됨)는 값과 id를 그대로 유지한 채 새
    // site id에 맞춰 siteId만 갱신했다. 매핑표상 실제 설비 호기(일련번호)
    // 정보가 없는 나머지 (사이트, 설비군) 조합은 serialNo="등록 대기"인
    // placeholder 호기를 1대씩 생성해 홈 화면 드롭다운에서 해당 사이트의
    // 설비군이 조회되도록 했다(EquipGroup↔Site 관계가 EquipUnit을 거쳐
    // 간접 계산되는 현재 구조 유지, 모델/쿼리 로직 변경 없음).
    // v21: [요청 반영] WIRE CONNECTION CHECK(427개 Check Point, 121개 구분
    // 그룹)가 다열 배치를 적용해도 한 화면에 다 들어오지 않아 스크롤이
    // 발생했다. 그룹을 쪼개지 않는 선에서 절반으로 나눠 "WIRE CONNECTION
    // CHECK (1)"(rtp_5_wire_connection_check_1, 그룹 1~63)/"(2)"
    // (rtp_5_wire_connection_check_2, 그룹 64~121) 두 개의 검사 항목으로
    // 분리했다(기존 rtp_5_wire_connection_check id는 더 이상 사용 안 함).
    // seedVersion을 올려 _templatesBox를 재시딩해야 새 항목 2개가 반영된다.
    // v22: [요청 반영] 설비군 코드 정리. RPNA/RPNA(1CH)/RPNA(2CH)로 나뉘어
    // 있던 설비군을 RPNA 하나로 통일하고, RTH2(1CH)는 RTH2로 단순화했다.
    // SP(SEC/16L 전용), DGS(SKH/P&T6 전용) 설비군은 완전히 제거했다(16L은
    // LR만 남고, P&T6은 설비군 없는 사이트로 남음). seed_data.dart의
    // _siteGroupMap/_groupDisplayNames 변경에 맞춰 _groupsBox/_unitsBox도
    // 재시딩해야 예전 grp_rpna_1ch/grp_rpna_2ch/grp_rth2_1ch/grp_sp/grp_dgs
    // id가 남지 않는다.
    // v23: [요청 반영] "1.1 Sticker 부착 확인"/"1.2 I-Mark 확인" 항목 하단
    // 사진이 작업자가 매번 촬영해야 하는 슬롯(photos)으로 돼 있었는데,
    // 실제로는 "사진찍는게 아니라 참고 사진이 필요한 것"이라는 요청에 따라
    // 원본 검수 문서에서 크롭한 고정 참고 이미지(referenceImageUrls)로
    // 전환했다. seedVersion을 올려 _templatesBox를 재시딩해야 새 "사진
    // 참조" 행이 반영된다(_resyncMaglevReferenceRows가 기존 세션도 보정).
    // v24: [요청 반영] "1.6 Cable 고정상태 확인" 항목도 동일하게 photos
    // 촬영 슬롯 → referenceImageUrls 고정 참고사진("사진 참조" 행)으로
    // 전환. 원본 문서 12페이지에서 크롭한 4장(Cable 고정도/길이 최적화
    // 시공/Cable 곡률반경/Cable 분리 정리)을 고정 표시한다.
    // v25: [버그 수정] "사진 참조"/"Stator Align"/"SCB Check"/"Power Control
    // Boards Information" 등 참고사진 전용 행에 불필요한 OK/NG 판정 버튼이
    // 표시되던 문제를 수정(displayOnly 플래그 추가). _resyncDisplayOnlyRows가
    // 기존 세션도 보정한다.
    // v26: 1.3 Cover류 부착/1.4 외관 도색/1.5 표시 Label 부착도 1.1/1.2/1.6과
    // 동일하게 photos(촬영 슬롯) → referenceImageUrls(고정 참고사진, 원본
    // 문서 8~11페이지에서 정밀 크롭) 전환. displayOnly=true로 OK/NG 버튼 없음.
    // v27: [정정, 중요] v25의 displayOnly 접근 자체가 설계 오류였음을
    // 사용자가 명확히 정정: "사진 참조 행 자체가 있으면 안 된다"(버튼만
    // 숨기는 게 아니라 행을 완전히 제거해야 함). 원본 문서를 재확인한 결과
    // "사진 참조)"는 표의 행이 아니라 표(Check Point) 아래에 별도로 배치된
    // 텍스트 헤딩 + 사진 그리드였다. 1.1~1.6 템플릿에서 "사진 참조" 더미
    // 행(TableRowTemplate)을 완전히 삭제하고, 해당 사진들을
    // InspectionItemTemplate.referenceImageUrls(항목/섹션 레벨, 신규 필드)로
    // 이전했다. 화면에서는 표 바로 아래에 "사진 참조)" 텍스트와 함께 사진
    // 그리드로 표시되며(_itemReferenceImageBlock), PDF/Word 출력도 동일하게
    // 반영했다. seedVersion을 올려 _templatesBox를 재시딩하고,
    // _removeLegacyPhotoReferenceRows()로 기존 세션에 남은 "사진 참조" 더미
    // 행도 제거한다(2.11 Maglev의 Stator Align/SCB Check, 2.19 Mux Power의
    // Power Control Boards Information 행은 사용자가 지적한 "사진 참조"라는
    // 이름이 아니며 원본 대조 검증이 안 된 상태라 이번 정정 대상에서 제외).
    // v28: 1.7 Process Kit에 Edge Ring 고정 참고사진(합격 시편, 원본 그대로
    // 삽입, referenceImageUrls)과 Edge Ring 실측 촬영 슬롯(PM1/PM2/PM3,
    // 항목 레벨 photoSlotLabels)을 추가. 사용자가 명확히 확인: "사진 참조"
    // 행 문제는 K-Maglev(Stator Align/SCB Check)나 Mux Power(Power Control
    // Boards Information)와 무관하며, 오직 라벨 "사진 참조"+Spec "원본 문서
    // 사진"+비활성 "-" 버튼으로 구성된 더미 행만을 가리킴(v27에서 이미 제거
    // 완료). 해당 행들은 수정하지 않는다.
    // v29: [요청 반영, 정정] 사용자가 이번에는 명확히 "2.11 K-Maglev Check
    // (1) 맨 아래 Stator Align/SCB Check 2개 행을 삭제해달라"고 재요청함
    // (v27/v28의 "제외 대상" 결정을 뒤집는 최신 지시). seed_data.dart에서
    // 두 행을 제거했으나 seedVersion을 올리지 않아 _templatesBox가
    // 재시딩되지 않는 한 이미 시딩된 기기/브라우저에는 반영되지 않는다.
    // seedVersion을 올려 _templatesBox를 재시딩하고,
    // _removeMaglevStatorScbRows()로 기존 세션에 남은 두 행도 제거한다.
    // v30: 사용자가 2.11 K-Maglev Check (2)~(5)의 맨 아래 "사진 참조" 더미
    // 행도 동일하게 삭제 요청. seed_data.dart에서 (2) Maglev 부상 Gain
    // Check, (3) Maglev Motor Gain Check/Maglev Phase Angle Set Check,
    // (4) Maglev Hall Optimize Option, (5) Maglev X,Y,Z Sensor Check 행을
    // 제거하고, _kMaglevDummyRowLabelsByTemplate 맵과
    // _removeMaglevStatorScbRows()를 5개 템플릿 전체를 처리하도록 일반화해
    // 기존 세션에도 반영되게 한다. (6) Parameter Setting Check는 요청 대상이
    // 아니므로 수정하지 않는다.
    // v31: [요청 반영] (1) 2.18 Lamp Check 좌측 목록 shortTitle을 title과
    // 다르게 "Lamp-Pyro Zone"으로 남아있던 것을 "Lamp Check"로 통일. (2) 2.17
    // Reflection Check에 원본 문서에만 있던 Spec 텍스트 표시용
    // extraSpecText 열과, OK/NG 자동 판정 색상을 끄는 noOutOfSpecColoring
    // 플래그 추가(화면/PDF/Word 모두 판정색 없이 입력값만 표시). (3) 2.18
    // Lamp Check Watt/Generation/수량 행에 PM1→PM2/PM3 일괄 적용 버튼
    // (bulkFillRow), Lot Number/개수 확인 행에 팝업 대신 표 안에서 바로
    // 여러 줄 입력 가능한 인라인 편집(inlineTextEdit) 추가. seedVersion을
    // 올려 _templatesBox를 재시딩하고, _resyncItemTextFromTemplates()가
    // 기존 세션의 shortTitle/extraSpecText/noOutOfSpecColoring/bulkFillRow/
    // inlineTextEdit을 최신 템플릿 기준으로 동기화하도록 한다.
    // v32: [요청 반영] 2.19 Mux Board Power Set Check의 "Power Control
    // Boards Information" 참고사진 안내 행(실제 점검 항목이 아님) 삭제.
    // seed_data.dart에서 해당 TableRowTemplate을 제거하고,
    // _kMaglevDummyRowLabelsByTemplate 맵에 'rtp_2_19_mux_power' 항목을
    // 추가해 _removeMaglevStatorScbRows()가 기존 세션에 남은 동일 라벨
    // 행도 제거하도록 한다. seedVersion을 올려 _templatesBox를 재시딩한다.
    // v33: [요청 반영, 전면 수정] (1) 2.29 DSP Firmware Version Check를
    // OK/NG 버튼 대신 실제 Firmware Version을 수기 입력하는 text 행으로
    // 변경(cellKind okNg->text, Spec 열에 기준값 유지).
    // (2) Check Point 라벨이 길어 "..."로 잘림이 발생하던 문제를
    // item_detail_screen.dart의 _labelColWidth가 TextPainter로 가장 긴
    // 라벨 폭을 측정해 자동으로 넓히도록 수정(전체 항목 공통 적용).
    // (3) 세로로 길어 스크롤이 필요하던 2.14 Pyrometer S/N, 2.16 Response
    // Calibration, 2.17 Reflection, 2.24 Teaching(TM) 항목에 PM1/PM2/PM3
    // 탭 전환 적용(_pmRowsTabbedBody, 2.6 MFC S/N과 동일 패턴 재사용).
    // pmIndex를 seed_data.dart에 새로 지정했으므로
    // _resyncItemTextFromTemplates()가 기존 세션의 pmIndex도 라벨 기준
    // 동기화하도록 추가했다. seedVersion을 올려 _templatesBox를 재시딩한다.
    // v34: [요청 반영, 원본과 다름 제보] 2.35 TM Wafer Sensor Position
    // Check(Only ISSG)이 원본 문서(검수 표 1행 + Station/다이어그램은 참고
    // 사진)와 달리 Station별 Left/Right Sensor Num 5행을 실제 입력 표로
    // 잘못 구현되어 있던 것을 원복: columns를 '결과' 1열로, rows를
    // "TM Wafer Sensor Position Patch파일 적용" _okRow 1행으로 되돌리고,
    // Station 표(신규 생성 이미지)+I/Fork Type 다이어그램 2장을 항목 레벨
    // referenceImageUrls(참고 사진, 입력 대상 아님)로 이동. 기존 세션의
    // 예전 6행 구조를 새 1행 구조로 재구성하는 _resyncTmWaferSensorRows()를
    // 추가했다. seedVersion을 올려 _templatesBox를 재시딩한다.
    // v35: [요청 반영] 4.2 Hot Cycle Test의 "Recipe" 행은 정해진 Spec과
    // 대조하는 항목이 아니라 실측/설정값을 그대로 수기 기입하는 항목이므로
    // Spec 표시값("1000℃30S")을 제거해 빈 칸으로 자유 기입하게 한다.
    // specText는 _resyncItemTextFromTemplates()의 기존 라벨 매칭 동기화
    // 로직이 그대로 처리하므로 별도 resync 함수는 불필요. seedVersion을
    // 올려 _templatesBox를 재시딩한다.
    // v36: [요청 반영] LR(Load Lock Robot) 설비군의 lrTemplateSet()을 기존
    // 9개 항목의 간이 데모 버전에서 실제 원본 문서(KORONA RTP-12LR
    // INSPECTION CHECK SHEET, SEC/P4D Site, Rev.E12/2026.06, 73페이지) 기준
    // 1.1~1.10 + 2.1~2.40 + PART III/IIII/IIIII/IIIIII 전체(67개 항목)로
    // 전면 교체했다. seedVersion을 올려 _templatesBox를 강제 재시딩한다.
    // v37: [요청 반영] "원래는 이렇게 양식마다 Revision 관리를 했었다"는
    // 서버 문서(History 표: Rev No./개정 내용/개정 일자/담당자) 캡처에 따라
    // InspectionTemplateSet에 revisionHistory 필드를 추가하고, LR 양식에
    // 원본 History 표(Rev. E00~E12) 13건을 그대로 반영했다. seedVersion을
    // 올려 _templatesBox를 재시딩해야 새 개정 이력이 반영된다.
    // v38: [요청 반영] 유진테크(EUGENE)/한화세미텍(HANWHA) 고객사를 목록에서
    // 제거하고, 서버 RPA(07)는 앱의 RPA2와 동일한 설비군임을 확인해 순번을
    // 확정했다. seedVersion을 올려 _customersBox를 재시딩한다.
    // v39: [요청 반영] "MP 검수 양식 지워줘"는 MP 설비군/메뉴 자체를 삭제해
    // 달라는 뜻이 아니라, MP 양식 안의 항목(외관 확인/Sputter 상태/CVD 측정/
    // 정비 사진 + 공통 ESD Label)만 비워달라는 뜻이었다. MP 설비군(grp_mp),
    // 사이트 매핑, 데모 호기(eq_3)는 그대로 두고 mpTemplateSet()의 items만
    // 빈 리스트로 변경했다. seedVersion을 올려 _templatesBox를 재시딩한다.
    // v40: [요청 반영] v39에서 items만 비운 tpl_mp 공통 양식 객체가 여전히
    // 남아있어 "검수 양식 관리" 좌측 MP 배지가 0이 아니라 1(양식 개수)로
    // 보였다. mpTemplateSet() 자체를 제거해 MP도 다른 빈 설비군(LPO/MPn
    // 등)과 동일하게 등록된 양식이 0개가 되도록 했다. MP 설비군/메뉴, 사이트
    // 매핑, 데모 호기(eq_3)는 그대로 유지한다. seedVersion을 올려
    // _templatesBox를 재시딩한다.
    // v41: ATM_MP(SEC) PDF 전체 내용을 반영한 mpTemplateSet()(68개 항목)을
    // 신규 구현하여 등록. seedVersion을 올려 _templatesBox를 재시딩한다.
    // v42: ATM_MP_SKH(SKH 오버라이드) PDF 내용을 반영한 mpSkhTemplateSet()을
    // 신규 구현하여 등록(SEC 대비 차이나는 항목만 새로 작성, 나머지는
    // copyWith로 재사용). seedVersion을 올려 _templatesBox를 재시딩한다.
    // v43: LPRR(신규, 공통양식) lprrTemplateSet()을 신규 구현하여 등록.
    // rtpTemplateSet()(LPRR_CXMT)을 베이스로 CXMT 전용 3항목(Gas Rear Time
    // Flow Test/MFC 유량 매칭 여부 확인/TM T3BI Parameter Check)을 제외하고
    // 번호를 재부여했다(copyWith로 재사용). 또한 rtpTemplateSet() 자체에서
    // 발견된 기존 버그(1.11 5D 사진 확인 누락, Cold Cycle Test 오류 항목,
    // Process Profile Check/Particle Management Action/Particle Test 3항목
    // 누락, PART III S/W Check(2) 11/12번 누락)를 모두 원본 대조 후 수정했다.
    // v44: RPNA 국내(rpnaKrTemplateSet) 신규 구현 - LR을 베이스로 EFEM/TM
    // 관련 항목 제거, PM1/PM2(2모듈) 구조 축소, RPNA 전용 4항목(Pyrometer
    // S/N&IP, Baratron Gauge, Wafer Slip, 양산 Config) 추가.
    // seedVersion을 올려 _templatesBox를 재시딩한다.
    // v45: RPNA는 실제로 PM1/PM2(2모듈)로만 출하되어 PM3가 존재하지 않음을
    // 현장 확인. v44에서 LR(3모듈) 템플릿을 그대로 복사해 Particle Test에
    // PM3 행 3개가 잘못 포함되고, 2.22 Maglev Cover/2.25 Wafer Slip/2.26
    // 양산 Config의 컬럼도 PM3를 포함하고 있던 버그를 수정(원본 문서의
    // Summary 집계표에서 해당 항목들의 PM3가 전부 N/A로 명시되어 있음을
    // 근거로, 상세 섹션에 남아있던 PM3 'OK' 값은 LR 템플릿의 미정리
    // 잔존물로 판단). seedVersion을 올려 _templatesBox를 재시딩한다.
    // v46: [버그 수정] rpnaKrTemplateSet()의 groupId가 'grp_rpna_kr'로
    // 되어 있어 실제 EquipGroup.id('grp_rpna', _siteGroupMap의 'RPNA'
    // 코드로부터 생성)와 전혀 매치되지 않아 화면 어디에도 노출되지 않던
    // 고아 데이터 버그를 수정(groupId: 'grp_rpna', customerId: null로
    // SEC 등 공통/기본 양식으로 등록). 또한 해외(SKH 등)향 rpnaOsTemplateSet()
    // 을 신규 구현하여 동일 groupId + customerId: 'cust_skh' 오버라이드로
    // 등록(mpTemplateSet()/mpSkhTemplateSet() 패턴과 동일). 원본 대조 결과
    // 국내/해외 내용은 100% 동일(PM3 N/A 포함)하며 제목 표기 2곳만 보정.
    // seedVersion을 올려 _templatesBox를 재시딩한다.
    // v47: [요청 반영] VAC 공통 Pool(_commonPoolItemsBox)에 17개 항목을
    // 최초 1회 시드(SeedData.vacCommonPoolItems 참고, PM 챔버 개수 차이만
    // 예외로 허용하고 나머지는 엄격 비교해 5개 VAC 양식 전체에서 완전
    // 동일하다고 확정된 항목들). _seed()는 이 플래그('vacCommonPoolSeeded')가
    // true가 아닐 때만 주입하므로, 이미 Pool을 사용 중인 기기(관리자가 직접
    // 추가/수정한 항목이 있는 경우)에는 영향을 주지 않는다. seedVersion을
    // 올려 _seed()가 다시 실행되도록 한다(_commonPoolItemsBox 자체는 clear
    // 대상이 아니므로 기존 Pool 데이터는 보존됨).
    // v48: ATM 설비군의 미구현 검수 양식 3종을 신규 구현하여 등록.
    // mpnTemplateSet()(MPn, 공통양식), lpoTemplateSet()(LPO, 공통양식),
    // lpoSkhTemplateSet()(LPO_SKH, cust_skh 오버라이드, LPO 대비 He Leak
    // Check(2.2, PM3는 ATM 2챔버 구조상 N/A 안내)·Regulator Leak Check(2.3,
    // 원본에 누락되어 있던 항목을 요청에 따라 LPO 2.2.2 내용으로 신규 추가,
    // Rev.E12로 개정 이력 반영)만 차이나는 항목으로 추가하고 나머지는
    // copyWith로 재사용)을 mpTemplateSet()/mpSkhTemplateSet() 패턴과 동일하게
    // 구현했다. seedVersion을 올려 _templatesBox를 재시딩한다.
    // v49: [요청 반영] ATM 공통 Pool(_commonPoolItemsBox)에 48개 항목을
    // 최초 1회 시드(SeedData.atmCommonPoolItems 참고, ATM 5개 양식(MP/
    // MP_SKH/MPn/LPO/LPO_SKH) 전체에서 contentEqualsIgnoringPmCount 기준으로
    // 완전 동일하다고 확정된 항목들 — ATM은 전 설비군이 PM1/PM2 2챔버로 PM
    // 개수 차이 자체가 없음). vacCommonPoolSeeded와 동일하게 'atmCommonPoolSeeded'
    // 플래그로 최초 1회만 주입하므로, 이미 Pool을 사용 중인 기기(관리자가
    // 직접 추가/수정한 항목이 있는 경우)에는 영향을 주지 않는다. seedVersion을
    // 올려 _seed()가 다시 실행되도록 한다.
    // v50: [버그 수정] LPRR(공통)/LPRR(CXMT)/RPNA(국내)/RPNA(해외) 4개
    // 양식에 개정 이력(revisionHistory)이 전혀 입력되어 있지 않아 "제·개정
    // 이력이 최신화 안 돼있다"는 지적으로 이어졌다. 사용자가 제공한 원본
    // PDF(VAC_LPRR/VAC_LPRR_CXMT/VAC_RPNA(국내)/VAC_RPNA(해외)) 2페이지
    // History 표를 그대로 반영(LPRR/LPRR_CXMT: Rev.E00~E13, RPNA 국내/해외:
    // Rev.E00~E11). seedVersion을 올려 _templatesBox를 재시딩한다.
    // v51: [버그 수정] RPNA(국내/해외) 9개 항목에 참고 사진을 소스에 추가했으나
    // seedVersion을 올리지 않아 이미 시딩된 기기/브라우저에는 반영되지 않는
    // 문제가 있었다("RPNA 들어갔는데 사진이 없는데?"). seedVersion을 올려
    // _templatesBox를 재시딩한다.
    // v52: [버그 수정] RPNA 해외판(tpl_rpna_os)이 "SKH 고객사 전체"에
    // 적용되고 있었으나, 실제로는 SKH의 Wuxi 사이트(사이트 코드 'C2'/
    // 'C2F')에서만 해외판이 맞고 SKH의 다른 사이트(M14/M16/R4/M15X)는
    // 국내판을 써야 한다. InspectionTemplateSet.siteCodes를 추가하고
    // templateSetFor()가 siteId까지 확인하도록 수정했다. seedVersion을
    // 올려 _templatesBox를 재시딩한다.
    // v53: [버그 수정] v50에서 RPNA(국내) 9개 항목 "참고 사진 누락"을
    // 보완한다며 LR/LPRR의 참고 사진을 그대로 가져다 썼으나, 사용자가
    // 업로드한 실제 PDF(VAC_RPNA(국내) 복사.pdf)를 재확인한 결과 1.1
    // Sticker, 1.2 I-Mark, 1.3 Cover, 1.4 외관도색, 1.5 Label, 1.6
    // Cable, 2.22 Maglev Cover, 4.2 RTO Profile 등 약 36장 전체가
    // RPNA 고유 사진이 아닌 LR/LPRR 사진으로 잘못 들어가 있었다
    // ("RPNA(국내), RPNA(해외) 내가 보내준 PDF 파일 보고 한번 확인해봐").
    // PDF 페이지를 300dpi로 렌더링하고 numpy로 표 셀 경계를 분석해
    // RPNA 고유 참고 사진 36장을 전부 정밀 크롭하여 교체했다(4.2 RTO
    // Profile은 기존에 전혀 다른 고객사 "CXMT ISSG#1호기" 그래프가 들어가
    // 있던 것을 "유진 RPNA_Wuxi#2_PM 간 RTO Matching" 실측 그래프로
    // 교체). seedVersion을 올려 _templatesBox를 재시딩한다.
    // v54: [기능 보완] 1) ATM 계열 5개 양식(MP/MP_SKH/MPn/LPO/LPO_SKH)의
    // 1.7 Process Kit 항목에 원본 PDF(ATM_MP 등 15페이지)에서 정밀 크롭한
    // Edge Ring PM1/PM2 참고 사진을 추가(VAC 계열은 기존에 이미 있었음).
    // 2) RPNA(국내/해외) 1.8 Heater Block, 1.9 Clamp Ring을 LR/LPRR과
    // 동일하게 단순 OK/NG dataTable에서 measurement 타입(PM1/PM2 각
    // 12포인트 실측 입력, Spec 범위 판정)으로 전환(RPNA는 2챔버 설비라
    // PM3 없음). seedVersion을 올려 _templatesBox를 재시딩한다.
    // v55: [오타 수정] LPRR(CXMT) 전용 "2.7 Gas Rear Time Flow Test" 항목
    // 제목의 오타(Rear → Real)를 수정했으나 seedVersion을 올리지 않아
    // 기존에 이미 시딩된 기기/브라우저에는 반영되지 않는 문제가 있었다.
    // seedVersion을 올려 _templatesBox를 재시딩한다.
    // v56: K-Maglev Check (6) - Parameter Setting Check 항목들에서 불필요한
    // "부상 Parking Para"/"전류제한시간증가" 사진 참조 행(및 참고 이미지
    // 라벨)을 제거했다. seedVersion을 올려 재시딩한다.
    // v57: LR/LPRR/RTP/CXMT 계열 "Pyrometer Setting Check" 항목에서 불필요한
    // "Cavity Factor Table"/"Gain Options" 사진 참조 행을 제거했다.
    // v58: 1) Pyrometer S/N Check 라벨 매칭 버그 수정(큐 방식) +
    // '4(5)&5(7)' 표기 통일, 2) 탭 전용 표(_pmRowsTabbedBody/
    // _mfcSnTabbedBody) 좌측 정렬 버그 수정(가운데 정렬), 3) Teaching Data
    // - Brooks Robot (TM) 탭 분리 제거(단일 표로 복원), 4) EFEM 형광등
    // Type 확인 "형광등" 더미 행 제거(참고 사진은 유지)
    // v59: 4.1 Hot Cycle Test(100 wafers/Chamber) PM 중복 행 버그 수정
    // (columns가 이미 PM1/PM2/PM3를 구분하는데 rows 라벨에도 PM 접두어가
    // 붙어 Recipe/Heater Pressure/Hot Cycle Wafer/Error가 PM별로 중복
    // 생성되던 문제, LR/RTP/RPNA_KR 12행→4행·8행→4행 정리)
    // v60: ELEC SETTING / JUMPER CONNECTOR CHECK 원본 대조 결과, Check
    // Result가 PM1/PM2/PM3별 OK/NG(일부 N/A)인데 대부분의 행이 자유 텍스트
    // 입력(_textRow)으로 잘못 구현되어 있던 것을 OK/NG(_okRow)로 전환
    // v61: ELEC SETTING / JUMPER CONNECTOR CHECK 표가 PM1/PM2/PM3 3열이
    // 아니라 단일 열(['설정값/결과'])로 잘못 지정되어 있던 것을 기본값
    // (PM1/PM2/PM3)으로 수정. 기존 세션은 _resyncElecSettingJumperColumns()
    // 에서 별도로 열 개수를 동기화한다.
    // v62: 제보 3건 반영 - 1) "-2Q1 UPS MCCB"(PM1만 존재)/DSP OMAP 등 6개
    // 항목(PM1 N/A)에 disabledCellIndexes 신설해 해당 없는 PM 열을 회색
    // "N/A" 고정 표시로 바꿈(OK/NG 버튼 노출 버그 수정), 2) SMOKE SENSOR
    // 경계/행동/화재1/화재2/공기흡입량 5행을 동일 라벨로 묶어 Check Point
    // 열에 1회만 표시(라벨 "..." 잘림/그룹 미구분 수정), 3) DSP OMAP 등
    // 6개 행이 v60에서 라벨에 "(PM1 N/A)" 문구를 추가하는 바람에 기존
    // 세션과 라벨 매칭이 끊겨 cellKind 동기화(text->OK/NG)가 적용되지
    // 않던 버그 수정(라벨을 원래 문구로 복원, N/A는 disabledCellIndexes로
    // 표현). 4) lr_4_1_hot_cycle/rtp_4_1_hot_cycle에 원본 문서상 존재하는
    // "T3B Position" 측정 행 누락 복구.
    // v63: 제보("DSP OMAP부터 Water Flow Meter까지 PM1도 PM2/PM3처럼
    // OK/NG/N/A 버튼이어야 하는데 PM1만 N/A로 고정돼 있다") 반영. v62에서
    // "PM1에는 해당 장비가 없다"고 보고 DSP OMAP/WATER LEAK AMP/DP 40T
    // GAUGE/BARATRON GAUGE(1000T, 20T)/WATER FLOW METER(HTR) 6개 항목에
    // disabledCellIndexes:[0]을 적용했었으나, 원본 PDF를 이미지로 변환해
    // 픽셀 단위로 열 정렬을 직접 대조한 결과 해당 행들은 PM1/PM2/PM3 모두
    // 값이 존재했다(Inspector 열에 이름 대신 OK가 하나 더 들어간 것은
    // 원본 문서 자체의 기재 누락으로 보임). 6개 항목의 disabledCellIndexes
    // 를 제거해 PM1도 PM2/PM3와 동일하게 OK/NG/N/A 버튼으로 되돌림.
    // (-2Q1 UPS MCCB는 PM1에만 장착되는 별개 사례로 기존 유지, 미변경)
    // v64: 이월 제보 2건 반영 - 1) Teaching Data - Brooks Robot (TM)의
    // "PM1(Position3) A arm" 등 라벨이 "..."으로 잘려 보이던 문제 수정
    // (_labelColWidth 상한을 130*2.2→130*2.3으로 소폭 확대, 필요폭 292px이
    // 상한 286px을 6px 초과해 발생). 2) Mux Board Power Set Check에서
    // "Power Control Boards Information" 참고사진 더미 행을 제거(v32)하며
    // 사진 자체까지 함께 사라졌던 문제 수정(item.referenceImageUrls로
    // 복원, _resyncItemTextFromTemplates()가 기존 세션에도 동기화).
    // v65: 2.18/2.20 Reflection Check "0.225" 열(제보: "0.225 Wafer는
    // OK/NG 기준이 뭐로 들어가 있어? 기준 있으면 지우고 그냥 OK로 들어가게
    // 해줘")은 원래부터 cellMin/cellMax가 모두 null이라 자동 판정 기준은
    // 없었으나, 숫자 미입력 셀이 공란으로 보여 "기준이 있는 것처럼" 보일
    // 여지가 있었다. fixedOkCellIndexes:[2]를 신설해 해당 열을 입력 없이
    // 항상 초록색 "OK"로 고정 표시(탭 불가, 완료/NG 판정에서 항상 정상
    // 처리)하도록 변경.
    // v66: Particle Management Action(LR 4.4/MP 4.5/RTP 4.5) 11개 행의
    // 상세 설명(specText)이 hideSpecColumn:true로 인해 화면에서 통째로
    // 숨겨져 있던 버그 수정(제보: "원본 보면 옆에 설명 엄청 많잖아 설명이
    // 다 지워져 있는데?"). hideSpecColumn 제거 + specColumnScale:3.0으로
    // Spec 열 폭 확대. 기존 세션도 item-level resync(hideSpecColumn/
    // specColumnScale 비교)로 자동 동기화됨.
    // v67: RPNA(국내/해외) 1.5 표시 Label 부착 확인 항목에 원본 PDF 8번째
    // 사진인 "Maglev Controller Fan"이 빠져있던 버그 수정(제보: "RPNA
    // 보면 Maglev Controller Fan 사진 있는데 앱에는 안 나온다"). 코드는
    // 이미 수정했으나 seedVersion을 올리지 않아 기존에 시딩된 기기/브라우저
    // (Hive 로컬 DB)에는 반영되지 않았던 문제. seedVersion을 올려
    // _templatesBox를 강제 재시딩한다.
    // v74: [버그 수정] K-Maglev Check 참고사진 7종(Stator Align/SCB Check/
    // Gain Check/Motor Gain/Phase Angle/Hall Optimize/XYZ Sensor)이 전부
    // "Parameter Setting Check" 항목 하나에만 몰려 있던 것을, 원래대로
    // 각 해당 항목(기본 항목/Gain Check/Motor Gain/Hall Optimize/XYZ Sensor)
    // 아래로 재분배했다(VAC 계열: LR/RTP/RPNA_KR; LPRR/RPNA_OS는 자동 전파).
    // seedVersion을 올려 _templatesBox를 재시딩한다.
    // v75: [버그 수정, 정정] 원본 PDF 재대조 결과 Pyrometer Setting Check의
    // "Cavity Factor Table"/"Gain Options"는 별도 체크 항목이 아니라
    // "I/O Definitions" 참고사진에 포함되는 화면이었음을 확인. 직전
    // 수정(v73)에서 독립 행으로 잘못 추가한 것을 제거하고 I/O Definitions
    // 행의 참고사진으로 통합한다. seedVersion을 올려 _templatesBox를
    // 재시딩한다.
    const seedVersion = 75;
    if (_metaBox.get('seedVersion') != seedVersion) {
      await _customersBox.clear();
      await _sitesBox.clear();
      await _groupsBox.clear();
      await _unitsBox.clear();
      await _templatesBox.clear();
      await _commonItemsBox.clear();
      await _seed();
      await _metaBox.put('seedVersion', seedVersion);
      await _metaBox.put('seeded', true);
    }
    _loadAll();
  }

  Future<void> _seed() async {
    for (final c in SeedData.customers()) {
      await _customersBox.put(c.id, c.toJson());
    }
    for (final s in SeedData.sites()) {
      await _sitesBox.put(s.id, s.toJson());
    }
    for (final g in SeedData.equipGroups()) {
      await _groupsBox.put(g.id, g.toJson());
    }
    for (final u in SeedData.equipUnits()) {
      await _unitsBox.put(u.id, u.toJson());
    }
    final lr = SeedData.lrTemplateSet();
    final lprr = SeedData.lprrTemplateSet();
    final rpnaKr = SeedData.rpnaKrTemplateSet();
    final rpnaOs = SeedData.rpnaOsTemplateSet();
    final lprrCxmt = SeedData.rtpTemplateSet();
    final mp = SeedData.mpTemplateSet();
    final mpSkh = SeedData.mpSkhTemplateSet();
    final mpn = SeedData.mpnTemplateSet();
    final lpo = SeedData.lpoTemplateSet();
    final lpoSkh = SeedData.lpoSkhTemplateSet();
    for (final t in [
      lr,
      lprr,
      rpnaKr,
      rpnaOs,
      lprrCxmt,
      mp,
      mpSkh,
      mpn,
      lpo,
      lpoSkh,
    ]) {
      await _templatesBox.put(t.id, t.toJson());
    }
    for (final item in SeedData.allCommonItems()) {
      await _commonItemsBox.put(item.id, item.toJson());
      // ATM 공통 항목(_boxCommonItems, 예: ESD Label)은 관리자가 화면에서
      // 직접 등록/수정하는 성격이 아니라 코드에 고정된 양식 내용이므로 계속
      // 이 경로로 시딩한다. ATM/VAC 공통 "Pool"(_commonPoolItemsBox, 아래)과는
      // 완전히 별개 저장소다.
    }
    // [요청 반영: VAC 공통 Pool 최초 1회 시드] "VAC 5개 양식(LR/LPRR/
    // LPRR_CXMT/RPNA_KR/RPNA_OS) 전체에서 PM 챔버 개수 차이만 예외로
    // 허용하고 나머지는 엄격 비교했을 때 완전 동일한 17개 항목"을
    // CommonInspectionItem(VAC Pool)으로 등록한다. _commonPoolItemsBox는
    // 관리자가 화면에서 직접 수정/추가/삭제하는 데이터이므로, seedVersion이
    // 올라가 _templatesBox 등이 재시딩되더라도 이 박스 자체는 clear하지
    // 않는다(기존 설계 유지). 대신 별도의 'vacCommonPoolSeeded' 플래그로
    // "최초 1회만" 17개를 주입하고, 이후에는 관리자가 Pool에서 직접
    // 수정/삭제한 내용을 그대로 보존한다(앱을 다시 켤 때마다 시드로
    // 덮어써지지 않도록).
    if (_metaBox.get('vacCommonPoolSeeded') != true) {
      for (final common in SeedData.vacCommonPoolItems(
        lr: lr,
        lprr: lprr,
        lprrCxmt: lprrCxmt,
        rpnaKr: rpnaKr,
        rpnaOs: rpnaOs,
      )) {
        await _commonPoolItemsBox.put(common.id, common.toJson());
      }
      await _metaBox.put('vacCommonPoolSeeded', true);
    }
    // [요청 반영: ATM 공통 Pool 최초 1회 시드] "ATM 5개 양식(MP/MP_SKH/MPn/
    // LPO/LPO_SKH) 전체에서 완전 동일하다고 확정된 48개 항목"을
    // CommonInspectionItem(ATM Pool)으로 등록한다. vacCommonPoolSeeded와
    // 동일한 설계: _commonPoolItemsBox는 관리자가 직접 수정하는 데이터이므로
    // 'atmCommonPoolSeeded' 플래그로 최초 1회만 주입하고, 이후에는 관리자가
    // Pool에서 직접 수정/삭제한 내용을 그대로 보존한다.
    if (_metaBox.get('atmCommonPoolSeeded') != true) {
      for (final common in SeedData.atmCommonPoolItems(
        mp: mp,
        mpSkh: mpSkh,
        mpn: mpn,
        lpo: lpo,
        lpoSkh: lpoSkh,
      )) {
        await _commonPoolItemsBox.put(common.id, common.toJson());
      }
      await _metaBox.put('atmCommonPoolSeeded', true);
    }
  }

  void _loadAll() {
    customers = sortCustomersCanonical(
      _customersBox.values
          .map((e) => Customer.fromJson(Map<dynamic, dynamic>.from(e)))
          .toList(),
    );
    sites = _sitesBox.values
        .map((e) => Site.fromJson(Map<dynamic, dynamic>.from(e)))
        .toList();
    groups = _groupsBox.values
        .map((e) => EquipGroup.fromJson(Map<dynamic, dynamic>.from(e)))
        .toList();
    units = _unitsBox.values
        .map((e) => EquipUnit.fromJson(Map<dynamic, dynamic>.from(e)))
        .toList();
    templateSets = _templatesBox.values
        .map(
          (e) => InspectionTemplateSet.fromJson(Map<dynamic, dynamic>.from(e)),
        )
        .toList();
    commonItems = _commonItemsBox.values
        .map(
          (e) => InspectionItemTemplate.fromJson(Map<dynamic, dynamic>.from(e)),
        )
        .toList();
    commonPoolItems = _commonPoolItemsBox.values
        .map(
          (e) => CommonInspectionItem.fromJson(Map<dynamic, dynamic>.from(e)),
        )
        .toList();
    sessions = _sessionsBox.values
        .map((e) => InspectionSession.fromJson(Map<dynamic, dynamic>.from(e)))
        .toList();
    sessions.sort((a, b) => b.startedAt.compareTo(a.startedAt));
    _cleanupStaleReferenceImages();
    _renameLegacyElecSettingRowLabels();
    _resyncApcModelTypo();
    _resyncRpnaMaglevFix();
    _resyncItemTextFromTemplates();
    _resyncItemPhotoSlots();
    _cleanupStaleEsdItems();
    _removeLegacyPhotoReferenceRows();
    _resyncMaglevReferenceRows();
    _removeMaglevStatorScbRows();
    _resyncDisplayOnlyRows();
    _resyncGasFlowRows();
    _resyncMfcSnRowOrder();
    _resyncMfcSnMakerPnSnFields();
    _resyncEdgeRingSeasoningLabels();
    _resyncTmWaferSensorRows();
    _resyncGasBoxDpRows();
    _resyncHotCycleTestRows();
    _resyncElecSettingJumperColumns();
    _resyncPyroCavityGainRows();
    _removePyroCavityGainDummyRows();
    notifyListeners();
  }

  /// 요청(K-Maglev Check 참고사진 "미촬영" 표시 버그 수정): 항목 레벨
  /// photoSlotLabels(예: K-Maglev의 'Stator Align', 'SCB Check' 등)가
  /// seed_data.dart에서 행 레벨 referenceImageUrls(고정 참고사진)로
  /// 전환되어 템플릿에서는 photoSlotLabels가 빈 배열이 되었지만, 이미
  /// 생성되어 저장된 기존 세션(inspection_sessions)의
  /// InspectionItemResult.photoSlots에는 예전 촬영 슬롯(base64Data: null
  /// = "미촬영")이 세션 보존 정책상 그대로 남아있어, 화면에 불필요한
  /// "미촬영" 촬영 슬롯 UI가 계속 표시되는 문제가 있었다(K-Maglev
  /// Check 6개 항목뿐 아니라 과거 Mux/EFEM 전환 등 동일 패턴 전환 전체에
  /// 잠재).
  /// 여기서 항목 로드 시점마다 최신 템플릿의 photoSlotLabels를 기준으로
  /// 기존 세션의 item.photoSlots를 다시 맞춘다. 라벨이 그대로 남아있는
  /// 슬롯은 이미 촬영된 사진(base64Data)을 보존하고, 템플릿에서 사라진
  /// 라벨의 슬롯만 제거한다(새로 추가된 라벨의 슬롯은 빈 슬롯으로 추가).
  void _resyncItemPhotoSlots() {
    final byId = <String, InspectionItemTemplate>{};
    for (final set in templateSets) {
      for (final t in set.items) {
        byId[t.id] = t;
      }
    }
    for (final t in commonItems) {
      byId[t.id] = t;
    }
    for (final session in sessions) {
      var changed = false;
      for (final item in session.items) {
        final t = byId[item.templateId];
        if (t == null) continue;
        final targetLabels = t.photoSlotLabels;
        final currentLabels = item.photoSlots.map((p) => p.label).toList();
        if (_listEquals(currentLabels, targetLabels)) continue;
        final oldByLabel = <String, List<PhotoSlotResult>>{};
        for (final p in item.photoSlots) {
          oldByLabel.putIfAbsent(p.label, () => []).add(p);
        }
        item.photoSlots = targetLabels.map((label) {
          final queue = oldByLabel[label];
          if (queue != null && queue.isNotEmpty) {
            return queue.removeAt(0);
          }
          return PhotoSlotResult(label: label);
        }).toList();
        changed = true;
      }
      if (changed) {
        _sessionsBox.put(session.id, session.toJson());
      }
    }
  }

  /// 요청(K-Maglev Check 참고사진 "미촬영" 표시 버그 수정, 계속): K-Maglev
  /// Check 6개 항목(rtp_2_11_maglev 등)은 photos(항목 레벨 촬영 슬롯)를
  /// 행 레벨 referenceImageUrls로 전환하면서 "Stator Align", "SCB Check"
  /// 등 참고사진 전용 TableRowTemplate 행이 새로 추가되어 최신 템플릿의
  /// rows 개수가 기존 세션보다 많아졌다. 세션 보존 정책상 기존 세션의
  /// tableRows는 자동으로 늘어나지 않으므로, 여기서 최신 템플릿 rows를
  /// 기준으로 기존 세션에 누락된 참고사진 행을 복원한다(_resyncGasFlowRows
  /// 와 동일한 라벨 매칭 방식으로 이미 입력된 값은 보존).
  // v23: 1.1 Sticker 부착 확인/1.2 I-Mark 확인도 동일한 문제(photos 촬영
  // 슬롯 → referenceImageUrls 고정 참고사진 "사진 참조" 행 추가)가 있어
  // 이 목록에 추가했다. 사용자가 "사진찍는게 아니라 참고 사진이 필요한
  // 것"이라고 명확히 요청하여, 원본 검수 문서(5/6/7/8페이지)에서 정밀
  // 크롭한 원본 사진을 고정 참고 이미지로 표시한다.
  // v24: 1.6 Cable 고정상태 확인도 동일한 전환(원본 문서 12페이지 4장)을
  // 적용해 이 목록에 추가했다.
  static const List<String> _kMaglevReferenceRowTemplateIds = [
    'rtp_2_11_maglev',
    'rtp_2_11a_maglev_gain_check',
    'rtp_2_11b_maglev_motor_gain',
    'rtp_2_11c_maglev_hall_optimize',
    'rtp_2_11d_maglev_xyz_sensor',
    'rtp_2_11e_maglev_param_setting',
  ];

  void _resyncMaglevReferenceRows() {
    for (final templateId in _kMaglevReferenceRowTemplateIds) {
      _resyncRowsByLabel(templateId);
    }
  }

  /// 버그 수정(v73): Pyrometer Setting Check의 "Cavity Factor Table"/
  /// "Gain Options" 참고사진 2개 행이 과거 "불필요한 항목"으로 오판되어
  /// 삭제되었다가, 원본 PDF(LR 33~34p, RPNA 27p) 재대조 결과 복원이
  /// 필요함을 확인하여 다시 추가했다. 최신 템플릿 기준(행 2개 추가)으로
  /// 기존 세션에 누락된 행을 라벨 매칭으로 복원한다(_resyncRowsByLabel
  /// 재사용).
  static const List<String> _kPyroCavityGainTemplateIds = [
    'lr_2_13_pyro_setting',
    'rtp_2_13_pyro_setting',
    'lprr_2_13_pyro_setting',
    'rpna_kr_2_13_pyro_setting',
    'rpna_os_2_13_pyro_setting',
  ];

  void _resyncPyroCavityGainRows() {
    for (final templateId in _kPyroCavityGainTemplateIds) {
      _resyncRowsByLabel(templateId);
    }
  }

  /// [버그 수정, 정정] 원본 PDF(LR 33~34p, RPNA 26~27p)를 다시 정밀 대조한
  /// 결과, Pyrometer Setting Check의 체크 항목은 "Set up 항목"/
  /// "I/O Definitions" 2개뿐이고 "Cavity Factor Table"/"Gain Options"는
  /// 별도 번호의 체크 항목이 아니라 I/O Definitions 바로 뒤에 이어지는
  /// 참고사진(Setup 트리 하위 화면)이었다. 직전 수정에서 이를 독립된
  /// 3,4번 행으로 잘못 추가했으므로 템플릿에서 제거하고(완료), 그 사이
  /// 생성된 기존 세션에 남아있는 더미 행도 함께 제거한다.
  void _removePyroCavityGainDummyRows() {
    const labels = {'Cavity Factor Table', 'Gain Options'};
    for (final session in sessions) {
      for (final item in session.items) {
        if (!_kPyroCavityGainTemplateIds.contains(item.templateId)) continue;
        final before = item.tableRows.length;
        item.tableRows = item.tableRows
            .where((r) => !labels.contains(r.label))
            .toList();
        if (item.tableRows.length != before) {
          _sessionsBox.put(session.id, session.toJson());
        }
      }
    }
  }

  /// 버그 수정(v58): rtp_2_27_gasbox_dp(및 copyWith 파생 lprr_2_27_
  /// gasbox_dp)가 PM2/PM3 Alarm 행 2개만 정의되어 있어, 원본 문서처럼
  /// PM1 Alarm + GUI-Gauge 값 매칭 여부(PM1~3) 4개 행이 누락된 채로
  /// 보이는 문제를 수정했다. 최신 템플릿 기준(6행)으로 기존 세션에
  /// 누락된 행을 라벨 매칭으로 복원한다(_resyncRowsByLabel 재사용).
  static const List<String> _kGasBoxDpTemplateIds = [
    'rtp_2_27_gasbox_dp',
    'lprr_2_27_gasbox_dp',
  ];

  void _resyncGasBoxDpRows() {
    for (final templateId in _kGasBoxDpTemplateIds) {
      _resyncRowsByLabel(templateId);
    }
  }

  /// [_resyncGasFlowRows]에서 사용하던 "최신 템플릿 rows 기준으로 기존
  /// 세션의 누락된 행을 라벨 매칭으로 복원"하는 로직을 임의의 templateId에
  /// 재사용할 수 있도록 범용화한 헬퍼.
  void _resyncRowsByLabel(String templateId) {
    InspectionItemTemplate? template;
    for (final set in templateSets) {
      for (final t in set.items) {
        if (t.id == templateId) {
          template = t;
          break;
        }
      }
      if (template != null) break;
    }
    if (template == null) return;
    final correctRows = template.tableRows;
    if (correctRows.isEmpty) return;

    for (final session in sessions) {
      for (final item in session.items) {
        if (item.templateId != templateId) continue;
        if (item.tableRows.length >= correctRows.length) continue;

        final oldByLabel = <String, List<TableRowResult>>{};
        for (final r in item.tableRows) {
          oldByLabel.putIfAbsent(r.label, () => []).add(r);
        }
        final rebuilt = <TableRowResult>[];
        for (final tmplRow in correctRows) {
          final queue = oldByLabel[tmplRow.label];
          if (queue != null && queue.isNotEmpty) {
            rebuilt.add(queue.removeAt(0));
          } else {
            rebuilt.add(
              TableRowResult(
                label: tmplRow.label,
                specText: tmplRow.specText,
                cellKindStr: cellKindToStr(tmplRow.cellKind),
                specMin: tmplRow.specMin,
                specMax: tmplRow.specMax,
                unit: tmplRow.unit,
                merged: tmplRow.merged,
                makerPnSn: tmplRow.makerPnSn,
                makerLabel: tmplRow.makerLabel,
                modelLabel: tmplRow.modelLabel,
                groupKey: tmplRow.groupKey,
                pmIndex: tmplRow.pmIndex,
                cellSpecMin: tmplRow.cellSpecMin,
                cellSpecMax: tmplRow.cellSpecMax,
                cells: List.generate(
                  tmplRow.merged ? 1 : template!.tableColumns.length,
                  (_) => TableCellResult(),
                ),
                photoSlotLabels: tmplRow.photoSlotLabels,
                referenceImageUrls: tmplRow.referenceImageUrls,
                referenceImageLabels: tmplRow.referenceImageLabels,
                choiceOptions: tmplRow.choiceOptions,
                graphInput: tmplRow.graphInput,
                fullWidthImage: tmplRow.fullWidthImage,
                displayOnly: tmplRow.displayOnly,
                extraSpecText: tmplRow.extraSpecText,
                noOutOfSpecColoring: tmplRow.noOutOfSpecColoring,
                bulkFillRow: tmplRow.bulkFillRow,
                inlineTextEdit: tmplRow.inlineTextEdit,
              ),
            );
          }
        }
        item.tableRows = rebuilt;
        _sessionsBox.put(session.id, session.toJson());
      }
    }
  }

  /// [버그 수정, 정정] "사진 참조" 행 자체를 표에서 완전히 제거해야 한다는
  /// 사용자 정정에 따라, 1.1~1.6(rtp_1_1_sticker~rtp_1_6_cable)의 템플릿은
  /// 더 이상 "사진 참조"라는 이름의 더미 행을 갖지 않고 item.referenceImageUrls
  /// (항목 레벨)로 전환되었다. 그러나 이미 세션이 생성되어 저장된 기존
  /// 사용자 데이터에는 과거 세션 생성 시점에 스냅샷으로 복사된 "사진 참조"
  /// 더미 행(TableRowResult, displayOnly=true)이 여전히 tableRows 배열에
  /// 남아있을 수 있다. 이 더미 행들을 라벨로 식별해 제거하고, 그 사진들은
  /// 최신 템플릿의 item.referenceImageUrls로 이미 동기화된다
  /// (_resyncItemTextFromTemplates에서 처리).
  // 2.11 Maglev(Stator Align/SCB Check)/2.19 Mux Power(Power Control Boards
  // Information)는 "사진 참조"라는 이름이 아니고 이번 정정의 검증 대상이
  // 아니므로 제외(targetTemplateIds로 1.1~1.6만 범위를 한정).
  static const Set<String> _kLegacyPhotoReferenceRowLabels = {'사진 참조'};

  void _removeLegacyPhotoReferenceRows() {
    const targetTemplateIds = {
      'rtp_1_1_sticker',
      'rtp_1_2_imark',
      'rtp_1_3_cover',
      'rtp_1_4_paint',
      'rtp_1_5_label',
      'rtp_1_6_cable',
    };
    for (final session in sessions) {
      for (final item in session.items) {
        if (!targetTemplateIds.contains(item.templateId)) continue;
        final before = item.tableRows.length;
        item.tableRows = item.tableRows
            .where((r) => !_kLegacyPhotoReferenceRowLabels.contains(r.label))
            .toList();
        if (item.tableRows.length != before) {
          _sessionsBox.put(session.id, session.toJson());
        }
      }
    }
  }

  /// 요청(v29/v30): 2.11 K-Maglev Check (1)~(5) 각 항목 맨 아래에 있던
  /// "사진 참조" 역할의 merged 더미 행(실제 점검 항목이 아니라 참고사진
  /// 안내용)을 완전히 삭제한다. 라벨이 정확히 일치하는 행만 제거하므로
  /// "Stator Alignment 상태"/"Gain Check N" 등 실제 OK/NG·숫자 점검 행은
  /// 절대 건드리지 않는다. templateId별로 제거할 라벨 집합이 다르므로
  /// 맵으로 관리한다(새 항목 추가 시 이 맵에만 추가하면 됨).
  static const Map<String, Set<String>> _kMaglevDummyRowLabelsByTemplate = {
    'rtp_2_11_maglev': {'Stator Align', 'SCB Check'},
    'rtp_2_11a_maglev_gain_check': {'Maglev 부상 Gain Check'},
    'rtp_2_11b_maglev_motor_gain': {
      'Maglev Motor Gain Check',
      'Maglev Phase Angle Set Check',
    },
    'rtp_2_11c_maglev_hall_optimize': {'Maglev Hall Optimize Option'},
    'rtp_2_11d_maglev_xyz_sensor': {'Maglev X,Y,Z Sensor Check'},
    // v32: 2.19 Mux Board Power Set Check의 "Power Control Boards
    // Information" 참고사진 안내 행도 동일 방식으로 제거.
    'rtp_2_19_mux_power': {'Power Control Boards Information'},
    // v58: EFEM 형광등 Type 확인의 "형광등 | 사진 참조 | -" 더미 행 제거
    // (참고 사진은 item-level referenceImageUrls로 이전되어 그대로 유지됨).
    'lr_2_21_efem_fluorescent': {'형광등'},
    'rtp_2_21_efem_fluorescent': {'형광등'},
  };

  void _removeMaglevStatorScbRows() {
    for (final session in sessions) {
      for (final item in session.items) {
        final labels = _kMaglevDummyRowLabelsByTemplate[item.templateId];
        if (labels == null) continue;
        final before = item.tableRows.length;
        item.tableRows = item.tableRows
            .where((r) => !labels.contains(r.label))
            .toList();
        if (item.tableRows.length != before) {
          _sessionsBox.put(session.id, session.toJson());
        }
      }
    }
  }

  /// 요청("사진 참조" 행 OK/NG 버튼 제거 버그 수정): 기존 세션은 "사진 참조"
  /// 등 참고사진 전용 행이 displayOnly=false로 저장되어 있어 OK/NG 버튼이
  /// 그대로 남아있고 완료 조건에도 포함된다. 최신 템플릿 기준으로 라벨이
  /// 일치하는 행만 displayOnly를 강제 동기화한다(입력값 변경 없음).
  void _resyncDisplayOnlyRows() {
    final byLabel = <String, bool>{};
    for (final set in templateSets) {
      for (final t in set.items) {
        for (final r in t.tableRows) {
          if (r.displayOnly) byLabel[r.label] = true;
        }
      }
    }
    if (byLabel.isEmpty) return;
    for (final session in sessions) {
      for (final item in session.items) {
        var changed = false;
        for (final row in item.tableRows) {
          final shouldBe = byLabel[row.label] ?? false;
          if (shouldBe && !row.displayOnly) {
            row.displayOnly = true;
            changed = true;
          }
        }
        if (changed) {
          _sessionsBox.put(session.id, session.toJson());
        }
      }
    }
  }

  /// 과거 seedVersion 8 이하로 시딩된 기기/브라우저에서는 "2.5 Gas Flow
  /// Test" 항목의 Check Point가 9행이 아니라 일부 행(N2 30SLM/50SLM 두 번째
  /// 등장분)이 누락된 7행으로 저장되어 있었다. 동일한 가스명이 여러 번
  /// 나오는 것은 중복이 아니라 서로 다른 실제 MFC 채널을 검사하는 별도
  /// 행이므로, 절대 하나로 합치거나 삭제하지 않고 seed_data.dart의 최신
  /// 9행 구조를 기준으로 기존 세션에도 누락된 행을 복원한다. 이미 값이
  /// 입력된 행은 라벨+순서로 최대한 매칭하여 입력값을 보존한다.
  void _resyncGasFlowRows() {
    const templateId = 'rtp_2_5_gasflow';
    InspectionItemTemplate? template;
    for (final set in templateSets) {
      for (final t in set.items) {
        if (t.id == templateId) {
          template = t;
          break;
        }
      }
      if (template != null) break;
    }
    if (template == null) return;
    final correctRows = template.tableRows;
    if (correctRows.length <= 0) return;

    for (final session in sessions) {
      for (final item in session.items) {
        if (item.templateId != templateId) continue;
        if (item.tableRows.length >= correctRows.length) continue;

        // 라벨별로 기존 행들을 순서대로 대기열에 넣어두고, 최신 구조의
        // 각 행 위치에 같은 라벨의 기존 행이 남아있으면 그 값을 그대로
        // 재사용한다(입력했던 값 보존). 남는 라벨(누락되었던 행)은 새
        // 빈 행으로 생성한다.
        final oldByLabel = <String, List<TableRowResult>>{};
        for (final r in item.tableRows) {
          oldByLabel.putIfAbsent(r.label, () => []).add(r);
        }
        final rebuilt = <TableRowResult>[];
        for (final tmplRow in correctRows) {
          final queue = oldByLabel[tmplRow.label];
          if (queue != null && queue.isNotEmpty) {
            rebuilt.add(queue.removeAt(0));
          } else {
            rebuilt.add(
              TableRowResult(
                label: tmplRow.label,
                specText: tmplRow.specText,
                cellKindStr: cellKindToStr(tmplRow.cellKind),
                specMin: tmplRow.specMin,
                specMax: tmplRow.specMax,
                unit: tmplRow.unit,
                merged: tmplRow.merged,
                makerPnSn: tmplRow.makerPnSn,
                makerLabel: tmplRow.makerLabel,
                modelLabel: tmplRow.modelLabel,
                groupKey: tmplRow.groupKey,
                pmIndex: tmplRow.pmIndex,
                cellSpecMin: tmplRow.cellSpecMin,
                cellSpecMax: tmplRow.cellSpecMax,
                cells: List.generate(
                  tmplRow.merged ? 1 : template!.tableColumns.length,
                  (_) => TableCellResult(),
                ),
                photoSlotLabels: tmplRow.photoSlotLabels,
                referenceImageUrls: tmplRow.referenceImageUrls,
                referenceImageLabels: tmplRow.referenceImageLabels,
                choiceOptions: tmplRow.choiceOptions,
                graphInput: tmplRow.graphInput,
                fullWidthImage: tmplRow.fullWidthImage,
              ),
            );
          }
        }
        item.tableRows = rebuilt;
        _sessionsBox.put(session.id, session.toJson());
      }
    }
  }

  /// 과거 버전에는 "2.6 MFC Serial Number Check" 행이 가스 종류별로 그룹핑
  /// (N2 50SLM N/O → 그 가스에 대한 CH#A/B/C, N2 50SLM → CH#A/B/C, ...)
  /// 되어 있었으나, 원본 문서는 채널(CH#A=PM1/CH#B=PM2/CH#C=PM3) 단위로
  /// 그룹핑되어 있다(CH#A의 가스 9개 전체 → CH#B 9개 전체 → CH#C 9개 전체).
  /// 세션 보존 정책상 기존 세션의 행 순서는 자동으로 바뀌지 않으므로,
  /// 여기서 라벨을 기준으로 최신 템플릿(seed_data.dart)의 순서에 맞춰
  /// 기존 세션의 행을 재배열한다. 입력값은 라벨이 그대로 유지되므로 100%
  /// 보존되며, 행을 추가/삭제/병합하지 않는다(개수 동일 시에만 재배열).
  void _resyncMfcSnRowOrder() {
    const templateId = 'rtp_2_6_mfc_sn';
    InspectionItemTemplate? template;
    for (final set in templateSets) {
      for (final t in set.items) {
        if (t.id == templateId) {
          template = t;
          break;
        }
      }
      if (template != null) break;
    }
    if (template == null) return;
    final correctOrder = [for (final r in template.tableRows) r.label];
    if (correctOrder.isEmpty) return;

    for (final session in sessions) {
      for (final item in session.items) {
        if (item.templateId != templateId) continue;
        if (item.tableRows.length != correctOrder.length) continue;

        final currentOrder = [for (final r in item.tableRows) r.label];
        if (_listEquals(currentOrder, correctOrder)) continue;
        // 라벨 집합이 다르면(예: 행 자체가 다른 버전) 안전하게 건너뛴다.
        final currentSet = currentOrder.toSet();
        final correctSet = correctOrder.toSet();
        if (currentSet.length != correctSet.length ||
            !currentSet.containsAll(correctSet)) {
          continue;
        }

        final byLabel = <String, List<TableRowResult>>{};
        for (final r in item.tableRows) {
          byLabel.putIfAbsent(r.label, () => []).add(r);
        }
        final reordered = <TableRowResult>[];
        for (final label in correctOrder) {
          final queue = byLabel[label];
          if (queue != null && queue.isNotEmpty) {
            reordered.add(queue.removeAt(0));
          }
        }
        if (reordered.length != item.tableRows.length) continue;
        item.tableRows = reordered;
        _sessionsBox.put(session.id, session.toJson());
      }
    }
  }

  /// 과거 버전(커밋 127dc9b 이전)에는 "2.6 MFC Serial Number Check"의
  /// L/L N2 (50SLM), TM N2 (30SLM) 두 행이 makerPnSn 3필드 입력이 아니라
  /// 단순 text 행으로 되어 있어서, Maker/P·N/S·N 값이 "MKS / GE50A-CN2AV /
  /// MFC2024001" 형태로 textValue 한 필드에 통째로 저장되어 있었다.
  /// 이후 템플릿(seed_data.dart)은 CH#A/B/C 채널 행과 동일하게 makerPnSn
  /// 3필드 방식으로 고쳐졌지만, 세션 보존 정책상 이미 생성된 기존 세션의
  /// 행 데이터(makerPnSn=false, textValue에 값이 뭉쳐진 상태)는 그대로
  /// 남아있어 화면/PDF/Word에 여전히 "한 셀에 다 들어간" 모습으로
  /// 표시되는 문제가 있었다. 여기서 해당 두 행을 찾아 makerPnSn=true로
  /// 갱신하고, 기존 textValue를 "Maker / P·N / S·N" 패턴으로 파싱해
  /// makerValue/pnValue/snValue 3필드로 분리해 준다(값 손실 없이 이전).
  void _resyncMfcSnMakerPnSnFields() {
    const templateId = 'rtp_2_6_mfc_sn';
    for (final session in sessions) {
      for (final item in session.items) {
        if (item.templateId != templateId) continue;
        var changed = false;
        for (final row in item.tableRows) {
          if (row.makerPnSn) continue; // 이미 최신 구조
          if (row.cells.isEmpty) continue;
          final cell = row.cells.first;
          // "MKS / GE50A-CN2AV / MFC2024001" 형태를 '/'로 분리해서
          // Maker/P·N/S·N 3필드로 옮긴다. 구분자가 없거나 개수가 다르면
          // 안전하게 textValue 전체를 Maker 필드에 그대로 보존한다.
          final raw = cell.textValue.trim();
          if (raw.isNotEmpty) {
            final parts = raw.split('/').map((s) => s.trim()).toList();
            if (parts.length == 3) {
              cell.makerValue = parts[0];
              cell.pnValue = parts[1];
              cell.snValue = parts[2];
            } else {
              cell.makerValue = raw;
            }
            cell.textValue = '';
          }
          row.makerPnSn = true;
          row.merged = true;
          changed = true;
        }
        if (changed) {
          _sessionsBox.put(session.id, session.toJson());
        }
      }
    }
  }

  bool _listEquals(List<String> a, List<String> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  /// 4.4 Edge Ring RTO Seasoning: 과거 버전에는 Check Point 라벨에 Spec
  /// 값까지 함께 들어가 있었다(예: "CH#A >20매", specText="20"). 최신
  /// seed_data.dart에서는 Check Point="CH#A", Spec=">20매"로 분리했으나,
  /// 라벨 자체가 바뀌어 기존 세션은 라벨 매칭 기반 리싱크(예:
  /// _resyncItemTextFromTemplates)로 갱신되지 않는다. 여기서는 같은
  /// templateId의 행 개수가 일치할 때 "위치(순서)" 기준으로 라벨/Spec을
  /// 최신 템플릿 값으로 강제 동기화한다(입력했던 결과값(cells)은 그대로
  /// 보존, 라벨/specText 문구만 갱신).
  ///
  /// [버그 수정, 계속] 원본 문서에는 Check Result가 OK/NG가 아니라 실제
  /// 매수("20")나 Type 값("W")을 기입하는 항목이었는데, 과거 버전에는
  /// cellKind가 okNg(OK/NG 토글)으로 잘못 만들어져 있었다. 최신
  /// seed_data.dart에서는 CH#A/B/C 매수 행을 number(specMin:20,
  /// unit:'매'), Type 행을 text로 변경했으므로, 여기서 cellKindStr/
  /// specMin/specMax/unit도 함께 동기화한다. cellKindStr이 바뀌는 경우
  /// 기존 okNg judge 값은 number/text 값으로 그대로 이전할 수 없으므로
  /// (의미가 다름) 새 셀 값으로 초기화한다.
  void _resyncEdgeRingSeasoningLabels() {
    // [버그 수정] 템플릿 id가 'rtp_4_4_...'에서 'rtp_4_3_...'로 변경됐으나
    // 이 상수가 갱신되지 않아 함수가 항상 템플릿을 찾지 못해 조용히
    // 아무 일도 하지 않던 문제를 수정.
    const templateId = 'rtp_4_3_edge_ring_seasoning';
    InspectionItemTemplate? template;
    for (final set in templateSets) {
      for (final t in set.items) {
        if (t.id == templateId) {
          template = t;
          break;
        }
      }
      if (template != null) break;
    }
    if (template == null) return;
    final correctRows = template.tableRows;
    if (correctRows.isEmpty) return;

    for (final session in sessions) {
      for (final item in session.items) {
        if (item.templateId != templateId) continue;
        if (item.tableRows.length != correctRows.length) continue;
        var changed = false;
        for (var i = 0; i < correctRows.length; i++) {
          final r = item.tableRows[i];
          final tmpl = correctRows[i];
          if (r.label != tmpl.label) {
            r.label = tmpl.label;
            changed = true;
          }
          if (r.specText != tmpl.specText) {
            r.specText = tmpl.specText;
            changed = true;
          }
          final newCellKind = cellKindToStr(tmpl.cellKind);
          if (r.cellKindStr != newCellKind) {
            r.cellKindStr = newCellKind;
            // cellKind가 바뀌면 기존 okNg judge 값은 number/text 값과
            // 의미가 다르므로 새 종류에 맞는 빈 셀로 초기화한다.
            r.cells = List.generate(r.cells.length, (_) => TableCellResult());
            changed = true;
          }
          if (r.specMin != tmpl.specMin) {
            r.specMin = tmpl.specMin;
            changed = true;
          }
          if (r.specMax != tmpl.specMax) {
            r.specMax = tmpl.specMax;
            changed = true;
          }
          if (r.unit != tmpl.unit) {
            r.unit = tmpl.unit;
            changed = true;
          }
          // v17: CH#A/B/C Type 행이 text(자유 입력) → choice(K/W 선택
          // 버튼)로 바뀌었으므로 choiceOptions도 함께 최신화한다.
          if (r.choiceOptions.join('|') != tmpl.choiceOptions.join('|')) {
            r.choiceOptions = tmpl.choiceOptions;
            changed = true;
          }
        }
        if (changed) {
          _sessionsBox.put(session.id, session.toJson());
        }
      }
    }
  }

  /// 요청(2.35 TM Wafer Sensor Position Check, 원본과 다름 제보): 과거
  /// 버전은 Station별 Left/Right Sensor Num(Load Lock A/B, Chamber A/B/C
  /// 5행)을 실제 입력 가능한 숫자 표로 잘못 만들었으나, 원본 문서는 검수
  /// 표에 "TM Wafer Sensor Position Patch파일 적용" 1행(OK/NG)만 있고
  /// Station 표/다이어그램은 그 아래 참고 사진(항목 레벨 referenceImageUrls)
  /// 으로만 배치된다. seed_data.dart를 1행(_okRow) + 항목 레벨 참고사진
  /// 3장 구조로 되돌렸으므로, 이미 생성된 기존 세션에 남아있는 예전 6행
  /// 구조(5개 number 행 + displayOnly 다이어그램 행)를 새 1행 구조로
  /// 재구성한다. 행 개수/종류(cellKind)가 모두 바뀌므로 다른 범용
  /// _resync*Rows() 헬퍼(라벨 매칭 복원/재배열 전용)로는 처리할 수 없어
  /// 전용 함수를 둔다. 예전 Station 숫자 입력값은 새 구조에 대응되는
  /// 필드가 없으므로 보존하지 않고(애초에 원본에는 없던 잘못된 입력
  /// 항목), 동일 라벨("TM Wafer Sensor Position Patch파일 적용")의 예전
  /// 판정값만 있으면 그대로 이어받는다.
  void _resyncTmWaferSensorRows() {
    const templateId = 'rtp_2_35_tm_wafer_sensor';
    InspectionItemTemplate? template;
    for (final set in templateSets) {
      for (final t in set.items) {
        if (t.id == templateId) {
          template = t;
          break;
        }
      }
      if (template != null) break;
    }
    if (template == null || template.tableRows.isEmpty) return;
    final correctRows = template.tableRows;
    final correctLabels = correctRows.map((r) => r.label).toSet();

    for (final session in sessions) {
      for (final item in session.items) {
        if (item.templateId != templateId) continue;
        final currentLabels = item.tableRows.map((r) => r.label).toSet();
        if (item.tableRows.length == correctRows.length &&
            currentLabels.difference(correctLabels).isEmpty &&
            correctLabels.difference(currentLabels).isEmpty) {
          continue; // 이미 최신 구조
        }
        final oldByLabel = <String, TableRowResult>{
          for (final r in item.tableRows) r.label: r,
        };
        final rebuilt = <TableRowResult>[];
        for (final tmplRow in correctRows) {
          final old = oldByLabel[tmplRow.label];
          final keepOld =
              old != null && old.cellKindStr == cellKindToStr(tmplRow.cellKind);
          rebuilt.add(
            TableRowResult(
              label: tmplRow.label,
              specText: tmplRow.specText,
              cellKindStr: cellKindToStr(tmplRow.cellKind),
              specMin: tmplRow.specMin,
              specMax: tmplRow.specMax,
              unit: tmplRow.unit,
              merged: tmplRow.merged,
              makerPnSn: tmplRow.makerPnSn,
              makerLabel: tmplRow.makerLabel,
              modelLabel: tmplRow.modelLabel,
              groupKey: tmplRow.groupKey,
              pmIndex: tmplRow.pmIndex,
              cellSpecMin: tmplRow.cellSpecMin,
              cellSpecMax: tmplRow.cellSpecMax,
              cells: keepOld
                  ? old.cells
                  : List.generate(
                      tmplRow.merged ? 1 : item.tableColumns.length,
                      (_) => TableCellResult(),
                    ),
              photoSlotLabels: tmplRow.photoSlotLabels,
              referenceImageUrls: tmplRow.referenceImageUrls,
              referenceImageLabels: tmplRow.referenceImageLabels,
              choiceOptions: tmplRow.choiceOptions,
              imageNote: tmplRow.imageNote,
              graphInput: tmplRow.graphInput,
              fullWidthImage: tmplRow.fullWidthImage,
              displayOnly: tmplRow.displayOnly,
              extraSpecText: tmplRow.extraSpecText,
              noOutOfSpecColoring: tmplRow.noOutOfSpecColoring,
              bulkFillRow: tmplRow.bulkFillRow,
              inlineTextEdit: tmplRow.inlineTextEdit,
            ),
          );
        }
        item.tableRows = rebuilt;
        item.tableColumns = template.tableColumns;
        item.checkPointColumnHeader = template.checkPointColumnHeader;
        _sessionsBox.put(session.id, session.toJson());
      }
    }
  }

  /// v59 버그 수정: 4.1 Hot Cycle Test(100 wafers/Chamber)는 columns가 이미
  /// PM1/PM2/PM3(또는 PM1/PM2)로 PM별 열을 구분하는데, 예전 seed_data.dart는
  /// 행 라벨에도 "PM1 Recipe"/"PM2 Recipe"처럼 PM 접두어를 붙여 Recipe/
  /// Heater Pressure/Hot Cycle Wafer/Error가 PM 개수만큼(3배 또는 2배)
  /// 중복 표시되었다. 최신 템플릿은 공통 Check Point 행(Recipe/Heater
  /// Pressure/Hot Cycle Wafer/Error 등)만 남기므로 행 라벨이 완전히
  /// 달라져(label 매칭 불가) 다른 범용 _resync*Rows() 헬퍼로는 처리할 수
  /// 없어 전용 함수를 둔다. 예전 PM별 중복 행의 입력값은 새 구조에 대응되는
  /// 필드가 없으므로 보존하지 않는다(애초에 원본에 없던 잘못된 구조).
  static const List<String> _kHotCycleTestTemplateIds = [
    'lr_4_1_hot_cycle',
    'rtp_4_1_hot_cycle',
    'lprr_4_1_hot_cycle',
    'rpna_kr_4_1_hot_cycle',
  ];

  void _resyncHotCycleTestRows() {
    for (final templateId in _kHotCycleTestTemplateIds) {
      InspectionItemTemplate? template;
      for (final set in templateSets) {
        for (final t in set.items) {
          if (t.id == templateId) {
            template = t;
            break;
          }
        }
        if (template != null) break;
      }
      if (template == null || template.tableRows.isEmpty) continue;
      final correctRows = template.tableRows;
      final correctLabels = correctRows.map((r) => r.label).toSet();

      for (final session in sessions) {
        for (final item in session.items) {
          if (item.templateId != templateId) continue;
          final currentLabels = item.tableRows.map((r) => r.label).toSet();
          if (item.tableRows.length == correctRows.length &&
              currentLabels.difference(correctLabels).isEmpty &&
              correctLabels.difference(currentLabels).isEmpty) {
            continue; // 이미 최신 구조
          }
          final oldByLabel = <String, TableRowResult>{
            for (final r in item.tableRows) r.label: r,
          };
          final rebuilt = <TableRowResult>[];
          for (final tmplRow in correctRows) {
            final old = oldByLabel[tmplRow.label];
            final keepOld =
                old != null &&
                old.cellKindStr == cellKindToStr(tmplRow.cellKind);
            rebuilt.add(
              TableRowResult(
                label: tmplRow.label,
                specText: tmplRow.specText,
                cellKindStr: cellKindToStr(tmplRow.cellKind),
                specMin: tmplRow.specMin,
                specMax: tmplRow.specMax,
                unit: tmplRow.unit,
                merged: tmplRow.merged,
                pmIndex: tmplRow.pmIndex,
                cellSpecMin: tmplRow.cellSpecMin,
                cellSpecMax: tmplRow.cellSpecMax,
                cells: keepOld
                    ? old.cells
                    : List.generate(
                        tmplRow.merged ? 1 : template!.tableColumns.length,
                        (_) => TableCellResult(),
                      ),
                photoSlotLabels: tmplRow.photoSlotLabels,
                referenceImageUrls: tmplRow.referenceImageUrls,
                referenceImageLabels: tmplRow.referenceImageLabels,
                choiceOptions: tmplRow.choiceOptions,
                graphInput: tmplRow.graphInput,
                fullWidthImage: tmplRow.fullWidthImage,
                displayOnly: tmplRow.displayOnly,
                extraSpecText: tmplRow.extraSpecText,
                noOutOfSpecColoring: tmplRow.noOutOfSpecColoring,
                bulkFillRow: tmplRow.bulkFillRow,
                inlineTextEdit: tmplRow.inlineTextEdit,
              ),
            );
          }
          item.tableRows = rebuilt;
          item.tableColumns = template.tableColumns;
          _sessionsBox.put(session.id, session.toJson());
        }
      }
    }
  }

  /// v61 버그 수정: ELEC SETTING / JUMPER CONNECTOR CHECK는 원본 문서상
  /// Check Result가 PM1/PM2/PM3 3개 열로 구분되어야 하는데, 예전
  /// seed_data.dart는 columns를 단일 열(['설정값/결과'])로 잘못 지정해
  /// PM 구분이 사라져 있었다. seed_data.dart에서는 columns 지정을 제거해
  /// 기본값(PM1/PM2/PM3)이 적용되도록 고쳤지만, 이미 생성된 기존 세션은
  /// item.tableColumns와 각 행의 cells 배열 길이가 1로 저장되어 있어
  /// _resyncItemTextFromTemplates()의 cellKindStr 비교만으로는 열 개수
  /// 변경이 반영되지 않는다. 여기서 templateId 기준으로 tableColumns 길이가
  /// 달라졌으면 각 행의 cells 배열을 새 열 개수에 맞게 재생성한다(열 개수
  /// 자체가 바뀌므로 예전 단일 열 입력값은 새 PM1/PM2/PM3 열에 의미상
  /// 대응시킬 수 없어 보존하지 않고 빈 값으로 초기화한다).
  static const List<String> _kElecSettingJumperTemplateIds = [
    'lr_6_elec_setting_jumper',
    'rtp_6_elec_setting_jumper',
    'lprr_6_elec_setting_jumper',
    'rpna_kr_6_elec_setting_jumper',
  ];

  void _resyncElecSettingJumperColumns() {
    for (final templateId in _kElecSettingJumperTemplateIds) {
      InspectionItemTemplate? template;
      for (final set in templateSets) {
        for (final t in set.items) {
          if (t.id == templateId) {
            template = t;
            break;
          }
        }
        if (template != null) break;
      }
      if (template == null || template.tableColumns.isEmpty) continue;
      final newColCount = template.tableColumns.length;

      for (final session in sessions) {
        for (final item in session.items) {
          if (item.templateId != templateId) continue;
          if (item.tableColumns.length == newColCount) continue; // 이미 최신
          item.tableColumns = template.tableColumns;
          for (final row in item.tableRows) {
            final targetLen = row.merged ? 1 : newColCount;
            if (row.cells.length != targetLen) {
              row.cells = List.generate(targetLen, (_) => TableCellResult());
            }
          }
          _sessionsBox.put(session.id, session.toJson());
        }
      }
    }
  }

  /// 버그 수정(제보: "-2Q1 UPS MCCB 행에 PM1만 결과 존재라고 적혀 있는데
  /// 버튼이 3개 다 있다"): v60~v62에서 ELEC SETTING / JUMPER CONNECTOR
  /// CHECK의 "-2Q1 UPS MCCB: 설정값(PM1만 결과 존재)"와 DSP OMAP 등 6개
  /// 행의 라벨에서 괄호 안내 문구("(PM1만 결과 존재)", "(PM1 N/A)")를
  /// 제거하고 그 의미를 disabledCellIndexes 필드로 옮겼다. 그런데
  /// _resyncItemTextFromTemplates()의 disabledCellIndexes 동기화는 "같은
  /// label"을 기준으로 매칭하기 때문에, 라벨 문구 자체가 바뀌기 전인
  /// 과거(v59 이전)에 생성된 세션은 옛 라벨("...(PM1만 결과 존재)" 등)이
  /// 그대로 남아있어 최신 템플릿과 매칭되지 않고 disabledCellIndexes가
  /// 전혀 동기화되지 않았다(PM1/2/3 모두 버튼으로 보이는 원인). 여기서
  /// 구 라벨을 신 라벨로 먼저 바꿔준 뒤 _resyncItemTextFromTemplates()가
  /// 정상적으로 라벨 매칭해 disabledCellIndexes를 동기화하도록 한다.
  static const Map<String, String> _kLegacyElecSettingRowLabelRenames = {
    '-2Q1 UPS MCCB: 설정값(PM1만 결과 존재)': '-2Q1 UPS MCCB: 설정값',
    '-1A2 DSP OMAP: 설정값(PM1 N/A)': '-1A2 DSP OMAP: 설정값',
    '-4A9 WATER LEAK AMP: 설정값(PM1 N/A)': '-4A9 WATER LEAK AMP: 설정값',
    '-6A11 DP 40T GAUGE: 설정값(PM1 N/A)': '-6A11 DP 40T GAUGE: 설정값',
    '-7A2.1 BARATRON GAUGE(1000T): 설정값(PM1 N/A)':
        '-7A2.1 BARATRON GAUGE(1000T): 설정값',
    '-7A2.2 BARATRON GAUGE(20T): 설정값(PM1 N/A)':
        '-7A2.2 BARATRON GAUGE(20T): 설정값',
    '-7A13 WATER FLOW METER(HTR): 설정값(PM1 N/A)':
        '-7A13 WATER FLOW METER(HTR): 설정값',
  };

  // v70: [버그 수정] RPNA(국내/해외) 2.10 APC Serial Number Check의 Model이
  // 원본 문서 대조 결과 T3BIB-34610이 아니라 T2BA-35723임이 확인되어
  // seed_data.dart는 수정했지만, 세션 보존 정책상 이미 생성된 기존 세션의
  // TableRowResult.modelLabel은 예전 값이 그대로 남아 화면에 계속 구버전
  // 값이 표시되는 문제가 있었다(제보: "아직 T3~인데 Model이"). 정확히
  // 구버전 오타값(T3BIB-34610)과 일치하는 행만 새 값으로 교체한다(사용자가
  // 이미 다른 값으로 직접 수정한 행은 덮어쓰지 않음).
  void _resyncApcModelTypo() {
    const oldValue = 'T3BIB-34610';
    const newValue = 'T2BA-35723';
    for (final session in sessions) {
      var changed = false;
      for (final item in session.items) {
        for (final row in item.tableRows) {
          if (row.modelLabel == oldValue) {
            row.modelLabel = newValue;
            changed = true;
          }
        }
      }
      if (changed) {
        _sessionsBox.put(session.id, session.toJson());
      }
    }
  }

  /// [버그 수정] RPNA(국내/해외) "2.12 K-Maglev Check (5)/(6)" 두 항목은
  /// 과거 LR 템플릿을 그대로 copyWith 재사용하면서, LR 전용 "Rotor 가속
  /// 시간" 행 부재/LPRR 전용 "Rotor 240RPM 도달시간" 행 혼입/정 정지 spec
  /// 오류(6sec→6.5sec)/가감속 SW 확인 행 누락이 함께 발생했다. 원본 PDF
  /// ("VAC_RPNA(국내) 복사.pdf" 23~24페이지) 재대조 후 전용 템플릿으로
  /// 분리했으므로, 기존 세션에도 최신 템플릿 rows 내용을 전면 재구성한다
  /// (라벨 매칭으로 기존 입력값은 최대한 보존, 사라진 행은 버리고 새
  /// 행은 빈 값으로 추가).
  static const List<String> _kRpnaMaglevFixTemplateIds = [
    'rpna_kr_2_11d_maglev_xyz_sensor',
    'rpna_os_2_11d_maglev_xyz_sensor',
    'rpna_kr_2_11e_maglev_param_setting',
    'rpna_os_2_11e_maglev_param_setting',
    // Lamp Check: RPNA 전용 원본 대조 결과 Pyro_7 담당 Zone 개수가 LR과
    // 달라(6개→8개) 전용 템플릿으로 분리한 것도 동일한 방식으로 동기화.
    'rpna_kr_2_18_lamp_pyro_zone',
    'rpna_os_2_18_lamp_pyro_zone',
  ];

  void _resyncRpnaMaglevFix() {
    for (final templateId in _kRpnaMaglevFixTemplateIds) {
      InspectionItemTemplate? template;
      for (final set in templateSets) {
        for (final t in set.items) {
          if (t.id == templateId) template = t;
        }
      }
      if (template == null) continue;
      final correctRows = template.tableRows;
      if (correctRows.isEmpty) continue;

      for (final session in sessions) {
        for (final item in session.items) {
          if (item.templateId != templateId) continue;
          final sameShape =
              item.tableRows.length == correctRows.length &&
              List.generate(
                correctRows.length,
                (i) => item.tableRows[i].label == correctRows[i].label,
              ).every((ok) => ok);
          if (sameShape) continue;

          final oldByLabel = <String, List<TableRowResult>>{};
          for (final r in item.tableRows) {
            oldByLabel.putIfAbsent(r.label, () => []).add(r);
          }
          final rebuilt = <TableRowResult>[];
          for (final tmplRow in correctRows) {
            final queue = oldByLabel[tmplRow.label];
            if (queue != null && queue.isNotEmpty) {
              rebuilt.add(queue.removeAt(0));
            } else {
              rebuilt.add(
                TableRowResult(
                  label: tmplRow.label,
                  specText: tmplRow.specText,
                  cellKindStr: cellKindToStr(tmplRow.cellKind),
                  specMin: tmplRow.specMin,
                  specMax: tmplRow.specMax,
                  unit: tmplRow.unit,
                  merged: tmplRow.merged,
                  makerPnSn: tmplRow.makerPnSn,
                  makerLabel: tmplRow.makerLabel,
                  modelLabel: tmplRow.modelLabel,
                  groupKey: tmplRow.groupKey,
                  pmIndex: tmplRow.pmIndex,
                  cellSpecMin: tmplRow.cellSpecMin,
                  cellSpecMax: tmplRow.cellSpecMax,
                  cells: List.generate(
                    tmplRow.merged ? 1 : template!.tableColumns.length,
                    (_) => TableCellResult(),
                  ),
                  photoSlotLabels: tmplRow.photoSlotLabels,
                  referenceImageUrls: tmplRow.referenceImageUrls,
                  referenceImageLabels: tmplRow.referenceImageLabels,
                  choiceOptions: tmplRow.choiceOptions,
                  graphInput: tmplRow.graphInput,
                  fullWidthImage: tmplRow.fullWidthImage,
                  displayOnly: tmplRow.displayOnly,
                  extraSpecText: tmplRow.extraSpecText,
                  noOutOfSpecColoring: tmplRow.noOutOfSpecColoring,
                  bulkFillRow: tmplRow.bulkFillRow,
                  inlineTextEdit: tmplRow.inlineTextEdit,
                ),
              );
            }
          }
          item.tableRows = rebuilt;
          _sessionsBox.put(session.id, session.toJson());
        }
      }
    }
  }

  void _renameLegacyElecSettingRowLabels() {
    for (final session in sessions) {
      var changed = false;
      for (final item in session.items) {
        for (final row in item.tableRows) {
          final newLabel = _kLegacyElecSettingRowLabelRenames[row.label];
          if (newLabel != null) {
            row.label = newLabel;
            changed = true;
          }
        }
      }
      if (changed) {
        _sessionsBox.put(session.id, session.toJson());
      }
    }
  }

  /// 과거 버전에서 잘못 심어졌다가 이후 제거된 고정 참고 사진(예: Wafer Lifter
  /// "Lift Pin Type" 행)이 이미 생성된 기존 세션(inspection_sessions)에는
  /// seedVersion 변경과 무관하게 그대로 남아있을 수 있다. seedVersion 변경 시
  /// 세션 데이터 자체는 보존 정책상 지우지 않으므로, 여기서 알려진 잘못된 행
  /// 라벨에 대해서만 referenceImageUrls를 제거하는 1회성 정리를 수행한다.
  static const Set<String> _kStaleReferenceImageRowLabels = {'Lift Pin Type'};

  void _cleanupStaleReferenceImages() {
    var changed = false;
    for (final session in sessions) {
      for (final item in session.items) {
        for (final row in item.tableRows) {
          if (row.referenceImageUrls.isNotEmpty &&
              _kStaleReferenceImageRowLabels.contains(row.label)) {
            row.referenceImageUrls = const [];
            changed = true;
          }
        }
      }
      if (changed) {
        _sessionsBox.put(session.id, session.toJson());
      }
    }
  }

  /// 요청(Round5 재확인): 세션 생성(createSession) 시점에 템플릿의
  /// title/shortTitle/description이 세션 항목에 "스냅샷"으로 복사되어
  /// 저장되기 때문에, 이후 seed_data.dart에서 템플릿 문구를 고쳐도(예: Clamp
  /// Ring 제목을 "1.9 Clamp Ring 가공 측정 입력 (12점 측정)" →
  /// "Clamp Ring 가공 측정 확인 (OK/NG)"로 변경) 이미 생성되어 저장된 기존
  /// 세션(특히 관리자 데모 세션 생성 기능으로 만든 세션)에는 예전 문구가
  /// 그대로 남아있어 사용자가 "수정이 반영되지 않았다"고 느끼는 문제가
  /// 있었다. 앱 로드 시점에 항상 최신 템플릿(templateSets + commonItems)의
  /// title/shortTitle/description을 templateId 기준으로 다시 찾아 기존
  /// 세션 항목에 덮어써서, 세션이 보존되더라도 표시 문구는 항상 최신 상태를
  /// 따르도록 한다.
  void _resyncItemTextFromTemplates() {
    final byId = <String, InspectionItemTemplate>{};
    for (final set in templateSets) {
      for (final t in set.items) {
        byId[t.id] = t;
      }
    }
    for (final t in commonItems) {
      byId[t.id] = t;
    }
    for (final session in sessions) {
      var changed = false;
      for (final item in session.items) {
        final t = byId[item.templateId];
        if (t == null) continue;
        if (item.title != t.title) {
          item.title = t.title;
          changed = true;
        }
        if (item.shortTitle != t.shortTitle) {
          item.shortTitle = t.shortTitle;
          changed = true;
        }
        if (item.description != t.description) {
          item.description = t.description;
          changed = true;
        }
        if (item.footnote != t.footnote) {
          item.footnote = t.footnote;
          changed = true;
        }
        if (item.hideSpecColumn != t.hideSpecColumn) {
          item.hideSpecColumn = t.hideSpecColumn;
          changed = true;
        }
        if (item.specColumnHeader != t.specColumnHeader) {
          item.specColumnHeader = t.specColumnHeader;
          changed = true;
        }
        if (item.checkPointColumnHeader != t.checkPointColumnHeader) {
          item.checkPointColumnHeader = t.checkPointColumnHeader;
          changed = true;
        }
        if (item.labelColumnScale != t.labelColumnScale) {
          item.labelColumnScale = t.labelColumnScale;
          changed = true;
        }
        if (item.specColumnScale != t.specColumnScale) {
          item.specColumnScale = t.specColumnScale;
          changed = true;
        }
        if (item.dataColumnScale != t.dataColumnScale) {
          item.dataColumnScale = t.dataColumnScale;
          changed = true;
        }
        if (item.referenceImageScale != t.referenceImageScale) {
          item.referenceImageScale = t.referenceImageScale;
          changed = true;
        }
        if (item.referenceImageUrls.join(',') !=
            t.referenceImageUrls.join(',')) {
          item.referenceImageUrls = t.referenceImageUrls;
          changed = true;
        }
        if (item.itemReferenceImageLabels.join(',') !=
            t.itemReferenceImageLabels.join(',')) {
          item.itemReferenceImageLabels = t.itemReferenceImageLabels;
          changed = true;
        }
        // 요청(Footnote 재배치): 2.13 Pyrometer Setting Check처럼 통합
        // item.footnote를 각 참고사진 행의 imageNote로 분리한 경우, 행
        // 개수는 그대로이므로 _resyncRowsByLabel(누락된 행 복원용)은
        // 실행되지 않는다. 여기서 라벨 매칭으로 각 행의 imageNote를
        // 최신 템플릿 값으로 항상 동기화한다(세션에 이미 입력된 값이
        // 있는 다른 필드는 그대로 보존, imageNote 문구만 갱신).
        if (t.tableRows.isNotEmpty && item.tableRows.isNotEmpty) {
          // 버그 수정: 2.17 Pyrometer S/N Check처럼 같은 라벨(예: "PM1")을
          // 가진 행이 한 항목 안에 여러 개(Pyro 1 / 2&3 / 4&5) 존재하는
          // 경우, 예전 코드는 putIfAbsent로 라벨당 템플릿 행 1개만 남겨
          // 모든 동일 라벨 행의 specText(Pyro. No)가 첫 번째 값으로
          // 덮어써지는 문제가 있었다(예: 전부 "1"로 표시됨). 라벨별 큐를
          // 만들어 등장 순서대로 하나씩 소비하도록 수정해 N번째 "PM1" 행은
          // 템플릿의 N번째 "PM1" 행과 매칭되게 한다.
          final tmplByLabel = <String, List<TableRowTemplate>>{};
          for (final tr in t.tableRows) {
            tmplByLabel.putIfAbsent(tr.label, () => []).add(tr);
          }
          final labelCursor = <String, int>{};
          for (final r in item.tableRows) {
            final queue = tmplByLabel[r.label];
            if (queue == null || queue.isEmpty) continue;
            final idx = labelCursor[r.label] ?? 0;
            if (idx >= queue.length) continue;
            labelCursor[r.label] = idx + 1;
            final tr = queue[idx];
            if (r.imageNote != tr.imageNote) {
              r.imageNote = tr.imageNote;
              changed = true;
            }
            if (r.specText != tr.specText) {
              r.specText = tr.specText;
              changed = true;
            }
            if (r.referenceImageUrls.join(',') !=
                tr.referenceImageUrls.join(',')) {
              r.referenceImageUrls = tr.referenceImageUrls;
              changed = true;
            }
            if (r.referenceImageLabels.join(',') !=
                tr.referenceImageLabels.join(',')) {
              r.referenceImageLabels = tr.referenceImageLabels;
              changed = true;
            }
            if (r.photoSlotLabels.join(',') != tr.photoSlotLabels.join(',')) {
              r.photoSlotLabels = tr.photoSlotLabels;
              changed = true;
            }
            // v17: 2.31 TM Robot Blade Type(Quartz Blade), 2.32 Load Lock
            // Shelf Type(Load Lock A/B) 등 "정해진 옵션 중 선택"해야 하는
            // 행이 자유 텍스트(text) 입력으로 잘못 만들어져 있던 것을
            // choice(선택 버튼)로 전환했다. 라벨/행 개수는 그대로이므로
            // 여기서 cellKindStr/choiceOptions를 최신 템플릿 기준으로
            // 동기화한다. 셀 종류가 바뀌면 기존 자유 텍스트 입력값은 새
            // 선택지와 정확히 일치하지 않을 수 있으므로(오탈자, 다른 표현
            // 등) 안전하게 빈 값으로 초기화한다.
            final newCellKind = cellKindToStr(tr.cellKind);
            if (r.cellKindStr != newCellKind) {
              r.cellKindStr = newCellKind;
              r.cells = List.generate(r.cells.length, (_) => TableCellResult());
              changed = true;
            }
            if (r.choiceOptions.join('|') != tr.choiceOptions.join('|')) {
              r.choiceOptions = tr.choiceOptions;
              changed = true;
            }
            // v31: 2.17 Reflection Check Spec 열 추가/판정색상 제거,
            // 2.18 Lamp Check 일괄적용 버튼/인라인 Lot Number 입력 지원.
            if (r.extraSpecText != tr.extraSpecText) {
              r.extraSpecText = tr.extraSpecText;
              changed = true;
            }
            if (r.noOutOfSpecColoring != tr.noOutOfSpecColoring) {
              r.noOutOfSpecColoring = tr.noOutOfSpecColoring;
              changed = true;
            }
            if (r.bulkFillRow != tr.bulkFillRow) {
              r.bulkFillRow = tr.bulkFillRow;
              changed = true;
            }
            if (r.inlineTextEdit != tr.inlineTextEdit) {
              r.inlineTextEdit = tr.inlineTextEdit;
              changed = true;
            }
            // v33: 2.14 Pyrometer S/N, 2.16 Response Cal, 2.17 Reflection,
            // 2.24 Teaching(TM) 등 세로로 긴 표에 PM1/PM2/PM3 탭 전환을
            // 적용하면서 pmIndex가 새로 지정됨. 기존 세션도 동일 라벨
            // 기준으로 pmIndex를 최신 템플릿 값으로 동기화해야 탭 분류가
            // 정상 동작한다.
            if (r.pmIndex != tr.pmIndex) {
              r.pmIndex = tr.pmIndex;
              changed = true;
            }
            // v59: 4.4 Process Profile Check(CXMT LPRR) 타겟값 기반 Flat
            // 그래프 지원. graphTargetValue/graphTitle이 바뀌면 최신
            // 템플릿 값으로 동기화한다(그래프 기본 틀/제목에 쓰이는
            // 참고용 값이므로 이미 입력된 chartDataJson은 건드리지 않음).
            if (r.graphTargetValue != tr.graphTargetValue) {
              r.graphTargetValue = tr.graphTargetValue;
              changed = true;
            }
            if (r.graphDefaultTolerance != tr.graphDefaultTolerance) {
              r.graphDefaultTolerance = tr.graphDefaultTolerance;
              changed = true;
            }
            if (r.graphTitle != tr.graphTitle) {
              r.graphTitle = tr.graphTitle;
              changed = true;
            }
            // v62: ELEC SETTING / JUMPER CONNECTOR CHECK "-2Q1 UPS MCCB"
            // (PM2/PM3 N/A), "-1A2 DSP OMAP" 등 6개 항목(PM1 N/A)처럼 특정
            // PM 열이 원본 문서상 측정 대상이 아닌 행에 disabledCellIndexes
            // 필드를 신설했다. 라벨은 그대로이므로 여기서 최신 템플릿 값으로
            // 동기화한다.
            if (r.disabledCellIndexes.toString() !=
                tr.disabledCellIndexes.toString()) {
              r.disabledCellIndexes = tr.disabledCellIndexes;
              changed = true;
            }
            // v65: 2.18/2.20 Reflection Check "0.225" 열은 원본 문서상
            // 판정 기준이 없어 입력 없이 항상 "OK"로 고정 표시하도록
            // fixedOkCellIndexes를 신설했다. 라벨은 그대로이므로 여기서
            // 최신 템플릿 값으로 동기화한다.
            if (r.fixedOkCellIndexes.toString() !=
                tr.fixedOkCellIndexes.toString()) {
              r.fixedOkCellIndexes = tr.fixedOkCellIndexes;
              changed = true;
            }
          }
        }
      }
      if (changed) {
        _sessionsBox.put(session.id, session.toJson());
      }
    }
  }

  /// 요청(Round5 #1): "ESD Label 부착 확인 (OK / NG)" 공통 항목(common_esd)은
  /// 현재 RTP-LPRR 검사 흐름(createSession)에서 더 이상 참조되지 않지만,
  /// 과거 버전에서 이미 생성되어 저장된 기존 세션(예: 데모 검사 세션)에는
  /// 여전히 해당 항목이 items 목록에 남아 있어 체크리스트 화면/PDF·Word
  /// Summary 표에 계속 노출되는 문제가 있었다. seedVersion 변경 시에도
  /// 세션 데이터는 보존 정책상 지우지 않으므로, 여기서 알려진 stale
  /// templateId(common_esd)를 가진 항목만 골라 기존 세션들에서 제거하는
  /// 1회성 정리를 수행한다.
  static const Set<String> _kStaleCommonItemTemplateIds = {'common_esd'};

  void _cleanupStaleEsdItems() {
    for (final session in sessions) {
      final before = session.items.length;
      session.items.removeWhere(
        (item) => _kStaleCommonItemTemplateIds.contains(item.templateId),
      );
      if (session.items.length != before) {
        _sessionsBox.put(session.id, session.toJson());
      }
    }
  }

  // ---------------- Query helpers ----------------
  List<Site> sitesForCustomer(String customerId) =>
      sites.where((s) => s.customerId == customerId).toList();

  List<EquipUnit> unitsForSiteAndGroup(String siteId, String groupId) =>
      units.where((u) => u.siteId == siteId && u.groupId == groupId).toList();

  List<EquipUnit> unitsForCustomerAndGroup(String customerId, String groupId) =>
      units
          .where((u) => u.customerId == customerId && u.groupId == groupId)
          .toList();

  /// 특정 사이트(라인)에 등록된 설비 호기들이 속한 설비군 목록
  /// (사이트는 양식 내용에 영향을 주지 않지만, 조직화상 어떤 설비군이 있는지 필터링에 사용)
  List<EquipGroup> groupsForSite(String siteId) {
    final groupIds = units
        .where((u) => u.siteId == siteId)
        .map((u) => u.groupId)
        .toSet();
    return groups.where((g) => groupIds.contains(g.id)).toList();
  }

  List<EquipGroup> groupsForCustomer(String customerId) {
    final groupIds = units
        .where((u) => u.customerId == customerId)
        .map((u) => u.groupId)
        .toSet();
    return groups.where((g) => groupIds.contains(g.id)).toList();
  }

  /// 특정 설비군(EquipGroup)을 실제로 사용하는 고객사 목록.
  /// (설비 호기 조직화 기준: 해당 설비군의 EquipUnit을 보유한 고객사 +
  /// 이미 전용 양식(customerId)을 만들어 둔 고객사까지 포함해, 아직 설비
  /// 호기가 등록되지 않았어도 전용 양식부터 먼저 만들어 둔 경우를 놓치지
  /// 않는다.)
  List<Customer> customersForGroup(String groupId) {
    final ids = <String>{
      ...units.where((u) => u.groupId == groupId).map((u) => u.customerId),
      ...templateSets
          .where((t) => t.groupId == groupId && t.customerId != null)
          .map((t) => t.customerId!),
    };
    return customers.where((c) => ids.contains(c.id)).toList();
  }

  /// (설비군, 고객사) 조합으로 양식을 찾는다. 고객사 전용 양식이 없으면
  /// 해당 설비군의 공통/기본 양식(customerId == null)으로 폴백한다.
  ///
  /// [버그 수정: "SKH면 무조건 해외"가 아니다] RPNA처럼 같은 고객사
  /// (SKH)라도 특정 사이트(Wuxi, 사이트 코드 'C2'/'C2F')에서만 해외판이
  /// 적용되고 나머지 사이트(M14/M16/R4/M15X 등)는 국내판을 쓰는 경우가
  /// 있다. 이를 위해 InspectionTemplateSet.siteCodes(해당 전용 양식이
  /// 적용되는 사이트 코드 제한 목록, null이면 제한 없음)를 함께 확인한다.
  ///  - siteId를 넘기지 않으면(기존 호출부·관리자 편집 화면과의 호환)
  ///    사이트 제한을 무시하고 고객사만으로 매칭한다(기존 동작 그대로).
  ///  - siteId를 넘기면, 그 사이트 코드가 siteCodes에 포함돼야만 전용
  ///    양식이 매칭되고, 포함되지 않으면 공통(기본) 양식으로 폴백한다.
  InspectionTemplateSet? templateSetFor(
    String groupId,
    String? customerId, {
    String? siteId,
  }) {
    final siteCode = siteId == null ? null : siteById(siteId)?.code;
    if (customerId != null) {
      try {
        return templateSets.firstWhere(
          (t) =>
              t.groupId == groupId &&
              t.customerId == customerId &&
              (t.siteCodes == null ||
                  siteCode == null ||
                  t.siteCodes!.contains(siteCode)),
        );
      } catch (_) {
        // 고객사 전용 양식이 없거나(또는 사이트 제한에 걸리면) 공통 양식으로 폴백
      }
    }
    try {
      return templateSets.firstWhere(
        (t) => t.groupId == groupId && t.customerId == null,
      );
    } catch (_) {
      return null;
    }
  }

  /// 특정 설비군에 등록된 모든 양식(공통 + 고객사별) 목록
  List<InspectionTemplateSet> templateSetsForGroup(String groupId) =>
      templateSets.where((t) => t.groupId == groupId).toList();

  /// [요청 반영] 세션(InspectionSession.templateSetId)이 실제로 사용한
  /// 양식을 id로 바로 조회한다. PDF/Word 바닥글의 Rev. 표기를 "세션이 시작될
  /// 당시의 양식"의 개정 이력과 연동하기 위해 사용(document_export_service.dart/
  /// docx_builder.dart).
  InspectionTemplateSet? templateSetById(String id) {
    try {
      return templateSets.firstWhere((t) => t.id == id);
    } catch (_) {
      return null;
    }
  }

  /// 하위호환/편의용: 설비군의 공통 양식만 조회 (customerId == null)
  InspectionTemplateSet? templateSetForGroup(String groupId) {
    try {
      return templateSets.firstWhere(
        (t) => t.groupId == groupId && t.customerId == null,
      );
    } catch (_) {
      return null;
    }
  }

  Customer? customerById(String id) {
    try {
      return customers.firstWhere((c) => c.id == id);
    } catch (_) {
      return null;
    }
  }

  Site? siteById(String id) {
    try {
      return sites.firstWhere((s) => s.id == id);
    } catch (_) {
      return null;
    }
  }

  EquipGroup? groupById(String id) {
    try {
      return groups.firstWhere((g) => g.id == id);
    } catch (_) {
      return null;
    }
  }

  EquipUnit? unitById(String id) {
    try {
      return units.firstWhere((u) => u.id == id);
    } catch (_) {
      return null;
    }
  }

  // ---------------- Session (검사 진행) ----------------
  String newId() => _uuid.v4();

  InspectionSession createSession({
    required Customer customer,
    Site? site,
    required EquipGroup group,
    required EquipUnit unit,
    required InspectionTemplateSet templateSet,
    required String inspectorName,
    // [담당자 다중화] SW/전장 담당자. 비어있으면 제조 담당자(inspectorName)로
    // 자동 폴백되므로(inspectorNameForTemplateId), 입력하지 않아도 기존처럼
    // 동작한다.
    String swName = '',
    String electricName = '',
  }) {
    final items = _buildItemResults(templateSet.items);

    final session = InspectionSession(
      id: newId(),
      customerId: customer.id,
      customerName: customer.name,
      siteId: site?.id ?? '',
      siteName: site?.name ?? '',
      groupId: group.id,
      groupName: group.name,
      equipUnitId: unit.id,
      equipSerial: unit.serialNo,
      templateSetId: templateSet.id,
      inspectorName: inspectorName,
      engineerSw: swName,
      engineerElectric: electricName,
      startedAt: DateTime.now(),
      items: items,
      partLabel: '검사 항목 (PART 1)',
    );
    sessions.insert(0, session);
    _saveSession(session);
    notifyListeners();
    return session;
  }

  /// [템플릿 → 빈 결과 항목] 변환 로직. createSession()과
  /// buildBlankSession()이 완전히 동일한 규칙으로 "입력값이 비어있는"
  /// InspectionItemResult 목록을 만들 수 있도록 공통 추출했다(중복 제거).
  List<InspectionItemResult> _buildItemResults(
    List<InspectionItemTemplate> templateItems,
  ) {
    return templateItems
        .map(
          (t) => InspectionItemResult(
            templateId: t.id,
            title: t.title,
            shortTitle: t.shortTitle,
            typeStr: itemTypeToStr(t.type),
            description: t.description,
            ngReasonOptions: t.ngReasons.isEmpty
                ? const ['외관 손상 / 파손', '이물질 / 오염', '구성품 누락', '기타']
                : t.ngReasons,
            photoSlots: t.photoSlotLabels
                .map((l) => PhotoSlotResult(label: l))
                .toList(),
            checklistRows: t.checklistRows
                .map(
                  (r) => ChecklistRowResult(name: r.name, location: r.location),
                )
                .toList(),
            measurementTabs: t.measurementTabs
                .map(
                  (m) => MeasurementTabResult(
                    tabName: m.tabName,
                    values: List<double?>.filled(m.pointCount, null),
                    specMin: m.specMin,
                    specMax: m.specMax,
                    unit: m.unit,
                    specLabel: m.specLabel,
                    referenceImageUrl: m.referenceImageUrl,
                  ),
                )
                .toList(),
            tableColumns: t.tableColumns,
            referenceImageUrls: t.referenceImageUrls,
            itemReferenceImageLabels: t.itemReferenceImageLabels,
            specColumnHeader: t.specColumnHeader,
            hideSpecColumn: t.hideSpecColumn,
            checkPointColumnHeader: t.checkPointColumnHeader,
            footnote: t.footnote,
            labelColumnScale: t.labelColumnScale,
            specColumnScale: t.specColumnScale,
            dataColumnScale: t.dataColumnScale,
            referenceImageScale: t.referenceImageScale,
            gasRowEditable: t.gasRowEditable,
            tableRows: t.tableRows
                .map(
                  (r) => TableRowResult(
                    label: r.label,
                    specText: r.specText,
                    cellKindStr: cellKindToStr(r.cellKind),
                    specMin: r.specMin,
                    specMax: r.specMax,
                    unit: r.unit,
                    merged: r.merged,
                    makerPnSn: r.makerPnSn,
                    makerLabel: r.makerLabel,
                    modelLabel: r.modelLabel,
                    groupKey: r.groupKey,
                    pmIndex: r.pmIndex,
                    cellSpecMin: r.cellSpecMin,
                    cellSpecMax: r.cellSpecMax,
                    photoSlotLabels: r.photoSlotLabels,
                    referenceImageUrls: r.referenceImageUrls,
                    referenceImageLabels: r.referenceImageLabels,
                    choiceOptions: r.choiceOptions,
                    imageNote: r.imageNote,
                    graphInput: r.graphInput,
                    fullWidthImage: r.fullWidthImage,
                    displayOnly: r.displayOnly,
                    extraSpecText: r.extraSpecText,
                    noOutOfSpecColoring: r.noOutOfSpecColoring,
                    bulkFillRow: r.bulkFillRow,
                    inlineTextEdit: r.inlineTextEdit,
                    graphTargetValue: r.graphTargetValue,
                    graphDefaultTolerance: r.graphDefaultTolerance,
                    graphTitle: r.graphTitle,
                    disabledCellIndexes: r.disabledCellIndexes,
                    fixedOkCellIndexes: r.fixedOkCellIndexes,
                    cells: List.generate(
                      r.merged ? 1 : t.tableColumns.length,
                      (_) => TableCellResult(),
                    ),
                    photoSlots: r.photoSlotLabels
                        .map((l) => PhotoSlotResult(label: l))
                        .toList(),
                  ),
                )
                .toList(),
          ),
        )
        .toList();
  }

  /// [양식(빈 체크시트) 다운로드 기능] 실제 검사 없이, 템플릿 항목만으로
  /// "입력값이 모두 비어있는" 가상 InspectionSession을 만든다. 기존
  /// PDF/Word 출력 로직(DocumentExportService)이 InspectionSession을
  /// 받도록 되어 있으므로, 이 세션을 그대로 넘기면 별도의 렌더링 코드를
  /// 새로 작성하지 않고도 "빈 양식" PDF/Word를 그대로 재사용해 만들 수
  /// 있다. Hive에 저장하지 않고(이력에 남기지 않음) 메모리에서만 사용한다.
  InspectionSession buildBlankSession({
    required InspectionTemplateSet templateSet,
    required String groupName,
    String customerName = '',
    String equipLabel = '',
  }) {
    return InspectionSession(
      id: 'blank_${templateSet.id}',
      customerId: templateSet.customerId ?? '',
      customerName: customerName,
      groupId: templateSet.groupId,
      groupName: groupName,
      equipUnitId: '',
      equipSerial: equipLabel,
      templateSetId: templateSet.id,
      inspectorName: '',
      startedAt: DateTime.now(),
      items: _buildItemResults(templateSet.items),
      partLabel: '검사 항목 (PART 1)',
    );
  }

  /// [요청 반영: 항목 미리보기를 실제 Word/PDF 출력 모양으로] 공통 Pool
  /// 화면 등에서 항목 하나만 "실제 출력됐을 때의 모습"으로 미리 보고 싶을
  /// 때 쓰는 단일 항목 세션. buildBlankSession과 동일한 방식으로 입력값이
  /// 비어있는 InspectionSession을 만들되, items 배열에 [item] 하나만 담아
  /// DocumentExportService.buildPdfBytes/buildDocxBytes를 그대로 재사용한다
  /// (새 렌더링 코드 없이 기존 출력 로직을 100% 그대로 탄다).
  InspectionSession buildSingleItemPreviewSession(
    InspectionItemTemplate item, {
    String groupName = '',
  }) {
    return InspectionSession(
      id: 'preview_${item.id}',
      customerId: '',
      customerName: '',
      groupId: '',
      groupName: groupName,
      equipUnitId: '',
      equipSerial: '',
      templateSetId: '',
      inspectorName: '',
      startedAt: DateTime.now(),
      items: _buildItemResults([item]),
      partLabel: '검사 항목 미리보기',
    );
  }

  Future<void> _saveSession(InspectionSession session) async {
    await _sessionsBox.put(session.id, session.toJson());
  }

  /// [notify]가 false면 Hive 저장만 하고 리스너에 알리지 않는다. 완료 화면의
  /// 서명란처럼 한 글자 입력할 때마다 화면 전체가 다시 그려지면 포커스가
  /// 깜빡이고 레이아웃이 순간적으로 깨지는 문제(요청 반영: 검사 완료 화면
  /// 서명란 입력 시 화면이 이상하게 보이는 버그 수정)가 있어, 그런 경우에는
  /// notify: false로 호출해 저장만 조용히 수행한다.
  Future<void> updateSession(
    InspectionSession session, {
    bool notify = true,
  }) async {
    await _saveSession(session);
    if (notify) notifyListeners();
  }

  /// 다른 기기(휴대폰/태블릿)에서 내보낸 검사 결과 JSON을 가져와 로컬에 병합한다.
  /// 동일 id의 세션이 이미 있으면 새 id를 부여해 복제 세션으로 추가한다.
  Future<InspectionSession> importSession(
    Map<dynamic, dynamic> json, {
    bool asNewCopy = false,
  }) async {
    var session = InspectionSession.fromJson(json);
    final exists = sessions.any((s) => s.id == session.id);
    if (asNewCopy || exists) {
      session = InspectionSession(
        id: newId(),
        customerId: session.customerId,
        customerName: session.customerName,
        siteId: session.siteId,
        siteName: session.siteName,
        groupId: session.groupId,
        groupName: session.groupName,
        equipUnitId: session.equipUnitId,
        equipSerial: session.equipSerial,
        templateSetId: session.templateSetId,
        inspectorName: session.inspectorName,
        startedAt: session.startedAt,
        completedAt: session.completedAt,
        items: session.items,
        partLabel: session.partLabel,
      );
    }
    sessions.insert(0, session);
    await _saveSession(session);
    notifyListeners();
    return session;
  }

  Future<void> deleteSession(String id) async {
    await _sessionsBox.delete(id);
    sessions.removeWhere((s) => s.id == id);
    notifyListeners();
  }

  InspectionSession? sessionById(String id) {
    try {
      return sessions.firstWhere((s) => s.id == id);
    } catch (_) {
      return null;
    }
  }

  // ---------------- Admin: Template management ----------------
  Future<void> saveTemplateSet(InspectionTemplateSet set) async {
    await _templatesBox.put(set.id, set.toJson());
    final idx = templateSets.indexWhere((t) => t.id == set.id);
    if (idx >= 0) {
      templateSets[idx] = set;
    } else {
      templateSets.add(set);
    }
    notifyListeners();
  }

  /// "YYYY.MM.DD" 형태의 오늘 날짜 문자열. 개정 이력 기록 시 여러 곳에서
  /// 중복으로 만들던 포맷팅 로직을 한 곳으로 모았다.
  static String _todayDateStr() {
    final now = DateTime.now();
    return '${now.year}.${now.month.toString().padLeft(2, '0')}.${now.day.toString().padLeft(2, '0')}';
  }

  /// [버그 수정: 개정 이력 미기록] group_list_screen.dart/template_edit_screen.dart의
  /// 항목 추가/수정/삭제 경로가 지금까지 InspectionTemplateSet을 copyWith
  /// 없이 생성자로 직접 재구성해 saveTemplateSet()을 호출하고 있었다. 이
  /// 방식은 revisionHistory 인자를 넘기지 않으므로 기존 개정 이력이 통째로
  /// 사라지고, 새 변경 내용도 전혀 기록되지 않는 문제가 있었다(= "제·개정
  /// 이력" 패널이 항목을 추가/수정/삭제해도 전혀 갱신되지 않던 원인).
  ///
  /// 이 함수는 saveCommonPoolItem()과 동일한 규칙(그 양식 자신의 개정 이력
  /// 개수를 기준으로 "Rev. E00", "Rev. E01"... 독립 부여, 날짜는 오늘)으로
  /// 변경 내용을 담은 RevisionEntry 한 줄을 자동으로 추가해 저장한다.
  /// 호출 측은 반환된(= 개정 이력이 반영된) 최신 InspectionTemplateSet으로
  /// 자신의 로컬 상태를 갱신해야 한다.
  Future<InspectionTemplateSet> saveTemplateSetWithRevision(
    InspectionTemplateSet set, {
    required String content,
    String author = '',
  }) async {
    final revision = RevisionEntry(
      revNo: 'Rev. E${set.revisionHistory.length.toString().padLeft(2, '0')}',
      content: content,
      date: _todayDateStr(),
      author: author,
    );
    final updated = set.copyWith(
      revisionHistory: [...set.revisionHistory, revision],
    );
    await saveTemplateSet(updated);
    return updated;
  }

  // ---------------- Admin: ATM/VAC 공통 검수 항목 Pool ----------------
  //
  // [요청 반영] "공통 검수 항목을 수정하면 연결된 여러 설비군 양식에 자동으로
  // 동일하게 반영(횡전개)되고 개정 이력도 함께 업데이트되어야 한다"는 요구를
  // 외부 클라우드 동기화 없이 로컬(Hive)에서 "저장 시점에 즉시 복사-전파"하는
  // 방식으로 구현한다. 공통 항목(CommonInspectionItem)을 저장하면:
  //   1) _commonPoolItemsBox에 공통 항목 자체를 저장(= 이후 수정 시 원본이 됨)
  //   2) linkedGroupIds에 속한 각 설비군의 "모든" InspectionTemplateSet(공통
  //      양식 + 고객사별 전용 양식 전부)에 동일 id의 InspectionItemTemplate을
  //      upsert(기존에 있으면 교체, 없으면 추가)
  //   3) 전파 대상 각 TemplateSet과 공통 항목 자체의 revisionHistory에
  //      동일한 개정 한 줄을 함께 기록
  // 기존 InspectionTemplateSet.items/화면(GroupListScreen 등)/세션 생성
  // (createSession)/PDF·Word 출력 로직은 전혀 변경하지 않는다 — 공통 항목도
  // 전파되고 나면 평범한 InspectionItemTemplate로서 기존 경로를 그대로 탄다.

  List<CommonInspectionItem> commonPoolItemsForPool(CommonPoolId poolId) =>
      commonPoolItems.where((c) => c.poolId == poolId).toList()
        ..sort((a, b) => a.item.order.compareTo(b.item.order));

  CommonInspectionItem? commonPoolItemById(String id) {
    try {
      return commonPoolItems.firstWhere((c) => c.id == id);
    } catch (_) {
      return null;
    }
  }

  /// [양식 관리 화면 통합] 설비군 양식 안의 검사 항목(templateItemId)이
  /// ATM/VAC 공통 Pool에 속한 항목인지 역으로 찾는다. 공통/고유 항목을
  /// 별도 화면으로 나누지 않고 "양식 관리" 화면 하나에서 함께 관리하되,
  /// 공통 항목을 수정할 때만 전체 반영 여부를 확인하기 위해 사용한다.
  CommonInspectionItem? commonPoolItemByTemplateItemId(String templateItemId) {
    try {
      return commonPoolItems.firstWhere(
        (c) =>
            c.setItemIds.values.contains(templateItemId) ||
            c.item.id == templateItemId,
      );
    } catch (_) {
      return null;
    }
  }

  /// 공통 Pool([poolId])에 소속된 설비군(EquipGroup) 목록
  /// (kCommonPoolGroupCodes 기준, 현재 등록된 설비군 중 실제 존재하는 것만).
  List<EquipGroup> groupsForCommonPool(CommonPoolId poolId) {
    final codes = kCommonPoolGroupCodes[poolId] ?? const [];
    return groups.where((g) => codes.contains(g.code)).toList();
  }

  /// 제목 맨 앞의 번호(예: "4.4", "2.19")를 [double]로 변환해 비교 가능하게
  /// 만든다. "4.4"는 4.4, "2.19"는 2.19가 아니라 2.019처럼 뒷자리 비교가
  /// 틀어지지 않도록 각 조각을 자리수 고정 폭으로 합쳐 비교용 정수로 만든다
  /// (자연 정렬). 번호가 없는 제목(예: "WIRE CONNECTION CHECK (2)")은 null.
  static List<int>? _parseLeadingNumber(String title) {
    final m = RegExp(r'^([0-9]+(?:\.[0-9]+)*)').firstMatch(title.trim());
    if (m == null) return null;
    return m.group(1)!.split('.').map(int.parse).toList();
  }

  /// 두 번호 리스트([_parseLeadingNumber] 결과)를 자릿수별로 비교.
  static int _compareNumberParts(List<int> a, List<int> b) {
    for (var i = 0; i < a.length && i < b.length; i++) {
      final c = a[i].compareTo(b[i]);
      if (c != 0) return c;
    }
    return a.length.compareTo(b.length);
  }

  /// [순서(order) 뒤섞임 방지] 새 항목(공통 Pool에서 아직 이 양식에 반영된
  /// 적 없는 항목)을 [set]의 items 안에서 "제목 번호 기준으로 올바른 위치"에
  /// 삽입하고, 그 지점 이후 항목들의 order만 1씩 밀어 올린다. 기존 항목들의
  /// 상대적 순서(앞뒤 관계)는 전혀 바뀌지 않는다 — order 값 자체가 일부
  /// 밀리는 것은 "새 항목이 끼어들었으니 당연한" 변화이며, 화면에 보이는
  /// "1.7"/"4.4" 같은 번호 표기는 title 문자열에 고정되어 있어 이 재배치와
  /// 무관하게 그대로 유지된다.
  ///
  /// [newItem]의 제목에 번호가 없으면(예: "WIRE CONNECTION CHECK (2)") 같은
  /// 섹션의 번호 없는 항목들 중 마지막 뒤, 또는 전체 끝에 추가한다.
  static List<InspectionItemTemplate> _insertByTitleNumber(
    List<InspectionItemTemplate> existing,
    InspectionItemTemplate newItem,
  ) {
    final sorted = [...existing]..sort((a, b) => a.order.compareTo(b.order));
    final newNum = _parseLeadingNumber(newItem.title);
    int insertAt = sorted.length;
    if (newNum != null) {
      insertAt = sorted.indexWhere((it) {
        final n = _parseLeadingNumber(it.title);
        return n != null && _compareNumberParts(n, newNum) > 0;
      });
      if (insertAt == -1) insertAt = sorted.length;
    }
    final result = <InspectionItemTemplate>[];
    for (var i = 0; i < sorted.length; i++) {
      if (i == insertAt) {
        result.add(newItem.copyWith(order: sorted[i].order));
      }
      // 삽입 지점 이후 항목은 order를 1 밀어서 새 항목에 자리를 내준다.
      result.add(
        sorted[i].copyWith(
          order: i < insertAt ? sorted[i].order : sorted[i].order + 1,
        ),
      );
    }
    if (insertAt == sorted.length) {
      final lastOrder = sorted.isEmpty ? 0 : sorted.last.order;
      result.add(newItem.copyWith(order: lastOrder + 1));
    }
    return result;
  }

  /// [요청 반영: VAC 설비군 간 "PM 챔버 개수 차이" 보존] LR/LPRR 계열은
  /// PM1/PM2/PM3(3챔버), RPNA 계열은 PM1/PM2(2챔버)처럼 설비군마다 실제
  /// 보유한 PM 개수가 다르다. 공통 Pool 항목은 이 차이를 무시하고 "같은
  /// 항목"으로 묶이지만(contentEqualsIgnoringPmCount 참고), 그렇다고 전파
  /// (저장) 시 Pool 원본의 tableColumns를 그대로 밀어넣으면 PM 개수가 적은
  /// 설비군에 실제로 없는 PM 열이 생기거나, PM 개수가 많은 설비군의 PM3
  /// 열이 사라지는 데이터 손상이 발생한다. 따라서 전파 직전, [existing]
  /// (그 양식에 원래 있던 항목)의 tableColumns 길이가 [source](Pool 원본)와
  /// 다르면 existing의 PM 개수를 그대로 유지하도록 Pool 내용을 조정한다.
  /// tableColumns 자체가 비어있는 항목(dataTable 타입이 아닌 경우)은 그대로
  /// source를 사용한다.
  static InspectionItemTemplate _withPreservedPmColumns(
    InspectionItemTemplate source,
    InspectionItemTemplate? existing,
  ) {
    if (existing == null) return source;
    final srcCols = source.tableColumns;
    final existingCols = existing.tableColumns;
    if (srcCols.isEmpty || existingCols.isEmpty) return source;
    if (srcCols.length == existingCols.length) return source;
    // existing 쪽 PM 개수를 기준으로 컬럼명을 교체한다(예: RPNA는 2개이므로
    // source의 [PM1, PM2, PM3] 중 앞 2개만 사용). existing 쪽이 더 많으면
    // source 뒤쪽을 existing 컬럼명으로 채워 늘린다(이론상 17개 항목에는
    // 해당 없음 — 안전망).
    final adjustedCols = List<String>.generate(
      existingCols.length,
      (i) => i < srcCols.length ? srcCols[i] : existingCols[i],
    );
    return source.copyWith(tableColumns: adjustedCols);
  }

  /// 공통 Pool 항목 하나를 특정 양식(set) 하나에 전파한다.
  ///
  /// [요청 반영: 순서(order) 뒤섞임 버그 수정] 기존에는 공통 항목의 id/order를
  /// 그대로 덮어써서, 설비군마다 전체 항목 수가 다르면(예: LR 67개 vs RPNA
  /// 51개) 같은 내용의 항목도 order가 서로 달라 전파 시 엉뚱한 위치로 튀거나
  /// (order 충돌/뒤섞임), id까지 다르면(예: 'lr_..' vs 'rpna_kr_..') 기존
  /// 항목을 "못 알아보고" 중복으로 추가해버리는 문제가 있었다. 이제는
  /// [common.setItemIds]에 "그 양식(set.id)에서 이 공통 항목을 나타내는 실제
  /// id"가 기록되어 있으면 그 id의 기존 항목만 찾아 **order는 그대로 둔 채**
  /// 내용(제목/표/설명 등)만 교체한다. 아직 그 양식에 반영된 적 없는
  /// (setItemIds에 없는) 경우에만 제목 번호 기준으로 새 위치를 찾아 삽입하고,
  /// 이때 생성된 실제 id를 반환해 호출 측이 setItemIds에 기록하도록 한다.
  ///
  /// 반환값: 이 양식에서 실제로 쓰인(교체되었거나 새로 생성된) item id.
  Future<String> _propagateCommonItemToSet(
    InspectionTemplateSet set,
    CommonInspectionItem common, {
    required String content,
    required String date,
    required String author,
  }) async {
    final existingId = common.setItemIds[set.id];
    final items = [...set.items];
    String resultId;
    if (existingId != null && items.any((it) => it.id == existingId)) {
      // 이미 이 양식에 반영된 적 있는 항목 → order는 유지한 채 내용만 교체.
      // PM 개수(tableColumns)는 이 양식에 원래 있던 값을 보존한다.
      final idx = items.indexWhere((it) => it.id == existingId);
      final keepOrder = items[idx].order;
      final adjusted = _withPreservedPmColumns(common.item, items[idx]);
      items[idx] = adjusted.copyWith(id: existingId, order: keepOrder);
      resultId = existingId;
    } else {
      // 이 양식에 처음 들어가는 항목 → 제목 번호로 올바른 위치를 찾아 삽입.
      // id는 공통 항목 id에 이 양식의 id를 붙여 양식별로 고유하게 만든다
      // (한 공통 항목이 여러 양식에 동시에 처음 들어갈 때 id 충돌 방지).
      // 신규 삽입 시에는 비교 대상(existing)이 없으므로 Pool 원본의
      // tableColumns를 그대로 쓴다(이 양식에 그 항목이 처음 생기는 것이므로
      // 보존할 기존 PM 개수 자체가 없음).
      final newId = '${common.id}__${set.id}';
      final newItem = common.item.copyWith(id: newId);
      final merged = _insertByTitleNumber(items, newItem);
      items
        ..clear()
        ..addAll(merged);
      resultId = newId;
    }
    final revision = RevisionEntry(
      revNo: 'Rev. E${set.revisionHistory.length.toString().padLeft(2, '0')}',
      content: content,
      date: date,
      author: author,
    );
    await saveTemplateSet(
      set.copyWith(
        items: items,
        revisionHistory: [...set.revisionHistory, revision],
      ),
    );
    return resultId;
  }

  /// 공통 항목을 저장(신규 등록 또는 수정)하고, linkedGroupIds에 연결된 모든
  /// 설비군의 모든 양식에 즉시 전파(횡전개)한다. [revisionContent]/[author]로
  /// 이번 수정 건의 개정 사유/일자/담당자를 전파 대상 양식 전체와 공통 항목
  /// 자신에게 전달하되, Rev 번호(예: "Rev. E07")는 각자 자기 고유의 개정
  /// 이력 개수를 기준으로 독립적으로 매겨진다(요청 반영: 문서별 개별 증가).
  ///
  /// [요청 반영: 순서 뒤섞임 방지] 전파 후 각 양식에서 실제로 쓰인 item id를
  /// [common.setItemIds]에 기록해 저장한다. 다음에 이 공통 항목을 다시
  /// 수정할 때는 이 매핑으로 "그 양식에서 원래 쓰던 항목"을 정확히 찾아
  /// order를 보존한 채 교체하므로, 몇 번을 반복 수정해도 설비군별 항목
  /// 순서가 흐트러지지 않는다.
  Future<void> saveCommonPoolItem(
    CommonInspectionItem common, {
    required String revisionContent,
    String author = '',
  }) async {
    final now = DateTime.now();
    final dateStr =
        '${now.year}.${now.month.toString().padLeft(2, '0')}.${now.day.toString().padLeft(2, '0')}';

    // 1) 연결된 모든 설비군의 모든 양식에 전파하며, 각 양식에서 실제로 쓰인
    //    item id를 수집한다(순서 유지를 위한 매핑 갱신).
    final newSetItemIds = <String, String>{...common.setItemIds};
    for (final groupId in common.linkedGroupIds) {
      for (final set in templateSetsForGroup(groupId)) {
        final usedId = await _propagateCommonItemToSet(
          set,
          common,
          content: revisionContent,
          date: dateStr,
          author: author,
        );
        newSetItemIds[set.id] = usedId;
      }
    }

    // 2) 공통 항목 자체 저장(자신의 revisionHistory.length 기준 Rev 번호로
    //    기록하고, 위에서 갱신된 setItemIds도 함께 저장).
    final selfRevision = RevisionEntry(
      revNo:
          'Rev. E${common.revisionHistory.length.toString().padLeft(2, '0')}',
      content: revisionContent,
      date: dateStr,
      author: author,
    );
    final updated = common.copyWith(
      revisionHistory: [...common.revisionHistory, selfRevision],
      setItemIds: newSetItemIds,
    );
    await _commonPoolItemsBox.put(updated.id, updated.toJson());
    final idx = commonPoolItems.indexWhere((c) => c.id == updated.id);
    if (idx >= 0) {
      commonPoolItems[idx] = updated;
    } else {
      commonPoolItems.add(updated);
    }
    notifyListeners();
  }

  /// 공통 항목을 Pool과 연결된 모든 양식에서 제거한다(공통 항목 자체도 삭제).
  /// 설비군(양식)마다 실제로 저장된 항목 id가 다를 수 있으므로
  /// [CommonInspectionItem.setItemIds]에 기록된 해당 양식 전용 id를 우선 사용하고,
  /// 아직 매핑이 없는 경우(한 번도 전파되지 않은 레거시 데이터)에만 common.item.id로 폴백한다.
  Future<void> deleteCommonPoolItem(String id) async {
    final common = commonPoolItemById(id);
    if (common == null) return;
    for (final groupId in common.linkedGroupIds) {
      for (final set in templateSetsForGroup(groupId)) {
        final targetId = common.setItemIds[set.id] ?? common.item.id;
        if (!set.items.any((it) => it.id == targetId)) continue;
        final items = set.items.where((it) => it.id != targetId).toList();
        await saveTemplateSet(set.copyWith(items: items));
      }
    }
    await _commonPoolItemsBox.delete(id);
    commonPoolItems.removeWhere((c) => c.id == id);
    notifyListeners();
  }

  /// [common]이 실제로 "사용 중인"(해당 id의 항목이 들어있는) 양식 수를 센다.
  /// 공통 항목 관리 화면의 "적용 대상 양식 수" 지표에 사용.
  /// (setItemIds 기반 — 설비군별 실제 저장 id 매핑을 사용, 없으면 common.item.id로 폴백)
  int commonPoolItemUsageCount(CommonInspectionItem common) {
    var count = 0;
    for (final groupId in common.linkedGroupIds) {
      for (final set in templateSetsForGroup(groupId)) {
        final targetId = common.setItemIds[set.id] ?? common.item.id;
        if (set.items.any((it) => it.id == targetId)) count++;
      }
    }
    return count;
  }

  Future<void> addEquipGroup(
    EquipGroup group,
    InspectionTemplateSet emptyTemplateSet,
  ) async {
    await _groupsBox.put(group.id, group.toJson());
    groups.add(group);
    await saveTemplateSet(emptyTemplateSet);
    notifyListeners();
  }

  Future<void> addEquipUnit(EquipUnit unit) async {
    await _unitsBox.put(unit.id, unit.toJson());
    units.add(unit);
    notifyListeners();
  }

  /// 요청(홈 화면 설비 호기 입력화): 설비 호기를 목록에서 "선택"하는 대신
  /// 작업자가 PJT No.(= EquipUnit.serialNo)를 직접 "입력"하도록 바꾸면서,
  /// 입력값이 그대로 사라지지 않고 저장되어야 한다. 관리자 화면에서 별도로
  /// 등록하는 절차 없이, 검사 시작 시 (사이트, 설비군, 입력된 PJT No.)
  /// 조합이 이미 있으면 그 EquipUnit을 재사용하고, 없으면 새로 만들어
  /// 저장한다. 호기(location)는 필수 입력이 아니므로 비어 있을 수 있다.
  EquipUnit findOrCreateEquipUnit({
    required String customerId,
    required String siteId,
    required String groupId,
    required String serialNo,
    String location = '',
  }) {
    final trimmed = serialNo.trim();
    final trimmedLocation = location.trim();
    final existing = units.where(
      (u) =>
          u.siteId == siteId && u.groupId == groupId && u.serialNo == trimmed,
    );
    if (existing.isNotEmpty) {
      final found = existing.first;
      // 호기(location)가 새로 입력되었거나 바뀌었으면 갱신해서 저장한다.
      if (found.location != trimmedLocation) {
        final updated = EquipUnit(
          id: found.id,
          customerId: found.customerId,
          siteId: found.siteId,
          groupId: found.groupId,
          serialNo: found.serialNo,
          location: trimmedLocation,
          customerModel: found.customerModel,
        );
        _unitsBox.put(updated.id, updated.toJson());
        final idx = units.indexWhere((u) => u.id == updated.id);
        if (idx >= 0) units[idx] = updated;
        notifyListeners();
        return updated;
      }
      return found;
    }

    final unit = EquipUnit(
      id: 'eq_${_uuid.v4().substring(0, 8)}',
      customerId: customerId,
      siteId: siteId,
      groupId: groupId,
      serialNo: trimmed,
      location: trimmedLocation,
    );
    _unitsBox.put(unit.id, unit.toJson());
    units.add(unit);
    notifyListeners();
    return unit;
  }

  Future<void> addCustomer(Customer c) async {
    await _customersBox.put(c.id, c.toJson());
    customers = sortCustomersCanonical([...customers, c]);
    notifyListeners();
  }

  Future<void> addSite(Site s) async {
    await _sitesBox.put(s.id, s.toJson());
    sites.add(s);
    notifyListeners();
  }

  Future<void> updateSite(Site s) async {
    await _sitesBox.put(s.id, s.toJson());
    final idx = sites.indexWhere((e) => e.id == s.id);
    if (idx >= 0) {
      sites[idx] = s;
    }
    notifyListeners();
  }

  /// 사이트 하나를 삭제한다. 이 사이트를 참조하는 설비 호기(EquipUnit)가 있으면
  /// 데이터 정합성이 깨지므로 삭제하지 않고 false를 반환한다(화면에서 안내).
  bool canDeleteSite(String siteId) => !units.any((u) => u.siteId == siteId);

  Future<bool> deleteSite(String siteId) async {
    if (!canDeleteSite(siteId)) return false;
    await _sitesBox.delete(siteId);
    sites.removeWhere((s) => s.id == siteId);
    notifyListeners();
    return true;
  }

  /// 특정 고객사에 등록된 설비 호기 개수 (사이트 삭제 가능 여부 등 판단용)
  int unitCountForSite(String siteId) =>
      units.where((u) => u.siteId == siteId).length;

  // ---------------- Admin: Customer/EquipGroup/EquipUnit 수정/삭제 ----------------
  // 요청(설비군/사이트/고객사/설비 호기 관리에 수정·삭제 기능 추가): 기존에는
  // addXxx()만 있고 updateXxx()/deleteXxx()가 없어 한 번 등록하면 수정하거나
  // 지울 수 없었다. Site의 update/canDelete/delete 패턴을 그대로 따라
  // Customer, EquipGroup, EquipUnit에도 동일하게 추가한다. 삭제는 항상 참조
  // 무결성을 먼저 확인해 하위 데이터가 있으면 막고 화면에서 안내하도록 한다.

  Future<void> updateCustomer(Customer c) async {
    await _customersBox.put(c.id, c.toJson());
    final idx = customers.indexWhere((e) => e.id == c.id);
    if (idx >= 0) {
      customers[idx] = c;
    }
    notifyListeners();
  }

  /// 특정 고객사에 등록된 사이트 개수 (고객사 삭제 가능 여부 판단/안내용)
  int siteCountForCustomer(String customerId) =>
      sites.where((s) => s.customerId == customerId).length;

  /// 특정 고객사에 등록된 설비 호기 개수 (고객사 삭제 가능 여부 판단/안내용)
  int unitCountForCustomer(String customerId) =>
      units.where((u) => u.customerId == customerId).length;

  /// 고객사 하나를 삭제한다. 이 고객사에 등록된 사이트/설비 호기, 또는 이
  /// 고객사 전용 검사 양식이 하나라도 있으면 데이터 정합성이 깨지므로
  /// 삭제하지 않고 false를 반환한다(화면에서 안내).
  bool canDeleteCustomer(String customerId) =>
      !sites.any((s) => s.customerId == customerId) &&
      !units.any((u) => u.customerId == customerId) &&
      !templateSets.any((t) => t.customerId == customerId);

  Future<bool> deleteCustomer(String customerId) async {
    if (!canDeleteCustomer(customerId)) return false;
    await _customersBox.delete(customerId);
    customers.removeWhere((c) => c.id == customerId);
    notifyListeners();
    return true;
  }

  Future<void> updateEquipGroup(EquipGroup g) async {
    await _groupsBox.put(g.id, g.toJson());
    final idx = groups.indexWhere((e) => e.id == g.id);
    if (idx >= 0) {
      groups[idx] = g;
    }
    notifyListeners();
  }

  /// 특정 설비군에 등록된 설비 호기 개수 (설비군 삭제 가능 여부 판단/안내용)
  int unitCountForGroup(String groupId) =>
      units.where((u) => u.groupId == groupId).length;

  /// 설비군 하나를 삭제한다. 이 설비군에 등록된 설비 호기가 있거나, 이
  /// 설비군으로 진행된 검사 세션(이력)이 있으면 데이터 정합성이 깨지므로
  /// 삭제하지 않고 false를 반환한다(화면에서 안내).
  bool canDeleteEquipGroup(String groupId) =>
      !units.any((u) => u.groupId == groupId) &&
      !sessions.any((s) => s.groupId == groupId);

  /// 설비군 삭제 시 함께 정리되는 검사 양식(공통 + 고객사별) 개수
  int templateSetCountForGroup(String groupId) =>
      templateSets.where((t) => t.groupId == groupId).length;

  Future<bool> deleteEquipGroup(String groupId) async {
    if (!canDeleteEquipGroup(groupId)) return false;
    await _groupsBox.delete(groupId);
    groups.removeWhere((g) => g.id == groupId);
    // 설비군이 사라지면 그에 연결된 양식(공통/고객사별)도 함께 정리한다.
    final relatedTemplateIds = templateSets
        .where((t) => t.groupId == groupId)
        .map((t) => t.id)
        .toList();
    for (final id in relatedTemplateIds) {
      await _templatesBox.delete(id);
    }
    templateSets.removeWhere((t) => t.groupId == groupId);
    notifyListeners();
    return true;
  }

  Future<void> updateEquipUnit(EquipUnit u) async {
    await _unitsBox.put(u.id, u.toJson());
    final idx = units.indexWhere((e) => e.id == u.id);
    if (idx >= 0) {
      units[idx] = u;
    }
    notifyListeners();
  }

  /// 설비 호기 하나를 삭제한다. 이 설비 호기로 진행된 검사 세션(이력)이
  /// 있으면 데이터 정합성이 깨지므로 삭제하지 않고 false를 반환한다
  /// (화면에서 안내).
  bool canDeleteEquipUnit(String unitId) =>
      !sessions.any((s) => s.equipUnitId == unitId);

  Future<bool> deleteEquipUnit(String unitId) async {
    if (!canDeleteEquipUnit(unitId)) return false;
    await _unitsBox.delete(unitId);
    units.removeWhere((u) => u.id == unitId);
    notifyListeners();
    return true;
  }
}
