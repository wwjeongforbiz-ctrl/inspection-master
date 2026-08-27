import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/demo_seed.dart';
import '../../services/data_service.dart';
import '../../theme/app_theme.dart';
import '../checklist_screen.dart';

/// 실제 태블릿 기기가 없어도, 넓은 화면(가로 780px 이상)에서 앱이 어떻게
/// 보이는지 미리 확인할 수 있는 미리보기 화면.
///
/// ChecklistScreen 내부의 반응형 분기 기준(kTabletBreakpoint = 780)보다
/// 넓은 고정폭 프레임 안에 화면을 강제로 렌더링해서, 휴대폰/좁은 창으로
/// 보고 있어도 태블릿용 마스터-디테일 레이아웃이 그대로 나타나게 한다.
class TabletPreviewScreen extends StatefulWidget {
  const TabletPreviewScreen({super.key});

  @override
  State<TabletPreviewScreen> createState() => _TabletPreviewScreenState();
}

class _TabletPreviewScreenState extends State<TabletPreviewScreen> {
  String? _sessionId;
  bool _loading = true;
  String? _error;

  static const double _previewWidth = 1024;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _prepareSession());
  }

  Future<void> _prepareSession() async {
    final data = context.read<DataService>();

    // 이미 완료된 검사 세션이 있으면 그걸 그대로 미리보기에 사용한다
    // (실제 데이터로 태블릿 화면이 어떻게 보이는지 확인 가능).
    if (data.sessions.isNotEmpty) {
      setState(() {
        _sessionId = data.sessions.first.id;
        _loading = false;
      });
      return;
    }

    // 세션이 하나도 없으면 데모 데이터로 미리보기 전용 세션을 하나 만든다.
    try {
      final customer = data.customerById('cust_cxmt');
      final group = data.groupById('grp_lprr');
      final unit = data.unitById('eq_4');
      final site = unit != null && unit.siteId.isNotEmpty
          ? data.siteById(unit.siteId)
          : null;
      final templateSet = (group != null && customer != null)
          ? data.templateSetFor(group.id, customer.id)
          : null;

      if (customer == null ||
          group == null ||
          unit == null ||
          templateSet == null) {
        setState(() {
          _loading = false;
          _error = '미리보기에 필요한 기준 데이터(CXMT/LPRR)를 찾을 수 없습니다.';
        });
        return;
      }

      final session = data.createSession(
        customer: customer,
        site: site,
        group: group,
        unit: unit,
        templateSet: templateSet,
        inspectorName: '미리보기',
      );
      await DemoSeed.fillFullDemo(session);
      await data.updateSession(session);

      if (!mounted) return;
      setState(() {
        _sessionId = session.id;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = '미리보기 생성 실패: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF20242C),
      appBar: AppBar(
        title: const Text('태블릿 화면 미리보기'),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
      ),
      body: SafeArea(
        child: _loading
            ? const Center(
                child: CircularProgressIndicator(color: Colors.white),
              )
            : (_error != null || _sessionId == null)
            ? Padding(
                padding: const EdgeInsets.all(24),
                child: Center(
                  child: Text(
                    _error ?? '미리보기용 데이터를 만들 수 없습니다.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white70),
                  ),
                ),
              )
            : Column(
                children: [
                  Container(
                    width: double.infinity,
                    color: Colors.black.withValues(alpha: 0.25),
                    padding: const EdgeInsets.symmetric(
                      vertical: 10,
                      horizontal: 14,
                    ),
                    child: const Text(
                      '실제 태블릿(가로 폭 780px 이상)에서 보이는 화면과 동일합니다.\n'
                      '화면이 잘려 보이면 좌우로 스크롤해서 전체를 확인하세요.',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 12.5,
                        height: 1.4,
                      ),
                    ),
                  ),
                  Expanded(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: SizedBox(
                        width: _previewWidth,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            border: Border.all(
                              color: Colors.black26,
                              width: 1,
                            ),
                          ),
                          // key를 세션 id로 고정해 재빌드 시 상태를 유지한다.
                          child: ChecklistScreen(
                            key: ValueKey('tablet_preview_$_sessionId'),
                            sessionId: _sessionId!,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}
