import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posego/core/camera/camera_service.dart';
import 'package:posego/core/capture/photo_store.dart';

void main() {
  late Directory temp;
  late Directory cache;
  late Directory root;
  late LocalPhotoStore store;

  setUp(() {
    temp = Directory.systemTemp.createTempSync('posego_store_test');
    cache = Directory('${temp.path}/cache')..createSync();
    root = Directory('${temp.path}/private/photos');
    store = LocalPhotoStore(root: () async => root);
  });

  tearDown(() => temp.deleteSync(recursive: true));

  CapturedPhoto shot(String id, {String ext = 'jpg', String body = 'x'}) {
    final fileName = id.replaceAll(RegExp(r'[^A-Za-z0-9]'), '');
    final file = File('${cache.path}/$fileName.$ext')..writeAsStringSync(body);
    return CapturedPhoto(
      id: id,
      capturedAt: DateTime.utc(2026, 12, 25),
      filePath: file.path,
    );
  }

  test('adopt 把暫存檔搬進私有目錄，保留順序與內容，暫存檔不再存在', () async {
    final inputs = [shot('a', body: 'AAA'), shot('b', body: 'BBB')];
    final adopted = await store.adopt(inputs);

    expect(adopted.map((p) => p.id), ['a', 'b']);
    for (var i = 0; i < inputs.length; i++) {
      final path = adopted[i].filePath!;
      expect(path.startsWith(root.path), isTrue);
      expect(File(path).readAsStringSync(), i == 0 ? 'AAA' : 'BBB');
      expect(File(inputs[i].filePath!).existsSync(), isFalse);
    }
    expect(await store.count(), 2);
  });

  test('私有目錄不在暫存目錄底下', () async {
    final adopted = await store.adopt([shot('a')]);
    expect(adopted.single.filePath!.startsWith(cache.path), isFalse);
  });

  test('沒有檔案的照片（stub）原樣回傳，不建立目錄', () async {
    final stub = CapturedPhoto(id: 's', capturedAt: DateTime.utc(2026));
    final adopted = await store.adopt([stub]);
    expect(adopted.single.filePath, isNull);
    expect(root.existsSync(), isFalse);
    expect(await store.count(), 0);
  });

  test('id 含特殊字元時檔名安全，副檔名沿用來源', () async {
    final adopted = await store.adopt([shot('a/../b c', ext: 'png')]);
    final name = adopted.single.filePath!.split(Platform.pathSeparator).last;
    expect(name, 'a____b_c.png');
  });

  test('delete 只刪那一張，檔案已不存在也不丟錯', () async {
    final adopted = await store.adopt([shot('a'), shot('b')]);
    await store.delete(adopted.first);
    expect(File(adopted.first.filePath!).existsSync(), isFalse);
    expect(File(adopted.last.filePath!).existsSync(), isTrue);
    await store.delete(adopted.first);
    expect(await store.count(), 1);
  });

  test('clearAll 清空私有目錄並回傳張數；空目錄回傳 0', () async {
    expect(await store.clearAll(), 0);
    await store.adopt([shot('a'), shot('b'), shot('c')]);
    expect(await store.clearAll(), 3);
    expect(await store.count(), 0);
  });

  group('備份排除', () {
    test('建立照片目錄時呼叫 BackupExclusion，且目錄已存在', () async {
      final fake = _FakeBackupExclusion();
      final backed = LocalPhotoStore(
        root: () async => root,
        backupExclusion: fake,
      );
      await backed.adopt([shot('a')]);

      expect(fake.excluded, [root.path]);
      expect(fake.existedWhenCalled, [true]);
    });

    test('已存在的舊目錄第一次使用也補設定，之後不重複呼叫', () async {
      root.createSync(recursive: true);
      final fake = _FakeBackupExclusion();
      final backed = LocalPhotoStore(
        root: () async => root,
        backupExclusion: fake,
      );
      await backed.adopt([shot('a')]);
      await backed.adopt([shot('b')]);

      expect(fake.excluded, [root.path]);
    });

    test('排除失敗（PlatformException）不影響存照片，下次再試', () async {
      final fake = _FakeBackupExclusion(failFirst: true);
      final backed = LocalPhotoStore(
        root: () async => root,
        backupExclusion: fake,
      );
      final first = await backed.adopt([shot('a')]);
      expect(File(first.single.filePath!).existsSync(), isTrue);
      await backed.adopt([shot('b')]);

      expect(fake.excluded, [root.path, root.path]);
    });
  });
}

class _FakeBackupExclusion implements BackupExclusion {
  _FakeBackupExclusion({this.failFirst = false});

  final bool failFirst;
  final excluded = <String>[];
  final existedWhenCalled = <bool>[];

  @override
  Future<void> exclude(Directory directory) async {
    excluded.add(directory.path);
    existedWhenCalled.add(directory.existsSync());
    if (failFirst && excluded.length == 1) {
      throw PlatformException(code: 'exclude_failed');
    }
  }
}
