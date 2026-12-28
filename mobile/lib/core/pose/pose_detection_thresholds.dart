/// 姿勢辨識「這是不是一個人」的門檻，全部集中在這裡（#114）。
///
/// 數字是開發期的起點，**沒有實機量測依據**；owner 實機確認後在這裡調整，並把
/// 調整理由補進 docs/AI_SPIKE_REPORT.md §4.5。其他檔案不要另外寫死同樣的數字。
library;

import 'blazepose_topology.dart';

// ---------------------------------------------------------------------------
// 一、MediaPipe Pose Landmarker 原生選項（送進 `PoseLandmarkerOptions`）
//
// `mediapipe_vision` 0.7.0 的 `PoseLandmarkerOptions` 有這三個參數，並經 FFI 傳到
// 原生 C API（`native_pose_landmarker.dart`）。官方文件的預設值都是 0.5：
// https://developers.google.com/edge/mediapipe/solutions/vision/pose_landmarker
// （Configuration options，查閱日期 2026-12-28）。
//
// 目前刻意維持官方預設：模型端的門檻會同時影響真人在低光、遠距離時的追蹤，沒有
// 實機數據前先只加 Dart 端的過濾（可單元測試、可逐項調整）。若實機仍有誤判，
// 下一步再調高 detection／presence。
// ---------------------------------------------------------------------------

/// 官方說明：pose detection 被視為成功的最低信心值。官方預設 0.5。
const double kPoseMinDetectionConfidence = 0.5;

/// 官方說明：pose landmark detection 中 pose presence 的最低信心值。官方預設 0.5。
const double kPoseMinPresenceConfidence = 0.5;

/// 官方說明：pose tracking 被視為成功的最低信心值（video／live stream 模式）。
/// 官方預設 0.5。
const double kPoseMinTrackingConfidence = 0.5;

// ---------------------------------------------------------------------------
// 二、Dart 端過濾（`PersonPresenceFilter`，在 estimator 發出 PoseFrame 之前）
//
// 實機（iPhone 17 Pro）對著桌上紙張時，模型仍回傳一副骨架：只要有一組點，畫面就
// 當成有人。以下三個條件都通過才算偵測到人；不通過就發出空的 PoseFrame，骨架、
// 修正提示與自動倒數都不會出現。
// ---------------------------------------------------------------------------

/// 判斷「是不是人」的核心關鍵點：雙肩、雙髖。
///
/// 軀幹四點是所有姿勢比對都會用到、真人正面或斜面站立時最穩定的點；誤判的骨架
/// 通常是這幾點的信心值只勉強過模型門檻。
const List<int> kPersonCoreLandmarks = [
  BlazePose.leftShoulder,
  BlazePose.rightShoulder,
  BlazePose.leftHip,
  BlazePose.rightHip,
];

/// 每個核心關鍵點的信心值（visibility，沒有時用 presence）都要達到這個值。
///
/// 0.6：比單點繪製門檻（estimator 的 `confidenceThreshold` 0.5）與模型自己的
/// presence 門檻（0.5）高一級，讓「勉強過模型門檻」的誤判骨架過不了；真人軀幹在
/// 正常光線下通常遠高於此。側身時遠側的髖可能被擋住而偏低，需實機確認。
const double kPersonCoreMinConfidence = 0.6;

/// 計算骨架外框時，只算信心值達到這個值的關鍵點（與畫面上會畫出來的點一致）。
const double kPersonBoxLandmarkMinConfidence = 0.5;

/// 骨架外框的長邊（寬或高，以畫面寬高為 1）至少要這麼大。
///
/// 0.25：腳架拍攝時人通常佔畫面高度一半以上（全身約 0.5–0.9，半身更大）；人形
/// 小於畫面 1/4 時關節角度也不夠準、提示沒有意義，而實機看到的誤判是角落的小骨架。
const double kPersonMinBoxExtent = 0.25;

/// 連續這麼多個畫面都通過才當成有人；任何一個畫面不通過就立刻清掉並重新累積。
///
/// 3：以 lite 模型 15–30 FPS 計約 0.1–0.2 秒的延遲，使用者幾乎察覺不到，但能擋掉
/// 單一畫面閃一下的誤判。
const int kPersonRequiredConsecutiveFrames = 3;
