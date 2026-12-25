import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:posego/app/app_router.dart';
import 'package:posego/app/posego_app.dart';
import 'package:posego/app/routes.dart';
import 'package:posego/core/camera/camera_permission.dart';
import 'package:posego/features/capture/camera_permission_screen.dart';

import 'helpers/fakes.dart';

void main() {
  late GoRouter router;

  setUp(() {
    router = createAppRouter(initialLocation: Routes.capturePermission);
  });

  tearDown(() => router.dispose());

  Future<void> pumpPermission(
    WidgetTester tester,
    FakeCameraPermissionGateway gateway,
  ) async {
    await tester.pumpWidget(
      PoseGoApp(
        services: fakeServices(gateway: gateway),
        router: router,
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('按下「允許相機」前不呼叫任何權限 API', (tester) async {
    final gateway = FakeCameraPermissionGateway();
    await pumpPermission(tester, gateway);

    expect(find.byKey(PermissionKeys.allow), findsOneWidget);
    expect(gateway.requestCalls, 0);
    expect(gateway.statusCalls, 0);

    await tester.tap(find.byKey(PermissionKeys.allow));
    await tester.pumpAndSettle();

    expect(gateway.requestCalls, 1);
    expect(find.byKey(PermissionKeys.granted), findsOneWidget);
  });

  testWidgets('拒絕後顯示去設定的說明，可再試一次', (tester) async {
    final gateway = FakeCameraPermissionGateway(
      requestResult: CameraPermissionStatus.denied,
    );
    await pumpPermission(tester, gateway);

    await tester.tap(find.byKey(PermissionKeys.allow));
    await tester.pumpAndSettle();

    expect(find.byKey(PermissionKeys.denied), findsOneWidget);
    expect(find.byKey(PermissionKeys.retry), findsOneWidget);

    await tester.tap(find.byKey(PermissionKeys.openSettings));
    await tester.pumpAndSettle();
    expect(gateway.openSettingsCalls, 1);

    gateway.requestResult = CameraPermissionStatus.granted;
    await tester.tap(find.byKey(PermissionKeys.retry));
    await tester.pumpAndSettle();
    expect(gateway.requestCalls, 2);
    expect(find.byKey(PermissionKeys.granted), findsOneWidget);
  });

  testWidgets('永久拒絕時只能前往設定，回到 App 後重新查詢', (tester) async {
    final gateway = FakeCameraPermissionGateway(
      requestResult: CameraPermissionStatus.permanentlyDenied,
    );
    await pumpPermission(tester, gateway);

    await tester.tap(find.byKey(PermissionKeys.allow));
    await tester.pumpAndSettle();

    expect(find.byKey(PermissionKeys.denied), findsOneWidget);
    expect(find.byKey(PermissionKeys.retry), findsNothing);
    expect(find.byKey(PermissionKeys.openSettings), findsOneWidget);

    // 模擬使用者在設定開啟權限後回到 App。
    gateway.currentStatus = CameraPermissionStatus.granted;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();

    expect(gateway.statusCalls, greaterThan(0));
    expect(find.byKey(PermissionKeys.granted), findsOneWidget);
  });
}
