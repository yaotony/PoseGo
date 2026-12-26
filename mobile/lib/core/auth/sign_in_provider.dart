import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';

/// 登入方式。
enum SignInMethod { apple, google }

/// 登入提供者回傳的結果。[idToken] 是 OIDC ID token，之後交給 `AuthSession`；
/// [displayName]、[email] 只用來顯示帳號卡。
@immutable
class SignInResult {
  const SignInResult({
    required this.idToken,
    required this.method,
    this.displayName,
    this.email,
  });

  final String idToken;
  final SignInMethod method;
  final String? displayName;
  final String? email;
}

/// 向第三方（Apple、Google）取得 ID token 的抽象，畫面只依賴這個介面。
abstract class SignInProvider {
  /// 進行 [method] 的登入流程。使用者取消時回傳 null；其他失敗丟例外。
  Future<SignInResult?> signIn(SignInMethod method);
}

/// 測試與預設用：每個方法回傳設定好的結果，或丟設定好的例外。
class StubSignInProvider implements SignInProvider {
  StubSignInProvider({this.results = const {}, this.errors = const {}});

  /// 各方法要回傳的結果；沒設定的方法回 null（視同取消）。
  final Map<SignInMethod, SignInResult?> results;

  /// 各方法要丟的例外；優先於 [results]。
  final Map<SignInMethod, Object> errors;

  /// 被呼叫過的方法，依序記錄。
  final List<SignInMethod> calls = [];

  @override
  Future<SignInResult?> signIn(SignInMethod method) async {
    calls.add(method);
    final error = errors[method];
    if (error != null) throw error;
    return results[method];
  }
}

/// Google OAuth client id（iOS 用 iOS client，後端 audience 對應的 web client 另見
/// [googleServerClientId]）。不寫死在程式碼，建置時用
/// `--dart-define=POSEGO_GOOGLE_CLIENT_ID=<id>` 帶入。
const googleClientId = String.fromEnvironment('POSEGO_GOOGLE_CLIENT_ID');

/// 後端驗證 ID token 時的 audience（web client id）。未設定時不指定。
const googleServerClientId = String.fromEnvironment(
  'POSEGO_GOOGLE_SERVER_CLIENT_ID',
);

/// 真正的第三方登入。
///
/// - Apple：`sign_in_with_apple`，要 email 與姓名，回傳 identityToken。
///   iOS 需在 Xcode 勾選 Sign in with Apple capability（見 mobile/README.md「登入設定」）。
/// - Google：`google_sign_in` 7.x，回傳 idToken。client id 走 dart-define，iOS 另需在
///   Info.plist 加 reversed client id 的 URL scheme（見 README），都不寫死在 repo。
class NativeSignInProvider implements SignInProvider {
  NativeSignInProvider();

  Future<void>? _googleInit;

  @override
  Future<SignInResult?> signIn(SignInMethod method) => switch (method) {
    SignInMethod.apple => _apple(),
    SignInMethod.google => _google(),
  };

  Future<SignInResult?> _apple() async {
    try {
      final credential = await SignInWithApple.getAppleIDCredential(
        scopes: [
          AppleIDAuthorizationScopes.email,
          AppleIDAuthorizationScopes.fullName,
        ],
      );
      final idToken = credential.identityToken;
      if (idToken == null) throw StateError('Apple 沒有回傳 identityToken');
      final name = [
        credential.givenName,
        credential.familyName,
      ].whereType<String>().where((e) => e.isNotEmpty).join(' ');
      return SignInResult(
        idToken: idToken,
        method: SignInMethod.apple,
        displayName: name.isEmpty ? null : name,
        email: credential.email,
      );
    } on SignInWithAppleAuthorizationException catch (e) {
      if (e.code == AuthorizationErrorCode.canceled) return null;
      rethrow;
    }
  }

  Future<SignInResult?> _google() async {
    final google = GoogleSignIn.instance;
    await (_googleInit ??= google.initialize(
      clientId: googleClientId.isEmpty ? null : googleClientId,
      serverClientId: googleServerClientId.isEmpty
          ? null
          : googleServerClientId,
    ));
    try {
      final account = await google.authenticate();
      final idToken = account.authentication.idToken;
      if (idToken == null) throw StateError('Google 沒有回傳 idToken');
      return SignInResult(
        idToken: idToken,
        method: SignInMethod.google,
        displayName: account.displayName,
        email: account.email,
      );
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) return null;
      rethrow;
    }
  }
}
