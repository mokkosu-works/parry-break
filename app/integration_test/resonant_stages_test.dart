// Issue #306: 第7章 7-4〜7-6 が並び、配置どおりのブロックが出る。7-6 は共鳴を割ると爆弾が誘爆して崩落する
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
import 'package:parry_break/ui/pixel_icons.dart';
import 'package:parry_break/ui/stage_select_screen.dart';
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

  testWidgets('7-4〜7-6: 順に開けて、配置どおりに出る。7-6 で誘爆と崩落が起きる', (t) async {
    await SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    SharedPreferences.setMockInitialValues({
      'settings.v1': '{"language":"en"}',
      'records': jsonEncode(
        Records(
          stages: {
            for (var c = 1; c <= 6; c++)
              for (var i = 1; i <= 10; i++)
                '$c-$i': const StageRecord(
                  cleared: true,
                  stars: [true, false, false],
                ),
            for (final id in ['7-1', '7-2', '7-3', '7-4', '7-5'])
              id: const StageRecord(cleared: true, stars: [true, false, false]),
          },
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

    Future<World> open(String id, int shotNo) async {
      await t.tap(find.text('STAGES'));
      await wait(t, 1.5);
      expect(find.byType(StageSelectScreen), findsOneWidget);
      await t.ensureVisible(find.text(id).first);
      await wait(t, 0.3);
      await shot(t, 'issue306_0${shotNo}_select');
      await t.tap(find.text(id).first);
      await wait(t, 0.5);
      await t.tap(find.text('START'));
      await wait(t, 0.8);
      expect(find.byType(GameScreen), findsOneWidget);
      await shot(t, 'issue306_0${shotNo}_$id');
      return world(t);
    }

    Future<void> back() async {
      await t.tap(
        find.byWidgetPredicate(
          (w) => w is PixelIcon && w.glyph == PixelIcons.pause,
        ),
      );
      await wait(t, 0.5);
      await t.tap(find.text('TITLE'));
      await wait(t, 1.5);
    }

    Map<String, int> count(World w) {
      final m = <String, int>{};
      for (final b in w.blocks) {
        m[b.type] = (m[b.type] ?? 0) + 1;
      }
      return m;
    }

    var w = await open('7-4', 1);
    expect(count(w), {'T': 2, 'Q': 24, 'N': 14});
    await back();
    w = await open('7-5', 2);
    expect(count(w), {'T': 2, 'Q': 7, 'X': 3, 'N': 18});
    await back();

    w = await open('7-6', 3);
    expect(count(w), {'T': 1, 'K': 2, 'Q': 4, 'B': 4, 'N': 20});
    final start = DateTime.now().add(const Duration(seconds: 8));
    while (w.phase != WorldPhase.playing && DateTime.now().isBefore(start)) {
      await wait(t, 0.1);
    }
    w.paddle.invuln = 1000;
    final bombs = w.blocks.where((b) => b.type == 'B').length;
    final nBefore = w.blocks.where((b) => b.type == 'N').length;
    // 共鳴ブロックを 1 つ割る (撃ち返しの弾と同じ原因で)
    final q = w.blocks.firstWhere((b) => b.type == 'Q');
    w.destroyBlock(q, DestroyCause.bullet);
    await wait(t, 0.2);
    // 下の爆弾にボールを当てる
    final bomb = w.blocks.firstWhere(
      (b) => b.type == 'B' && (b.x - q.x).abs() < 1 && !b.removed,
    );
    w.ball
      ..attached = false
      ..x = bomb.x + w.form.ox + bomb.w / 2
      ..y = bomb.y + w.form.oy + bomb.h + Field.ballR + 30
      ..vx = 0
      ..vy = -w.ball.speed;
    var blasted = false;
    for (var i = 0; i < 400 && !blasted; i++) {
      await t.pump(const Duration(milliseconds: 8));
      blasted = bomb.removed;
    }
    expect(blasted, isTrue, reason: '爆弾が壊れる');
    await shot(t, 'issue306_04_blast');
    await wait(t, 1.5);
    expect(
      w.blocks.where((b) => b.type == 'B').length,
      lessThan(bombs),
      reason: '誘爆',
    );
    expect(
      w.blocks.where((b) => b.type == 'Q').length,
      lessThan(4),
      reason: '爆風で隣の共鳴ブロックも壊れる',
    );
    expect(
      w.blocks.where((b) => b.type == 'N').length,
      lessThan(nBefore - 6),
      reason: '誘爆で橋の共鳴ブロックが壊れ、支えを失った塊が崩落する',
    );
    await shot(t, 'issue306_05_collapse');
  });
}
