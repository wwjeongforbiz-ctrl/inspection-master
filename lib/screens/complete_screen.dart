import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../services/data_service.dart';
import '../services/document_export_service.dart';
import '../theme/app_theme.dart';
import 'checklist_screen.dart';
import 'home_screen.dart';

class CompleteScreen extends StatefulWidget {
  final String sessionId;
  const CompleteScreen({super.key, required this.sessionId});

  @override
  State<CompleteScreen> createState() => _CompleteScreenState();
}

class _CompleteScreenState extends State<CompleteScreen> {
  bool _exportingPdf = false;
  bool _exportingWord = false;

  // [추가] Word(.docx) 파일 미리보기: 생성된 문서를 실제로 다운로드하지 않고도
  // 내용(고객사/설비/항목/표)을 바로 화면에서 확인할 수 있게 한다.
  bool _loadingWordPreview = true;
  String? _wordPreviewText;
  String? _wordPreviewError;

  late final TextEditingController _engineerManufactureCtrl;
  late final TextEditingController _engineerElectricCtrl;
  late final TextEditingController _engineerSwCtrl;
  late final TextEditingController _engineerProcessCtrl;
  late final TextEditingController _manufactureConfirmerCtrl;
  late final TextEditingController _fsConfirmerCtrl;
  bool _signaturesInit = false;

