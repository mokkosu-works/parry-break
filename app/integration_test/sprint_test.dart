// Issue #322: タイトルの SPRINT で 90 秒のスプリントを遊ぶ。残り時間が 1:30 から減り、クリアで +5 秒、
// ボールを落とすと -5 秒でゲームオーバーにならず出し直される。0 になると TIME UP の結果画面が出て、RETRY で最初から遊べる。
// ランキング・履歴・お題・XP には載らない。
//
//   SHOT_DIR=build/claude flutter drive -d <デバイス ID> \
//     --driver=test_driver/integration_test.dart --target=integration_test/sprint_test.dart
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

  /// ボールを出して、パドルを遠ざけて落とす (ミスしたら出し直しを待つ)。
  Future<void> loseBall(WidgetTester t, World w) async {
    w.ball
      ..attached = false
      ..vy = 500
      ..vx = 0
      ..y = Field.paddleY - 60;
    w.ball.x = 60;
    final end = DateTime.now().add(const Duration(seconds: 3));
    while (DateTime.now().isBefore(end) && !w.ball.lost) {
      w.input
        ..useTarget = true
        ..targetX = Field.width - 40;
      await t.pump(const Duration(milliseconds: 16));
    }
  }

  testWidgets('スプリント: 1:30 から減る → クリアで +5 → ミスで -5 → TIME UP → RETRY', (
    t,
  ) async {
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    SharedPreferences.setMockInitialValues({
      'settings.v1': jsonEncode(
        const Settings(language: 'en', timingOffsetMs: 0).toJson(),
      ),
      'records': jsonEncode(
        const Records(sprint: SprintRecord(bestScore: 12345, bestRounds: 3))
            .toJson(),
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

    // メニューを送って SPRINT を出す。記録があれば BEST が横に出る
    await t.ensureVisible(find.text('SPRINT'));
    await wait(t, 0.5);
    expect(find.text('BEST 12345'), findsOneWidget);
    await shot(t, 'issue322_01_title');
    await t.tap(find.text('SPRINT'));
    await wait(t, 0.4);

    // 開始の帯のあいだは 1:30 のまま
    expect(find.byType(GameScreen), findsOneWidget);
    var w = world(t);
    expect(w.mode, isA<SprintMode>());
    expect(w.round.number, 1);
    expect(w.difficulty, Difficulty.normal);
    expect(w.beginnerGuard, isFalse);
    expect(w.combo, 0);
    expect(sprintTimeText(w.sprintTime), '1:30');
    expect(w.sprintTime, 90);
    await shot(t, 'issue322_02_start');

    // 帯が明けると減りはじめる
    await wait(t, 3);
    expect(w.sprintTime, lessThan(89));
    expect(w.sprintTime, greaterThan(84));
    await shot(t, 'issue322_03_running');

    // クリアで +5 秒
    w.sprintTime = 50;
    w.blocks.clear();
    await wait(t, 0.4);
    expect(w.phase, WorldPhase.clearing);
    expect(w.sprintTime, greaterThan(54.5));
    expect(w.sprintTime, lessThanOrEqualTo(55));
    await wait(t, 4);
    expect(w.round.number, 2);
    expect(w.phase, WorldPhase.playing);
    await wait(t, 1.5);

    // ミスで -5 秒。ゲームオーバーにならず、ボールが出し直される
    final before = w.sprintTime;
    await loseBall(t, w);
    expect(w.phase, WorldPhase.playing);
    expect(w.sprintTime, lessThan(before - 4.9));
    expect(w.sprintTime, greaterThan(before - 6));
    await shot(t, 'issue322_04_miss');
    await wait(t, 1.5);
    expect(w.ball.lost, isFalse);
    expect(w.ball.attached, isTrue);

    // 残り 10 秒を切ると赤くなる
    w.sprintTime = 9.5;
    await wait(t, 0.5);
    await shot(t, 'issue322_05_warn');

    // 0 になると TIME UP
    w.sprintTime = 1.0;
    await wait(t, 2.5);
    expect(w.phase, WorldPhase.over);
    expect(w.sprintTime, 0);
    await wait(t, 4);
    expect(find.text('TIME UP'), findsWidgets);
    expect(find.text('ROUNDS'), findsOneWidget);
    expect(find.text('MAX CHAIN'), findsOneWidget);
    expect(find.text('BEST'), findsOneWidget);
    expect(find.text('SPRINT'), findsWidgets);
    expect(find.text('RETRY'), findsOneWidget);
    await shot(t, 'issue322_06_result');
    Records rec() => Records.fromJson(
      jsonDecode(prefs.getString('records')!) as Map<String, Object?>,
    );
    expect(rec().sprint.bestScore, greaterThanOrEqualTo(12345));
    expect(rec().endless.plays, 0);
    expect(prefs.getString('history.v1'), isNull);
    expect(prefs.getString('quests.v1'), isNull);
    expect(prefs.getString('progress.v1'), isNull);

    // RETRY で最初から (90 秒・R1)
    await t.tap(find.text('RETRY'));
    await wait(t, 0.5);
    w = world(t);
    expect(w.phase, WorldPhase.playing);
    expect(w.round.number, 1);
    expect(w.sprintTime, 90);
    await shot(t, 'issue322_07_retry');
  });
}
