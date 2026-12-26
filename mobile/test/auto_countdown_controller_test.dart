import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posego/features/capture/auto_countdown_controller.dart';

const _stable = Duration(seconds: 2);
const _grace = Duration(milliseconds: 400);
const _ms = Duration(milliseconds: 100);

void main() {
  late int starts;
  late int cancels;

  AutoCountdownController make({
    bool enabled = true,
    AutoCountdownTuning tuning = const AutoCountdownTuning(),
  }) {
    starts = 0;
    cancels = 0;
    return AutoCountdownController(
      tuning: tuning,
      onStart: () => starts++,
      onCancel: () => cancels++,
    )..enabled = enabled;
  }

  void ready(AutoCountdownController c, {bool achieved = true}) =>
      c.update(unavailable: null, achieved: achieved);

  test('預設參數：穩定 2 秒', () {
    expect(const AutoCountdownTuning().stableDuration, _stable);
  });

  test('達標持續滿穩定秒數才觸發，未滿不觸發', () {
    fakeAsync((async) {
      final c = make();
      ready(c);
      expect(c.phase, AutoCountdownPhase.stabilizing);
      async.elapse(_stable - _ms);
      expect(starts, 0);
      async.elapse(_ms);
      expect(starts, 1);
      expect(c.phase, AutoCountdownPhase.counting);
      c.dispose();
    });
  });

  test('穩定秒數可設定', () {
    fakeAsync((async) {
      final c = make(
        tuning: const AutoCountdownTuning(
          stableDuration: Duration(milliseconds: 500),
        ),
      );
      ready(c);
      async.elapse(const Duration(milliseconds: 499));
      expect(starts, 0);
      async.elapse(const Duration(milliseconds: 1));
      expect(starts, 1);
      c.dispose();
    });
  });

  test('短暫偏離會重算穩定時間，不會觸發', () {
    fakeAsync((async) {
      final c = make();
      ready(c);
      async.elapse(const Duration(milliseconds: 1500));
      ready(c, achieved: false);
      expect(c.phase, AutoCountdownPhase.waiting);
      async.elapse(const Duration(milliseconds: 200));
      ready(c);
      // 從第一次達標算起已過 1.7 秒，但要從重新達標再數滿 2 秒。
      async.elapse(const Duration(milliseconds: 1900));
      expect(starts, 0);
      async.elapse(const Duration(milliseconds: 100));
      expect(starts, 1);
      c.dispose();
    });
  });

  test('重複回報達標不會重設計時', () {
    fakeAsync((async) {
      final c = make();
      ready(c);
      async.elapse(const Duration(seconds: 1));
      ready(c);
      async.elapse(const Duration(seconds: 1));
      expect(starts, 1);
      c.dispose();
    });
  });

  test('倒數中偏離超過寬限時間：取消並留下原因', () {
    fakeAsync((async) {
      final c = make();
      ready(c);
      async.elapse(_stable);
      expect(starts, 1);

      ready(c, achieved: false);
      async.elapse(_grace - _ms);
      expect(cancels, 0);
      async.elapse(_ms);
      expect(cancels, 1);
      expect(c.notice, AutoCountdownNotice.deviated);
      expect(c.phase, AutoCountdownPhase.waiting);
      c.dispose();
    });
  });

  test('倒數中的短暫偏離（在寬限內回來）不取消', () {
    fakeAsync((async) {
      final c = make();
      ready(c);
      async.elapse(_stable);
      ready(c, achieved: false);
      async.elapse(const Duration(milliseconds: 200));
      ready(c);
      async.elapse(const Duration(seconds: 2));
      expect(cancels, 0);
      expect(c.notice, isNull);
      expect(c.phase, AutoCountdownPhase.counting);
      c.dispose();
    });
  });

  test('取消原因過一陣子自動消失，取消後回到姿勢再穩定可重新觸發', () {
    fakeAsync((async) {
      final c = make();
      ready(c);
      async.elapse(_stable);
      ready(c, achieved: false);
      async.elapse(_grace);
      expect(c.notice, isNotNull);
      async.elapse(const AutoCountdownTuning().noticeDuration);
      expect(c.notice, isNull);

      ready(c);
      async.elapse(_stable);
      expect(starts, 2);
      c.dispose();
    });
  });

  test('關閉開關：不觸發；倒數中關閉會取消（不留偏離原因）', () {
    fakeAsync((async) {
      final c = make(enabled: false);
      ready(c);
      async.elapse(const Duration(seconds: 10));
      expect(starts, 0);
      expect(c.phase, AutoCountdownPhase.off);

      c.enabled = true;
      async.elapse(_stable);
      expect(starts, 1);

      c.enabled = false;
      expect(cancels, 1);
      expect(c.notice, isNull);
      expect(c.phase, AutoCountdownPhase.off);
      c.dispose();
    });
  });

  test('穩定計時中關閉開關：不會觸發', () {
    fakeAsync((async) {
      final c = make();
      ready(c);
      async.elapse(const Duration(seconds: 1));
      c.enabled = false;
      async.elapse(const Duration(seconds: 5));
      expect(starts, 0);
      c.dispose();
    });
  });

  test('AI 暫停：停用、不觸發；倒數中暫停會取消並說明', () {
    fakeAsync((async) {
      final c = make();
      c.update(
        unavailable: AutoCountdownUnavailable.coachPaused,
        achieved: true,
      );
      expect(c.phase, AutoCountdownPhase.unavailable);
      expect(c.unavailable, AutoCountdownUnavailable.coachPaused);
      async.elapse(const Duration(seconds: 10));
      expect(starts, 0);

      ready(c);
      async.elapse(_stable);
      expect(starts, 1);
      c.update(
        unavailable: AutoCountdownUnavailable.coachPaused,
        achieved: true,
      );
      expect(cancels, 1);
      expect(c.notice, AutoCountdownNotice.coachUnavailable);
      expect(c.phase, AutoCountdownPhase.unavailable);
      c.dispose();
    });
  });

  test('姿勢未審核：停用並說明原因', () {
    final c = make();
    c.update(
      unavailable: AutoCountdownUnavailable.notCoachable,
      achieved: false,
    );
    expect(c.phase, AutoCountdownPhase.unavailable);
    expect(c.unavailable, AutoCountdownUnavailable.notCoachable);
    c.dispose();
  });

  test('穩定計時中 AI 暫停：不會觸發', () {
    fakeAsync((async) {
      final c = make();
      ready(c);
      async.elapse(const Duration(seconds: 1));
      c.update(
        unavailable: AutoCountdownUnavailable.coachPaused,
        achieved: true,
      );
      async.elapse(const Duration(seconds: 5));
      expect(starts, 0);
      c.dispose();
    });
  });

  test('拍完後姿勢要先離開再回來才會再觸發', () {
    fakeAsync((async) {
      final c = make();
      ready(c);
      async.elapse(_stable);
      expect(starts, 1);
      c.countdownEnded();
      expect(c.phase, AutoCountdownPhase.waiting);
      async.elapse(const Duration(seconds: 10));
      expect(starts, 1);

      ready(c, achieved: false);
      ready(c);
      async.elapse(_stable);
      expect(starts, 2);
      c.dispose();
    });
  });

  test('使用者自己取消自動倒數：不會立刻又重新開始', () {
    fakeAsync((async) {
      final c = make();
      ready(c);
      async.elapse(_stable);
      c.countdownEnded();
      async.elapse(const Duration(seconds: 10));
      expect(starts, 1);
      expect(cancels, 0);
      c.dispose();
    });
  });

  test('不是自動啟動的倒數結束，不影響狀態', () {
    fakeAsync((async) {
      final c = make();
      ready(c);
      async.elapse(const Duration(seconds: 1));
      c.countdownEnded();
      async.elapse(const Duration(seconds: 1));
      expect(starts, 1);
      c.dispose();
    });
  });
}
