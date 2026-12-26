import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../../app/routes.dart';

/// 從任何地方進入拍攝流程：直接進腳架拍攝畫面（#79 取消教學前置步驟）。
/// 相機權限與姿勢辨識同意由拍攝畫面自己處理；腳架教學畫面保留在
/// [Routes.captureOnboarding]，之後可從「我的」進入。
void openCapture(BuildContext context, {String? poseId}) {
  context.push(Routes.captureSessionFor(poseId));
}
