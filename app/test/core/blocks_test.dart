// Issue #136: ブロックごとの挙動・ロックオンレーザー・ボスの時間切れ (design.md 5章・7章)
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:parry_break/core/blocks/blink.dart';
import 'package:parry_break/core/blocks/fuse.dart';
import 'package:parry_break/core/core.dart';

import 'helpers.dart';

/// カウントダウンを終えた World (ボールはパドルに付いたまま)。
World ready(List<String> rows) {
  final w = testWorld(SingleRoundMode(rows));
  run(w, 1.1);
  return w;
}

Block cell(World w, int row, int col) => w.blocks.firstWhere(
  (b) =>
      b.x == Field.gridX0 + col * Field.cellW &&
      b.y == Field.gridY0 + row * Field.cellH,
);

/// [b] の下から、ボール [ball] を真上へ飛ばす ([dx] は中心からの横のずれ)。
void aimUp(World w, Ball ball, Block b, {double dx = 0}) {
  ball
    ..attached = false
    ..x = b.x + w.form.ox + b.w / 2 + dx
    ..y = b.y + w.form.oy + b.h + Field.ballR + 12
    ..vx = 0
    ..vy = -ball.speed;
}

/// [b] に何かが起きる (壊れる・ダメージ・弾かれる) まで 1 ステップずつ進め、そこまでのイベントを返す。
List<GameEvent> untilHit(World w, Block b, {int limit = 30}) {
  final events = <GameEvent>[];
  bool hit(GameEvent e) => switch (e) {
    BlockDestroyed(:final block) ||
    BlockDamaged(:final block) ||
    BlockDeflected(:final block) => identical(block, b),
    _ => false,
  };
  for (var i = 0; i < limit && !events.any(hit); i++) {
    w.step(World.dt);
    events.addAll(w.drainEvents());
  }
  expect(events.any(hit), isTrue, reason: 'ブロックに当たらなかった');
  return events;
}

/// ボールの向きが真下から何度ずれているか。
double degFromDown(Ball b) => (math.atan2(b.vx, b.vy) / deg).abs();

