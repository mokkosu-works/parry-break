import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/core.dart';
import 'records.dart';
import 'settings.dart';

/// 称号。獲得済みかは、保存済みの記録 ([Records]) だけから毎回計算する (称号そのものは保存しない)。
enum GameTitle {
  firstStep,
  starCollector,
  round10,
  chainMaster,
  collapseKing,
  ricochetAce,
  bossHunter,
  million;

  /// 保存と画面の Key に使う ID。
  String get id => name;

  /// 獲得済みか。記録のない項目は 0 として扱うので、古いデータは未獲得になる。
  bool earnedBy(Records r) {
    final endless = r.endless;
    final easy = r.endlessEasy;
    return switch (this) {
      firstStep => r.stages.values.any((s) => s.cleared),
      starCollector => r.stages.values.fold(0, (s, e) => s + e.starCount) >= 30,
      round10 => math.max(endless.bestRound, easy.bestRound) >= 10,
      chainMaster => math.max(endless.bestBlast, easy.bestBlast) >= 5,
      collapseKing => math.max(endless.bestCollapse, easy.bestCollapse) >= 5,
      ricochetAce => math.max(endless.bestRicochet, easy.bestRicochet) >= 5,
      bossHunter => r.bossRush.bestBosses >= BossRushMode.bosses,
      million => math.max(endless.bestScore, easy.bestScore) >= 1000000,
    };
  }
}

/// 獲得済みの称号。
Set<GameTitle> earnedTitles(Records r) => {
  for (final t in GameTitle.values)
    if (t.earnedBy(r)) t,
};

/// 称号画面で見せた (NEW を消した) 称号の ID。
class TitlesViewedNotifier extends Notifier<Set<String>> {
  static const key = 'titles.viewed.v1';

  @override
  Set<String> build() {
    final raw = ref.read(sharedPrefsProvider).getString(key);
    if (raw == null) return const {};
    try {
      final json = jsonDecode(raw);
      if (json is List) {
        final known = {for (final t in GameTitle.values) t.id};
        return {
          for (final e in json)
            if (e is String && known.contains(e)) e,
        };
      }
    } on FormatException {
      // 壊れていれば、何も見ていない状態
    }
    return const {};
  }

  /// 称号画面を開いた。獲得済みの称号をすべて「見た」にする。
  void markViewed(Set<GameTitle> earned) {
    final ids = {for (final t in earned) t.id};
    if (state.containsAll(ids)) return;
    state = {...state, ...ids};
    ref
        .read(sharedPrefsProvider)
        .setString(key, jsonEncode(state.toList()..sort()));
  }
}

final titlesViewedProvider =
    NotifierProvider<TitlesViewedNotifier, Set<String>>(
      TitlesViewedNotifier.new,
    );
