import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posego/core/camera/camera_lens.dart';
import 'package:posego/core/camera/camera_permission.dart';
import 'package:posego/core/camera/plugin_camera_service.dart';

import '../helpers/fakes.dart';

/// 不碰平台通道的假相機裝置，記錄被呼叫的情形。
class FakeCameraDevice implements CameraDevice {
  FakeCameraDevice(this.description, {this.failInitialize = false});

  final CameraDescription description;
  final bool failInitialize;

  bool initialized = false;
  bool disposed = false;
  int pictures = 0;

  /// 設定後 initialize 會等它完成，用來模擬開相機很慢。
  Completer<void>? initGate;

  @override
  Future<void> initialize() async {
    await initGate?.future;
    if (failInitialize) {
      throw const CameraUnavailableException('相機被其他 App 佔用');
    }
    initialized = true;
  }

  @override
  Future<String> takePicture() async =>
      '/tmp/${description.name}-${pictures++}.jpg';

  @override
  Widget buildPreview() => Text('preview:${description.name}');

  @override
  Future<void> dispose() async {
    disposed = true;
  }
}

const _back = CameraDescription(
  name: 'back',
  lensDirection: CameraLensDirection.back,
  sensorOrientation: 90,
);
const _front = CameraDescription(
  name: 'front',
  lensDirection: CameraLensDirection.front,
  sensorOrientation: 270,
);

