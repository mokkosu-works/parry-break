import 'package:flutter_test/flutter_test.dart';
import 'package:parry_break/core/core.dart';

import 'helpers.dart';

/// Issue #318: ボス稽古のモード (エンドレスのボスを 1 体だけ選んで戦う)。
void main() {
  BossDef bossOf(RoundSpec r) => (r.content as BossContent).boss;

  test('選べるボスは R10 / R20 / R30', () {
    expect(BossDrillMode.bosses, [10, 20, 30]);
  });

  for (final n in BossDrillMode.bosses) {
    group('R$n', () {
      final mode = BossDrillMode(endlessContent, n);

      test('roundAt は選んだボスだけを返し、倒したら次がない', () {
        expect(mode.firstRound, 1);
        final r = mode.roundAt(1)!;
        expect(r.number, n);
        expect(r.content, isA<BossContent>());
        expect(mode.roundAt(0), isNull);
        expect(mode.roundAt(2), isNull);
        expect(mode.roundAfter(r), isNull);
      });

      test('ボスの形・コアの HP・制限時間・アイテムはエンドレスと同じ', () {
        final drill = mode.roundAt(1)!, endless = endlessContent.round(n);
        final a = bossOf(drill), b = bossOf(endless);
        expect(a.index, b.index);
        expect(a.template, b.template);
        expect(a.coreHp, b.coreHp);
        expect(a.timeLimit, b.timeLimit);
        expect(drill.seed, endless.seed);
        expect(drill.items, endless.items);
      });
    });
  }

  test('World: 選んだボスの盤面から始まり、コンボは 0、記録のキーは bossDrill', () {
    final mode = BossDrillMode(endlessContent, 30);
    final w = testWorld(mode);
    expect(mode.recordKey, 'bossDrill');
    expect(w.round.number, 30);
    expect(w.boss!.index, 2);
    expect(w.combo, 0);
    expect(w.beginnerGuard, isFalse);
  });

  test('ボスを倒すと、次のラウンドに進まずに終わる', () {
    final w = testWorld(BossDrillMode(endlessContent, 10));
    for (final c in w.blocks.where((b) => b.type == bossCoreId).toList()) {
      w.damageCore(c, 9999);
    }
    for (var i = 0; i < 60 * 8 && w.phase != WorldPhase.completed; i++) {
      w.step(World.dt);
    }
    expect(w.phase, WorldPhase.completed);
  });
}
