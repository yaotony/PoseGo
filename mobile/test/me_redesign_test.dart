import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:posego/app/app_router.dart';
import 'package:posego/app/posego_app.dart';
import 'package:posego/app/routes.dart';
import 'package:posego/app/screen_keys.dart';
import 'package:posego/core/about/about_info.dart';
import 'package:posego/core/auth/auth_session.dart';
import 'package:posego/features/me/account_screen.dart';
import 'package:posego/features/me/me_screen.dart';

import 'helpers/fakes.dart';
import 'helpers/phone_viewport.dart';

void main() {
  late GoRouter router;
  late List<Uri> opened;

  setUp(() {
    router = createAppRouter(initialLocation: Routes.me);
    opened = [];
  });
  tearDown(() => router.dispose());

  Future<void> pump(WidgetTester tester, {InMemoryAuthSession? auth}) async {
    useZhTwPhone(tester);
    await tester.pumpWidget(
      PoseGoApp(
        services: fakeServices(
          auth: auth,
          openUrl: (uri) async {
            opened.add(uri);
            return true;
          },
        ),
        router: router,
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tapKey(WidgetTester tester, Key key) async {
    await tester.tap(find.byKey(key));
    await tester.pumpAndSettle();
  }

  testWidgets('第一屏是帳號卡、會員橫幅、功能格與條款列，沒有長清單', (tester) async {
    await pump(tester);
    expect(find.byKey(ScreenKeys.me), findsOneWidget);
    expect(find.byKey(MeKeys.accountCard), findsOneWidget);
    expect(find.text('Hi～'), findsOneWidget);
    expect(find.text('點擊頭像登入'), findsOneWidget);
    expect(find.byKey(MeKeys.membershipBanner), findsOneWidget);
    for (final key in [
      MeKeys.guide,
      MeKeys.gridSettings,
      MeKeys.gridPhotos,
      MeKeys.gridFeedback,
      MeKeys.gridAbout,
      MeKeys.terms,
      MeKeys.termsPrivacy,
      MeKeys.termsAi,
      MeKeys.termsLicenses,
    ]) {
      expect(find.byKey(key), findsOneWidget, reason: '$key');
      expect(
        tester.getRect(find.byKey(key)).bottom,
        lessThan(844),
        reason: '$key 不在第一屏',
      );
    }
    // 開關都搬到設定頁。
    expect(find.byKey(MeScreenKeys.liveCoach), findsNothing);
    expect(find.byKey(MeScreenKeys.voice), findsNothing);
  });

  testWidgets('未登入點帳號卡進登入畫面；已登入顯示「已登入」並進帳號頁，可登出', (tester) async {
    await pump(tester);
    await tapKey(tester, MeKeys.accountCard);
    expect(find.byKey(ScreenKeys.signIn), findsOneWidget);
    router.go(Routes.me);
    await tester.pumpAndSettle();

    final auth = InMemoryAuthSession(token: 'token');
    // 先拆掉舊的 App 再換 router，避免已 dispose 的 router 還被用到。
    await tester.pumpWidget(const SizedBox());
    router.dispose();
    router = createAppRouter(initialLocation: Routes.me);
    await pump(tester, auth: auth);
    expect(find.text('已登入'), findsOneWidget);
    expect(find.text('點擊頭像登入'), findsNothing);
    await tapKey(tester, MeKeys.accountCard);
    expect(find.byKey(ScreenKeys.account), findsOneWidget);
    await tapKey(tester, AccountKeys.signOut);
    expect(auth.isSignedIn, isFalse);
    expect(find.text('Hi～'), findsOneWidget);
  });

  testWidgets('功能格各自導頁：設定、我的照片、關於、構圖指南、會員橫幅、意見回饋', (tester) async {
    await pump(tester);
    final routes = {
      MeKeys.gridSettings: ScreenKeys.settings,
      MeKeys.gridPhotos: ScreenKeys.myPhotos,
      MeKeys.gridAbout: ScreenKeys.about,
      MeKeys.guide: ScreenKeys.compositionGuide,
      MeKeys.membershipBanner: ScreenKeys.membership,
    };
    for (final MapEntry(key: tap, value: screen) in routes.entries) {
      await tapKey(tester, tap);
      expect(find.byKey(screen), findsOneWidget, reason: '$tap');
      router.go(Routes.me);
      await tester.pumpAndSettle();
    }
    await tapKey(tester, MeKeys.gridFeedback);
    expect(opened.single.scheme, 'mailto');
    expect(opened.single.path, 'feedback@posego.app');
  });

  testWidgets('條款列：使用者條款與隱私政策開外部連結，AI 說明與授權開頁面', (tester) async {
    await pump(tester);
    await tapKey(tester, MeKeys.terms);
    expect(opened.last.toString(), endsWith('/terms'));
    await tapKey(tester, MeKeys.termsPrivacy);
    expect(opened.last, Uri.parse(privacyPolicyUrl));
    await tapKey(tester, MeKeys.termsAi);
    expect(find.text('AI 與授權說明'), findsWidgets);
    await tester.tap(find.text('關閉'));
    await tester.pumpAndSettle();
    await tapKey(tester, MeKeys.termsLicenses);
    expect(find.byType(LicensePage), findsOneWidget);
  });
}