void main() {
  resonanceTests();
  blinkTests();
  ampTests();
  fuseTests();
  group('反射ブロック', () {
    (double, double) reflect() {
      final w = ready(['......R......N']);
      final r = cell(w, 0, 6);
      aimUp(w, w.ball, r);
      final events = untilHit(w, r);
      expect(events.whereType<BlockDamaged>().single.block, same(r));
      expect(r.hp, 2);
      return (w.ball.vx, w.ball.vy);
    }

    test('当たると角度が 25〜45° ずれる', () {
      final (vx, vy) = reflect();
      expect(vy, greaterThan(0)); // 跳ね返って下へ
      final a = (math.atan2(vx, vy) / deg).abs();
      expect(a, inInclusiveRange(25 - 1e-6, 45 + 1e-6));
    });

    test('同じラウンドなら毎回同じ角度になる (シード固定)', () {
      expect(reflect(), reflect());
    });

    test('分身弾は角度がずれず、乱数を引かない', () {
      final w = ready(['......R......N']);
      final r = cell(w, 0, 6);
      final f = Ball(x: 0, y: 0, speed: w.targetSpeed, phantom: true, life: 5);
      w.phantoms.add(f);
      aimUp(w, f, r);
      untilHit(w, r);
      expect(f.vy, greaterThan(0));
      expect(f.vx, closeTo(0, 1e-9)); // そのまま跳ね返る
      // ラウンドの乱数はまだ 1 つも引かれていない
      expect(w.rng.next(), Mulberry32(w.round.seed).next());
    });
  });

  group('磁力ブロック', () {
    /// 磁力ブロックの中心から右へ [dist] px の位置を真下へ進むボールの、1 ステップ後の vx。
    double pullAt(double dist) {
      final w = ready(['......M......N']);
      final m = cell(w, 0, 6);
      final cx = m.x + w.form.ox + m.w / 2, cy = m.y + w.form.oy + m.h / 2;
      w.ball
        ..attached = false
        ..x = cx + dist
        ..y = cy
        ..vx = 0
        ..vy = w.ball.speed;
      w.step(World.dt);
      return w.ball.vx;
    }

    test('半径 140px 内のボールは引き寄せられる', () {
      expect(pullAt(100), lessThan(0));
      expect(pullAt(139), lessThan(0));
    });

    test('半径の外では曲がらない', () {
      expect(pullAt(141), 0);
      expect(pullAt(200), 0);
    });
  });

  group('鏡面ブロック', () {
    test('通常のボールでははじかれ、壊れない', () {
      final w = ready(['......X......N']);
      final x = cell(w, 0, 6);
      aimUp(w, w.ball, x);
      final events = untilHit(w, x);
      expect(events.whereType<BlockDeflected>(), hasLength(1));
      expect(x.removed, isFalse);
      expect(w.ball.vy, greaterThan(0));
    });

    test('貫通弾で壊れる', () {
      final w = ready(['......X......N']);
      final x = cell(w, 0, 6);
      aimUp(w, w.ball, x);
      w.ball.pierce = 1;
      untilHit(w, x);
      expect(x.removed, isTrue);
    });

    test('ブレイカーの衝撃波で壊れる', () {
      final w = ready(['......X......N']);
      final x = cell(w, 0, 6);
      aimUp(w, w.ball, x);
      w.ball.breaker = true;
      final events = untilHit(w, x);
      expect(events.whereType<BreakerTriggered>(), hasLength(1));
      expect(x.removed, isTrue);
      expect(
        events.whereType<BlockDestroyed>().single.cause,
        DestroyCause.blast,
      );
    });

    test('FEVER TIME 中のボールで壊れる', () {
      final w = ready(['......X......N']);
      w.addCombo(w.tuning.odCombo);
      expect(w.od, isTrue);
      final x = cell(w, 0, 6);
      aimUp(w, w.ball, x);
      untilHit(w, x);
      expect(x.removed, isTrue);
    });

    test('爆薬の爆風では壊れない', () {
      final w = ready(['BX...........N']);
      w.destroyBlock(cell(w, 0, 0), DestroyCause.ball);
      expect(run(w, 0.3).whereType<BlastExploded>(), hasLength(1));
      expect(cell(w, 0, 1).removed, isFalse);
    });

    test('撃ち返し弾をパドルへ跳ね返す (敵弾に戻る)', () {
      final w = ready(['......X......N']);
      final x = cell(w, 0, 6);
      w.fireBullet(
        x.x + w.form.ox + x.w / 2 - 100,
        x.y + w.form.oy + x.h + 40,
        -math.pi / 2,
        600,
      );
      final u = w.bullets.single..hostile = false;
      u.x = x.x + w.form.ox + x.w / 2;
      final events = run(w, 0.1);
      expect(events.whereType<BulletMirrored>(), hasLength(1));
      expect(w.bullets, contains(u)); // 弾は消えない
      expect(u.hostile, isTrue);
      expect(u.vy, greaterThan(0));
      // パドルの方へ向かう
      final toPaddle = math.atan2(Field.paddleY - u.y, w.paddle.x - u.x);
      expect(math.atan2(u.vy, u.vx), closeTo(toPaddle, 0.05));
      expect(x.removed, isFalse);
    });

    test('全消しに数えない (鏡面が残っていてもクリアになる)', () {
      final w = ready(['......X......N']);
      w.destroyBlock(cell(w, 0, 13), DestroyCause.ball);
      final events = run(w, World.dt);
      expect(events.whereType<RoundCleared>(), hasLength(1));
      expect(
        events.whereType<RoundCleared>().single.remaining.map((b) => b.type),
        ['X'],
      );
    });
  });

  group('破壊不可ブロック', () {
    test('貫通弾でははじかれて壊れず、貫通回数も減らない', () {
      final w = ready(['......#......N']);
      final b = cell(w, 0, 6);
      aimUp(w, w.ball, b);
      w.ball.pierce = 2;
      final events = untilHit(w, b);
      expect(events.whereType<BlockDeflected>(), hasLength(1));
      expect(b.removed, isFalse);
      expect(w.ball.pierce, 2);
      expect(w.ball.vy, greaterThan(0));
    });

    test('爆風では壊れない', () {
      final w = ready(['B#...........N']);
      w.destroyBlock(cell(w, 0, 0), DestroyCause.ball);
      expect(run(w, 0.3).whereType<BlastExploded>(), hasLength(1));
      expect(cell(w, 0, 1).removed, isFalse);
    });

    test('FEVER TIME 中のボールでは壊れて貫通する', () {
      final w = ready(['......#......N']);
      w.addCombo(w.tuning.odCombo);
      final b = cell(w, 0, 6);
      aimUp(w, w.ball, b);
      untilHit(w, b);
      expect(b.removed, isTrue);
      expect(w.ball.vy, lessThan(0)); // 貫通して上へ進む
    });

    test('FEVER TIME 中の爆風では壊れる', () {
      final w = ready(['B#...........N']);
      w.addCombo(w.tuning.odCombo);
      final wall = cell(w, 0, 1);
      w.destroyBlock(cell(w, 0, 0), DestroyCause.ball);
      run(w, 0.3);
      expect(wall.removed, isTrue);
    });
  });

  group('分裂ブロック', () {
    test('壊すと子ブロック 3 個が下に落ちる', () {
      final w = ready(['......S......N']);
      final s = cell(w, 0, 6);
      w.destroyBlock(s, DestroyCause.ball);
      final kids = w.blocks.where((b) => b.type == 's').toList();
      expect(kids, hasLength(3));
      run(w, 0.5);
      final drops = [for (final k in kids) k.y - (s.y + 6)]..sort();
      expect(drops, [closeTo(34, 1e-6), closeTo(44, 1e-6), closeTo(44, 1e-6)]);
      for (final k in kids) {
        expect(k.fall, 0);
      }
    });

    test('子ブロックは崩落の支えに含まない', () {
      // 要石 → 分裂 → 通常ブロック、と縦につながった塊
      final w = ready(const [
        '......K......N',
        '......S.......',
        '......N.......',
      ]);
      final s = cell(w, 1, 6), n = cell(w, 2, 6);
      expect(n.supported, isTrue);
      w.destroyBlock(s, DestroyCause.ball);
      final kids = w.blocks.where((b) => b.type == 's').toList();
      expect(kids, hasLength(3));
      final events = run(w, World.dt);
      // 子ブロックが間にあっても、下の通常ブロックは支えを失って崩れる
      expect(events.whereType<CollapseStarted>().single.count, 1);
      expect(n.removed, isTrue);
      expect(kids.every((k) => !k.removed && !k.supported), isTrue);
    });
  });

  group('爆薬', () {
    test('0.07 秒後に半径 84px を爆破し、破片を 3 発出す', () {
      final w = ready(['......B......N']);
      final b = cell(w, 0, 6);
      final c = w.blockCenter(b);
      w.destroyBlock(b, DestroyCause.ball);
      w.drainEvents();
      var steps = 0;
      BlastExploded? e;
      while (e == null && steps < 20) {
        w.step(World.dt);
        steps++;
        e = w.drainEvents().whereType<BlastExploded>().firstOrNull;
      }
      // 0.07 秒 = 4.2 ステップ: 5 ステップ目に爆発する
      expect(steps, 5);
      expect(e!.r, 84);
      expect(e.kind, BlastKind.bomb);
      expect(e.x, closeTo(c.x, 1e-6));
      expect(e.y, closeTo(c.y, 1e-6));
      final shrapnel = w.bullets
          .where((u) => u.kind == BulletKind.shrapnel)
          .toList();
      expect(shrapnel, hasLength(3));
      expect(shrapnel.every((u) => u.hostile && u.vy > 0), isTrue);
    });

    test('誘爆の連鎖の何発目かが chainIndex で出て、間を空けると 0 に戻る', () {
      final w = ready(['BBBB....B....N']);
      List<int> idx() => run(
        w,
        0.6,
      ).whereType<BlastExploded>().map((e) => e.chainIndex).toList();
      w.destroyBlock(cell(w, 0, 0), DestroyCause.ball);
      expect(idx(), [0, 1, 2, 3]);
      run(w, 1.0); // 0.7 秒途切れる
      w.destroyBlock(cell(w, 0, 8), DestroyCause.ball);
      expect(idx(), [0]);
    });

    test('範囲内の爆薬は誘爆し、範囲外の爆薬は誘爆しない', () {
      final chain = ready(['BB...........N']);
      chain.destroyBlock(cell(chain, 0, 0), DestroyCause.ball);
      expect(run(chain, 0.5).whereType<BlastExploded>(), hasLength(2));

      // 中心から 120px 先のブロック (近い辺までは 90px) には届かない
      final apart = ready(['B.B..........N']);
      apart.destroyBlock(cell(apart, 0, 0), DestroyCause.ball);
      expect(run(apart, 0.5).whereType<BlastExploded>(), hasLength(1));
      expect(cell(apart, 0, 2).removed, isFalse);
    });

    test('反射・磁力ブロックには 2 ダメージ', () {
      final w = ready(['RBM..........N']);
      final r = cell(w, 0, 0), m = cell(w, 0, 2);
      w.destroyBlock(cell(w, 0, 1), DestroyCause.ball);
      run(w, 0.3);
      expect(r.hp, 1);
      expect(m.hp, 1);
      expect(r.removed || m.removed, isFalse);
    });
  });

  group('要石', () {
    test('通常のボールでは 3 回で壊れる', () {
      final w = ready(['......K......N']);
      final k = cell(w, 0, 6);
      for (var i = 0; i < 2; i++) {
        aimUp(w, w.ball, k);
        untilHit(w, k);
        expect(k.removed, isFalse);
      }
      expect(k.hp, 1);
      aimUp(w, w.ball, k);
      final events = untilHit(w, k);
      expect(k.removed, isTrue);
      expect(events.whereType<KeystoneBroken>(), hasLength(1));
    });

    test('貫通弾では 1 回で壊れる', () {
      final w = ready(['......K......N']);
      final k = cell(w, 0, 6);
      aimUp(w, w.ball, k);
      w.ball.pierce = 1;
      untilHit(w, k);
      expect(k.removed, isTrue);
    });

    test('爆風では 1 回で壊れる', () {
      final w = ready(['BK...........N']);
      final k = cell(w, 0, 1);
      w.destroyBlock(cell(w, 0, 0), DestroyCause.ball);
      run(w, 0.3);
      expect(k.removed, isTrue);
    });
  });

  group('ブレイカー', () {
    test('次に当たったブロックで半径 120px の衝撃波が出て、鏡面も壊す', () {
      // 当てるのは 6 列目。7 列目の鏡面 (近い辺まで 30px) と 8 列目 (90px) は範囲内、
      // 9 列目 (150px) は範囲外
      final w = ready(['......NXNN...N']);
      final target = cell(w, 0, 6), mirror = cell(w, 0, 7);
      aimUp(w, w.ball, target);
      w.ball.breaker = true;
      final events = untilHit(w, target);
      expect(w.ball.breaker, isFalse);
      final e = events.whereType<BlastExploded>().single;
      expect(e.kind, BlastKind.breaker);
      expect(e.r, 120);
      expect(target.removed, isTrue);
      expect(mirror.removed, isTrue); // 鏡面
      expect(
        w.blocks.any((b) => b.x == Field.gridX0 + 8 * Field.cellW),
        isFalse,
      );
      expect(
        w.blocks.any((b) => b.x == Field.gridX0 + 9 * Field.cellW),
        isTrue,
      );
    });

    test('ボスのコアに 2 ダメージ', () {
      final w = World(mode: endlessMode)..start(fromRound: 10);
      w.sync.identity();
      run(w, 1.1);
      final core = w.blocks.firstWhere((b) => b.type == bossCoreId);
      final hp = core.hp;
      final ball = w.ball;
      aimUp(w, ball, core);
      ball
        ..pierce = 0
        ..breaker = true;
      final events = <GameEvent>[];
      for (
        var k = 0;
        k < 60 && !events.any((e) => e is BreakerTriggered);
        k++
      ) {
        ball.x = core.x + w.form.ox + core.w / 2; // 揺れに合わせて真下を保つ
        w.step(World.dt);
        events.addAll(w.drainEvents());
      }
      expect(events.whereType<CoreDamaged>().map((e) => e.amount), [2]);
      expect(core.hp, hp - 2);
    });
  });

  group('ロックオンレーザー', () {
    /// パドルから [dx] だけ横にレーザーを撃ち、[seconds] 秒進めたイベント。
    (World, List<GameEvent>) laser(
      double dx, {
      double seconds = 1.3,
      void Function(World w)? before,
    }) {
      final w = ready(['N............N']);
      // ボールは上へ飛ばしておく (押してもボールの発射にならないように)
      w.ball
        ..attached = false
        ..x = 40
        ..y = 300
        ..vx = 0
        ..vy = -w.ball.speed;
      w.fireLaser(w.paddle.x + dx);
      final t0 = w.t;
      final events = <GameEvent>[...w.drainEvents()];
      final n = (seconds / World.dt).round();
      for (var i = 0; i < n; i++) {
        before?.call(w);
        w.step(World.dt);
        final es = w.drainEvents();
        for (final e in es) {
          if (e is LaserFired || e is PlayerHurt) {
            // 照射と被弾は予兆の 0.85 秒が過ぎたステップで起きる
            expect(
              w.t - t0,
              inInclusiveRange(0.85 - 1e-9, 0.85 + World.dt + 1e-9),
            );
          }
        }
        events.addAll(es);
      }
      return (w, events);
    }

    test('予兆 0.85 秒の後に照射し、範囲内のパドルが被弾する', () {
      final (_, events) = laser(0);
      expect(events.whereType<LaserWarned>(), hasLength(1));
      expect(events.whereType<LaserFired>(), hasLength(1));
      expect(events.whereType<PlayerHurt>(), hasLength(1));
    });

    test('範囲 (中心から 74px 未満) の外なら被弾しない', () {
      expect(laser(73).$2.whereType<PlayerHurt>(), hasLength(1));
      expect(laser(74).$2.whereType<PlayerHurt>(), isEmpty);
    });

    test('パリィでは防げない', () {
      var pressed = false;
      final (w, events) = laser(
        0,
        before: (w) {
          if (!pressed &&
              w.lasers.isNotEmpty &&
              w.lasers.single.t >= 0.85 - 0.04) {
            w.pressAction(w.t);
            pressed = true;
          }
        },
      );
      expect(pressed, isTrue);
      expect(events.whereType<ParrySucceeded>(), isEmpty);
      expect(events.whereType<PlayerHurt>(), hasLength(1));
      expect(w.stats.hurt, 1);
    });

    test('無敵中は当たらない', () {
      final (w, events) = laser(
        0,
        before: (w) {
          if (w.paddle.invuln <= 0 && w.stats.hurt == 0) w.paddle.invuln = 2;
        },
      );
      expect(events.whereType<LaserFired>(), hasLength(1));
      expect(events.whereType<PlayerHurt>(), isEmpty);
      expect(w.stats.hurt, 0);
    });
  });

  group('ボスの時間切れ', () {
    test('残り時間が 0 で要塞が急降下し、TIME OVER でゲームオーバーになる。急降下中は砲台が撃たない', () {
      final w = World(mode: endlessMode)..start(fromRound: 10);
      run(w, 1.1);
      final boss = w.boss!..time = 0.1;
      final events = <GameEvent>[];
      while (!events.any((e) => e is BossTimeOver)) {
        expect(w.t, lessThan(10), reason: '時間切れにならない');
        w.step(World.dt);
        events.addAll(w.drainEvents());
      }
      expect(boss.plunge, isTrue);
      expect(boss.time, 0);
      final before = Set<Bullet>.identity()..addAll(w.bullets);
      final lasers = w.lasers.length;
      var oy = w.form.oy;
      final after = <GameEvent>[];
      while (w.phase == WorldPhase.playing) {
        expect(w.t, lessThan(20), reason: 'ゲームオーバーにならない');
        w.step(World.dt);
        after.addAll(w.drainEvents());
        if (w.phase == WorldPhase.playing) {
          expect(w.form.oy - oy, closeTo(520 * World.dt, 1e-6)); // 急降下
          oy = w.form.oy;
        }
        // 新しい敵弾・レーザーが出ない
        expect(w.bullets.where((u) => !before.contains(u)), isEmpty);
        expect(w.lasers.length, lessThanOrEqualTo(lasers));
      }
      expect(after.whereType<GameOver>().single.reason, 'TIME OVER');
      expect(w.overReason, 'TIME OVER');
    });
  });

  test('ブロックがデッドラインに届くと BLOCKS BREACHED でゲームオーバーになる', () {
    final w = ready(['......N......N']);
    final b = cell(w, 0, 6);
    // 下端がデッドラインの 1px 上に来るまで下ろす
    w.form.oy = Field.warnY - 1 - (b.y + b.h);
    final events = <GameEvent>[];
    var bottom = 0.0;
    while (w.phase == WorldPhase.playing) {
      expect(w.t, lessThan(5));
      bottom = b.y + w.form.oy + b.h;
      w.step(World.dt);
      events.addAll(w.drainEvents());
      if (w.phase == WorldPhase.playing) expect(bottom, lessThan(Field.warnY));
    }
    expect(w.lowest, greaterThanOrEqualTo(Field.warnY));
    expect(events.whereType<GameOver>().single.reason, 'BLOCKS BREACHED');
  });
}

