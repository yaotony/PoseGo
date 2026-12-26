import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:posego/app/app_router.dart';
import 'package:posego/app/posego_app.dart';
import 'package:posego/app/routes.dart';
import 'package:posego/app/screen_keys.dart';
import 'package:posego/core/about/about_info.dart';
import 'package:posego/core/auth/auth_session.dart';
import 'package:posego/core/auth/sign_in_provider.dart';
import 'package:posego/core/di/app_services.dart';
import 'package:posego/features/me/sign_in_screen.dart';
import 'package:posego/shared/widgets/sticker_card.dart';

import 'helpers/fakes.dart';
import 'helpers/phone_viewport.dart';

void main() {
  late GoRouter router;
  late InMemoryAuthSession auth;
  late StubSignInProvider provider;
  late AppServices services;
  late List<Uri> opened;

  setUp(() {
    router = createAppRouter();
    auth = InMemoryAuthSession();
    provider = StubSignInProvider(
      results: {
        SignInMethod.google: const SignInResult(
          idToken: 'google-token',
          method: SignInMethod.google,
          displayName: '小明',
          email: 'ming@example.com',
        ),
      },
    );
    opened = [];
    services = fakeServices(
      auth: auth,
      signInProvider: provider,
      openUrl: (url) async {
        opened.add(url);
        return true;
      },
    );
  });
  tearDown(() => router.dispose());

  /// 從首頁推進登入畫面，才有上一頁可以 pop。
  Future<void> pumpSignIn(WidgetTester tester) async {
    useZhTwPhone(tester);
    await tester.pumpWidget(PoseGoApp(services: services, router: router));
    await tester.pumpAndSettle();
    router.push(Routes.signIn);
    await tester.pumpAndSettle();
    expect(find.byKey(ScreenKeys.signIn), findsOneWidget);
  }

  Future<void> agree(WidgetTester tester) async {
    await tester.tap(find.byKey(SignInKeys.agree));
    await tester.pumpAndSettle();
  }

  bool tappable(WidgetTester tester, Key key) =>
      tester
          .widget<StickerCard>(
            find.descendant(
              of: find.byKey(key),
              matching: find.byType(StickerCard),
            ),
          )
          .onTap !=
      null;

  testWidgets('顯示標題與副標', (tester) async {
    await pumpSignIn(tester);
    expect(find.text('登入姿拍 PoseGo'), findsOneWidget);
    expect(find.text('選一種方式繼續'), findsOneWidget);
  });

  testWidgets('未勾同意時按鈕停用，按了不會呼叫登入', (tester) async {
    await pumpSignIn(tester);
    expect(tappable(tester, SignInKeys.google), isFalse);
    await tester.tap(find.byKey(SignInKeys.google));
    await tester.pumpAndSettle();
    expect(provider.calls, isEmpty);
    expect(auth.isSignedIn, isFalse);

    await agree(tester);
    expect(tappable(tester, SignInKeys.google), isTrue);
  });

  testWidgets('勾選同意後按 Google：登入、回上一頁、記下帳號名稱並提示', (tester) async {
    await pumpSignIn(tester);
    await agree(tester);
    await tester.tap(find.byKey(SignInKeys.google));
    await tester.pumpAndSettle();

    expect(provider.calls, [SignInMethod.google]);
    expect(auth.isSignedIn, isTrue);
    expect(await auth.accessToken(), 'google-token');
    expect(services.accountProfile.value?.displayName, '小明');
    expect(services.accountProfile.value?.email, 'ming@example.com');
    expect(find.byKey(ScreenKeys.signIn), findsNothing);
    expect(find.text('已登入'), findsOneWidget);
  });

  testWidgets('使用者取消（回傳 null）：不登入也不提示', (tester) async {
    provider = StubSignInProvider();
    services = fakeServices(auth: auth, signInProvider: provider);
    await pumpSignIn(tester);
    await agree(tester);
    await tester.tap(find.byKey(SignInKeys.google));
    await tester.pumpAndSettle();

    expect(provider.calls, [SignInMethod.google]);
    expect(auth.isSignedIn, isFalse);
    expect(services.accountProfile.value, isNull);
    expect(find.byKey(ScreenKeys.signIn), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('登入丟例外：顯示失敗提示，留在登入畫面', (tester) async {
    provider = StubSignInProvider(
      errors: {SignInMethod.google: StateError('boom')},
    );
    services = fakeServices(auth: auth, signInProvider: provider);
    await pumpSignIn(tester);
    await agree(tester);
    await tester.tap(find.byKey(SignInKeys.google));
    await tester.pumpAndSettle();

    expect(auth.isSignedIn, isFalse);
    expect(find.text('登入失敗，請再試一次'), findsOneWidget);
    expect(find.byKey(ScreenKeys.signIn), findsOneWidget);
    // 失敗後按鈕恢復可按，可以再試。
    expect(tappable(tester, SignInKeys.google), isTrue);
  });

  testWidgets('iOS 顯示 Apple 按鈕，按下呼叫 Apple 登入', (tester) async {
    provider = StubSignInProvider(
      results: {
        SignInMethod.apple: const SignInResult(
          idToken: 'apple-token',
          method: SignInMethod.apple,
        ),
      },
    );
    services = fakeServices(auth: auth, signInProvider: provider);
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    try {
      await pumpSignIn(tester);
      expect(find.byKey(SignInKeys.apple), findsOneWidget);
      expect(tappable(tester, SignInKeys.apple), isFalse);

      await agree(tester);
      await tester.tap(find.byKey(SignInKeys.apple));
      await tester.pumpAndSettle();

      expect(provider.calls, [SignInMethod.apple]);
      expect(await auth.accessToken(), 'apple-token');
      expect(services.accountProfile.value?.label, isNull);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('非 iOS 不顯示 Apple 按鈕', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    try {
      await pumpSignIn(tester);
      expect(find.byKey(SignInKeys.apple), findsNothing);
      expect(find.byKey(SignInKeys.google), findsOneWidget);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('條款與隱私政策連結用 openUrl 開啟', (tester) async {
    await pumpSignIn(tester);
    for (final (text, expected) in [
      ('《使用者條款》', Uri.parse(termsUrl)),
      ('《隱私政策》', Uri.parse(privacyPolicyUrl)),
    ]) {
      final richText = find.byWidgetPredicate(
        (w) => w is RichText && w.text.toPlainText().contains(text),
      );
      final span = tester.widget<RichText>(richText).text;
      // 直接觸發連結片段的點擊。
      void visit(InlineSpan s) {
        if (s is TextSpan) {
          if (s.text == text) {
            (s.recognizer! as dynamic).onTap();
          }
          s.children?.forEach(visit);
        }
      }

      visit(span);
      expect(opened.last, expected);
    }
  });
}
