import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/core.dart';
import 'settings.dart';

/// 保存データを読む。型の違う項目は初期値に置き換え、置き換えた・捨てた項目があれば [lossy] にする。
class _Reader {
  bool lossy = false;

  Map<String, Object?> map(Object? v) {
    if (v == null) return const {};
    if (v is Map<String, Object?>) return v;
    lossy = true;
    return const {};
  }

  int int_(Object? v) {
    if (v == null) return 0;
    if (v is num && v.isFinite) return v.toInt();
    lossy = true;
    return 0;
  }

  bool bool_(Object? v) {
    if (v == null) return false;
    if (v is bool) return v;
    lossy = true;
    return false;
  }

  List<bool> bools(Object? v) {
    if (v == null) return const [];
    if (v is! List) {
      lossy = true;
      return const [];
    }
    return [for (final s in v) s is bool ? s : _invalidStar()];
  }

  bool _invalidStar() {
    lossy = true;
    return false;
  }

  EndlessRecord endless(Object? v) {
    final j = map(v);
    return EndlessRecord(
      bestScore: int_(j['bestScore']),
      bestRound: int_(j['bestRound']),
      bestCollapse: int_(j['bestCollapse']),
      bestBlast: int_(j['bestBlast']),
      bestRicochet: int_(j['bestRicochet']),
      plays: int_(j['plays']),
    );
  }

  StageRecord stage(Map<String, Object?> j) => StageRecord(
    cleared: bool_(j['cleared']),
    bestScore: int_(j['bestScore']),
    stars: bools(j['stars']),
  );

  /// `bossRush` がない古いデータは、記録なしとして読む。
  BossRushRecord bossRush(Object? v) {
    final j = map(v);
    return BossRushRecord(
      bestBosses: int_(j['bestBosses']),
      bestScore: int_(j['bestScore']),
    );
  }

  /// `sprint` がない古いデータは、記録なしとして読む。負の値は記録なし (どちらも 0) にする。
  SprintRecord sprint(Object? v) {
    final wasLossy = lossy;
    final j = map(v);
    final score = int_(j['bestScore']), rounds = int_(j['bestRounds']);
    if (lossy && !wasLossy || score < 0 || rounds < 0) {
      lossy = true;
      return const SprintRecord(); // 壊れた値が 1 つでもあれば、記録なし
    }
    return SprintRecord(bestScore: score, bestRounds: rounds);
  }

  /// `mirror` がない古いデータは、記録なしとして読む。負の値は記録なし (どちらも 0) にする。
  MirrorRecord mirror(Object? v) {
    final wasLossy = lossy;
    final j = map(v);
    final score = int_(j['bestScore']), rounds = int_(j['bestRounds']);
    if (lossy && !wasLossy || score < 0 || rounds < 0) {
      lossy = true;
      return const MirrorRecord(); // 壊れた値が 1 つでもあれば、記録なし
    }
    return MirrorRecord(bestScore: score, bestRounds: rounds);
  }

  double time_(Object? v) {
    if (v == null) return 0;
    if (v is num && v.isFinite && v >= 0) return v.toDouble();
    lossy = true; // 負の値・型の違う値は記録なし
    return 0;
  }

  /// `bossDrill` がない古いデータは、記録なしとして読む。キーは 10 / 20 / 30 だけ。
  Map<int, BossDrillRecord> bossDrill(Object? v) {
    final out = <int, BossDrillRecord>{};
    for (final e in map(v).entries) {
      final boss = int.tryParse(e.key);
      final j = e.value;
      if (boss == null || !BossDrillMode.bosses.contains(boss) || j is! Map) {
        lossy = true; // 知らないキー・形の違う 1 件だけを捨てる
        continue;
      }
      final r = BossDrillRecord(
        bestTime: time_(j['bestTime']),
        bestScore: int_(j['bestScore']),
      );
      // 負のスコアは記録なし
      if (r.bestScore < 0) {
        lossy = true;
      } else if (r.cleared) {
        out[boss] = r;
      }
    }
    return out;
  }

