import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/inspection_result.dart';
import '../services/data_service.dart';

/// "Acceptance of the Test 서명" 입력 섹션 (공용 위젯).
/// 기존 complete_screen.dart에 있던 6개 서명자 입력 UI를 그대로 분리한
/// 것으로, 검사 완료 화면(CompleteScreen)과 체크리스트 사이드바의 "서명"
/// 메뉴(SignatureScreen) 양쪽에서 동일하게 재사용한다(중복 코드 없이
/// 하나의 소스로 관리).
class AcceptanceSignatureSection extends StatefulWidget {
  final InspectionSession session;
  final DataService data;
  const AcceptanceSignatureSection({
    super.key,
    required this.session,
    required this.data,
  });

  @override
  State<AcceptanceSignatureSection> createState() =>
      _AcceptanceSignatureSectionState();
}

class _AcceptanceSignatureSectionState
    extends State<AcceptanceSignatureSection> {
  late final TextEditingController _engineerManufactureCtrl;
  late final TextEditingController _engineerElectricCtrl;
  late final TextEditingController _engineerSwCtrl;
  late final TextEditingController _engineerProcessCtrl;
  late final TextEditingController _manufactureConfirmerCtrl;
  late final TextEditingController _fsConfirmerCtrl;
  late DateTime _acceptanceDate;

  @override
  void initState() {
    super.initState();
    final session = widget.session;
    _acceptanceDate = session.acceptanceDisplayDate;
    // [요청 반영] Engineer(Manufacture)/Engineer(Process)는 SW/전장 담당자와
    // 동일한 방식으로, 처음 화면(홈 화면)에서 입력한 제조 담당자 이름
    // (inspectorName)이 이미 "적혀 있는" 상태로 보여야 한다(힌트가 아니라
    // 실제 입력값). 아직 한 번도 수정한 적이 없을 때만 자동으로 채우고,
    // 이후 사용자가 직접 비우거나 수정하면 그 값을 그대로 유지한다.
    _engineerManufactureCtrl = TextEditingController(
      text: session.engineerManufacture.isNotEmpty
          ? session.engineerManufacture
          : session.inspectorName,
    );
    _engineerElectricCtrl = TextEditingController(
      text: session.engineerElectric,
    );
    _engineerSwCtrl = TextEditingController(text: session.engineerSw);
    _engineerProcessCtrl = TextEditingController(
      text: session.engineerProcess.isNotEmpty
          ? session.engineerProcess
          : session.inspectorName,
    );
    _manufactureConfirmerCtrl = TextEditingController(
      text: session.manufactureConfirmer,
    );
    _fsConfirmerCtrl = TextEditingController(text: session.fsConfirmer);
  }

  @override
  void dispose() {
    _engineerManufactureCtrl.dispose();
    _engineerElectricCtrl.dispose();
    _engineerSwCtrl.dispose();
    _engineerProcessCtrl.dispose();
    _manufactureConfirmerCtrl.dispose();
    _fsConfirmerCtrl.dispose();
    super.dispose();
  }

  void _save() {
    final session = widget.session;
    session.engineerManufacture = _engineerManufactureCtrl.text;
    session.engineerElectric = _engineerElectricCtrl.text;
    session.engineerSw = _engineerSwCtrl.text;
    session.engineerProcess = _engineerProcessCtrl.text;
    session.manufactureConfirmer = _manufactureConfirmerCtrl.text;
    session.fsConfirmer = _fsConfirmerCtrl.text;
    // notify: false — 매 키 입력마다 전체 화면 리빌드를 막아 포커스/레이아웃이
    // 깜빡이는 문제를 방지한다 (기존 complete_screen.dart 동작 그대로 유지).
    widget.data.updateSession(session, notify: false);
  }

  Future<void> _pickAcceptanceDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _acceptanceDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    setState(() => _acceptanceDate = picked);
    widget.session.acceptanceDate = picked;
    // 날짜 변경은 자주 일어나지 않으므로 notify: true로 다른 화면(개별
    // 검수 항목의 서명지 미리보기 등)에도 즉시 반영되게 한다.
    widget.data.updateSession(widget.session);
  }

  Widget _dateField() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: InkWell(
        onTap: _pickAcceptanceDate,
        child: InputDecorator(
          decoration: const InputDecoration(
            labelText: 'Date',
            isDense: true,
            border: OutlineInputBorder(),
            contentPadding: EdgeInsets.symmetric(
              horizontal: 10,
              vertical: 10,
            ),
          ),
          child: Row(
            children: [
              Text(
                DateFormat('yyyy-MM-dd').format(_acceptanceDate),
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              const Spacer(),
              Icon(
                Icons.edit_calendar,
                size: 16,
                color: Colors.grey.shade500,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _field(
    String label,
    TextEditingController controller, {
    String? hintText,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: TextField(
        controller: controller,
        onChanged: (_) => _save(),
        decoration: InputDecoration(
          labelText: label,
          hintText: hintText,
          isDense: true,
          border: const OutlineInputBorder(),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 10,
            vertical: 10,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Acceptance of the Test 서명',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 4),
        Text(
          '문서 마지막 페이지에 표기될 서명자 이름과 날짜를 입력하세요. '
          'Engineer(Manufacture)/Engineer(Process)는 비워두면 제조 담당자'
          '(${widget.session.inspectorName.isNotEmpty ? widget.session.inspectorName : "작업자명"})'
          '로 자동 채워집니다.',
          style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, constraints) {
            final twoCol = constraints.maxWidth >= 420;
            final fieldWidth = twoCol
                ? (constraints.maxWidth - 12) / 2
                : constraints.maxWidth;
            return SizedBox(width: fieldWidth, child: _dateField());
          },
        ),
        LayoutBuilder(
          builder: (context, constraints) {
            final twoCol = constraints.maxWidth >= 420;
            final fieldWidth = twoCol
                ? (constraints.maxWidth - 12) / 2
                : constraints.maxWidth;
            final autoName = widget.session.inspectorName;
            final fields = [
              ('Engineer(Manufacture)', _engineerManufactureCtrl, autoName),
              ('Engineer(Electric)', _engineerElectricCtrl, null),
              ('Engineer(S/W)', _engineerSwCtrl, null),
              ('Engineer(Process)', _engineerProcessCtrl, autoName),
              ('제조 Confirmer', _manufactureConfirmerCtrl, null),
              ('FS Confirmer', _fsConfirmerCtrl, null),
            ];
            return Wrap(
              spacing: 12,
              runSpacing: 4,
              children: [
                for (final f in fields)
                  SizedBox(
                    width: fieldWidth,
                    child: _field(f.$1, f.$2, hintText: f.$3),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}