// Issue #304: 共鳴ブロック (ボールは効かず、撃ち返した弾・爆風・貫通・FEVER TIME で壊れる)
void resonanceTests() {
  group('共鳴ブロック', () {
    test('ボールが当たっても HP は減らず、跳ね返って波紋が出る', () {
      final w = ready(['......Q......N']);
      final q = cell(w, 0, 6);
      expect(q.hp, 2);
      aimUp(w, w.ball, q);
      final events = untilHit(w, q);
      expect(events.whereType<BlockDeflected>(), hasLength(1));
      expect(q.hp, 2);
      expect(q.removed, isFalse);
      expect(q.ripple, greaterThan(0));
      expect(w.ball.vy, greaterThan(0));
    });

    test('撃ち返した弾で壊れる (撃ち返しボーナスが乗る)', () {
      final w = ready(['......Q......N']);
      final q = cell(w, 0, 6);
      w.fireBullet(
        q.x + w.form.ox + q.w / 2,
        q.y + w.form.oy + q.h + 40,
        -math.pi / 2,
        600,
      );
      w.bullets.single.hostile = false;
      final events = run(w, 0.1);
      expect(q.removed, isTrue);
      expect(
        events.whereType<BlockDestroyed>().single.cause,
        DestroyCause.bullet,
      );
    });

    test('爆風で壊れる', () {
      final w = ready(['BQ...........N']);
      final q = cell(w, 0, 1);
      w.destroyBlock(cell(w, 0, 0), DestroyCause.ball);
      run(w, 0.3);
      expect(q.removed, isTrue);
    });

    test('FEVER TIME 中のボールで壊れる', () {
      final w = ready(['......Q......N']);
      w.addCombo(w.tuning.odCombo);
      final q = cell(w, 0, 6);
      aimUp(w, w.ball, q);
      untilHit(w, q);
      expect(q.removed, isTrue);
    });

    test('貫通弾のボールで壊れて、貫通する', () {
      final w = ready(['......Q......N']);
      final q = cell(w, 0, 6);
      w.ball.pierce = 1;
      aimUp(w, w.ball, q);
      untilHit(w, q);
      expect(q.removed, isTrue);
      expect(w.ball.vy, lessThan(0));
    });

    test('全消しに数える (残っているとクリアにならない)', () {
      final w = ready(['......Q......N']);
      w.destroyBlock(cell(w, 0, 13), DestroyCause.ball);
      final events = run(w, World.dt);
      expect(events.whereType<RoundCleared>(), isEmpty);
    });
  });
}

