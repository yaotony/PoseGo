import 'pose_reference.dart';

/// 拍攝畫面顯示的一條教練提示。
///
/// 每個值對應一句 l10n 文案（`coachCue*`，見 `CoachPromptPanel` 的對照）；
/// 文案只描述動作，不評斷外貌、不打分（docs/COACH_PROMPT_COPY.md）。
enum CoachCue {
  raiseLeftArm,
  lowerLeftArm,
  raiseRightArm,
  lowerRightArm,
  straightenLeftElbow,
  bendLeftElbow,
  straightenRightElbow,
  bendRightElbow,
  liftLeftLeg,
  lowerLeftLeg,
  liftRightLeg,
  lowerRightLeg,
  straightenLeftKnee,
  bendLeftKnee,
  straightenRightKnee,
  bendRightKnee,
  widenStance,
  narrowStance,
  handsCloser,
  handsApart,

  /// 主要關節有一部分不在畫面裡（或信心太低），無法判斷。
  stepIntoFrame,

  /// 所有目標都在容差內：「姿勢到位」。
  poseMatched;

  /// 是否為「已達成」（薄荷色貼紙）；其餘為「要調整」（紅色貼紙）。
  bool get isAchieved => this == poseMatched;

  /// 關節角度比目標小（[tooSmall] 為 true）或大時，要使用者做的動作。
  static CoachCue forJoint(CoachJoint joint, {required bool tooSmall}) {
    final left = joint.side == BodySide.left;
    return switch (joint.kind) {
      // 夾角太小＝手臂太低。
      JointKind.shoulder =>
        tooSmall
            ? (left ? raiseLeftArm : raiseRightArm)
            : (left ? lowerLeftArm : lowerRightArm),
      // 夾角太小＝手肘太彎。
      JointKind.elbow =>
        tooSmall
            ? (left ? straightenLeftElbow : straightenRightElbow)
            : (left ? bendLeftElbow : bendRightElbow),
      // 夾角太小＝大腿與上身折得太多，腿要往下放；太大＝腿要往前抬。
      JointKind.hip =>
        tooSmall
            ? (left ? lowerLeftLeg : lowerRightLeg)
            : (left ? liftLeftLeg : liftRightLeg),
      // 夾角太小＝膝蓋太彎。
      JointKind.knee =>
        tooSmall
            ? (left ? straightenLeftKnee : straightenRightKnee)
            : (left ? bendLeftKnee : bendRightKnee),
    };
  }

  /// 相對位置比目標小（[tooSmall] 為 true）或大時，要使用者做的動作。
  static CoachCue forSpan(BodySpan span, {required bool tooSmall}) =>
      switch (span) {
        BodySpan.stance => tooSmall ? widenStance : narrowStance,
        BodySpan.hands => tooSmall ? handsApart : handsCloser,
      };
}
