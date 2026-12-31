import 'package:flutter_test/flutter_test.dart';
import 'package:parry_break/core/core.dart';
import 'package:parry_break/render/fx.dart';

import '../core/helpers.dart';

void main() {
  group('missGap', () {
    test('パドルの左に落ちたら左端から、右に落ちたら右端からの距離を返す', () {
      expect(missGap(100, 300, 120), 140); // 左端 240
      expect(missGap(500, 300, 120), 140); // 右端 360
    });
    test('パドルの真下 (端の内側・端ちょうど) は距離なし', () {
      expect(missGap(300, 300, 120), isNull);
      expect(missGap(240, 300, 120), isNull);
      expect(missGap(360, 300, 120), isNull);
    });
  });

  group('FxState の目印', () {
    // ボールを出さずにパドルを端に置き、落とす
    FxState dropBall(World w) {
      final fx = FxState(w);
      w.input.useTarget = true;
      for (var i = 0; i < 60 * 120 && w.phase == WorldPhase.playing; i++) {
        // パドルをボールの反対側へ逃がす
        w.input.targetX = w.ball.x < Field.width / 2 ? Field.width - 60 : 60;
        if (w.ball.attached) w.pressAction(w.t); // ボールを出す
        w.step(World.dt);
        w.drainEvents().forEach(fx.handle);
        fx.step(World.dt);
      }
      return fx;
    }

    test('エンドレスでボールを落とすと目印が出て、reset で消える', () {
      final w = testWorld(endlessMode);
      final fx = dropBall(w);
      expect(w.overReason, 'BALL LOST');
      final m = fx.miss;
      expect(m, isNotNull);
      expect(m!.x, inInclusiveRange(0, Field.width));
      fx.reset();
      expect(fx.miss, isNull);
    });

    test('ブロックが下まで来たゲームオーバーでは目印を出さない', () {
      final w = testWorld(endlessMode);
      final fx = FxState(w);
      fx.handle(
        GameOver(reason: 'BLOCKS BREACHED', score: 0, round: 1, stats: w.stats),
      );
      expect(fx.miss, isNull);
    });
  });
}
