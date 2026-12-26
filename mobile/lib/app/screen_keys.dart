import 'package:flutter/widgets.dart';

/// 各畫面根節點的 key，測試用來確認目前在哪個畫面。
abstract final class ScreenKeys {
  static const home = Key('screen.home');
  static const gallery = Key('screen.gallery');
  static const poseDetail = Key('screen.poseDetail');
  static const captureOnboarding = Key('screen.captureOnboarding');
  static const cameraPermission = Key('screen.cameraPermission');
  static const captureConsent = Key('screen.captureConsent');
  static const captureSession = Key('screen.captureSession');
  static const captureReview = Key('screen.captureReview');
  static const favorites = Key('screen.favorites');
  static const me = Key('screen.me');
  static const signIn = Key('screen.signIn');
  static const compositionGuide = Key('screen.compositionGuide');
}
