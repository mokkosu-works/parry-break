import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parry_break/core/core.dart';
import 'package:parry_break/services/records.dart';
import 'package:parry_break/services/settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/helpers.dart';

void main() {
  group('StageRecord', () {
    test('hasStar は記録より後ろの条件を未達成として扱う', () {
      const r = StageRecord(stars: [true, false]);
      expect(r.hasStar(0), isTrue);
      expect(r.hasStar(1), isFalse);
      expect(r.hasStar(2), isFalse);
      expect(r.starCount, 1);
    });

    test('JSON を往復しても同じ値になる', () {
      final r = StageRecord.fromJson(
        const StageRecord(
          cleared: true,
          bestScore: 1200,
          stars: [true, false],
        ).toJson(),
      );
      expect(r.cleared, isTrue);
      expect(r.bestScore, 1200);
      expect(r.stars, [true, false]);
    });
  });

  test('ステージの星は一度達成したら残る', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(
      overrides: [sharedPrefsProvider.overrideWithValue(prefs)],
    );
    addTearDown(container.dispose);
    final notifier = container.read(recordsProvider.notifier);

    StageResult result({required bool cleared, int score = 0}) =>
        StageResult(cleared: cleared, score: score, stats: RunStats());
    notifier.submitStage('1-1', result(cleared: true, score: 500), [
      true,
      false,
      true,
    ]);
    notifier.submitStage('1-1', result(cleared: false), [false, true, false]);

    final rec = container.read(recordsProvider).stage('1-1');
    expect(rec.stars, [true, true, true]);
    expect(rec.cleared, isTrue);
    expect(rec.bestScore, 500);
  });

  group('難易度', () {
    final campaign = Campaign.fromJson(
      jsonDecode(File('assets/stages/campaign.json').readAsStringSync())
          as Map<String, Object?>,
      endlessContent,
    );
    final s1 = campaign.stage('1-1')!, s2 = campaign.stage('1-2')!;

    Future<ProviderContainer> container([
      Map<String, Object> prefs = const {},
    ]) async {
      SharedPreferences.setMockInitialValues(prefs);
      final sp = await SharedPreferences.getInstance();
      final c = ProviderContainer(
        overrides: [sharedPrefsProvider.overrideWithValue(sp)],
      );
      addTearDown(c.dispose);
      return c;
    }

    StageResult clear(int score) =>
        StageResult(cleared: true, score: score, stats: RunStats());

    test('記録は難易度ごとに分けて残し、NORMAL は以前と同じキーを使う', () async {
      final c = await container();
      final n = c.read(recordsProvider.notifier);
      n.submitStage('1-1', clear(1000), [true, false, false]);
      n.submitStage('1-1', clear(5000), [
        true,
        true,
        false,
      ], difficulty: Difficulty.hard);
      final r = c.read(recordsProvider);
      expect(r.stage('1-1').bestScore, 1000);
      expect(r.stage('1-1', Difficulty.hard).bestScore, 5000);
      expect(r.stage('1-1', Difficulty.hard).starCount, 2);
      expect(r.stage('1-1', Difficulty.easy).cleared, isFalse);
      expect(
        r.toJson()['stages'],
        containsPair('1-1', isA<Map<String, Object?>>()),
      );
      expect(
        r.toJson()['stages'],
        containsPair('1-1@hard', isA<Map<String, Object?>>()),
      );
    });

    test('どの難易度でクリアしても次のステージが開く', () async {
      final c = await container();
      expect(c.read(recordsProvider).isUnlocked(campaign, s2), isFalse);
      c.read(recordsProvider.notifier).submitStage('1-1', clear(1000), [
        true,
      ], difficulty: Difficulty.easy);
      expect(c.read(recordsProvider).isUnlocked(campaign, s2), isTrue);
      expect(c.read(recordsProvider).isUnlocked(campaign, s1), isTrue);
    });

    test('ランキングの合計は、ステージごとに難易度をまたいだ最高スコアを足す', () async {
      final c = await container();
      final n = c.read(recordsProvider.notifier);
      n.submitStage('1-1', clear(1000), [true]);
      n.submitStage('1-1', clear(3000), [true], difficulty: Difficulty.hard);
      n.submitStage('1-2', clear(2000), [true], difficulty: Difficulty.easy);
      expect(c.read(recordsProvider).stagesTotal, 5000);
    });

    test('選んだ難易度は設定に保存される', () async {
      final c = await container();
      c
          .read(settingsProvider.notifier)
          .update((s) => s.copyWith(difficulty: Difficulty.hard));
      final raw = (await SharedPreferences.getInstance()).getString(
        'settings.v1',
      )!;
      expect(
        Settings.fromJson(jsonDecode(raw) as Map<String, Object?>).difficulty,
        Difficulty.hard,
      );
      expect(Settings.fromJson(const {}).difficulty, Difficulty.normal);
    });
  });

  group('壊れた保存データ (Issue #145)', () {
    Future<(ProviderContainer, SharedPreferences)> load(String raw) async {
      SharedPreferences.setMockInitialValues({'records': raw});
      final sp = await SharedPreferences.getInstance();
      final c = ProviderContainer(
        overrides: [sharedPrefsProvider.overrideWithValue(sp)],
      );
      addTearDown(c.dispose);
      return (c, sp);
    }

    StageResult clear(int score) =>
        StageResult(cleared: true, score: score, stats: RunStats());

    test('ステージの 1 件が壊れていても、他のステージとエンドレスの記録は読める', () async {
      const raw =
          '{"version":1,"endless":{"bestScore":5000},"stages":{"1-1":{"cleared":true},"1-2":"x"}}';
      final (c, sp) = await load(raw);
      final r = c.read(recordsProvider);
      expect(r.endless.bestScore, 5000);
      expect(r.stage('1-1').cleared, isTrue);
      expect(r.stages.containsKey('1-2'), isFalse);
      expect(
        sp.getString('records.broken'),
        raw,
        reason: '捨てた項目があるので、元のデータを退避する',
      );

      c
          .read(recordsProvider.notifier)
          .submitEndless(score: 100, round: 1, stats: RunStats());
      final saved = Records.fromJson(
        jsonDecode(sp.getString('records')!) as Map<String, Object?>,
      );
      expect(saved.endless.bestScore, 5000);
      expect(saved.stage('1-1').cleared, isTrue);
      expect(sp.getString('records.broken'), raw);
    });

    test('項目の型が違うときは、その項目だけ初期値にして残りは読む', () async {
      const raw =
          '{"version":1,"endless":{"bestScore":"x","bestRound":7},'
          '"stages":{"1-1":{"cleared":"yes","bestScore":800,"stars":[true,false]},"1-2":{"cleared":true,"stars":3}}}';
      final (c, sp) = await load(raw);
      final r = c.read(recordsProvider);
      expect(r.endless.bestScore, 0);
      expect(r.endless.bestRound, 7);
      expect(r.stage('1-1').cleared, isFalse);
      expect(r.stage('1-1').bestScore, 800);
      expect(r.stage('1-1').stars, [true, false]);
      expect(r.stage('1-2').cleared, isTrue);
      expect(r.stage('1-2').stars, isEmpty);
      expect(sp.getString('records.broken'), raw);
    });

    test('JSON として読めないときは、元の文字列を records.broken に残して初期値で始める', () async {
      const raw = '{"version":1,"endless":{"bestScore":50';
      final (c, sp) = await load(raw);
      expect(c.read(recordsProvider).endless.bestScore, 0);
      expect(sp.getString('records.broken'), raw);

      c.read(recordsProvider.notifier).submitStage('1-1', clear(300), [true]);
      expect(sp.getString('records.broken'), raw, reason: '保存しても退避したデータは残る');
      expect(sp.getString('records'), isNot(raw));
    });

    test('最上位が JSON のオブジェクトでないときも退避して初期値で始める', () async {
      final (c, sp) = await load('[1,2]');
      expect(c.read(recordsProvider).stages, isEmpty);
      expect(sp.getString('records.broken'), '[1,2]');
    });

    test('今より新しい version のデータは、読める項目を読み、元のデータを退避する', () async {
      final raw = jsonEncode({
        'version': Records.version + 1,
        'endless': {'bestScore': 9000, 'newField': 1},
        'stages': {
          '1-1': {
            'cleared': true,
            'bestScore': 700,
            'stars': [true],
          },
        },
        'future': {'x': 1},
      });
      final (c, sp) = await load(raw);
      final r = c.read(recordsProvider);
      expect(r.endless.bestScore, 9000);
      expect(r.stage('1-1').bestScore, 700);
      expect(sp.getString('records.broken'), raw);

      c
          .read(recordsProvider.notifier)
          .submitEndless(score: 10, round: 1, stats: RunStats());
      expect(sp.getString('records.broken'), raw, reason: '新しい版のデータは上書きで失わない');
    });

    test('正しいデータでは退避しない', () async {
      final raw = jsonEncode(
        const Records(
          endless: EndlessRecord(bestScore: 10),
          stages: {
            '1-1': StageRecord(
              cleared: true,
              bestScore: 5,
              stars: [true, false],
            ),
          },
        ).toJson(),
      );
      final (c, sp) = await load(raw);
      expect(c.read(recordsProvider).stage('1-1').stars, [true, false]);
      expect(sp.getString('records.broken'), isNull);
    });

    test('version がない古い形式も、退避せずに読む', () async {
      final (c, sp) = await load('{"endless":{"bestScore":42},"stages":{}}');
      expect(c.read(recordsProvider).endless.bestScore, 42);
      expect(sp.getString('records.broken'), isNull);
    });
  });

  group('エンドレス EASY の記録 (endlessEasy)', () {
    Future<(ProviderContainer, SharedPreferences)> load([String? raw]) async {
      SharedPreferences.setMockInitialValues({'records': ?raw});
      final sp = await SharedPreferences.getInstance();
      final c = ProviderContainer(
        overrides: [sharedPrefsProvider.overrideWithValue(sp)],
      );
      addTearDown(c.dispose);
      return (c, sp);
    }

    test('endlessEasy のない古いデータは、EASY を空として読む (endless はそのまま)', () async {
      final (c, _) = await load(
        '{"version":1,"endless":{"bestScore":5000,"plays":2},"stages":{}}',
      );
      final r = c.read(recordsProvider);
      expect(r.endless.bestScore, 5000);
      expect(r.endlessEasy.bestScore, 0);
      expect(r.endlessEasy.plays, 0);
      expect(r.endlessOf(Difficulty.easy).bestScore, 0);
      expect(r.endlessOf(Difficulty.normal).bestScore, 5000);
    });

    test('bossRush のない古いデータは記録なしとして読み、既存の記録は変わらない', () async {
      final (c, sp) = await load(
        '{"version":1,"endless":{"bestScore":5000,"plays":2},"stages":{}}',
      );
      final r = c.read(recordsProvider);
      expect(r.bossRush.played, isFalse);
      expect(r.bossRush.bestBosses, 0);
      expect(r.endless.bestScore, 5000);
      expect(sp.getString('records.broken'), isNull, reason: '退避しない');
      expect(r.toJson().containsKey('bossRush'), isFalse);
    });

    test('bossRush の記録は保存 → 読み込みで同じになり、下がらない', () async {
      final (c, sp) = await load();
      final n = c.read(recordsProvider.notifier);
      expect(n.submitBossRush(bosses: 1, score: 5000), isTrue);
      expect(
        n.submitBossRush(bosses: 2, score: 100),
        isTrue,
        reason: '数が多いほうが上',
      );
      expect(n.submitBossRush(bosses: 1, score: 9999), isFalse);
      expect(n.submitBossRush(bosses: 2, score: 50), isFalse);
      expect(
        n.submitBossRush(bosses: 2, score: 300),
        isTrue,
        reason: '同じ数ならスコア',
      );
      final c2 = ProviderContainer(
        overrides: [sharedPrefsProvider.overrideWithValue(sp)],
      );
      addTearDown(c2.dispose);
      final r = c2.read(recordsProvider);
      expect(r.bossRush.bestBosses, 2);
      expect(r.bossRush.bestScore, 300);
      expect(sp.getString('records.broken'), isNull);
    });

    test('bossRush を足しても、エンドレス・ステージの記録の保存は変わらない', () async {
      final (c, _) = await load();
      final n = c.read(recordsProvider.notifier);
      n.submitEndless(score: 900, round: 5, stats: RunStats());
      n.submitBossRush(bosses: 3, score: 1);
      final r = c.read(recordsProvider);
      expect(r.endless.bestScore, 900);
      expect(r.bossRush.bestBosses, 3);
    });

    test('bossDrill のない古いデータは記録なしとして読み、既存の記録は変わらない', () async {
      final (c, sp) = await load(
        '{"version":1,"endless":{"bestScore":5000,"plays":2},"stages":{}}',
      );
      final r = c.read(recordsProvider);
      expect(r.bossDrill, isEmpty);
      expect(r.drillOf(10).cleared, isFalse);
      expect(r.endless.bestScore, 5000);
      expect(sp.getString('records.broken'), isNull, reason: '退避しない');
      expect(r.toJson().containsKey('bossDrill'), isFalse, reason: '遊ぶまで書かない');
    });

    test('bossDrill の記録は、クリアしたときだけ、短いほうに更新される', () async {
      final (c, sp) = await load();
      final n = c.read(recordsProvider.notifier);
      expect(n.submitBossDrill(boss: 20, time: 90.5, score: 1000), isTrue);
      expect(n.submitBossDrill(boss: 20, time: 95, score: 9999), isFalse);
      expect(n.submitBossDrill(boss: 20, time: 90.5, score: 900), isFalse);
      expect(n.submitBossDrill(boss: 20, time: 90.5, score: 1100), isTrue);
      expect(n.submitBossDrill(boss: 20, time: 80.1, score: 10), isTrue);
      expect(n.submitBossDrill(boss: 10, time: 50, score: 5), isTrue);
      expect(
        n.submitBossDrill(boss: 40, time: 1, score: 1),
        isFalse,
        reason: '選べないボス',
      );
      expect(n.submitBossDrill(boss: 30, time: 0, score: 1), isFalse);
      final c2 = ProviderContainer(
        overrides: [sharedPrefsProvider.overrideWithValue(sp)],
      );
      addTearDown(c2.dispose);
      final r = c2.read(recordsProvider);
      expect(r.drillOf(20).bestTime, 80.1);
      expect(r.drillOf(20).bestScore, 10);
      expect(r.drillOf(10).bestTime, 50);
      expect(r.drillOf(30).cleared, isFalse);
      expect(sp.getString('records.broken'), isNull);
    });

    test('bossDrill の壊れた値・負の値は記録なしとして読み、ほかは残す', () async {
      final (c, sp) = await load(
        '{"version":1,"endless":{"bestScore":5000},"stages":{},'
        '"bossDrill":{"10":{"bestTime":-3,"bestScore":5},'
        '"20":{"bestTime":"x","bestScore":5},'
        '"30":{"bestTime":61.5,"bestScore":700},'
        '"99":{"bestTime":1,"bestScore":1}}}',
      );
      final r = c.read(recordsProvider);
      expect(r.drillOf(10).cleared, isFalse);
      expect(r.drillOf(20).cleared, isFalse);
      expect(r.drillOf(30).bestTime, 61.5);
      expect(r.drillOf(30).bestScore, 700);
      expect(r.endless.bestScore, 5000);
      expect(sp.getString('records.broken'), isNotNull, reason: '元を退避する');
      final (c2, _) = await load('{"version":1,"bossDrill":"x"}');
      expect(c2.read(recordsProvider).bossDrill, isEmpty);
    });

    test('bossDrill を足しても、ボスラッシュ・エンドレスの保存で消えない', () async {
      final (c, _) = await load();
      final n = c.read(recordsProvider.notifier);
      n.submitBossDrill(boss: 10, time: 40, score: 7);
      n.submitEndless(score: 900, round: 5, stats: RunStats());
      n.submitBossRush(bosses: 1, score: 1);
      final r = c.read(recordsProvider);
      expect(r.drillOf(10).bestTime, 40);
      expect(r.endless.bestScore, 900);
    });

    test('sprint の記録は、スコアが高いほう (同点ならラウンド数が多いほう) に更新される', () async {
      final (c, sp) = await load();
      final n = c.read(recordsProvider.notifier);
      expect(c.read(recordsProvider).toJson().containsKey('sprint'), isFalse);
      expect(n.submitSprint(score: 12000, rounds: 4), isTrue);
      expect(n.submitSprint(score: 9000, rounds: 9), isFalse);
      expect(n.submitSprint(score: 12000, rounds: 3), isFalse);
      expect(n.submitSprint(score: 12000, rounds: 5), isTrue);
      expect(n.submitSprint(score: -1, rounds: 9), isFalse);
      final c2 = ProviderContainer(
        overrides: [sharedPrefsProvider.overrideWithValue(sp)],
      );
      addTearDown(c2.dispose);
      final r = c2.read(recordsProvider);
      expect(r.sprint.bestScore, 12000);
      expect(r.sprint.bestRounds, 5);
      expect(sp.getString('records.broken'), isNull);
    });

    test('sprint がない古いデータ・壊れた値・負の値は記録なしとして読む', () async {
      final (c, _) = await load('{"version":1,"endless":{"bestScore":5000}}');
      expect(c.read(recordsProvider).sprint.played, isFalse);
      expect(c.read(recordsProvider).endless.bestScore, 5000);
      for (final bad in [
        '"x"',
        '{"bestScore":"a","bestRounds":2}',
        '{"bestScore":-5,"bestRounds":2}',
        '{"bestScore":100,"bestRounds":-1}',
      ]) {
        final (c2, sp) = await load(
          '{"version":1,"endless":{"bestScore":5000},"sprint":$bad}',
        );
        final r = c2.read(recordsProvider);
        expect(r.sprint.played, isFalse, reason: bad);
        expect(r.endless.bestScore, 5000, reason: bad);
        expect(sp.getString('records.broken'), isNotNull, reason: bad);
      }
    });

    test('sprint を足しても、ほかの記録の保存で消えない (逆も同じ)', () async {
      final (c, _) = await load();
      final n = c.read(recordsProvider.notifier);
      n.submitSprint(score: 700, rounds: 2);
      n.submitEndless(score: 900, round: 5, stats: RunStats());
      n.submitBossRush(bosses: 1, score: 1);
      n.submitBossDrill(boss: 10, time: 40, score: 7);
      var r = c.read(recordsProvider);
      expect(r.sprint.bestScore, 700);
      n.submitSprint(score: 800, rounds: 3);
      r = c.read(recordsProvider);
      expect(r.endless.bestScore, 900);
      expect(r.bossRush.bestBosses, 1);
      expect(r.drillOf(10).bestTime, 40);
    });

    test('mirror の記録は、スコアが高いほう (同点ならラウンド数が多いほう) に更新される', () async {
      final (c, sp) = await load();
      final n = c.read(recordsProvider.notifier);
      expect(c.read(recordsProvider).toJson().containsKey('mirror'), isFalse);
      expect(n.submitMirror(score: 12000, rounds: 4), isTrue);
      expect(n.submitMirror(score: 9000, rounds: 9), isFalse);
      expect(n.submitMirror(score: 12000, rounds: 3), isFalse);
      expect(n.submitMirror(score: 12000, rounds: 5), isTrue);
      expect(n.submitMirror(score: -1, rounds: 9), isFalse);
      final c2 = ProviderContainer(
        overrides: [sharedPrefsProvider.overrideWithValue(sp)],
      );
      addTearDown(c2.dispose);
      final r = c2.read(recordsProvider);
      expect(r.mirror.bestScore, 12000);
      expect(r.mirror.bestRounds, 5);
      expect(sp.getString('records.broken'), isNull);
    });

    test('mirror がない古いデータ・壊れた値・負の値は記録なしとして読む', () async {
      final (c, _) = await load('{"version":1,"endless":{"bestScore":5000}}');
      expect(c.read(recordsProvider).mirror.played, isFalse);
      expect(c.read(recordsProvider).endless.bestScore, 5000);
      for (final bad in [
        '"x"',
        '{"bestScore":"a","bestRounds":2}',
        '{"bestScore":-5,"bestRounds":2}',
        '{"bestScore":100,"bestRounds":-1}',
      ]) {
        final (c2, sp) = await load(
          '{"version":1,"endless":{"bestScore":5000},"mirror":$bad}',
        );
        final r = c2.read(recordsProvider);
        expect(r.mirror.played, isFalse, reason: bad);
        expect(r.endless.bestScore, 5000, reason: bad);
        expect(sp.getString('records.broken'), isNotNull, reason: bad);
      }
    });

    test('mirror を足しても、ほかの記録の保存で消えない (逆も同じ)', () async {
      final (c, _) = await load();
      final n = c.read(recordsProvider.notifier);
      n.submitSprint(score: 11, rounds: 1);
      n.submitMirror(score: 700, rounds: 2);
      n.submitEndless(score: 900, round: 5, stats: RunStats());
      n.submitBossRush(bosses: 1, score: 1);
      n.submitBossDrill(boss: 10, time: 40, score: 7);
      var r = c.read(recordsProvider);
      expect(r.mirror.bestScore, 700);
      expect(r.sprint.bestScore, 11);
      n.submitMirror(score: 800, rounds: 3);
      r = c.read(recordsProvider);
      expect(r.endless.bestScore, 900);
      expect(r.bossRush.bestBosses, 1);
      expect(r.drillOf(10).bestTime, 40);
    });

    test('EASY の記録は NORMAL と混ざらない', () async {
      final (c, sp) = await load();
      final n = c.read(recordsProvider.notifier);
      expect(n.submitEndless(score: 900, round: 5, stats: RunStats()), isTrue);
      expect(
        n.submitEndless(
          score: 5000,
          round: 9,
          stats: RunStats(),
          difficulty: Difficulty.easy,
        ),
        isTrue,
        reason: 'EASY の自己ベストは EASY の記録と比べる',
      );
      expect(
        n.submitEndless(score: 700, round: 2, stats: RunStats()),
        isFalse,
        reason: 'NORMAL の自己ベスト 900 は EASY の 5000 に影響されない',
      );
      final r = c.read(recordsProvider);
      expect(r.endless.bestScore, 900);
      expect(r.endless.bestRound, 5);
      expect(r.endlessEasy.bestScore, 5000);
      expect(r.endlessEasy.bestRound, 9);
      // 回数は難易度を問わず合計 (はじめの防壁の判定)
      expect(r.endless.plays, 2);
      expect(r.endlessEasy.plays, 1);
      expect(r.endlessPlays, 3);
      // ステージの結果を記録しても EASY の記録を失わない
      n.submitStage(
        '1-1',
        StageResult(cleared: true, score: 100, stats: RunStats()),
        const [true],
      );
      expect(c.read(recordsProvider).endlessEasy.bestScore, 5000);
      // 保存は `records` キーのまま、後ろ互換の項目が足されるだけ
      final json = jsonDecode(sp.getString('records')!) as Map<String, Object?>;
      expect((json['endless'] as Map)['bestScore'], 900);
      expect((json['endlessEasy'] as Map)['bestScore'], 5000);
      expect(json['version'], 1);
      final back = Records.fromJson(json);
      expect(back.endlessEasy.bestScore, 5000);
      expect(back.endless.bestScore, 900);
    });
  });
}
