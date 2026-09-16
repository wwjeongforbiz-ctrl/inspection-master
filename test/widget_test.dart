import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_app/main.dart';

void main() {
  testWidgets('App launches and shows home screen', (
    WidgetTester tester,
  ) async {
    // NOTE: AppRoot의 initState()에서 DataService.init()이 호출되는데, 이
    // 함수는 Hive.initFlutter()/Box 열기 등 실제 파일 I/O를 수행한다.
    // testWidgets 콜백은 FakeAsync 존 안에서 실행되므로 진짜 비동기 I/O가
    // 끼어들면 pumpAndSettle()이 영원히 안정화되지 못해 타임아웃된다
    // (사전 존재 버그, 이번 기능 변경과는 무관). tester.runAsync()로
    // pump 루프를 감싸 실제 이벤트 루프에서 I/O가 진행되도록 한다.
    await tester.runAsync(() async {
      await tester.pumpWidget(const AppRoot());
      // DataService.init()의 실제 파일 I/O(Hive box 열기 등)가 끝날
      // 때까지 실제 이벤트 루프를 몇 차례 돌며 대기한다.
      for (var i = 0; i < 20; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
        await tester.pump();
        if (find.text('① 검사 대상 선택').evaluate().isNotEmpty) break;
      }
    });

    expect(find.text('Inspection Master'), findsOneWidget);
    expect(find.text('① 검사 대상 선택'), findsOneWidget);
  });
}