void main() {
  late FakeCameraPermissionGateway gateway;
  late List<FakeCameraDevice> devices;
  late List<CameraDescription> cameras;
  late int listCalls;
  bool failNextInitialize = false;
  Completer<void>? nextInitGate;

  PluginCameraService build({CameraLens initialLens = CameraLens.back}) =>
      PluginCameraService(
        permission: gateway,
        listCameras: () async {
          listCalls++;
          return cameras;
        },
        createDevice: (description) {
          final device = FakeCameraDevice(
            description,
            failInitialize: failNextInitialize,
          );
          failNextInitialize = false;
          device.initGate = nextInitGate;
          nextInitGate = null;
          devices.add(device);
          return device;
        },
        now: () => DateTime.utc(2026, 12, 25, 10),
        tick: Duration.zero,
        initialLens: initialLens,
      );

  setUp(() {
    gateway = FakeCameraPermissionGateway(
      currentStatus: CameraPermissionStatus.granted,
    );
    devices = [];
    cameras = [_back, _front];
    listCalls = 0;
    failNextInitialize = false;
    nextInitGate = null;
  });

  group('權限', () {
    for (final status in [
      CameraPermissionStatus.unknown,
      CameraPermissionStatus.denied,
      CameraPermissionStatus.permanentlyDenied,
      CameraPermissionStatus.restricted,
    ]) {
      test('權限為 ${status.name} 時不開相機並丟出 StateError', () async {
        gateway.currentStatus = status;
        final camera = build();
        await expectLater(camera.initialize(), throwsStateError);
        expect(camera.isInitialized, isFalse);
        expect(devices, isEmpty);
        // 只查詢，不會替使用者請求權限。
        expect(gateway.requestCalls, 0);
      });
    }

    test('permissionStatus 轉交給權限 gateway', () async {
      gateway.currentStatus = CameraPermissionStatus.permanentlyDenied;
      expect(
        await build().permissionStatus(),
        CameraPermissionStatus.permanentlyDenied,
      );
    });
  });

  group('開啟與釋放', () {
    test('預設開啟後鏡頭，重複 initialize 不會開第二顆', () async {
      final camera = build();
      await camera.initialize();
      await camera.initialize();
      expect(camera.isInitialized, isTrue);
      expect(devices, hasLength(1));
      expect(devices.single.description, _back);
      expect(devices.single.initialized, isTrue);
      expect(camera.lens, CameraLens.back);
    });

    test('dispose 釋放相機，再次 initialize 會重新開啟（回前景）', () async {
      final camera = build();
      await camera.initialize();
      await camera.dispose();
      expect(camera.isInitialized, isFalse);
      expect(devices.single.disposed, isTrue);

      await camera.initialize();
      expect(camera.isInitialized, isTrue);
      expect(devices, hasLength(2));
      expect(devices.last.disposed, isFalse);
      // 相機清單只查一次。
      expect(listCalls, 1);
    });

    test('快速進出背景時依序執行，不會留下兩顆開著的相機', () async {
      final camera = build();
      final first = camera.initialize();
      final release = camera.dispose();
      final second = camera.initialize();
      await Future.wait([first, release, second]);

      expect(devices, hasLength(2));
      expect(devices.first.disposed, isTrue);
      expect(devices.last.disposed, isFalse);
      expect(camera.isInitialized, isTrue);
    });

    test('開相機途中離開畫面，開完會立刻被釋放', () async {
      final camera = build();
      final gate = nextInitGate = Completer<void>();
      final opening = camera.initialize();
      await Future<void>.delayed(Duration.zero);
      expect(devices.single.initialized, isFalse, reason: '還在開相機');
      final release = camera.dispose();
      gate.complete();
      await Future.wait([opening, release]);

      expect(camera.isInitialized, isFalse);
      expect(devices.single.disposed, isTrue);
    });

    test('開相機失敗時丟出錯誤並釋放裝置，下一次仍可重試', () async {
      final camera = build();
      failNextInitialize = true;
      await expectLater(
        camera.initialize(),
        throwsA(isA<CameraUnavailableException>()),
      );
      expect(camera.isInitialized, isFalse);
      expect(devices.single.disposed, isTrue);

      await camera.initialize();
      expect(camera.isInitialized, isTrue);
    });

    test('裝置沒有相機時丟出 CameraUnavailableException', () async {
      cameras = [];
      final camera = build();
      await expectLater(
        camera.initialize(),
        throwsA(isA<CameraUnavailableException>()),
      );
      expect(camera.isInitialized, isFalse);
    });

    test('沒有指定鏡頭時改用第一顆可用的相機', () async {
      cameras = [_front];
      final camera = build();
      await camera.initialize();
      expect(devices.single.description, _front);
      expect(camera.lens, CameraLens.front);
    });
  });

  group('拍照', () {
    test('拍照回傳本機檔案路徑與 UTC 時間，連拍回傳指定張數', () async {
      final camera = build();
      await camera.initialize();

      final single = await camera.capture();
      expect(single, hasLength(1));
      expect(single.single.filePath, '/tmp/back-0.jpg');
      expect(single.single.capturedAt, DateTime.utc(2026, 12, 25, 10));

      final burst = await camera.capture(burstCount: 3);
      expect(burst, hasLength(3));
      expect(burst.map((p) => p.id).toSet(), hasLength(3));
      expect(devices.single.pictures, 4);
    });

    test('張數小於 1 時丟出 ArgumentError', () async {
      final camera = build();
      await camera.initialize();
      expect(() => camera.capture(burstCount: 0), throwsArgumentError);
    });

    test('相機未開啟時拍照丟出 StateError', () async {
      final camera = build();
      await expectLater(camera.capture(), throwsStateError);
    });
  });

  group('切換鏡頭', () {
    test('前後鏡頭都有時可以切換，會重新開啟相機', () async {
      final camera = build();
      expect(camera.canSwitchLens, isFalse, reason: '初始化前不知道有哪些鏡頭');
      await camera.initialize();
      expect(camera.canSwitchLens, isTrue);

      await camera.switchLens();
      expect(camera.lens, CameraLens.front);
      expect(devices, hasLength(2));
      expect(devices.first.disposed, isTrue);
      expect(devices.last.description, _front);
      expect(camera.isInitialized, isTrue);

      await camera.switchLens();
      expect(camera.lens, CameraLens.back);
      expect(devices.last.description, _back);
    });

    test('只有一顆鏡頭時切換不做任何事', () async {
      cameras = [_back];
      final camera = build();
      await camera.initialize();
      expect(camera.canSwitchLens, isFalse);
      await camera.switchLens();
      expect(camera.lens, CameraLens.back);
      expect(devices, hasLength(1));
    });

    test('切換後釋放再開啟，仍使用切換後的鏡頭', () async {
      final camera = build();
      await camera.initialize();
      await camera.switchLens();
      await camera.dispose();
      await camera.initialize();
      expect(devices.last.description, _front);
    });
  });

  group('倒數', () {
    test('依序發出剩餘秒數到 0', () async {
      final values = await build()
          .startCountdown(const Duration(seconds: 3))
          .toList();
      expect(values, [3, 2, 1, 0]);
    });

    test('取消訂閱後不再發出', () async {
      final received = <int>[];
      final sub = build()
          .startCountdown(const Duration(seconds: 5))
          .listen(received.add);
      await Future<void>.delayed(Duration.zero);
      await sub.cancel();
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(received.length, lessThan(6));
      expect(received, isNot(contains(0)));
    });
  });

  testWidgets('預覽在相機開啟時顯示裝置畫面，釋放後換成黑畫面', (tester) async {
    final camera = build();
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Builder(builder: camera.buildPreview),
      ),
    );
    expect(find.textContaining('preview:'), findsNothing);

    await tester.runAsync(camera.initialize);
    await tester.pump();
    expect(find.text('preview:back'), findsOneWidget);

    await tester.runAsync(camera.dispose);
    await tester.pump();
    expect(find.textContaining('preview:'), findsNothing);
  });
}
