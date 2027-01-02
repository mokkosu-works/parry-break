import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:parry_break/core/blocks/explosive.dart';
import 'package:parry_break/core/blocks/turret.dart';
import 'package:parry_break/core/core.dart';

import 'helpers.dart';

void main() {
  final campaign = Campaign.fromJson(
    jsonDecode(File('assets/stages/campaign.json').readAsStringSync())
        as Map<String, Object?>,
    endlessContent,
  );

  test('10-4〜10-6: 星が 3 つ・ラウンドが 1 つで、配置が盤面に収まり、導火線 (D) を使う (#337)', () {
    for (final id in ['10-4', '10-5', '10-6']) {
      final s = campaign.stage(id)!;
      expect(s.stars, hasLength(3), reason: id);
      expect(s.rounds, hasLength(1), reason: id);
      final rows = (s.rounds.single.content as LayoutContent).rows;
      expect(rows.every((r) => r.length == Field.cols), isTrue, reason: id);
      expect(rows.any((r) => r.contains('D')), isTrue, reason: id);
      expect(s.title.of('ja'), isNotEmpty);
      expect(s.title.of('en'), isNotEmpty);
      final w = World(mode: StageMode(s))..start();
      expect(w.blocks.every((b) => b.hp > 0), isTrue, reason: id);
    }
    // 10-5 は導火線の列の端に爆薬がある
    final rows =
        (campaign.stage('10-5')!.rounds.single.content as LayoutContent).rows;
    expect(rows[1], contains('BD'));
    expect(rows[1], contains('DB'));
  });

  test('すべてのステージを読み込め、ID が重複しない', () {
    final ids = campaign.stages.map((s) => s.id).toList();
    expect(ids.toSet().length, ids.length);
    expect(campaign.chapters.first.stages.first.title.of('ja'), 'はじめの一撃');
    for (final s in campaign.stages) {
      expect(s.stars, isNotEmpty, reason: s.id);
      final w = World(mode: StageMode(s))..start();
      expect(w.blocks, isNotEmpty, reason: s.id);
    }
  });

  test('第 1〜6 章は 10 ステージで、最後はボス 1〜6 を順に使う。第 7 章は 7-1〜7-6、第 8 章は 8-1〜8-3、第 9 章は 9-1〜9-6、第 10 章は 10-1〜10-6', () {
    expect(campaign.chapters, hasLength(10));
    expect(
      [for (final s in campaign.chapters[9].stages) s.id],
      ['10-1', '10-2', '10-3', '10-4', '10-5', '10-6'],
    );
    // 導火線ブロック (D) が配置に使われている
    for (final s in campaign.chapters[9].stages) {
      final rows = [
        for (final r in s.rounds)
          if (r.content is LayoutContent) ...(r.content as LayoutContent).rows,
      ];
      expect(rows.any((r) => r.contains('D')), isTrue, reason: s.id);
    }
    expect(
      [for (final s in campaign.chapters[8].stages) s.id],
      ['9-1', '9-2', '9-3', '9-4', '9-5', '9-6'],
    );
    expect(
      [for (final s in campaign.chapters[7].stages) s.id],
      ['8-1', '8-2', '8-3'],
    );
    expect(
      [for (final s in campaign.chapters[6].stages) s.id],
      ['7-1', '7-2', '7-3', '7-4', '7-5', '7-6'],
    );
    for (final (i, ch) in campaign.chapters.take(6).indexed) {
      expect(ch.stages, hasLength(10), reason: ch.id);
      expect(
        [for (final s in ch.stages) s.id],
        [for (var k = 1; k <= 10; k++) '${i + 1}-$k'],
        reason: ch.id,
      );
      expect(ch.stages.last.rounds.single.boss?.index, i, reason: ch.id);
      expect(
        ch.stages.where((s) => s.rounds.any((w) => w.boss != null)),
        hasLength(1),
        reason: ch.id,
      );
    }
  });

  test('第 7 章 7-4〜7-6 は 14 幅の配置で、共鳴ブロックを含み、難易度が 7-3 から上がっていく (#306)', () {
    var prev = campaign.stage('7-3')!.rounds.single.difficulty;
    for (final (id, letters) in [
      ('7-4', 'QN'),
      ('7-5', 'QXN'),
      ('7-6', 'QBKN'),
    ]) {
      final s = campaign.stage(id)!;
      final w = s.rounds.single;
      final rows = (w.content as LayoutContent).rows;
      for (final r in rows) {
        expect(r.length, 14, reason: id);
      }
      final used = rows
          .join()
          .replaceAll('.', '')
          .replaceAll('T', '')
          .split('')
          .toSet();
      expect(used, letters.split('').toSet(), reason: id);
      expect(w.difficulty, greaterThan(prev), reason: id);
      prev = w.difficulty;
      expect(s.stars[0], isA<ClearStar>(), reason: id);
      expect(s.stars[2] is NoHitStar || s.stars[2] is TimeStar, isTrue);
    }
    expect(
      (campaign.stage('7-6')!.stars[1] as StatStar).kind,
      StatKind.chainBlast,
    );
  });

  test('第 9 章 9-4〜9-6 は増幅ブロックを含み、星の種類と難易度の並びが決まっている (#329)', () {
    var prev = campaign.stage('9-3')!.rounds.single.difficulty;
    for (final (id, letters, kind) in [
      ('9-4', 'ABN', StatKind.chainBlast),
      ('9-5', 'AQN', StatKind.returnKills),
      ('9-6', 'AKN', StatKind.returnKills),
    ]) {
      final s = campaign.stage(id)!;
      final w = s.rounds.single;
      final rows = (w.content as LayoutContent).rows;
      for (final r in rows) {
        expect(r.length, 14, reason: id);
      }
      final used = rows
          .join()
          .replaceAll('.', '')
          .replaceAll('T', '')
          .split('')
          .toSet();
      expect(used, letters.split('').toSet(), reason: id);
      expect(w.difficulty, greaterThan(prev), reason: id);
      prev = w.difficulty;
      expect(s.stars[0], isA<ClearStar>(), reason: id);
      expect((s.stars[1] as StatStar).kind, kind, reason: id);
    }
    expect(campaign.stage('9-5')!.stars[2], isA<NoHitStar>());
    expect(campaign.stage('9-4')!.stars[2], isA<TimeStar>());
    expect(campaign.stage('9-6')!.stars[2], isA<TimeStar>());
  });

  test('ステージ名が章名と同じ文字列にならない (ステージ選択で見分けられるように)', () {
    for (final ch in campaign.chapters) {
      for (final lang in ['ja', 'en']) {
        // 「CHAPTER 2  FEVER TIME」「第2章 フィーバータイム」から章の番号を除いた名前
        final name = ch.title
            .of(lang)
            .replaceFirst(RegExp(r'^(CHAPTER\s+\d+|第\d+章)\s+'), '');
        for (final s in ch.stages) {
          expect(s.title.of(lang), isNot(name), reason: '${s.id} ($lang)');
        }
      }
    }
  });

  test('新しい攻撃ブロックは、説明付きのステージで初めて登場する', () {
    final seen = <String>{};
    for (final s in campaign.stages) {
      for (final w in s.rounds) {
        final c = w.content;
        if (c is! LayoutContent) continue;
        final ids = {
          for (var r = 0; r < c.rows.length; r++)
            for (var k = 0; k < 14; k++)
              if (c.rows[r][k] != '.') c.blockIdAt(r, k),
        };
        for (final (id, intro) in [
          ('F', 'spread'),
          ('G', 'gatling'),
          ('O', 'ring'),
          ('Z', 'spiral'),
          ('P', 'sniper'),
        ]) {
          if (ids.contains(id) && seen.add(id)) {
            expect(w.introKey, 'intro.$intro', reason: '${s.id} で $id が初登場');
          }
        }
      }
    }
    expect(seen, {'F', 'G', 'O', 'Z', 'P'});
  });

  // 同じ配置を別の面で使い回すと、遊ぶ側には同じ面に見える (#165)。
  // 意図して使い回すときは、ここに '<面>:<ラウンド>' を足して理由を書く。
  test('別の面 (同じ面の別ラウンドも) で同じ配置を使っていない', () {
    const allowed = <String>{};
    final seen = <String, String>{};
    for (final s in campaign.stages) {
      for (final (i, w) in s.rounds.indexed) {
        final c = w.content;
        if (c is! LayoutContent) continue;
        final where = '${s.id}:${i + 1}';
        final key = [
          for (var r = 0; r < c.rows.length; r++)
            [
              for (var k = 0; k < c.rows[r].length; k++)
                c.rows[r][k] == '.' ? '.' : c.blockIdAt(r, k),
            ].join(),
        ].join('/');
        final prev = seen[key];
        if (prev != null && !allowed.contains(where)) {
          fail('$where は $prev と同じ配置');
        }
        seen[key] ??= where;
      }
    }
  });

  // design.md 6章「章とステージの並べ方」の難しさの並べ方 (#164)。ボス (10 番目) は除く。
  // 面の難易度は、その面のラウンドのうち最も高いもの (連戦は通しで見る)。
  test('難易度は章の中でおおむね上がり、章ごとに上がっていく (新しい攻撃ブロックの初登場から始まる章は例外)', () {
    const newAttackIntros = {
      'intro.spread',
      'intro.gatling',
      'intro.ring',
      'intro.spiral',
      'intro.sniper',
    };
    int level(StageDef s) => s.rounds.map((w) => w.difficulty).reduce(math.max);
    for (final (i, ch) in campaign.chapters.indexed) {
      final stages = ch.stages
          .where((s) => s.rounds.every((w) => w.content is! BossContent))
          .toList();
      // 章の中: 直前の面より 2 を超えて下げない
      for (var k = 1; k < stages.length; k++) {
        expect(
          level(stages[k]),
          greaterThanOrEqualTo(level(stages[k - 1]) - 2),
          reason: '${stages[k].id} が ${stages[k - 1].id} より下がりすぎている',
        );
      }
      if (i == 0) continue;
      final prev = campaign.chapters[i - 1].stages
          .where((s) => s.rounds.every((w) => w.content is! BossContent))
          .toList();
      final first = stages.first;
      final prevMax = prev.map(level).reduce(math.max);
      if (ch.id == 'ch07' || ch.id == 'ch10') {
        // 第 7 章 (共鳴)・第 10 章 (導火) は作りかけ。新しいブロックを覚える面なので、
        // 前の章の最大より少し下 (10 以内) から始めてよい
        expect(level(first), greaterThanOrEqualTo(prevMax - 10));
        continue;
      }
      // 章の終わり (いちばん難しい面) は、前の章より上
      expect(
        stages.map(level).reduce(math.max),
        greaterThan(prevMax),
        reason: ch.id,
      );
      // 章の最初の面は前の章の最大以上。新しい攻撃ブロックの初登場から始まる章だけは下げてよい
      if (!newAttackIntros.contains(first.rounds.first.introKey)) {
        expect(level(first), greaterThanOrEqualTo(prevMax), reason: first.id);
      }
    }
  });

  test('6-9 のラウンドは第6章の難易度帯 (50 以上) にある (#165)', () {
    expect([
      for (final w in campaign.stage('6-9')!.rounds) w.difficulty,
    ], everyElement(greaterThanOrEqualTo(50)));
  });

  // design.md 6章「章とステージの並べ方」の星とクリア条件の並べ方 (#166)。
  // 星の並び順は記録の互換のため変えられないので、方針から外れる面は例外として design.md に書いてある。
  test('星は ★1 がクリア、★3 が縛り (被弾なし・時間)。スコアの面は ★2 がスコア (例外は design.md に書いた面)', () {
    // ★3 が縛りでない面: 1-3 は貫通の練習で ★3 も判定の課題、スコアの面は ★3 がギミック
    const star3NotLimit = {'1-3', '2-8', '3-5', '5-7', '6-6'};
    // ★2 がギミックでなく縛りの面: 1-6 は反射を数える統計がない
    const star2Limit = {'1-6'};
    for (final s in campaign.stages) {
      expect(s.stars, hasLength(3), reason: s.id);
      expect(s.stars[0], isA<ClearStar>(), reason: s.id);
      final limit3 = s.stars[2] is NoHitStar || s.stars[2] is TimeStar;
      expect(limit3, !star3NotLimit.contains(s.id), reason: '${s.id} の ★3');
      final limit2 = s.stars[1] is NoHitStar || s.stars[1] is TimeStar;
      expect(limit2, star2Limit.contains(s.id), reason: '${s.id} の ★2');
      if (s.rounds.first.clear is ScoreClear) {
        expect(
          (s.stars[1] as StatStar).kind,
          StatKind.score,
          reason: '${s.id} はスコアの面',
        );
      }
    }
  });

  test('スコア・耐久のクリア条件の面は各章に 1 つずつ (第4章にはスコアの面を置かない)', () {
    // 第 7 章 (共鳴)・第 8 章 (明滅)・第 9 章 (増幅) は作りかけなので数えない
    for (final ch in campaign.chapters.take(6)) {
      int count(bool Function(ClearCondition) f) =>
          ch.stages.where((s) => s.rounds.any((w) => f(w.clear))).length;
      expect(
        count((c) => c is ScoreClear),
        ch.id == 'ch04' ? 0 : 1,
        reason: '${ch.id} のスコアの面',
      );
      expect(count((c) => c is SurviveClear), 1, reason: '${ch.id} の耐久の面');
    }
  });

  test('崩落の星がある面には、崩落の支点 (要石・ボスのコア) がある', () {
    final registry = standardBlocks();
    for (final s in campaign.stages) {
      if (!s.stars.any((c) => c is StatStar && c.kind == StatKind.collapse)) {
        continue;
      }
      final hasAnchor = s.rounds.any(
        (w) => switch (w.content) {
          BossContent() => true, // ボスのコアが支点になる
          final LayoutContent c => [
            for (var r = 0; r < c.rows.length; r++)
              for (var k = 0; k < c.rows[r].length; k++)
                if (c.rows[r][k] != '.') c.blockIdAt(r, k),
          ].any((id) => registry[id].anchor),
        },
      );
      expect(hasAnchor, isTrue, reason: '${s.id} は崩落の星があるのに、支点がない');
    }
  });

  test('エンドレスの配置を借りた面は、ステージ側に intro がなければエンドレスの説明を引き継ぐ', () {
    String? intro(String id) => campaign.stage(id)!.rounds.first.introKey;
    // 借りたラウンドの説明 (新しいブロックの初登場)
    expect(intro('1-2'), 'intro.keystone');
    expect(intro('1-4'), 'intro.turret');
    expect(intro('1-5'), 'intro.explosive');
    expect(intro('1-6'), 'intro.reflector');
    expect(intro('1-9'), 'intro.magnet');
    expect(intro('2-4'), 'intro.splitter');
    expect(intro('2-6'), 'intro.mirror');
    // ステージ側に intro があれば、そちらが優先される
    expect(intro('1-1'), 'intro.parry');
    expect(intro('1-3'), 'intro.pierce');
    expect(intro('1-7'), 'intro.score');
    expect(intro('1-8'), 'intro.survive');
    expect(intro('2-1'), 'intro.feverTime');
    expect(intro('4-1'), 'intro.spread');
    // 借りたラウンドに説明がなければ何も付かない (帯にはクリア条件が出る)
    expect(intro('2-2'), isNull);
    expect(intro('3-3'), isNull);
    // どの {"endless": n} の面も、ステージ側の intro か、エンドレスの R{n} の intro になる
    final raw = jsonDecode(
      File('assets/stages/campaign.json').readAsStringSync(),
    ) as Map<String, Object?>;
    for (final c in (raw['chapters'] as List).cast<Map<String, Object?>>()) {
      for (final s in (c['stages'] as List).cast<Map<String, Object?>>()) {
        for (final (i, r)
            in (s['rounds'] as List).cast<Map<String, Object?>>().indexed) {
          if (r['endless'] case final num n) {
            expect(
              campaign.stage(s['id'] as String)!.rounds[i].introKey,
              r['intro'] ?? endlessContent.intros[n.toInt()],
              reason: '${s['id']} の ${i + 1} ラウンド目',
            );
          }
        }
      }
    }
  });

  // 敵弾を出すのは砲台・爆薬の破片・ボス。崩落の瓦礫だけでは数が足りない。
  test('グレイズ・撃ち返しの星がある面には、敵弾を出すブロック (砲台・爆薬) かボスがある', () {
    final registry = standardBlocks();
    for (final s in campaign.stages) {
      if (!s.stars.any(
        (c) =>
            c is StatStar &&
            (c.kind == StatKind.graze || c.kind == StatKind.returnKills),
      )) {
        continue;
      }
      final hasGun = s.rounds.any(
        (w) => switch (w.content) {
          BossContent() => true, // ボスが弾を撃つ
          final LayoutContent c =>
            [
              for (var r = 0; r < c.rows.length; r++)
                for (var k = 0; k < c.rows[r].length; k++)
                  if (c.rows[r][k] != '.') c.blockIdAt(r, k),
            ].any(
              (id) =>
                  registry[id] is GunBlock || registry[id] is ExplosiveBlock,
            ),
        },
      );
      expect(hasGun, isTrue, reason: '${s.id} は敵弾を使う星があるのに、敵弾を出すブロックがない');
    }
  });

  test('エンドレスのボスの番号を指定したステージでも、ボスではなく配置になる', () {
    final s = campaign.stage('2-4')!; // エンドレスの R20 (分裂の学習ラウンド)
    final w = World(mode: StageMode(s))..start();
    expect(w.boss, isNull);
    expect(w.blocks.any((b) => b.type == 'S'), isTrue);
  });

  test('生存ステージは時間が来たらクリアになり、モードが終わる', () {
    final s = campaign.stage('1-8')!; // 防衛線を死守せよ (40 秒耐える)
    final w = World(mode: StageMode(s))..start();
    final events = run(w, 50, before: autopilot(w));
    if (w.phase == WorldPhase.over) return; // 自動操作が先に落とした場合は判定しない
    expect(events.whereType<RoundCleared>(), hasLength(1));
    expect(events.whereType<StageCompleted>(), hasLength(1));
    expect(w.phase, WorldPhase.completed);
  });

  test('耐久のステージは発射しないまま制限時間を過ぎてもクリアにならない (#100)', () {
    final s = campaign.stage('5-5')!; // 狙撃戦 (50 秒耐える)
    final w = World(mode: StageMode(s))..start();
    final events = run(w, 60); // 入力なし = 発射しない
    expect(events.whereType<RoundCleared>(), isEmpty);
    expect(w.roundTime, 0);
    expect(w.phase, WorldPhase.over);
    expect(w.overReason, 'BLOCKS BREACHED');
  });

  test('星の判定', () {
    final s = campaign.stage('1-4')!; // clear / returnKills 3 / noHit
    final stats = RunStats()..returnKills = 3;
    expect(s.evaluate(StageResult(cleared: true, score: 0, stats: stats)), [
      true,
      true,
      true,
    ]);
    stats.hurt = 1;
    expect(s.evaluate(StageResult(cleared: true, score: 0, stats: stats)), [
      true,
      true,
      false,
    ]);
    expect(s.evaluate(StageResult(cleared: false, score: 0, stats: stats)), [
      false,
      false,
      false,
    ]);
  });

  group('JSON の読み込み', () {
    test('星の条件を種類ごとに読み分ける', () {
      expect(StarCondition.fromJson({'type': 'clear'}), isA<ClearStar>());
      expect(StarCondition.fromJson({'type': 'noHit'}), isA<NoHitStar>());
      expect(
        StarCondition.fromJson({'type': 'time', 'value': 45}),
        isA<TimeStar>().having((t) => t.seconds, 'seconds', 45),
      );
      expect(
        StarCondition.fromJson({'type': 'score', 'value': 1000}),
        isA<StatStar>()
            .having((t) => t.kind, 'kind', StatKind.score)
            .having((t) => t.value, 'value', 1000),
      );
      expect(
        StarCondition.fromJson({'type': 'just', 'value': 3}),
        isA<StatStar>().having((t) => t.kind, 'kind', StatKind.just),
      );
    });

    test('星の条件の形が合わなければ例外', () {
      expect(
        () => StarCondition.fromJson({'type': 'time'}),
        throwsFormatException,
      );
      expect(() => StarCondition.fromJson({'value': 3}), throwsFormatException);
      expect(
        () => StarCondition.fromJson({'type': 'unknown', 'value': 3}),
        throwsArgumentError,
      );
    });

    Campaign one(Map<String, Object?> round) => Campaign.fromJson({
      'chapters': [
        {
          'id': 'c',
          'title': 'C',
          'stages': [
            {
              'id': 's',
              'title': 'S',
              'rounds': [round],
            },
          ],
        },
      ],
    }, endlessContent);

    test('ラウンドの書き方ごとに中身と既定の難易度が決まる', () {
      final rows = one({
        'rows': ['..NN..', '..XX..'],
        'legend': {'X': 'T'},
      }).stage('s')!.rounds.single;
      expect(rows.difficulty, 1);
      expect((rows.content as LayoutContent).blockIdAt(1, 2), 'T');

      final fromEndless = one({'endless': 4}).stage('s')!.rounds.single;
      expect(fromEndless.difficulty, 4);
      expect(fromEndless.content, isA<LayoutContent>());

      final boss = one({'boss': 0}).stage('s')!.rounds.single;
      expect(boss.difficulty, endlessContent.bossEvery);
      expect(boss.boss, same(endlessContent.bosses.first));

      expect(
        one({'boss': 0, 'difficulty': 3}).stage('s')!.rounds.single.difficulty,
        3,
      );
    });

    test('星を書かないステージはクリアだけ、中身のないラウンドは例外', () {
      expect(one({'endless': 1}).stage('s')!.stars.single, isA<ClearStar>());
      expect(() => one({'difficulty': 2}), throwsFormatException);
    });

    test('言語ごとの文字列', () {
      expect(LocalizedText.fromJson({'ja': 'あ', 'en': 'a'}).of('ja'), 'あ');
      expect(LocalizedText.fromJson({'ja': 'あ'}).of('en'), 'あ');
      expect(LocalizedText.fromJson('plain').of('ja'), 'plain');
      expect(LocalizedText.fromJson(null).of('en'), '');
    });
  });

  // Issue #147: 鍵のかかったステージに、どれをクリアすると開くかを出す
  test('開くためにクリアするステージ: 章の途中は 1 つ前、章の最初は前の章の最後', () {
    String? by(String id) => campaign.unlockedBy(campaign.stage(id)!)?.id;
    expect(by('1-1'), isNull);
    expect(by('1-2'), '1-1');
    expect(by('1-10'), '1-9');
    expect(by('2-1'), '1-10');
    expect(by('2-2'), '2-1');
    expect(by('6-1'), '5-10');
  });
}