// Issue #316: 明滅ブロック (2.0 秒ごとに実体あり/なしが入れ替わる。実体なしは素通りで、撃ち返した弾だけ壊せる)
void blinkTests() {
  BlinkBlock beh(Block b) => b.behavior as BlinkBlock;
  group('明滅ブロック', () {
    test('2.0 秒の境界で実体あり/なしが入れ替わる。l は逆位相', () {
      final w = ready(['......L.....l.']);
      final a = cell(w, 0, 6), b = cell(w, 0, 12);
      a.blinkT = 0;
      b.blinkT = 0;
      expect(beh(a).isSolid(a), isTrue);
      expect(beh(b).isSolid(b), isFalse);
      a.blinkT = 1.99;
      expect(beh(a).isSolid(a), isTrue);
      a.blinkT = 2.0;
      expect(beh(a).isSolid(a), isFalse);
      a.blinkT = 3.99;
      expect(beh(a).isSolid(a), isFalse);
      a.blinkT = 4.0;
      expect(beh(a).isSolid(a), isTrue);
      b.blinkT = 2.0;
      expect(beh(b).isSolid(b), isTrue);
    });

    test('入れ替わる 0.5 秒前から予告する', () {
      final w = ready(['......L.......']);
      final b = cell(w, 0, 6);
      b.blinkT = 1.4;
      expect(beh(b).isWarning(b), isFalse);
      b.blinkT = 1.6;
      expect(beh(b).isWarning(b), isTrue);
      b.blinkT = 2.1;
      expect(beh(b).isWarning(b), isFalse);
      b.blinkT = 3.6;
      expect(beh(b).isWarning(b), isTrue);
    });

    test('時間はステップで進み、同じ入力なら同じ結果になる', () {
      List<bool> trace() {
        final w = ready(['......L.....l.N']);
        final b = cell(w, 0, 6);
        final out = <bool>[];
        for (var k = 0; k < 600; k++) {
          w.step(World.dt);
          out.add(beh(b).isSolid(b));
        }
        return out;
      }

      final x = trace();
      expect(x, trace());
      expect(x.contains(true) && x.contains(false), isTrue);
    });

    test('実体ありなら、ボールで壊れる (100 点)', () {
      final w = ready(['......L......N']);
      final b = cell(w, 0, 6);
      aimUp(w, w.ball, b);
      final s0 = w.score;
      untilHit(w, b);
      expect(b.removed, isTrue);
      expect(w.score - s0, 100 * w.mult);
    });

    test('実体なしの間は、ボールが素通りして壊れない・跳ね返らない', () {
      final w = ready(['......l......N']);
      final b = cell(w, 0, 6);
      aimUp(w, w.ball, b);
      final events = <GameEvent>[];
      var through = false;
      for (var k = 0; k < 60 && beh(b).isSolid(b) == false; k++) {
        w.step(World.dt);
        events.addAll(w.drainEvents());
        if (w.ball.y < b.y + w.form.oy) through = true;
      }
      expect(through, isTrue, reason: 'ボールがブロックの上まで抜けた');
      expect(b.removed, isFalse);
      expect(b.hp, 1);
      expect(events.whereType<BlockDeflected>(), isEmpty);
    });

    test('実体なしのブロックは、貫通弾・爆風・SHOT でも壊れない', () {
      final w = ready(['Bl...........N']);
      final l = cell(w, 0, 1);
      w.destroyBlock(cell(w, 0, 0), DestroyCause.ball);
      run(w, 0.3);
      expect(l.removed, isFalse);
      expect(beh(l).onShot(w, l), isFalse);
      expect(l.removed, isFalse);
    });

    test('実体ありなら、爆風でも壊れる', () {
      final w = ready(['BL...........N']);
      final l = cell(w, 0, 1);
      w.destroyBlock(cell(w, 0, 0), DestroyCause.ball);
      run(w, 0.3);
      expect(l.removed, isTrue);
    });

    test('実体なしでも、撃ち返した弾で壊れて 200 点入る', () {
      final w = ready(['......l......N']);
      final b = cell(w, 0, 6);
      expect(beh(b).isSolid(b), isFalse);
      final s0 = w.score;
      w.fireBullet(
        b.x + w.form.ox + b.w / 2,
        b.y + w.form.oy + b.h + 40,
        -math.pi / 2,
        600,
      );
      w.bullets.single.hostile = false;
      final events = run(w, 0.1);
      expect(b.removed, isTrue);
      expect(
        events.whereType<BlockDestroyed>().single.cause,
        DestroyCause.bullet,
      );
      expect(w.score - s0, 200 * w.mult);
    });

    test('全消しに数える (残っているとクリアにならない)', () {
      final w = ready(['......l......N']);
      w.destroyBlock(cell(w, 0, 13), DestroyCause.ball);
      final events = run(w, World.dt);
      expect(events.whereType<RoundCleared>(), isEmpty);
    });
  });
}

