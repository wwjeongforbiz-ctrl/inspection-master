import '../models/common_inspection_item.dart';

/// 공통 항목 풀(ATM/VAC)에 소속된 설비군 코드 목록.
///
/// [요청 반영] 사용자 확정 지침: "ATM 설비: MP, MPn, LPO / VAC 설비: LR, LPRR,
/// RPNA". RPNA는 추후 국내판/해외판 2개 독립 설비군(코드 예: RPNA_KR,
/// RPNA_OS)으로 분리될 예정이며, 분리되면 이 목록에 해당 코드를 추가하기만
/// 하면 된다(병합/폐기 없이 VAC 풀에 둘 다 포함).
const Map<CommonPoolId, List<String>> kCommonPoolGroupCodes = {
  CommonPoolId.atm: ['MP', 'MPn', 'LPO'],
  CommonPoolId.vac: ['LR', 'LPRR', 'RPNA'],
};

String commonPoolLabel(CommonPoolId p) =>
    p == CommonPoolId.atm ? 'ATM 공통 양식' : 'VAC 공통 양식';

String commonPoolShortLabel(CommonPoolId p) =>
    p == CommonPoolId.atm ? 'ATM 공통' : 'VAC 공통';

/// "ATM"/"VAC" 계열 이름만 (접미어 "공통" 없이). 적용범위 배지처럼 짧게
/// "ATM·설비군" 식으로 조합해야 할 때 쓴다.
String commonPoolShortName(CommonPoolId p) =>
    p == CommonPoolId.atm ? 'ATM' : 'VAC';
