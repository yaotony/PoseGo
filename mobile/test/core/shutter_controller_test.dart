import 'package:flutter_test/flutter_test.dart';
import 'package:posego/core/camera/camera_service.dart';
import 'package:posego/core/capture/photo_store.dart';
import 'package:posego/features/capture/shutter_controller.dart';

import '../helpers/fakes.dart';

/// 第 [failAt] 次（從 1 起算）拍照失敗的假相機。
class _FlakyCamera extends PhotoCameraService {
  _FlakyCamera({required this.failAt}) : super(tick: Duration.zero);

  final int failAt;

  @override
  Future<List<CapturedPhoto>> capture({int burstCount = 1}) async {
    if (captureCalls + 1 == failAt) {
      captureCalls++;
      throw StateError('拍照失敗');
    }
    return super.capture(burstCount: burstCount);
  }
}

void main() {
  late PhotoCameraService camera;
  late InMemoryPhotoStore store;
  late int haptics;
  late ShutterController controller;

  ShutterController make(PhotoCameraService camera) => ShutterController(
    camera: camera,
    store: store,
    haptic: () async => haptics++,
  );

  setUp(() async {
    camera = PhotoCameraService(tick: const Duration(milliseconds: 10));
    await camera.initialize();
    store = InMemoryPhotoStore();
    haptics = 0;
    controller = make(camera);
  });

  tearDown(() => controller.dispose());

  test('倒數依序發出剩餘秒數，0 時才拍照並觸覺回饋', () async {
    controller.seconds = 3;
    final seen = <int>[];
    controller.addListener(() {
      if (controller.isCounting) seen.add(controller.remaining);
    });

    final outcome = await controller.startCountdown();
    expect(outcome, isA<ShutterCaptured>());
    expect(seen.toSet().toList(), containsAllInOrder([3, 2, 1, 0]));
    expect(camera.captureCalls, 1);
    expect(haptics, 1);
    expect(controller.phase, ShutterPhase.idle);
  });

  test('倒數中取消：不拍照、沒有觸覺回饋，之後可以再開始', () async {
    final pending = controller.startCountdown();
    expect(controller.isCounting, isTrue);
    await Future<void>.delayed(const Duration(milliseconds: 15));
    controller.cancel();
    expect(controller.phase, ShutterPhase.idle);

    expect(await pending, isA<ShutterCancelled>());
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(camera.captureCalls, 0);
    expect(haptics, 0);

    controller.seconds = 3;
    expect(await controller.startCountdown(), isA<ShutterCaptured>());
    expect(camera.captureCalls, 1);
  });

  test('連拍 3 張：照片依拍攝順序、每張一次觸覺回饋、全部進私有目錄', () async {
    controller.burst = 3;
    final outcome = await controller.shutterNow();
    final photos = (outcome as ShutterCaptured).photos;
    expect(photos.map((p) => p.id), ['shot-1', 'shot-2', 'shot-3']);
    expect(store.photos.map((p) => p.id), ['shot-1', 'shot-2', 'shot-3']);
    expect(haptics, 3);
  });

  test('連拍到一半失敗：保留已拍到的照片', () async {
    final flaky = _FlakyCamera(failAt: 3);
    await flaky.initialize();
    final c = make(flaky)..burst = 5;
    addTearDown(c.dispose);

    final outcome = await c.shutterNow();
    expect((outcome as ShutterCaptured).photos, hasLength(2));
    expect(store.photos, hasLength(2));
  });

  test('第一張就失敗：回報失敗且不留照片', () async {
    final flaky = _FlakyCamera(failAt: 1);
    await flaky.initialize();
    final c = make(flaky);
    addTearDown(c.dispose);

    expect(await c.shutterNow(), isA<ShutterFailed>());
    expect(store.photos, isEmpty);
    expect(c.phase, ShutterPhase.idle);
  });

  test('手動快門在倒數中按下：取消倒數並只拍一次', () async {
    final pending = controller.startCountdown();
    await Future<void>.delayed(const Duration(milliseconds: 15));

    final manual = await controller.shutterNow();
    expect(manual, isA<ShutterCaptured>());
    expect(await pending, isA<ShutterCancelled>());
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(camera.captureCalls, 1);
  });

  test('拍照中再按快門或開始倒數會被忽略', () async {
    final first = controller.shutterNow();
    expect(controller.isCapturing, isTrue);
    expect(await controller.shutterNow(), isA<ShutterIgnored>());
    expect(await controller.startCountdown(), isA<ShutterIgnored>());
    await first;
    expect(camera.captureCalls, 1);
  });

  test('相機沒開時回報 NotReady，快門與倒數都不會拍', () async {
    await camera.dispose();
    expect(await controller.shutterNow(), isA<ShutterNotReady>());
    expect(await controller.startCountdown(), isA<ShutterNotReady>());
    expect(camera.captureCalls, 0);
  });

  test('倒數與拍照中不能改秒數與張數', () async {
    final pending = controller.startCountdown();
    controller
      ..seconds = 10
      ..burst = 5;
    expect(controller.seconds, 5);
    expect(controller.burst, 1);
    controller.cancel();
    await pending;
  });

  test('dispose 會取消進行中的倒數，不會再拍', () async {
    final c = make(camera);
    final pending = c.startCountdown();
    c.dispose();
    expect(await pending, isA<ShutterCancelled>());
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(camera.captureCalls, 0);
  });
}
