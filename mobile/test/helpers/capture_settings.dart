import 'package:flutter_test/flutter_test.dart';
import 'package:posego/features/capture/capture_controls.dart';
import 'package:posego/features/capture/capture_session_screen.dart';

/// 拍攝設定面板（#85）的測試輔助：倒數、連拍與自動倒數都在齒輪打開的面板裡。
/// 用固定時間 pump 而不是 pumpAndSettle，倒數中開面板才不會把倒數整個跑完。
Future<void> openCaptureSettings(WidgetTester tester) async {
  await tester.tap(find.byKey(CaptureControlKeys.settings));
  for (var i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 150));
  }
}

Future<void> closeCaptureSettings(WidgetTester tester) async {
  await tester.tap(find.byKey(CaptureControlKeys.settingsDone));
  for (var i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 150));
  }
}

/// 在面板裡點一個選項（只找面板內的字，避免和構圖列的「關」撞名）。
Future<void> pickCaptureSetting(WidgetTester tester, String label) async {
  await openCaptureSettings(tester);
  await tester.tap(
    find.descendant(
      of: find.byKey(CaptureControlKeys.settingsSheet),
      matching: find.text(label),
    ),
  );
  await tester.pump();
  await closeCaptureSettings(tester);
}

/// 倒數設「關」：按快門直接拍。
Future<void> timerOff(WidgetTester tester) => pickCaptureSetting(tester, '關');

/// 第一次按快門會先問要不要把位置寫進照片（#87）；測試沒有先回答過時按「先不要」。
/// 用固定時間 pump，倒數中呼叫也不會把倒數跑完。
Future<void> declinePhotoLocation(WidgetTester tester) async {
  await tester.pump();
  if (find.byKey(CaptureSessionKeys.photoLocationPrompt).evaluate().isEmpty) {
    return;
  }
  await tester.tap(find.byKey(CaptureSessionKeys.photoLocationDecline));
  for (var i = 0; i < 3; i++) {
    await tester.pump(const Duration(milliseconds: 150));
  }
}
