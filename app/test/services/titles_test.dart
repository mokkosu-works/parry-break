// Issue #320: 称号の判定・「見た」の保存
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parry_break/services/records.dart';
import 'package:parry_break/services/settings.dart';
import 'package:parry_break/services/titles.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  Records endless({
    int score = 0,
    int round = 0,
    int collapse = 0,
    int blast = 0,
    int ricochet = 0,
  }) => Records(
    endless: EndlessRecord(
      bestScore: score,
      bestRound: round,
      bestCollapse: collapse,
      bestBlast: blast,
      bestRicochet: ricochet,
    ),
  );

  test('記録なしは 8 つとも未獲得', () {
    expect(earnedTitles(const Records()), isEmpty);
    expect(GameTitle.values.length, 8);
  });

  test('境界: 手前は未獲得、丁度で獲得', () {
    bool e(GameTitle t, Records r) => t.earnedBy(r);
    expect(e(GameTitle.round10, endless(round: 9)), isFalse);
    expect(e(GameTitle.round10, endless(round: 10)), isTrue);
    expect(e(GameTitle.chainMaster, endless(blast: 4)), isFalse);
    expect(e(GameTitle.chainMaster, endless(blast: 5)), isTrue);
    expect(e(GameTitle.collapseKing, endless(collapse: 4)), isFalse);
    expect(e(GameTitle.collapseKing, endless(collapse: 5)), isTrue);
    expect(e(GameTitle.ricochetAce, endless(ricochet: 4)), isFalse);
    expect(e(GameTitle.ricochetAce, endless(ricochet: 5)), isTrue);
    expect(e(GameTitle.million, endless(score: 999999)), isFalse);
    expect(e(GameTitle.million, endless(score: 1000000)), isTrue);
    expect(
      e(
        GameTitle.bossHunter,
        const Records(bossRush: BossRushRecord(bestBosses: 2)),
      ),
      isFalse,
    );
    expect(
      e(
        GameTitle.bossHunter,
        const Records(bossRush: BossRushRecord(bestBosses: 3)),
      ),
      isTrue,
    );
  });

  test('ステージのクリアと星の合計', () {
    expect(
      GameTitle.firstStep.earnedBy(
        const Records(stages: {'1-1': StageRecord(bestScore: 5)}),
      ),
      isFalse,
    );
    expect(
      GameTitle.firstStep.earnedBy(
        const Records(stages: {'1-1': StageRecord(cleared: true)}),
      ),
      isTrue,
    );
    Records stars(int n) => Records(
      stages: {
        for (var i = 0; i < 10; i++)
          's$i': StageRecord(
            stars: [for (var k = 0; k < 3; k++) i * 3 + k < n],
          ),
      },
    );
    expect(GameTitle.starCollector.earnedBy(stars(29)), isFalse);
    expect(GameTitle.starCollector.earnedBy(stars(30)), isTrue);
  });

  test('キーのない・壊れた記録は未獲得', () {
    expect(earnedTitles(Records.decode('{}').records), isEmpty);
    expect(earnedTitles(Records.decode('{"version":1}').records), isEmpty);
    expect(earnedTitles(Records.decode('not json').records), isEmpty);
    expect(
      earnedTitles(
        Records.decode(
          '{"endless":{"bestRound":"x","bestBlast":null},"stages":{"a":3},'
          '"bossRush":[]}',
        ).records,
      ),
      isEmpty,
    );
  });

  group('見た印', () {
    Future<(ProviderContainer, SharedPreferences)> load([
      Map<String, Object> prefs = const {},
    ]) async {
      SharedPreferences.setMockInitialValues(prefs);
      final sp = await SharedPreferences.getInstance();
      final c = ProviderContainer(
        overrides: [sharedPrefsProvider.overrideWithValue(sp)],
      );
      addTearDown(c.dispose);
      return (c, sp);
    }

    test('キーがなければ全部見ていない。見たら保存し、読み直しても残る', () async {
      final (c, sp) = await load();
      expect(c.read(titlesViewedProvider), isEmpty);
      c.read(titlesViewedProvider.notifier).markViewed({GameTitle.firstStep});
      expect(c.read(titlesViewedProvider), {'firstStep'});
      expect(jsonDecode(sp.getString(TitlesViewedNotifier.key)!), [
        'firstStep',
      ]);
      final c2 = ProviderContainer(
        overrides: [sharedPrefsProvider.overrideWithValue(sp)],
      );
      addTearDown(c2.dispose);
      expect(c2.read(titlesViewedProvider), {'firstStep'});
    });

    test('壊れた保存は何も見ていない扱い', () async {
      for (final raw in ['oops', '{"a":1}', '[1,"nope"]']) {
        final (c, _) = await load({TitlesViewedNotifier.key: raw});
        expect(c.read(titlesViewedProvider), isEmpty, reason: raw);
      }
    });
  });
}
