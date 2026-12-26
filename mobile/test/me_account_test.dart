import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:posego/app/app_router.dart';
import 'package:posego/app/posego_app.dart';
import 'package:posego/app/routes.dart';
import 'package:posego/core/api/posego_api_client.dart';
import 'package:posego/core/auth/auth_session.dart';
import 'package:posego/core/collection/pose_collection_store.dart';
import 'package:posego/core/consent/consent_store.dart';
import 'package:posego/core/consent/synced_consent_store.dart';
import 'package:posego/core/di/app_services.dart';
import 'package:posego/features/me/me_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fake_api_client.dart';
import 'helpers/fakes.dart';
import 'helpers/phone_viewport.dart';

/// 「我的」頁的刪除帳號（兩步確認）與同意同步（假 API client）。
void main() {
  late GoRouter router;
  late FakeApiClient client;
  late InMemoryAuthSession auth;
  late SharedPreferences prefs;
  late InMemoryPoseCollectionStore collection;
  late SyncedConsentStore consent;
  late AppServices services;

  setUp(() async {
    PackageInfo.setMockInitialValues(
      appName: 'PoseGo',
      packageName: 'tw.posego.app',
      version: '1.2.3',
      buildNumber: '45',
      buildSignature: '',
    );
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    router = createAppRouter(initialLocation: Routes.account);
    client = FakeApiClient();
    auth = InMemoryAuthSession(token: 'token');
    collection = InMemoryPoseCollectionStore(
      favorites: ['beach-look-back'],
      recents: ['cafe-hair-tuck'],
    );
    consent = SyncedConsentStore(
      local: SharedPrefsConsentStore(prefs),
      client: client,
      auth: auth,
      prefs: prefs,
      source: 'android',
    );
    services = fakeServices(
      auth: auth,
      poseCollection: collection,
      consent: consent,
      apiClient: client,
    );
  });
  tearDown(() => router.dispose());

  Future<void> pumpMe(WidgetTester tester) async {
    useZhTwPhone(tester);
    await tester.pumpWidget(PoseGoApp(services: services, router: router));
    await tester.pumpAndSettle();
  }

  Future<void> reveal(WidgetTester tester, Key key) async {
    await tester.scrollUntilVisible(
      find.byKey(key),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    // scrollUntilVisible 只保證部分可見，再對齊一次免得切到畫面外。
    await tester.ensureVisible(find.byKey(key));
    await tester.pumpAndSettle();
    final bottom =
        tester.view.physicalSize.height / tester.view.devicePixelRatio;
    if (tester.getCenter(find.byKey(key)).dy > bottom - 160) {
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -160));
      await tester.pumpAndSettle();
    }
  }

  Future<void> tapKey(WidgetTester tester, Key key) async {
    await tester.tap(find.byKey(key));
    await tester.pumpAndSettle();
  }

  Future<void> openDelete(WidgetTester tester) async {
    await reveal(tester, MeScreenKeys.deleteAccount);
    await tapKey(tester, MeScreenKeys.deleteAccount);
  }

  void expectNothingDeleted() {
    expect(client.calls, isNot(contains('deleteAccount')));
    expect(auth.isSignedIn, isTrue);
    expect(collection.favorites, ['beach-look-back']);
    expect(consent.isGranted(ConsentPurpose.cloudPhotoAnalysis), isTrue);
  }

  group('刪除帳號（已登入）', () {
    setUp(() {
      consent.setGranted(
        ConsentPurpose.cloudPhotoAnalysis,
        true,
        notice: const ConsentNotice(locale: 'zh-Hant-TW', textSha256: 'x'),
      );
    });

    testWidgets('兩步確認後呼叫 API，清本機資料並登出', (tester) async {
      await pumpMe(tester);
      await openDelete(tester);

      // 第一步：說明會刪除什麼。
      expect(find.text('要刪除帳號嗎？'), findsOneWidget);
      expect(find.textContaining('撤回所有同意'), findsOneWidget);
      await tapKey(tester, MeScreenKeys.deleteAccountContinue);

      // 第二步：無法復原，還沒呼叫 API。
      expect(find.text('確定要刪除？'), findsOneWidget);
      expect(client.calls, isNot(contains('deleteAccount')));
      await tapKey(tester, MeScreenKeys.deleteAccountConfirm);

      expect(client.calls, contains('deleteAccount'));
      expect(auth.isSignedIn, isFalse);
      expect(collection.favorites, isEmpty);
      expect(collection.recents, isEmpty);
      expect(consent.recordOf(ConsentPurpose.cloudPhotoAnalysis), isNull);
      expect(consent.isGranted(ConsentPurpose.cloudPhotoAnalysis), isFalse);
      expect(find.text('帳號已刪除，這支手機上的資料也已清除'), findsOneWidget);
      // 清本機不會送出撤回（帳號已刪除）。
      expect(client.calls, isNot(contains('withdraw:cloud_photo_critique')));
      // 登出後說明改成「只清本機」。
      expect(find.textContaining('目前沒有登入'), findsOneWidget);
    });

    testWidgets('第一步取消：什麼都不刪', (tester) async {
      await pumpMe(tester);
      await openDelete(tester);
      await tapKey(tester, MeScreenKeys.deleteAccountCancel);

      expect(find.text('要刪除帳號嗎？'), findsNothing);
      expectNothingDeleted();
    });

    testWidgets('第二步取消：什麼都不刪', (tester) async {
      await pumpMe(tester);
      await openDelete(tester);
      await tapKey(tester, MeScreenKeys.deleteAccountContinue);
      await tapKey(tester, MeScreenKeys.deleteAccountCancel);

      expect(find.text('確定要刪除？'), findsNothing);
      expectNothingDeleted();
    });

    testWidgets('API 失敗：本機資料與登入狀態都保留，顯示失敗', (tester) async {
      client.failAll = const ApiException(null, 'offline');
      await pumpMe(tester);
      await openDelete(tester);
      await tapKey(tester, MeScreenKeys.deleteAccountContinue);
      await tapKey(tester, MeScreenKeys.deleteAccountConfirm);

      expect(client.calls, contains('deleteAccount'));
      expect(client.accountDeleted, isFalse);
      expect(auth.isSignedIn, isTrue);
      expect(collection.favorites, ['beach-look-back']);
      expect(consent.isGranted(ConsentPurpose.cloudPhotoAnalysis), isTrue);
      expect(find.text('刪除失敗，資料都還在。請確認網路後再試一次'), findsOneWidget);
    });
  });

  testWidgets('未登入：只清本機資料，不呼叫 API', (tester) async {
    auth.signOut();
    consent.setGranted(
      ConsentPurpose.onDeviceLiveCoach,
      true,
      source: ConsentSource.prompt,
    );
    await pumpMe(tester);
    await reveal(tester, MeScreenKeys.deleteAccount);
    expect(find.textContaining('目前沒有登入'), findsOneWidget);

    await tapKey(tester, MeScreenKeys.deleteAccount);
    expect(find.textContaining('伺服器上沒有你的資料'), findsOneWidget);
    await tapKey(tester, MeScreenKeys.deleteAccountContinue);
    await tapKey(tester, MeScreenKeys.deleteAccountConfirm);

    expect(client.calls, isEmpty);
    expect(collection.favorites, isEmpty);
    // 同意紀錄清空，回到初次安裝的預設（裝置端辨識預設關閉，進拍攝前會再詢問，#60）。
    expect(consent.recordOf(ConsentPurpose.onDeviceLiveCoach), isNull);
    expect(consent.isGranted(ConsentPurpose.onDeviceLiveCoach), isFalse);
    expect(consent.needsPrompt(ConsentPurpose.onDeviceLiveCoach), isTrue);
    expect(find.text('已清除這支手機上的資料'), findsOneWidget);
  });

  testWidgets('登入時在「我的」頁開關雲端分析：本機立即生效並同步到 API', (tester) async {
    await pumpMe(tester);
    // 同意開關在設定頁（#94）。
    router.go(Routes.settings);
    await tester.pumpAndSettle();
    await reveal(tester, MeScreenKeys.cloudAnalysis);

    await tapKey(tester, MeScreenKeys.cloudAnalysis);
    expect(consent.isGranted(ConsentPurpose.cloudPhotoAnalysis), isTrue);
    await tester.pumpAndSettle();
    final sent = client.consents.single;
    expect(sent.purpose, 'cloud_photo_critique');
    expect(sent.policyLocale, 'zh-Hant-TW');
    // 雜湊是畫面上顯示的標題與說明。
    final shown = ConsentNotice.fromText(
      locale: 'zh-Hant-TW',
      text: '雲端照片分析\n預設關閉。目前還沒有雲端分析功能，這裡只記錄你的選擇；功能上線前會再說明並徵求你的同意。',
    );
    expect(sent.policyTextSha256, shown.textSha256);

    await tapKey(tester, MeScreenKeys.cloudAnalysis);
    expect(consent.isGranted(ConsentPurpose.cloudPhotoAnalysis), isFalse);
    expect(client.calls.last, 'withdraw:cloud_photo_critique');
  });

  testWidgets('同步失敗時開關照樣生效，之後補送', (tester) async {
    client.failAll = const ApiException(503);
    await pumpMe(tester);
    router.go(Routes.settings);
    await tester.pumpAndSettle();
    await reveal(tester, MeScreenKeys.cloudAnalysis);
    await tapKey(tester, MeScreenKeys.cloudAnalysis);

    expect(consent.isGranted(ConsentPurpose.cloudPhotoAnalysis), isTrue);
    expect(consent.pending, {ConsentPurpose.cloudPhotoAnalysis});

    client.failAll = null;
    await tester.runAsync(consent.flushPending);
    expect(client.consents, hasLength(1));
    expect(consent.pending, isEmpty);
  });
}
