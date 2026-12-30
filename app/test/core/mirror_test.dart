import 'package:flutter_test/flutter_test.dart';
import 'package:parry_break/core/core.dart';

import 'helpers.dart';

/// Issue #331: ミラー (エンドレスの配置を左右反転して遊ぶ)。
void main() {
  final mode = MirrorMode(endlessContent);

  List<(String, int, int)> cells(LayoutContent c) => [
    for (var r = 0; r < c.rows.length; r++)
      for (var col = 0; col < Field.cols; col++)
        if (c.rows[r][col] != '.') (c.blockIdAt(r, col), col, r),
  ];

  test('配置は左右の鏡像で、種類・行は変わらない。2 回反転すると元と同じ', () {
    for (final n in [1, 2, 5, 12, 25]) {
      final orig = endlessContent.round(n);
      final flipped = orig.flipped();
      final a = orig.content as LayoutContent;
      final b = flipped.content as LayoutContent;
      expect(
        cells(b),
        unorderedEquals([
          for (final (id, col, r) in cells(a)) (id, Field.cols - 1 - col, r),
        ]),
        reason: 'R$n',
      );
      expect(flipped.mirrored, isTrue);
      expect(flipped.number, orig.number);
      expect(flipped.seed, orig.seed);
      final twice = flipped.flipped();
      expect((twice.content as LayoutContent).rows, a.rows);
      expect(twice.mirrored, isFalse);
    }
  });

  test('World に置かれたブロックの x が鏡像で、HP・種類・砲台のタイマーが同じ', () {
    List<(double, double, int, String, double)> key(
      World w, {
      bool flip = false,
    }) =>
        [
          for (final b in w.blocks)
            (
              flip ? Field.width - b.x - b.w : b.x,
              b.y,
              b.hp,
              b.behavior.id,
              b.fireT,
            ),
        ]..sort(
          (p, q) => p.$2 != q.$2 ? p.$2.compareTo(q.$2) : p.$1.compareTo(q.$1),
        );
    for (final i in [1, 3, 8, 12, 20, 30]) {
      final plain = World(mode: EndlessMode(endlessContent))
        ..start(fromRound: mode.numberOf(i));
      final mirrored = World(mode: mode)..start(fromRound: i);
      expect(mirrored.round.mirrored, isTrue);
      expect(mirrored.round.number, plain.round.number);
      expect(mirrored.blocks, isNotEmpty);
      expect(mirrored.blocks.length, plain.blocks.length, reason: '$i');
      expect(key(mirrored), key(plain, flip: true), reason: '$i');
    }
  });

  test('エンドレスの R1, R2 … をボス以外の順に返し、ボスは反転しない', () {
    final numbers = <int>[];
    var r = mode.roundAt(mode.firstRound);
    for (var i = 0; i < 30; i++) {
      numbers.add(r.number);
      expect(r.mirrored, isTrue);
      r = mode.roundAfter(r);
    }
    expect(numbers.take(12), [1, 2, 3, 4, 5, 6, 7, 8, 9, 11, 12, 13]);
    expect(mode.recordKey, 'mirror');
    expect(mode.clearedAt(11), 9);
    final boss = endlessContent.round(endlessContent.bossEvery);
    expect(identical(boss.flipped(), boss), isTrue);
  });

  test('エンドレス・DAILY・ステージの配置は反転しない', () {
    expect(EndlessMode(endlessContent).roundAt(1).mirrored, isFalse);
    expect(testWorld(EndlessMode(endlessContent)).round.mirrored, isFalse);
  });

  test('はじめはコンボ 0・防壁なし', () {
    final w = testWorld(mode);
    expect(w.combo, 0);
    expect(w.effects.guardHold, isFalse);
    expect(w.round.number, 1);
  });
}
