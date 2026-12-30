import 'boss_def.dart';

/// 1 ラウンドの中身。配置 ([LayoutContent]) かボス ([BossContent]) のどちらか。
sealed class RoundContent {
  const RoundContent();
}

/// グリッド配置のラウンド。
///
/// [rows] は 1 行 14 文字の文字列で、`.` は空き。それ以外の文字は [legend] で
/// ブロックの種類 ID に読み替える (legend にない文字はそのまま ID として扱う)。
final class LayoutContent extends RoundContent {
  const LayoutContent(this.rows, {this.legend = const {}});
  final List<String> rows;
  final Map<String, String> legend;

  String blockIdAt(int r, int c) {
    final ch = rows[r][c];
    return legend[ch] ?? ch;
  }

  /// 左右を反転した配置 (各行を逆順にする)。2 回反転すると元に戻る。
  LayoutContent flipped() => LayoutContent([
    for (final r in rows) r.split('').reversed.join(),
  ], legend: legend);
}

final class BossContent extends RoundContent {
  const BossContent(this.boss);
  final BossDef boss;
}

/// ラウンドのクリア条件。
sealed class ClearCondition {
  const ClearCondition();

  static ClearCondition fromJson(Map<String, Object?>? j) =>
      switch (j?['type']) {
        null || 'annihilate' => const AnnihilateClear(),
        'score' => ScoreClear((j!['value'] as num).toInt()),
        'survive' => SurviveClear((j!['value'] as num).toDouble()),
        final t => throw FormatException('unknown clear type: $t'),
      };
}

/// 全消し (ボス戦ではコアをすべて壊す)。
final class AnnihilateClear extends ClearCondition {
  const AnnihilateClear();
}

/// プレイ全体のスコアが [target] に届く (全消しでもクリア)。
final class ScoreClear extends ClearCondition {
  const ScoreClear(this.target);
  final int target;
}

/// [seconds] 秒生き残る (全消しでもクリア)。
final class SurviveClear extends ClearCondition {
  const SurviveClear(this.seconds);
  final double seconds;
}

/// 1 ラウンドの定義。ゲームモードが番号ごとに作る。
class RoundSpec {
  const RoundSpec({
    required this.number,
    required this.difficulty,
    required this.content,
    this.loop = 0,
    this.loopMul = 1,
    this.clear = const AnnihilateClear(),
    this.introKey,
    this.ending = false,
    this.tuning = const {},
    this.items = false,
    this.itemIntro = false,
    this.mirrored = false,
  });

  /// 画面に出すラウンド番号。乱数のシードにも使う。
  final int number;

  /// 難易度 (エンドレスではループを除いたラウンド番号 1〜60)。速度・砲台などの式に使う。
  final int difficulty;

  /// 周回数 (0 始まり)。
  final int loop;

  /// 周回ごとの速度倍率 (ボール・弾・降下の速度、砲台の発射頻度)。
  final double loopMul;

  final ClearCondition clear;

  final RoundContent content;

  /// 新ギミックの説明の翻訳キー。
  final String? introKey;

  /// 最終ラウンド (クリアで大ボーナス)。
  final bool ending;

  /// このラウンドだけ上書きするバランス値 ([Tuning.copyWith])。
  final Map<String, Object?> tuning;

  /// アイテム (design.md 7.10) が出るラウンドか。
  final bool items;

  /// 開始の帯に、アイテムの説明を 1 行足すか (アイテムが初めて出るラウンド)。
  final bool itemIntro;

  /// 左右反転したラウンドか (MIRROR)。配置は [flipped] で反転済みで、反射ブロックの曲がる向きもこれで反転する。
  final bool mirrored;

  /// 配置・反射ブロックの向きを左右反転したラウンド。ほかの中身 (番号・難易度・乱数の種など) は同じ。
  /// ボスのラウンドは配置がないので、そのまま返す。2 回反転すると元と同じになる。
  RoundSpec flipped() => switch (content) {
    final LayoutContent c => RoundSpec(
      number: number,
      difficulty: difficulty,
      content: c.flipped(),
      loop: loop,
      loopMul: loopMul,
      clear: clear,
      introKey: introKey,
      ending: ending,
      tuning: tuning,
      items: items,
      itemIntro: itemIntro,
      mirrored: !mirrored,
    ),
    BossContent() => this,
  };

  /// 反射ブロック・砲台の初期タイマーに使う固定シード (ブラウザ版と同じ式)。
  int get seed => number * 131 + 7;

  /// アイテムの抽選だけに使う乱数のシード。ほかの乱数 ([seed] から作る 2 本) とは別の列にする。
  int get itemSeed => seed * 13 + 5;

  RoundSpec copyWith({
    int? number,
    int? loop,
    double? loopMul,
    String? introKey,
    bool? ending,
    bool? items,
  }) => RoundSpec(
    number: number ?? this.number,
    difficulty: difficulty,
    content: content,
    loop: loop ?? this.loop,
    loopMul: loopMul ?? this.loopMul,
    clear: clear,
    introKey: introKey ?? this.introKey,
    ending: ending ?? this.ending,
    tuning: tuning,
    items: items ?? this.items,
    itemIntro: (items ?? this.items) && itemIntro,
    mirrored: mirrored,
  );

  BossDef? get boss => switch (content) {
    BossContent(:final boss) => boss,
    LayoutContent() => null,
  };
}
