// Issue #308: タイトルから BOSS RUSH を選ぶと R10 のボスが始まり、倒すと次のボスへ進む。
// ミスすると BOSSES n/3、3 体倒すと BOSS RUSH CLEAR が出て、記録は下がらない。
//
//   SHOT_DIR=build/claude flutter drive -d <デバイス ID> \
//     --driver=test_driver/integration_test.dart --target=integration_test/boss_rush_test.dart
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:parry_break/core/core.dart';
import 'package:parry_break/game/game_screen.dart';
import 'package:parry_break/main.dart';
import 'package:parry_break/render/field_painter.dart';
import 'package:parry_break/services/content.dart';
import 'package:parry_break/services/leaderboard.dart';
import 'package:parry_break/services/records.dart';
import 'package:parry_break/services/settings.dart';
import 'package:parry_break/ui/title/title_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  Future<void> wait(WidgetTester t, double seconds) =>
      t.pump(Duration(milliseconds: (seconds * 1000).round()));

  var surfaceConverted = false;
  Future<void> shot(WidgetTester t, String name) async {
    if (Platform.isAndroid && !surfaceConverted) {
      await binding.convertFlutterSurfaceToImage();
      surfaceConverted = true;
      await t.pump();
    }
    await binding.takeScreenshot(name);
  }

  World world(WidgetTester t) => t
      .widgetList<CustomPaint>(find.byType(CustomPaint))
      .map((c) => c.painter)
      .whereType<FieldPainter>()
      .first
      .world;

  /// ボスのコアをすべて倒す。
  void killBoss(World w) {
    for (final c in w.blocks.where((b) => b.type == bossCoreId).toList()) {
      w.damageCore(c, 9999);
    }
  }

  /// ボールを出して、パドルを遠ざけて落とす。
  Future<void> loseBall(WidgetTester t, World w) async {
    w.ball
      ..attached = false
      ..vy = 500
      ..vx = 0
      ..y = Field.paddleY - 60;
    w.ball.x = 60;
    final end = DateTime.now().add(const Duration(seconds: 6));
    while (DateTime.now().isBefore(end) && w.phase != WorldPhase.over) {
      w.input
        ..useTarget = true
        ..targetX = Field.width - 40;
      await t.pump(const Duration(milliseconds: 16));
    }
  }

  testWidgets('ボスラッシュ: 選ぶ → 1 体目 → 2 体目 → ミスで BOSSES 1/3、クリアで CLEAR', (
    t,
  ) async {
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    SharedPreferences.setMockInitialValues({
      'settings.v1': jsonEncode(
        const Settings(language: 'en', timingOffsetMs: 0).toJson(),
      ),
      // 前に 2 体倒した記録がある
      'records': jsonEncode(
        const Records(
          bossRush: BossRushRecord(bestBosses: 2, bestScore: 777000),
        ).toJson(),
      ),
    });
    final prefs = await SharedPreferences.getInstance();
    final content = await GameContent.load(rootBundle);
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPrefsProvider.overrideWithValue(prefs),
          contentProvider.overrideWithValue(content),
          leaderboardProvider.overrideWithValue(DisabledLeaderboard()),
        ],
        child: const ParryBreakApp(),
      ),
    );
    await wait(t, 3);
    expect(find.byType(TitleScreen), findsOneWidget);

    // メニューを送って BOSS RUSH を出す。最高の倒した数が出ている
    await t.ensureVisible(find.text('BOSS RUSH'));
    await wait(t, 0.5);
    expect(find.text('BEST 2/3'), findsOneWidget);
    await shot(t, 'issue308_01_title');

    // 選ぶとすぐ R10 のボス (要塞) の戦いが始まる
    await t.tap(find.text('BOSS RUSH'));
    await wait(t, 1.5);
    expect(find.byType(GameScreen), findsOneWidget);
    var w = world(t);
    expect(w.mode, isA<BossRushMode>());
    expect(w.round.number, 10);
    expect(w.boss?.index, 0);
    expect(w.difficulty, Difficulty.normal);
    expect(w.beginnerGuard, isFalse);
    await shot(t, 'issue308_02_boss1');

    // 1 体目を倒すと 2 体目 (砲台要塞) へ
    w.ball
      ..attached = false
      ..vy = -500;
    killBoss(w);
    await wait(t, 1.0);
    await shot(t, 'issue308_03_boss1_clear');
    await wait(t, 3.5);
    expect(w.round.number, 20);
    expect(w.boss?.index, 1);
    expect(w.combo, 0, reason: '次のボスはコンボ 0 から');
    await shot(t, 'issue308_04_boss2');

    // 2 体目でミス → 結果に BOSSES 1/3
    await wait(t, 1.5);
    await loseBall(t, w);
    expect(w.phase, WorldPhase.over);
    await wait(t, 4);
    expect(find.text('BOSSES'), findsOneWidget);
    expect(find.text('1/3'), findsOneWidget);
    expect(find.text('GAME OVER'), findsWidgets);
    await shot(t, 'issue308_05_result_miss');
    // 記録は下がらない (2 体のまま)
    final rec = Records.fromJson(
      jsonDecode(prefs.getString('records')!) as Map<String, Object?>,
    );
    expect(rec.bossRush.bestBosses, 2);
    expect(rec.bossRush.bestScore, 777000);

    // RETRY で 3 体とも倒す → BOSS RUSH CLEAR、記録が 3 に上がる
    await t.tap(find.text('RETRY'));
    await wait(t, 1.5);
    w = world(t);
    expect(w.round.number, 10);
    for (final n in [10, 20, 30]) {
      expect(w.round.number, n);
      w.ball
        ..attached = false
        ..vy = -500;
      killBoss(w);
      await wait(t, n == 30 ? 3.5 : 4.5);
    }
    expect(w.phase, WorldPhase.completed);
    await wait(t, 4);
    expect(find.text('BOSS RUSH CLEAR'), findsWidgets);
    expect(find.text('3/3'), findsOneWidget);
    await shot(t, 'issue308_06_result_clear');
    final rec2 = Records.fromJson(
      jsonDecode(prefs.getString('records')!) as Map<String, Object?>,
    );
    expect(rec2.bossRush.bestBosses, 3);
    // エンドレスの記録・ランキング用の履歴には載らない
    expect(rec2.endless.plays, 0);
    expect(prefs.getString('history'), isNull);
  });
}