  Records records(Map<String, Object?> j) {
    final v = j['version'];
    // version がない古いデータは 1 として読む。今より新しい版のデータは、知っている項目だけを読む
    // (知らない項目は次の保存で失うので、元のデータを退避させる)。
    if (v != null && !(v is int && v <= Records.version)) lossy = true;
    final stages = <String, StageRecord>{};
    for (final e in map(j['stages']).entries) {
      final s = e.value;
      if (s is Map<String, Object?>) {
        stages[e.key] = stage(s);
      } else {
        lossy = true; // 形の違うこの 1 件だけを捨てる
      }
    }
    return Records(
      endless: endless(j['endless']),
      endlessEasy: endless(j['endlessEasy']),
      stages: stages,
      bossRush: bossRush(j['bossRush']),
      bossDrill: bossDrill(j['bossDrill']),
      sprint: sprint(j['sprint']),
      mirror: mirror(j['mirror']),
    );
  }
}

/// ボス稽古の、ボス 1 体ぶんの記録 (端末の中だけ。ランキング・実績・履歴には載せない)。
/// 最短のクリア時間 (秒) が短いほど上で、同じならスコアが高いほう。クリアしたときだけ更新する。
class BossDrillRecord {
  const BossDrillRecord({this.bestTime = 0, this.bestScore = 0});

  /// 最短のクリア時間 (秒)。0 ならまだクリアしていない。
  final double bestTime;

  /// [bestTime] を出したときのスコア。
  final int bestScore;

  bool get cleared => bestTime > 0;

  /// 今回の [time] 秒・[score] が、この記録を超えるか。
  bool isBeatenBy(double time, int score) =>
      !cleared || time < bestTime || (time == bestTime && score > bestScore);

  Map<String, Object?> toJson() => {
    'bestTime': bestTime,
    'bestScore': bestScore,
  };
}

/// スプリントの記録 (端末の中だけ。ランキング・実績・履歴には載せない)。
/// スコアが高いほど上で、同じスコアならクリアしたラウンドの数が多いほう。
class SprintRecord {
  const SprintRecord({this.bestScore = 0, this.bestRounds = 0});

  /// これまでで最高のスコア。
  final int bestScore;

  /// [bestScore] を出したときの、クリアしたラウンドの数。
  final int bestRounds;

  /// 記録があるか (1 度でも遊んで、得点かクリアがあった)。
  bool get played => bestScore > 0 || bestRounds > 0;

  /// 今回の [score]・[rounds] が、この記録を超えるか。
  bool isBeatenBy(int score, int rounds) =>
      score > bestScore || (score == bestScore && rounds > bestRounds);

  Map<String, Object?> toJson() => {
    'bestScore': bestScore,
    'bestRounds': bestRounds,
  };
}

/// ミラーの記録 (端末の中だけ。ランキング・実績・履歴には載せない)。
/// スコアが高いほど上で、同じスコアならクリアしたラウンドの数が多いほう。
class MirrorRecord {
  const MirrorRecord({this.bestScore = 0, this.bestRounds = 0});

  /// これまでで最高のスコア。
  final int bestScore;

  /// [bestScore] を出したときの、クリアしたラウンドの数。
  final int bestRounds;

  /// 記録があるか (1 度でも遊んで、得点かクリアがあった)。
  bool get played => bestScore > 0 || bestRounds > 0;

  /// 今回の [score]・[rounds] が、この記録を超えるか。
  bool isBeatenBy(int score, int rounds) =>
      score > bestScore || (score == bestScore && rounds > bestRounds);

  Map<String, Object?> toJson() => {
    'bestScore': bestScore,
    'bestRounds': bestRounds,
  };
}

/// ボスラッシュの記録 (端末の中だけ。ランキング・実績・履歴には載せない)。
/// 倒したボスの数が多いほど上で、同じ数ならスコアが高いほう。
class BossRushRecord {
  const BossRushRecord({this.bestBosses = 0, this.bestScore = 0});

  /// これまでで最高の、倒したボスの数。
  final int bestBosses;

  /// [bestBosses] を出したときのスコア (同じ数ならスコアの高いほうに更新する)。
  final int bestScore;

  /// 記録があるか (1 度でも遊んで、得点があった)。
  bool get played => bestBosses > 0 || bestScore > 0;

  /// 今回の [bosses] 体・[score] が、この記録を超えるか。
  bool isBeatenBy(int bosses, int score) =>
      bosses > bestBosses || (bosses == bestBosses && score > bestScore);

