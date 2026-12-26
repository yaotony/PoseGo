import 'package:camera/camera.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posego/core/camera/camera_permission.dart';
import 'package:posego/core/camera/plugin_camera_service.dart';
import 'package:posego/core/pose/camera_frame_source.dart';

import '../helpers/fakes.dart';
import '../helpers/pose_fakes.dart';

/// 支援 image stream 的假相機裝置。
class FakeStreamingDevice implements CameraDevice, ImageStreamCameraDevice {
  FakeStreamingDevice(this.description, {this.failStream = false});

  final CameraDescription description;
  final bool failStream;
  void Function(CameraFrame frame)? onFrame;
  int stops = 0;
  bool disposed = false;

  @override
  Future<void> initialize() async {}

  @override
  Future<String> takePicture() async => '/tmp/${description.name}.jpg';

  @override
  Widget buildPreview() => const SizedBox();

  @override
  Future<void> dispose() async {
    disposed = true;
    onFrame = null;
  }

  @override
  Future<void> startImageStream(
    void Function(CameraFrame frame) onFrame,
  ) async {
    if (failStream) throw CameraException('stream', '不支援');
    this.onFrame = onFrame;
  }

  @override
  Future<void> stopImageStream() async {
    stops++;
    onFrame = null;
  }

  void push() => onFrame?.call(fakeCameraFrame());
}

/// 不支援 image stream 的假相機裝置。
class FakePlainDevice implements CameraDevice {
  @override
  Future<void> initialize() async {}

  @override
  Future<String> takePicture() async => '/tmp/plain.jpg';

  @override
  Widget buildPreview() => const SizedBox();

  @override
  Future<void> dispose() async {}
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
  late List<FakeStreamingDevice> devices;
  late bool failStream;

  PluginCameraService build() => PluginCameraService(
    permission: FakeCameraPermissionGateway(
      currentStatus: CameraPermissionStatus.granted,
    ),
    listCameras: () async => [_back, _front],
    createDevice: (description) {
      final device = FakeStreamingDevice(description, failStream: failStream);
      devices.add(device);
      return device;
    },
  );

  setUp(() {
    devices = [];
    failStream = false;
  });

  test('相機開啟後才接上畫面；先要求畫面也會等相機開好', () async {
    final service = build();
    final frames = <CameraFrame>[];
    await service.startFrameStream(frames.add);
    await service.initialize();
    devices.single.push();
    expect(frames, hasLength(1));
    await service.dispose();
  });

  test('相機已開時要求畫面立即開始；stop 後不再送出', () async {
    final service = build();
    await service.initialize();
    final frames = <CameraFrame>[];
    await service.startFrameStream(frames.add);
    devices.single.push();
    await service.stopFrameStream();
    expect(devices.single.stops, 1);
    devices.single.push();
    expect(frames, hasLength(1));
    await service.dispose();
  });

  test('回前景重新開相機、換鏡頭後自動接回同一個監聽者', () async {
    final service = build();
    final frames = <CameraFrame>[];
    await service.initialize();
    await service.startFrameStream(frames.add);

    // 進背景釋放相機，回前景重新開啟。
    await service.dispose();
    await service.initialize();
    expect(devices, hasLength(2));
    devices.last.push();
    expect(frames, hasLength(1));

    await service.switchLens();
    expect(devices, hasLength(3));
    expect(devices.last.description.name, 'front');
    devices.last.push();
    expect(frames, hasLength(2));
    await service.dispose();
  });

  test('串流開不起來時回報 onError，預覽與拍照照常', () async {
    failStream = true;
    final service = build();
    final errors = <Object>[];
    await service.initialize();
    await service.startFrameStream((_) {}, onError: errors.add);
    await pumpEventQueue();
    expect(errors, hasLength(1));
    final photos = await service.capture();
    expect(photos.single.filePath, '/tmp/back.jpg');
    await service.dispose();
  });

  test('裝置不支援 image stream 時回報 onError', () async {
    final service = PluginCameraService(
      permission: FakeCameraPermissionGateway(
        currentStatus: CameraPermissionStatus.granted,
      ),
      listCameras: () async => [_back],
      createDevice: (_) => FakePlainDevice(),
    );
    final errors = <Object>[];
    await service.initialize();
    await service.startFrameStream((_) {}, onError: errors.add);
    expect(errors.single, isA<UnsupportedError>());
    await service.stopFrameStream();
    await service.dispose();
  });
}
