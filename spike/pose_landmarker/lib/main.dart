import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'ui/spike_screen.dart';

/// 姿拍 PoseGo — MediaPipe Pose Landmarker 可行性 spike（issue #10）。
///
/// 量測流程見 docs/AI_SPIKE_PROTOCOL.md。本 app 不儲存、不上傳任何影像。
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  runApp(const PoseSpikeApp());
}

class PoseSpikeApp extends StatelessWidget {
  const PoseSpikeApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'PoseGo Spike',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorSchemeSeed: const Color(0xFF2B6CB0),
        useMaterial3: true,
      ),
      home: const SpikeScreen(),
    );
  }
}
