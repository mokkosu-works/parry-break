// Issue #318: タイトルの BOSS DRILL でボスを 1 体選んで戦う。ミスの結果画面にもボスの名前・時間が出て、
// RETRY ですぐ挑み直せる。倒すと BOSS DRILL CLEAR で、最短時間の記録が縮む。ランキング・履歴・お題には載らない。
//
//   SHOT_DIR=build/claude flutter drive -d <デバイス ID> \
//     --driver=test_driver/integration_test.dart --target=integration_test/boss_drill_test.dart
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

  testWidgets('ボス稽古: 選ぶ → ミスで結果 → RETRY → 倒して CLEAR、最短時間が縮む', (t) async {
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    SharedPreferences.setMockInitialValues({
      'settings.v1': jsonEncode(
        const Settings(language: 'en', timingOffsetMs: 0).toJson(),
      ),
      // TRIPLE CORE を 1:23.4 でクリアした記録がある
      'records': jsonEncode(
        const Records(
          bossDrill: {30: BossDrillRecord(bestTime: 83.4, bestScore: 5000)},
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

    // メニューを送って BOSS DRILL を出し、押すと選択パネルが開く
    await t.ensureVisible(find.text('BOSS DRILL'));
    await wait(t, 0.5);
    await shot(t, 'issue318_01_title');
    await t.tap(find.text('BOSS DRILL'));
    await wait(t, 0.8);
    expect(find.text('FORTRESS'), findsOneWidget);
    expect(find.text('CANNON FORTRESS'), findsOneWidget);
    expect(find.text('TRIPLE CORE'), findsOneWidget);
    expect(find.text('1:23.4'), findsOneWidget);
    expect(find.text('--'), findsNWidgets(2));
    expect(find.text('Pick one boss and take it on'), findsOneWidget);
    await shot(t, 'issue318_02_panel');

    // CLOSE で閉じる。開き直して TRIPLE CORE を選ぶ
    await t.tap(find.text('CLOSE'));
    await wait(t, 0.8);
    expect(find.text('TRIPLE CORE'), findsNothing);
    await t.tap(find.text('BOSS DRILL'));
    await wait(t, 0.8);
    await t.tap(find.text('TRIPLE CORE'));
    await wait(t, 1.5);
    expect(find.byType(GameScreen), findsOneWidget);
    var w = world(t);
    expect(w.mode, isA<BossDrillMode>());
    expect(w.round.number, 30);
    expect(w.boss?.index, 2);
    expect(w.difficulty, Difficulty.normal);
    expect(w.beginnerGuard, isFalse);
    expect(w.combo, 0);
    await shot(t, 'issue318_03_boss');

    // ミス → 結果にボスの名前・時間・最短時間。RETRY がある
    await wait(t, 1.5);
    await loseBall(t, w);
    expect(w.phase, WorldPhase.over);
    await wait(t, 4);
    expect(find.text('GAME OVER'), findsWidgets);
    expect(find.text('TRIPLE CORE'), findsWidgets);
    expect(find.text('BEST TIME'), findsOneWidget);
    expect(find.text('1:23.4'), findsOneWidget);
    expect(find.text('TIME'), findsOneWidget);
    await shot(t, 'issue318_04_result_miss');
    Records rec() => Records.fromJson(
      jsonDecode(prefs.getString('records')!) as Map<String, Object?>,
    );
    expect(rec().drillOf(30).bestTime, 83.4, reason: 'ミスでは更新しない');

    // RETRY で選び直さずにすぐ同じボスが始まり、倒すと CLEAR
    await t.tap(find.text('RETRY'));
    await wait(t, 1.5);
    expect(find.text('FORTRESS'), findsNothing);
    w = world(t);
    expect(w.round.number, 30);
    expect(w.phase, WorldPhase.playing);
    w.ball
      ..attached = false
      ..vy = -500;
    killBoss(w);
    await wait(t, 3.5);
    expect(w.phase, WorldPhase.completed);
    await wait(t, 4);
    expect(find.text('BOSS DRILL CLEAR'), findsWidgets);
    expect(find.text('TRIPLE CORE'), findsWidgets);
    await shot(t, 'issue318_05_result_clear');
    expect(rec().drillOf(30).bestTime, lessThan(83.4));
    expect(rec().drillOf(10).cleared, isFalse);
    // エンドレスの記録・履歴・お題・XP には載らない
    expect(rec().endless.plays, 0);
    expect(prefs.getString('history.v1'), isNull);
    expect(prefs.getString('quests.v1'), isNull);
    expect(prefs.getString('progress.v1'), isNull);
  });
}