  Map<String, Object?> toJson() => {
    'bestBosses': bestBosses,
    'bestScore': bestScore,
  };

  /// 型の違う項目は 0 として読む。
  factory BossRushRecord.fromJson(Map<String, Object?> j) =>
      _Reader().bossRush(j);
}

class EndlessRecord {
  const EndlessRecord({
    this.bestScore = 0,
    this.bestRound = 0,
    this.bestCollapse = 0,
    this.bestBlast = 0,
    this.bestRicochet = 0,
    this.plays = 0,
  });
  final int bestScore, bestRound, bestCollapse, bestBlast, bestRicochet;

  /// エンドレスを遊び終えた回数 (はじめの防壁の判定に使う。デイリー・ステージ・練習場は数えない。EASY の回数は `endlessEasy` 側に持つ)。
  /// この項目を足す前のデータにはないので 0 として読む ([endlessPlayCount] が履歴で補う)。
  final int plays;

  Map<String, Object?> toJson() => {
    'bestScore': bestScore,
    'bestRound': bestRound,
    'bestCollapse': bestCollapse,
    'bestBlast': bestBlast,
    'bestRicochet': bestRicochet,
    'plays': plays,
  };

  /// 型の違う項目は 0 として読む。
  factory EndlessRecord.fromJson(Map<String, Object?> j) =>
      _Reader().endless(j);
}

class StageRecord {
  const StageRecord({
    this.cleared = false,
    this.bestScore = 0,
    this.stars = const [],
  });
  final bool cleared;
  final int bestScore;

  /// 条件ごとに一度でも達成したか。
  final List<bool> stars;

  int get starCount => stars.where((s) => s).length;

  /// [index] 番目の星を達成したか。記録より後に足した条件は未達成として扱う。
  bool hasStar(int index) => index < stars.length && stars[index];

  Map<String, Object?> toJson() => {
    'cleared': cleared,
    'bestScore': bestScore,
    'stars': stars,
  };

  /// 型の違う項目は初期値として読む。
  factory StageRecord.fromJson(Map<String, Object?> j) => _Reader().stage(j);
}

/// 記録 (スキーマのバージョン付き JSON で保存する)。
class Records {
  const Records({
    this.endless = const EndlessRecord(),
    this.endlessEasy = const EndlessRecord(),
    this.stages = const {},
    this.bossRush = const BossRushRecord(),
    this.bossDrill = const {},
    this.sprint = const SprintRecord(),
    this.mirror = const MirrorRecord(),
  });

  /// エンドレス NORMAL の記録 (キーは以前のまま `endless`)。
  final EndlessRecord endless;

  /// エンドレス EASY の記録 (`endlessEasy`)。この項目を足す前のデータにはないので、空として読む。
  final EndlessRecord endlessEasy;
  final Map<String, StageRecord> stages;

  /// ボスラッシュの記録 (`bossRush`)。この項目を足す前のデータにはないので、記録なしとして読む。
  final BossRushRecord bossRush;

  /// ボス稽古の記録 (`bossDrill`。キーはボスの番号 10 / 20 / 30)。足す前のデータにはないので、記録なしとして読む。
  final Map<int, BossDrillRecord> bossDrill;

  /// スプリントの記録 (`sprint`)。足す前のデータにはないので、記録なしとして読む。
  final SprintRecord sprint;

  /// ミラーの記録 (`mirror`)。足す前のデータにはないので、記録なしとして読む。
  final MirrorRecord mirror;

  /// ボス [boss] (10 / 20 / 30) のボス稽古の記録。
  BossDrillRecord drillOf(int boss) =>
      bossDrill[boss] ?? const BossDrillRecord();

  static const version = 1;

  /// エンドレスの記録。難易度ごとに別に持つ (EASY 以外は NORMAL の記録)。
  EndlessRecord endlessOf(Difficulty difficulty) =>
      difficulty == Difficulty.easy ? endlessEasy : endless;

  /// エンドレスを遊び終えた回数 (難易度を問わない)。
  int get endlessPlays => endless.plays + endlessEasy.plays;

  /// ステージの記録。難易度ごとに別に持つ (NORMAL のキーはステージ ID のまま)。
  StageRecord stage(String id, [Difficulty difficulty = Difficulty.normal]) =>
      stages[stageKey(id, difficulty)] ?? const StageRecord();