// Issue #335: 導火線ブロック (壊れると隣の導火線ブロックへ 0.2 秒ずつ遅れて火が移る)
void fuseTests() {
  group('導火線ブロック', () {
    test('壊すと隣の導火線ブロックだけが 0.2 秒ずつ遅れて壊れ、通常ブロックには移らない', () {
      final w = ready(['......T......N', '..DDDD.......N']);
      final ds = [for (var c = 2; c <= 5; c++) cell(w, 1, c)];
      final n = cell(w, 0, 13);
      w.destroyBlock(ds[0], DestroyCause.ball);
      expect(ds[1].fuseT, FuseBlock.delay);
      expect(ds[2].fuseT, 0);
      run(w, 0.15);
      expect(ds[1].removed, isFalse);
      run(w, 0.1); // 0.25 秒後
      expect(ds[1].removed, isTrue);
      expect(ds[2].removed, isFalse);
      run(w, 0.2);
      expect(ds[2].removed, isTrue);
      expect(ds[3].removed, isFalse);
      run(w, 0.25);
      expect(ds.every((b) => b.removed), isTrue);
      expect(n.removed, isFalse);
      expect(n.fuseT, 0);
    });

    test('通常ブロックをはさむと火が止まる。斜めには移らない', () {
      final w = ready(['......T......N', '..DDNDD.......', '......D.......']);
      final d0 = cell(w, 1, 2), d1 = cell(w, 1, 3);
      final far = cell(w, 1, 5), far2 = cell(w, 1, 6), below = cell(w, 2, 6);
      w.destroyBlock(d0, DestroyCause.ball);
      run(w, 1.0);
      expect(d1.removed, isTrue);
      expect(cell(w, 1, 4).removed, isFalse);
      expect(far.removed, isFalse);
      expect(far2.removed, isFalse);
      // 端の 1 つを壊せば、つながった 3 つが順に壊れる
      w.destroyBlock(far, DestroyCause.shot);
      run(w, 1.0);
      expect(far2.removed, isTrue);
      expect(below.removed, isTrue);
    });

    test('爆風・SHOT・撃ち返しなど、どの手段で壊しても火が移る', () {
      for (final cause in [
        DestroyCause.blast,
        DestroyCause.shot,
        DestroyCause.bullet,
        DestroyCause.pierce,
      ]) {
        final w = ready(['......T......N', '..DD..........']);
        w.destroyBlock(cell(w, 1, 2), cause);
        run(w, 0.5);
        expect(w.blocks.where((b) => b.type == 'D'), isEmpty, reason: '$cause');
      }
    });

    test('火で壊した点は基本点 100 × 倍率で、壊れた順に CHAIN BLAST の数に入る', () {
      final w = ready(['......T......N', '..DDDD........']);
      final first = cell(w, 1, 2);
      w.destroyBlock(first, DestroyCause.ball);
      final s0 = w.score;
      final m = w.mult;
      final ev = run(w, 1.5);
      final fused = ev.whereType<BlockDestroyed>().where(
        (e) => e.cause == DestroyCause.fuse,
      );
      expect(fused, hasLength(3));
      expect(fused.every((e) => e.points == 100 * m), isTrue);
      expect(w.score - s0, greaterThanOrEqualTo(300 * m));
      expect(w.stats.bestBlast, 3);
    });

    test('同じ入力なら同じ結果になる', () {
      List<Object> play() {
        final w = ready(['......T......N', '..DDDDDD......', '....DD........']);
        w.destroyBlock(cell(w, 1, 4), DestroyCause.ball);
        final log = <Object>[];
        for (var i = 0; i < 90; i++) {
          w.step(World.dt);
          for (final e in w.drainEvents()) {
            if (e is BlockDestroyed) log.add('$i:${e.cx}:${e.cy}:${e.points}');
          }
        }
        return log..add(w.score);
      }

      final a = play(), b = play();
      expect(a, b);
      expect(a.length, greaterThan(5));
    });

    test('ボールが当たって壊すと、隣の導火線ブロックに火がつく', () {
      final w = ready(['......T......N', '..DDDD........']);
      final d = cell(w, 1, 2);
      aimUp(w, w.ball, d);
      untilHit(w, d);
      expect(d.removed, isTrue);
      expect(cell(w, 1, 3).fuseT, greaterThan(0));
    });

    test('火で壊れて支えを失った塊は崩落する', () {
      final w = ready(['......T.......', 'KDDNNNNN......', '..............']);
      final d = cell(w, 1, 1);
      final mass = [for (var c = 3; c <= 7; c++) cell(w, 1, c)];
      expect(mass.every((b) => b.supported), isTrue);
      w.destroyBlock(d, DestroyCause.ball);
      final ev = run(w, 1.5);
      expect(ev.whereType<CollapseStarted>(), isNotEmpty);
      expect(mass.every((b) => b.removed), isTrue);
    });
  });
}

