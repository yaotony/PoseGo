/// MediaPipe Pose Landmarker（BlazePose GHUM 3D）的 33 個關鍵點編號。
///
/// 編號來源：https://developers.google.com/edge/mediapipe/solutions/vision/pose_landmarker
/// （「Pose landmarker model」表格，查閱日期 2026-12-25）。
abstract final class BlazePose {
  static const int landmarkCount = 33;

  static const int nose = 0;
  static const int leftEyeInner = 1;
  static const int leftEye = 2;
  static const int leftEyeOuter = 3;
  static const int rightEyeInner = 4;
  static const int rightEye = 5;
  static const int rightEyeOuter = 6;
  static const int leftEar = 7;
  static const int rightEar = 8;
  static const int mouthLeft = 9;
  static const int mouthRight = 10;
  static const int leftShoulder = 11;
  static const int rightShoulder = 12;
  static const int leftElbow = 13;
  static const int rightElbow = 14;
  static const int leftWrist = 15;
  static const int rightWrist = 16;
  static const int leftPinky = 17;
  static const int rightPinky = 18;
  static const int leftIndex = 19;
  static const int rightIndex = 20;
  static const int leftThumb = 21;
  static const int rightThumb = 22;
  static const int leftHip = 23;
  static const int rightHip = 24;
  static const int leftKnee = 25;
  static const int rightKnee = 26;
  static const int leftAnkle = 27;
  static const int rightAnkle = 28;
  static const int leftHeel = 29;
  static const int rightHeel = 30;
  static const int leftFootIndex = 31;
  static const int rightFootIndex = 32;

  /// 姿勢比對與信心值統計使用的 12 個身體主要關節（不含臉、手指、腳尖）。
  static const List<int> keyBodyLandmarks = [
    leftShoulder,
    rightShoulder,
    leftElbow,
    rightElbow,
    leftWrist,
    rightWrist,
    leftHip,
    rightHip,
    leftKnee,
    rightKnee,
    leftAnkle,
    rightAnkle,
  ];

  /// 疊圖用的骨架連線。
  static const List<(int, int)> connections = [
    (leftShoulder, rightShoulder),
    (leftShoulder, leftElbow),
    (leftElbow, leftWrist),
    (rightShoulder, rightElbow),
    (rightElbow, rightWrist),
    (leftShoulder, leftHip),
    (rightShoulder, rightHip),
    (leftHip, rightHip),
    (leftHip, leftKnee),
    (leftKnee, leftAnkle),
    (rightHip, rightKnee),
    (rightKnee, rightAnkle),
    (leftAnkle, leftHeel),
    (leftHeel, leftFootIndex),
    (rightAnkle, rightHeel),
    (rightHeel, rightFootIndex),
    (leftWrist, leftIndex),
    (rightWrist, rightIndex),
    (nose, leftEyeInner),
    (nose, rightEyeInner),
    (leftEyeOuter, leftEar),
    (rightEyeOuter, rightEar),
    (mouthLeft, mouthRight),
  ];
}
