import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../services/data_service.dart';
import '../../theme/app_theme.dart';

/// 설비 호기 조회 화면.
///
/// [변경] 설비 호기는 더 이상 관리자 화면에서 별도로 등록하지 않는다.
/// 홈 화면에서 작업자가 검사를 시작할 때 Serial No.를 직접 입력하면
/// (사이트, 설비군, Serial No.) 조합 기준으로 자동 생성/재사용되어 저장된다
/// (DataService.findOrCreateEquipUnit). 이 화면은 그렇게 쌓인 설비 호기
/// 목록을 조회만 하는 용도로 남긴다(추가/수정 버튼 없음).
class EquipUnitManageScreen extends StatelessWidget {
  const EquipUnitManageScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final data = context.watch<DataService>();
    return Scaffold(
      appBar: AppBar(title: const Text('설비 호기 조회')),
      body: SafeArea(
        child: data.units.isEmpty
            ? const Center(child: Text('등록된 설비 호기가 없습니다.'))
            : ListView.separated(
                padding: const EdgeInsets.all(14),
                itemCount: data.units.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  final u = data.units[index];
                  final customer = data.customerById(u.customerId);
                  final site = data.siteById(u.siteId);
                  final group = data.groupById(u.groupId);
                  return Card(
                    child: ListTile(
                      leading: const CircleAvatar(
                        backgroundColor: AppColors.bg,
                        child: Icon(
                          Icons.precision_manufacturing,
                          color: AppColors.primary,
                        ),
                      ),
                      title: Text(
                        u.serialNo,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        '${customer?.name ?? "-"} > ${site?.name ?? "-"}  |  ${group?.name ?? "-"}'
                        '${u.location.isEmpty ? "" : "  |  ${u.location}"}',
                      ),
                    ),
                  );
                },
              ),
      ),
    );
  }
}
