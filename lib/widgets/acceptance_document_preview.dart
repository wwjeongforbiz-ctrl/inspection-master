import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/inspection_result.dart';
import '../theme/app_theme.dart';
import '../utils/equip_cover_label.dart';

/// [서명지 화면 요청 반영] PDF/Word에 실제로 들어가는 "Acceptance of the
/// Test" 서명 페이지와 동일한 레이아웃(회색 타이틀바 + 안내 문구 + Date +
/// 6명의 서명자)을 인앱에서 그대로 미리볼 수 있게 하는 공용 위젯.
/// document_export_service.dart의 PDF 생성 로직과 같은 데이터(session의
/// engineerManufacture 등 6개 필드, equipSerial, coverLabel)를 읽기만 하므로
/// 입력값이 바뀌면(서명 화면에서 수정) 다음에 열 때 자동으로 최신 내용이
/// 보인다.
class AcceptanceDocumentPreview extends StatelessWidget {
  final InspectionSession session;
  const AcceptanceDocumentPreview({super.key, required this.session});

  @override
  Widget build(BuildContext context) {
    final coverLabel = resolveEquipCoverLabel(session.groupName);
    final reportDate = session.completedAt ?? session.startedAt;
    final dateStr = DateFormat('yyyy-MM-dd').format(reportDate);

    Widget field(String label, String value) {
      final v = value.trim();
      return Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 150,
              child: Text(
                label,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 12.5,
                ),
              ),
            ),
            const Text(
              ':  ',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5),
            ),
            Expanded(
              child: Text(
                v.isEmpty ? '_______________' : '_${v}_',
                style: TextStyle(
                  fontSize: 12.5,
                  color: v.isEmpty ? Colors.grey.shade500 : Colors.black87,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: AppColors.cardBorder),
        borderRadius: BorderRadius.circular(8),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.description_outlined,
                size: 16,
                color: Colors.grey.shade600,
              ),
              const SizedBox(width: 6),
              Text(
                '문서 미리보기 (PDF/Word 서명 페이지)',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: Colors.grey.shade600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            color: Colors.grey.shade300,
            padding: const EdgeInsets.symmetric(vertical: 8),
            alignment: Alignment.center,
            child: const Text(
              'Acceptance of the Test',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
            ),
          ),
          const SizedBox(height: 16),
          RichText(
            text: TextSpan(
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: Colors.black87,
              ),
              children: [
                const TextSpan(
                  text: 'We confirm that the hardware of the PJT no ',
                ),
                TextSpan(
                  text: '_${session.equipSerial}_',
                  style: const TextStyle(color: AppColors.primary),
                ),
                TextSpan(
                  text:
                      '\n(KORONA ${coverLabel.model}) system has passed all tests specified in this document.'
                      '\nFor installation and set-up details, refer to the remarks on this document.',
                  style: const TextStyle(fontWeight: FontWeight.w500),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          field('Date', dateStr),
          field('Engineer(Manufacture)', session.engineerManufacture),
          field('Engineer(Electric)', session.engineerElectric),
          field('Engineer(S/W)', session.engineerSw),
          field('Engineer(Process)', session.engineerProcess),
          field('제조 Confirmer', session.manufactureConfirmer),
          field('FS Confirmer', session.fsConfirmer),
        ],
      ),
    );
  }
}