// Issue #324: 増幅ブロック (撃ち返した弾で壊すと 4.0 秒間、ブロックの基本点が × 2)
void ampTests() {
  /// [b] の真下から、撃ち返した弾 (味方の弾) を真上へ撃つ。
  void returnShot(World w, Block b) {
    w.fireBullet(
      b.x + w.form.ox + b.w / 2,
      b.y + w.form.oy + b.h + 40,
      -math.pi / 2,
      600,
    );
    w.bullets.last.hostile = false;
  }

  /// [b] を [cause] で壊し、そのときの得点を返す。
  int breakWith(World w, Block b, DestroyCause cause) {
    final m = w.mult;
    final s0 = w.score;
    w.destroyBlock(b, cause);
    expect(w.score - s0, greaterThan(0));
    return (w.score - s0) ~/ m;
  }

  group('増幅ブロック', () {
    test('ボールで壊しても 100 点のままで、増幅は始まらない', () {
      final w = ready(['......A......N']);
      final a = cell(w, 0, 6);
      aimUp(w, w.ball, a);
      final s0 = w.score, m = w.mult;
      untilHit(w, a);
      expect(a.removed, isTrue);
      expect(w.score - s0, 100 * m);
      expect(w.amped, isFalse);
      expect(w.ampTime, 0);
    });

    test('SHOT の弾・爆風で壊しても増幅は始まらない', () {
      final w = ready(['......A.....AN']);
      final a = cell(w, 0, 6), b = cell(w, 0, 12);
      expect(a.behavior.onShot(w, a), isTrue);
      expect(a.removed, isTrue);
      w.destroyBlock(b, DestroyCause.blast);
      expect(w.amped, isFalse);
    });

    test('撃ち返した弾で壊すと 200 点で、そのあと 4.0 秒の増幅が始まる', () {
      final w = ready(['......A......N']);
      final a = cell(w, 0, 6);
      final m = w.mult, s0 = w.score;
      returnShot(w, a);
      final events = run(w, 0.1);
      expect(a.removed, isTrue);
      final e = events.whereType<BlockDestroyed>().single;
      expect(e.cause, DestroyCause.bullet);
      expect(e.amped, isFalse, reason: '壊した点は増幅が始まる前の倍率');
      expect(w.score - s0, 200 * m);
      expect(w.amped, isTrue);
      expect(w.ampMul, 2);
      expect(w.ampTime, inInclusiveRange(3.8, World.ampDuration));
      expect(events.whereType<AmpStarted>(), hasLength(1));
    });

    test('増幅中は基本点が 2 倍で、4.0 秒たつと元に戻る', () {
      final w = ready(['......A.....NNN']);
      returnShot(w, cell(w, 0, 6));
      run(w, 0.1);
      expect(breakWith(w, cell(w, 0, 12), DestroyCause.ball), 200);
      run(w, 3.8);
      expect(w.amped, isTrue);
      run(w, 0.3);
      expect(w.amped, isFalse);
      expect(w.ampMul, 1);
      expect(breakWith(w, cell(w, 0, 13), DestroyCause.ball), 100);
    });

    test('増幅中にもう一度撃ち返しで壊すと、× 2 のまま残りが 4.0 秒に戻る', () {
      final w = ready(['......A.....AN']);
      returnShot(w, cell(w, 0, 6));
      run(w, 2.0);
      expect(w.ampTime, lessThan(2.2));
      final b = cell(w, 0, 12);
      final m = w.mult, s0 = w.score;
      returnShot(w, b);
      run(w, 0.1);
      expect(b.removed, isTrue);
      expect(w.score - s0, 100 * 2 * 2 * m, reason: '基本点 × 増幅 × 撃ち返し');
      expect(w.ampTime, inInclusiveRange(3.8, World.ampDuration));
      expect(w.ampMul, 2, reason: '重ならない');
    });

    test('ラウンドの終わりで消える', () {
      final w = ready(['......A.....NN']);
      returnShot(w, cell(w, 0, 6));
      run(w, 0.1);
      expect(w.amped, isTrue);
      w.destroyBlock(cell(w, 0, 12), DestroyCause.ball);
      w.destroyBlock(cell(w, 0, 13), DestroyCause.ball);
      final events = run(w, World.dt * 2);
      expect(events.whereType<RoundCleared>(), isNotEmpty);
      expect(w.amped, isFalse);
    });

    test('ボールが落ちてゲームオーバーになると消える', () {
      final w = ready(['......A......N']);
      returnShot(w, cell(w, 0, 6));
      run(w, 0.1);
      expect(w.amped, isTrue);
      w.ball
        ..attached = false
        ..x = Field.width / 2
        ..y = Field.height + 100
        ..vx = 0
        ..vy = 100;
      run(w, 0.3);
      expect(w.phase, WorldPhase.over);
      expect(w.amped, isFalse);
    });

    test('崩落で落ちたブロックの基本点も 2 倍になる', () {
      final w = ready(['KNN..A.......N']);
      final k = cell(w, 0, 0);
      returnShot(w, cell(w, 0, 5));
      run(w, 0.1);
      expect(w.amped, isTrue);
      w.destroyBlock(k, DestroyCause.ball);
      final events = run(w, 1.0);
      final falls = events.whereType<Popup>().where(
        (p) => p.kind == PopupKind.ampScore,
      );
      expect(falls, hasLength(2));
    });

    test('時間はステップで進み、同じ入力なら同じ結果になる', () {
      List<num> trace() {
        final w = ready(['......A.....NNN']);
        returnShot(w, cell(w, 0, 6));
        final out = <num>[];
        for (var k = 0; k < 300; k++) {
          w.step(World.dt);
          out
            ..add(w.ampTime)
            ..add(w.score);
          if (k == 60) w.destroyBlock(cell(w, 0, 12), DestroyCause.ball);
        }
        return out;
      }

      expect(trace(), trace());
    });

    test('全消しに数える (残っているとクリアにならない)', () {
      final w = ready(['......A......N']);
      w.destroyBlock(cell(w, 0, 13), DestroyCause.ball);
      final events = run(w, World.dt);
      expect(events.whereType<RoundCleared>(), isEmpty);
    });
  });
}