  static String stageKey(String id, Difficulty difficulty) =>
      '$id${difficulty.recordSuffix}';

  /// どれかの難易度でクリアしたか。
  bool clearedAny(String id) =>
      Difficulty.values.any((d) => stage(id, d).cleared);

  /// ステージごとの最高スコア (難易度をまたいだ最大) の合計。ランキングに送る。
  int get stagesTotal {
    final best = <String, int>{};
    for (final e in stages.entries) {
      final id = e.key.split('@').first;
      best[id] = math.max(best[id] ?? 0, e.value.bestScore);
    }
    return best.values.fold(0, (s, v) => s + v);
  }

  /// ステージを遊べるか: 各章の最初のステージは前の章の最後を、それ以外は同じ章の 1 つ前を
  /// (どの難易度でもよいので) クリアすると開く。
  /// どれをクリアすると開くかは [Campaign.unlockedBy]。
  bool isUnlocked(Campaign c, StageDef s) {
    if (!c.stages.contains(s)) return false;
    final by = c.unlockedBy(s);
    return by == null || clearedAny(by.id);
  }

  /// 次に遊ぶステージ: 開いていて、まだクリアしていない最初のステージ。全部クリアしたら null。
  StageDef? nextStage(Campaign c) {
    for (final st in c.stages) {
      if (isUnlocked(c, st) && !clearedAny(st.id)) return st;
    }
    return null;
  }

  Map<String, Object?> toJson() => {
    'version': version,
    'endless': endless.toJson(),
    'endlessEasy': endlessEasy.toJson(),
    'stages': {for (final e in stages.entries) e.key: e.value.toJson()},
    // 遊ぶまでは書かない (遊んでいない人の保存データは今までと同じ形のまま)
    if (bossRush.played) 'bossRush': bossRush.toJson(),
    if (bossDrill.isNotEmpty)
      'bossDrill': {
        for (final e in bossDrill.entries) '${e.key}': e.value.toJson(),
      },
    if (sprint.played) 'sprint': sprint.toJson(),
    if (mirror.played) 'mirror': mirror.toJson(),
  };

  /// 壊れた項目 (形の違うステージの 1 件、型の違う値) だけを捨て、読める項目は残す。
  factory Records.fromJson(Map<String, Object?> j) => _Reader().records(j);

  /// 保存した文字列を読む。`intact` が false なら、捨てた項目がある・JSON として読めない・
  /// 今より新しい版のデータのどれかで、そのまま上書きすると元のデータを失う。
  static ({Records records, bool intact}) decode(String raw) {
    final Object? json;
    try {
      json = jsonDecode(raw);
    } on FormatException {
      return (records: const Records(), intact: false);
    }
    if (json is! Map<String, Object?>) {
      return (records: const Records(), intact: false);
    }
    final reader = _Reader();
    final records = reader.records(json);
    return (records: records, intact: !reader.lossy);
  }
}

class RecordsNotifier extends Notifier<Records> {
  static const _key = 'records';

  /// 読めなかった (一部でも捨てた) 元のデータの退避先。最新の 1 世代だけを残す。
  static const brokenKey = 'records.broken';

  @override
  Records build() {
    final prefs = ref.read(sharedPrefsProvider);
    final raw = prefs.getString(_key);
    if (raw == null) return const Records();
    final (:records, :intact) = Records.decode(raw);
    // 次の保存で records を上書きする前に、元の文字列を残しておく。
    if (!intact) prefs.setString(brokenKey, raw);
    return records;
  }

  void _save(Records r) {
    state = r;
    ref.read(sharedPrefsProvider).setString(_key, jsonEncode(r.toJson()));
  }

  /// エンドレスの結果を記録する。最高スコアを更新したら true。
  bool submitEndless({
    required int score,
    required int round,
    required RunStats stats,
    Difficulty difficulty = Difficulty.normal,
  }) {
    final e = state.endlessOf(difficulty);
    final newBest = score > e.bestScore;
    final updated = EndlessRecord(
      bestScore: math.max(e.bestScore, score),
      bestRound: math.max(e.bestRound, round),
      bestCollapse: math.max(e.bestCollapse, stats.bestCollapse),
      bestBlast: math.max(e.bestBlast, stats.bestBlast),
      bestRicochet: math.max(e.bestRicochet, stats.bestRicochet),
      plays: e.plays + 1,
    );
    final easy = difficulty == Difficulty.easy;
    _save(
      Records(
        endless: easy ? state.endless : updated,
        endlessEasy: easy ? updated : state.endlessEasy,
        stages: state.stages,
        bossRush: state.bossRush,
        bossDrill: state.bossDrill,
        sprint: state.sprint,
        mirror: state.mirror,
      ),
    );
    return newBest;
  }

