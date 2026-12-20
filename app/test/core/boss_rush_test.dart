import 'package:flutter_test/flutter_test.dart';
import 'package:parry_break/core/core.dart';

import 'helpers.dart';

/// Issue #308: ボスラッシュのモード (エンドレスの R10 / R20 / R30 のボスを続けて戦う)。
void main() {
  final mode = BossRushMode(endlessContent);

  BossDef bossOf(RoundSpec r) => (r.content as BossContent).boss;

  test('roundAt は R10 / R20 / R30 のボスだけを順に返し、4 つ目で終わる', () {
    expect(mode.firstRound, 1);
    final rounds = [for (var i = 1; i <= 3; i++) mode.roundAt(i)!];
    expect([for (final r in rounds) r.number], [10, 20, 30]);
    expect(mode.roundAt(0), isNull);
    expect(mode.roundAt(4), isNull);
    for (final r in rounds) {
      expect(r.content, isA<BossContent>());
    }
  });

  test('ボスの形・コアの HP・制限時間は、エンドレスの同じ番号のボスと一致する', () {
    for (var i = 1; i <= 3; i++) {
      final rush = mode.roundAt(i)!;
      final endless = endlessContent.round(i * 10);
      final a = bossOf(rush), b = bossOf(endless);
      expect(a.index, b.index);
      expect(a.template, b.template);
      expect(a.coreHp, b.coreHp);
      expect(a.timeLimit, b.timeLimit);
      expect(rush.seed, endless.seed);
      expect(rush.items, endless.items, reason: 'アイテムはエンドレスと同じ決まり');
    }
  });

  test('roundAfter は 1 体目 → 2 体目 → 3 体目 → 終わりと進む', () {
    final r1 = mode.roundAt(1)!;
    final r2 = mode.roundAfter(r1)!;
    final r3 = mode.roundAfter(r2)!;
    expect([r2.number, r3.number], [20, 30]);
    expect(mode.roundAfter(r3), isNull);
  });

  test('倒したボスの数: 途中でミスしたらその前まで、クリアしたら 3', () {
    expect(mode.defeated(10, cleared: false), 0);
    expect(mode.defeated(20, cleared: false), 1);
    expect(mode.defeated(30, cleared: false), 2);
    expect(mode.defeated(30, cleared: true), 3);
  });

  test('World: 1 体目の盤面から始まり、記録のキーは bossRush', () {
    final w = testWorld(mode);
    expect(mode.recordKey, 'bossRush');
    expect(w.round.number, 10);
    expect(w.boss, isNotNull);
    expect(w.boss!.index, 0);
  });
}
