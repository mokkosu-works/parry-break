import 'package:flutter_test/flutter_test.dart';
import 'package:parry_break/core/core.dart';

import 'helpers.dart';

/// Issue #322: スプリント (90 秒の制限時間でエンドレスのラウンドを順に遊ぶ)。
void main() {
  final mode = SprintMode(endlessContent);

  group('モード', () {
    test('エンドレスの R1, R2 … をボス以外の順に返す', () {
      final numbers = <int>[];
      var r = mode.roundAt(mode.firstRound);
      for (var i = 0; i < 40; i++) {
        numbers.add(r.number);
        r = mode.roundAfter(r);
      }
      expect(numbers.take(12), [1, 2, 3, 4, 5, 6, 7, 8, 9, 11, 12, 13]);
      expect(numbers.any((n) => n % endlessContent.bossEvery == 0), isFalse);
      for (var i = 1; i < numbers.length; i++) {
        expect(numbers[i], greaterThan(numbers[i - 1]));
      }
      for (final r in [mode.roundAt(1), mode.roundAt(12)]) {
        expect(r.content, isA<LayoutContent>());
        expect(
          r.seed,
          endlessContent.round(r.number).seed,
          reason: 'エンドレスと同じ配置・乱数',
        );
      }
      expect(mode.recordKey, 'sprint');
    });

    test('クリアしたラウンドの数は、ボスを数えない', () {
      expect(mode.clearedAt(1), 0);
      expect(mode.clearedAt(9), 8);
      expect(mode.clearedAt(11), 9);
      expect(mode.clearedAt(21), 18);
    });

    test('残り時間は 1:30 の形で、秒は切り上げる', () {
      expect(sprintTimeText(90), '1:30');
      expect(sprintTimeText(89.01), '1:30');
      expect(sprintTimeText(60), '1:00');
      expect(sprintTimeText(9.2), '0:10');
      expect(sprintTimeText(0), '0:00');
      expect(sprintTimeText(-1), '0:00');
    });
  });

  group('時間', () {
    test('はじめは 90 秒・コンボ 0・防壁なしで、開始の帯のあいだは減らない', () {
      final w = testWorld(mode);
      expect(w.sprintTime, 90);
      expect(w.combo, 0);
      expect(w.effects.guardHold, isFalse);
      expect(w.round.number, 1);
      run(w, 0.5);
      expect(w.countdown, greaterThan(0));
      expect(w.sprintTime, 90);
      run(w, 1.5);
      expect(w.sprintTime, closeTo(90 - (2 - w.tuning.countdown), 0.05));
    });

    test('ヒットストップ中 (シミュレーションが進まない間) は減らない', () {
      final w = testWorld(mode);
      run(w, 1.5);
      final left = w.sprintTime;
      final session = Session(w)..advance(0);
      w.hitstop = 0.5;
      session.advance(0.1);
      session.advance(0.2);
      expect(w.sprintTime, left);
      session.pause();
      session.advance(5);
      expect(w.sprintTime, left);
    });

    test('ラウンドをクリアすると +5 秒、90 秒を超えない', () {
      final w = testWorld(mode);
      run(w, 1.5);
      w.sprintTime = 50;
      w.blocks.clear();
      final events = run(w, 0.1);
      expect(events.whereType<RoundCleared>(), hasLength(1));
      expect(w.sprintTime, closeTo(55, 0.1));
      expect(w.phase, WorldPhase.clearing);
      run(w, 3.2);
      expect(w.round.number, 2, reason: 'すぐ次のラウンドへ');
      expect(w.phase, WorldPhase.playing);

      run(w, 1.5);
      w.sprintTime = 88;
      w.blocks.clear();
      run(w, 0.1);
      expect(w.sprintTime, 90);
    });

    test('ボールを落とすと -5 秒で、ゲームオーバーにならずに出し直される', () {
      final w = testWorld(mode);
      run(w, 1.1);
      w.pressAction(w.t);
      run(w, 0.1);
      final before = w.sprintTime;
      w.ball
        ..y = Field.height - 4
        ..vy = 600;
      final events = run(w, 0.5);
      expect(events.whereType<GameOver>(), isEmpty);
      expect(events.whereType<SprintBallLost>(), hasLength(1));
      expect(w.phase, WorldPhase.playing);
      expect(w.sprintTime, closeTo(before - 5 - 0.5, 0.1));
      run(w, 0.8);
      expect(w.ball.lost, isFalse);
      expect(w.ball.attached, isTrue);
      expect(w.phase, WorldPhase.playing);
    });

    test('残り 5 秒以下でボールを落とすと TIME UP で終わる', () {
      final w = testWorld(mode);
      run(w, 1.1);
      w.pressAction(w.t);
      run(w, 0.1);
      w.sprintTime = 4;
      w.ball
        ..y = Field.height - 4
        ..vy = 600;
      final events = run(w, 0.5);
      expect(w.phase, WorldPhase.over);
      expect(w.sprintTime, 0);
      expect(events.whereType<GameOver>().single.reason, 'TIME UP');
    });

    test('0 になったら TIME UP。残り 10 秒からは 1 秒ごとに合図が出る', () {
      final w = testWorld(mode);
      run(w, 1.5);
      w.sprintTime = 10.5;
      final events = run(w, 12, before: autopilot(w));
      expect(w.phase, WorldPhase.over);
      expect(w.overReason, 'TIME UP');
      expect(w.sprintTime, 0);
      final ticks = events.whereType<SprintTick>().map((e) => e.secondsLeft);
      expect(ticks.toList(), [9, 8, 7, 6, 5, 4, 3, 2, 1]);
      expect(events.whereType<GameOver>(), hasLength(1));
    });

    test('RETRY (start し直し) で 90 秒・R1 に戻る', () {
      final w = testWorld(mode);
      run(w, 3);
      w.sprintTime = 3;
      w.start();
      expect(w.sprintTime, 90);
      expect(w.round.number, 1);
    });
  });

  test('エンドレス・ステージのミスは今までどおりゲームオーバー', () {
    final w = testWorld(endlessMode);
    expect(w.sprintTime, 0);
    run(w, 1.1);
    w.pressAction(w.t);
    run(w, 0.1);
    w.ball
      ..y = Field.height - 4
      ..vy = 600;
    run(w, 0.5);
    expect(w.phase, WorldPhase.over);
    expect(w.overReason, 'BALL LOST');
  });
}