  /// ボスラッシュの結果を記録する。倒した数が増えた (同じ数ならスコアが上がった) ら true。
  bool submitBossRush({required int bosses, required int score}) {
    final old = state.bossRush;
    if (!old.isBeatenBy(bosses, score)) return false;
    _save(
      Records(
        endless: state.endless,
        endlessEasy: state.endlessEasy,
        stages: state.stages,
        bossRush: BossRushRecord(bestBosses: bosses, bestScore: score),
        bossDrill: state.bossDrill,
        sprint: state.sprint,
        mirror: state.mirror,
      ),
    );
    return true;
  }

  /// ボス稽古でボス [boss] を倒した結果を記録する (倒したときだけ呼ぶ)。
  /// 最短時間を更新した (同じ時間ならスコアが上がった) ら true。
  bool submitBossDrill({
    required int boss,
    required double time,
    required int score,
  }) {
    if (!(time > 0) || !BossDrillMode.bosses.contains(boss)) return false;
    if (!state.drillOf(boss).isBeatenBy(time, score)) return false;
    _save(
      Records(
        endless: state.endless,
        endlessEasy: state.endlessEasy,
        stages: state.stages,
        bossRush: state.bossRush,
        bossDrill: {
          ...state.bossDrill,
          boss: BossDrillRecord(bestTime: time, bestScore: score),
        },
        sprint: state.sprint,
        mirror: state.mirror,
      ),
    );
    return true;
  }

  /// スプリントの結果を記録する。スコアが上がった (同じなら、クリアしたラウンドが増えた) ら true。
  bool submitSprint({required int score, required int rounds}) {
    if (score < 0 || rounds < 0) return false;
    if (!state.sprint.isBeatenBy(score, rounds)) return false;
    _save(
      Records(
        endless: state.endless,
        endlessEasy: state.endlessEasy,
        stages: state.stages,
        bossRush: state.bossRush,
        bossDrill: state.bossDrill,
        sprint: SprintRecord(bestScore: score, bestRounds: rounds),
        mirror: state.mirror,
      ),
    );
    return true;
  }

  /// ミラーの結果を記録する。スコアが上がった (同じなら、クリアしたラウンドが増えた) ら true。
  bool submitMirror({required int score, required int rounds}) {
    if (score < 0 || rounds < 0) return false;
    if (!state.mirror.isBeatenBy(score, rounds)) return false;
    _save(
      Records(
        endless: state.endless,
        endlessEasy: state.endlessEasy,
        stages: state.stages,
        bossRush: state.bossRush,
        bossDrill: state.bossDrill,
        sprint: state.sprint,
        mirror: MirrorRecord(bestScore: score, bestRounds: rounds),
      ),
    );
    return true;
  }

  /// ステージの結果を記録する。最高スコアを更新したら true。
  bool submitStage(
    String id,
    StageResult result,
    List<bool> stars, {
    Difficulty difficulty = Difficulty.normal,
  }) {
    final old = state.stage(id, difficulty);
    final merged = [
      for (var i = 0; i < stars.length; i++) stars[i] || old.hasStar(i),
    ];
    final newBest = result.cleared && result.score > old.bestScore;
    _save(
      Records(
        endless: state.endless,
        endlessEasy: state.endlessEasy,
        stages: {
          ...state.stages,
          Records.stageKey(id, difficulty): StageRecord(
            cleared: old.cleared || result.cleared,
            bestScore: result.cleared
                ? math.max(old.bestScore, result.score)
                : old.bestScore,
            stars: merged,
          ),
        },
        bossRush: state.bossRush,
        bossDrill: state.bossDrill,
        sprint: state.sprint,
        mirror: state.mirror,
      ),
    );
    return newBest;
  }
}

final recordsProvider = NotifierProvider<RecordsNotifier, Records>(
  RecordsNotifier.new,
);
