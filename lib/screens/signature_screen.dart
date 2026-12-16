import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../services/data_service.dart';
import '../theme/app_theme.dart';
import '../widgets/acceptance_signature_section.dart';

/// [서명 메뉴 요청 반영] 체크리스트 사이드바에서 "PART I 외관검사"보다
/// 앞에 노출되는 "서명" 메뉴 화면. 기존 CompleteScreen(검사 완료 화면)에
/// 있던 "Acceptance of the Test 서명" 섹션을 그대로 재사용(공용 위젯
/// AcceptanceSignatureSection)해, 검사가 아직 진행 중이어도 서명을 미리
/// 입력/수정할 수 있게 한다. 완료 화면에서 수정해도, 여기서 수정해도 같은
/// session 필드(engineerManufacture 등)를 쓰므로 자동으로 동기화된다.
class SignatureScreen extends StatelessWidget {
  final String sessionId;
  final bool embedded;
  const SignatureScreen({
    super.key,
    required this.sessionId,
    this.embedded = false,
  });

  @override
  Widget build(BuildContext context) {
    final data = context.watch<DataService>();
    final session = data.sessionById(sessionId);
    if (session == null) {
      return const Scaffold(body: Center(child: Text('검사 세션을 찾을 수 없습니다.')));
    }
    final body = SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: AcceptanceSignatureSection(session: session, data: data),
        ),
      ),
    );
    if (embedded) {
      return Container(color: AppColors.bg, child: body);
    }
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        title: const Text('서명'),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
      ),
      body: SafeArea(top: false, child: body),
    );
  }
}