  @override
  void initState() {
    super.initState();
    // 화면이 열리자마자 Word 미리보기를 백그라운드에서 생성해둔다.
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadWordPreview());
  }

  Future<void> _loadWordPreview() async {
    if (!mounted) return;
    final data = context.read<DataService>();
    final session = data.sessionById(widget.sessionId);
    if (session == null) return;
    setState(() {
      _loadingWordPreview = true;
      _wordPreviewError = null;
    });
    try {
      final equipModel = data.unitById(session.equipUnitId)?.customerModel;
      final bytes = await DocumentExportService.buildDocxBytes(
        session,
        equipModel: equipModel,
      );
      final text = DocumentExportService.extractDocxPreviewText(bytes);
      if (mounted) {
        setState(() {
          _wordPreviewText = text;
          _loadingWordPreview = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _wordPreviewError = '$e';
          _loadingWordPreview = false;
        });
      }
    }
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

  void _saveSignatures(DataService data, dynamic session) {
    session.engineerManufacture = _engineerManufactureCtrl.text;
    session.engineerElectric = _engineerElectricCtrl.text;
    session.engineerSw = _engineerSwCtrl.text;
    session.engineerProcess = _engineerProcessCtrl.text;
    session.manufactureConfirmer = _manufactureConfirmerCtrl.text;
    session.fsConfirmer = _fsConfirmerCtrl.text;
    data.updateSession(session);
  }

  @override
  Widget build(BuildContext context) {
    final data = context.watch<DataService>();
    final session = data.sessionById(widget.sessionId);
    if (session == null) {
      return const Scaffold(body: Center(child: Text('세션을 찾을 수 없습니다.')));
    }
    if (!_signaturesInit) {
      _engineerManufactureCtrl = TextEditingController(
        text: session.engineerManufacture,
      );
      _engineerElectricCtrl = TextEditingController(
        text: session.engineerElectric,
      );
      _engineerSwCtrl = TextEditingController(text: session.engineerSw);
      _engineerProcessCtrl = TextEditingController(
        text: session.engineerProcess,
      );
      _manufactureConfirmerCtrl = TextEditingController(
        text: session.manufactureConfirmer,
      );
      _fsConfirmerCtrl = TextEditingController(text: session.fsConfirmer);
      _signaturesInit = true;
    }
    final equipModel = data.unitById(session.equipUnitId)?.customerModel;

    // [수정] 검사 이력에서 "상세 보기"로 들어온 경우(뒤로 갈 이전 화면이
    // 있는 push) 뒤로가기 버튼을 보여주고, 검사를 막 완료한 직후(이전
    // 체크리스트 화면을 pushReplacement로 대체해 뒤로 갈 곳이 없는 경우)에는
    // 기존처럼 뒤로가기 버튼을 숨긴다.
    final canPop = Navigator.of(context).canPop();
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        title: const Text('검사 완료'),
        automaticallyImplyLeading: canPop,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              const SizedBox(height: 12),
              Container(
                width: 88,
                height: 88,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.ok,
                ),
                child: const Icon(Icons.check, color: Colors.white, size: 52),
              ),
              const SizedBox(height: 16),
              const Text(
                '검사가 완료되었습니다',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 14),
              // [추가] 요약 화면에서도 전체 검수 내용(항목/사진/표)을 처음부터
              // 다시 살펴볼 수 있도록 체크리스트 화면으로 이동하는 버튼을 둔다.
              // startFromFirst: true로 항상 첫 항목부터 보여준다(완료된 세션은
              // 모든 항목이 완료 상태라 기본 로직으로는 마지막 항목이 선택됨).
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => ChecklistScreen(
                          sessionId: session.id,
                          startFromFirst: true,
                        ),
                      ),
                    );
                  },
                  icon: const Icon(Icons.checklist, size: 18),
                  label: const Text('검수 화면 보기 (처음부터)'),
                ),
              ),
              const SizedBox(height: 20),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      _infoRow('고객사', session.customerName),
                      _infoRow('설비군', session.groupName),
                      _infoRow('설비호기', session.equipSerial),
                      _infoRow('작업자', session.inspectorName),
                      _infoRow(
                        '검사 일시',
                        DateFormat(
                          'yyyy-MM-dd HH:mm',
                        ).format(session.completedAt ?? session.startedAt),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: _summaryBox(
                      '전체',
                      session.totalCount.toString(),
                      AppColors.primary,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _summaryBox(
                      'OK',
                      session.okCount.toString(),
                      AppColors.ok,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _summaryBox(
                      'NG',
                      session.ngCount.toString(),
                      AppColors.ng,
                    ),
                  ),
                ],
              ),
              if (session.ngCount > 0) ...[
                const SizedBox(height: 16),
                Card(
                  color: AppColors.ng.withValues(alpha: 0.05),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'NG 항목',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            color: AppColors.ng,
                          ),
                        ),
                        const SizedBox(height: 8),
                        ...session.items
                            .where((i) => i.hasNg)
                            .map(
                              (i) => Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 3,
                                ),
                                child: Row(
                                  children: [
                                    const Icon(
                                      Icons.error,
                                      color: AppColors.ng,
                                      size: 16,
                                    ),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        i.shortTitle,
                                        style: const TextStyle(fontSize: 13),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                      ],
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 16),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Acceptance of the Test 서명',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '문서 마지막 페이지에 표기될 서명자 이름을 입력하세요.',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey.shade600,
                        ),
                      ),
                      const SizedBox(height: 12),
                      _signatureField(
                        'Engineer(Manufacture)',
                        _engineerManufactureCtrl,
                        data,
                        session,
                      ),
                      _signatureField(
                        'Engineer(Electric)',
                        _engineerElectricCtrl,
                        data,
                        session,
                      ),
                      _signatureField(
                        'Engineer(S/W)',
                        _engineerSwCtrl,
                        data,
                        session,
                      ),
                      _signatureField(
                        'Engineer(Process)',
                        _engineerProcessCtrl,
                        data,
                        session,
                      ),
                      _signatureField(
                        '제조 Confirmer',
                        _manufactureConfirmerCtrl,
                        data,
                        session,
                      ),
                      _signatureField(
                        'FS Confirmer',
                        _fsConfirmerCtrl,
                        data,
                        session,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              _wordPreviewCard(),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _exportingPdf
                      ? null
                      : () async {
                          setState(() => _exportingPdf = true);
                          try {
                            await DocumentExportService.exportAndSharePdf(
                              session,
                              equipModel: equipModel,
                            );
                          } catch (e) {
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text('PDF 출력 실패: $e')),
                              );
                            }
                          } finally {
                            if (mounted) setState(() => _exportingPdf = false);
                          }
                        },
                  icon: _exportingPdf
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.picture_as_pdf),
                  label: Text(_exportingPdf ? 'PDF 생성 중...' : 'PDF 출력'),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: _exportingWord
                      ? null
                      : () async {
                          setState(() => _exportingWord = true);
                          try {
                            await DocumentExportService.exportAndShareWord(
                              session,
                              equipModel: equipModel,
                            );
                          } catch (e) {
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text('Word 출력 실패: $e')),
                              );
                            }
                          } finally {
                            if (mounted) setState(() => _exportingWord = false);
                          }
                        },
                  icon: _exportingWord
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.description),
                  label: Text(_exportingWord ? 'Word 생성 중...' : 'Word 출력'),
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: TextButton(
                  onPressed: () {
                    Navigator.of(context).pushAndRemoveUntil(
                      MaterialPageRoute(builder: (_) => const HomeScreen()),
                      (route) => false,
                    );
                  },
                  child: const Text('메인으로'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// [추가] 생성될 Word(.docx) 문서의 내용을 다운로드 없이 바로 확인할 수
  /// 있는 미리보기 카드. 실제 .docx와 동일한 데이터로 만들어진 문단/표
  /// 텍스트를 순서대로 보여준다(이미지·서식은 표현하지 않는 텍스트 미리보기).
  Widget _wordPreviewCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.description, color: AppColors.primary, size: 18),
                const SizedBox(width: 6),
                const Expanded(
                  child: Text(
                    'Word 문서 미리보기',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
                if (!_loadingWordPreview)
                  IconButton(
                    tooltip: '새로고침',
                    icon: const Icon(Icons.refresh, size: 18),
                    onPressed: _loadWordPreview,
                  ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '실제 Word 출력 시 생성되는 내용을 미리 확인할 수 있습니다.',
              style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
            ),
            const SizedBox(height: 10),
            if (_loadingWordPreview)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Center(
                  child: SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2.4),
                  ),
                ),
              )
            else if (_wordPreviewError != null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  '미리보기를 불러오지 못했습니다: $_wordPreviewError',
                  style: const TextStyle(color: AppColors.ng, fontSize: 12.5),
                ),
              )
            else
              Container(
                width: double.infinity,
                constraints: const BoxConstraints(maxHeight: 320),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.grey.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.grey.shade300),
                ),
                child: SingleChildScrollView(
                  child: SelectableText(
                    (_wordPreviewText == null || _wordPreviewText!.trim().isEmpty)
                        ? '표시할 내용이 없습니다.'
                        : _wordPreviewText!,
                    style: const TextStyle(fontSize: 12.5, height: 1.5),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _signatureField(
    String label,
    TextEditingController controller,
    DataService data,
    dynamic session,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: TextField(
        controller: controller,
        onChanged: (_) => _saveSignatures(data, session),
        decoration: InputDecoration(
          labelText: label,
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

  Widget _infoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          SizedBox(
            width: 80,
            child: Text(
              label,
              style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  Widget _summaryBox(String label, String value, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
          const SizedBox(height: 2),
          Text(label, style: TextStyle(fontSize: 12, color: color)),
        ],
      ),
    );
  }
}
