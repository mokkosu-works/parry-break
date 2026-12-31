// Issue #333: ボールを落としたゲームオーバーで、落ちた位置の床に印と GAP n が出る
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
import 'package:parry_break/services/settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  Future<void> wait(WidgetTester t, double s) =>
      t.pump(Duration(milliseconds: (s * 1000).round()));

  var converted = false;
  Future<void> shot(WidgetTester t, String name) async {
    if (Platform.isAndroid && !converted) {
      await binding.convertFlutterSurfaceToImage();
      converted = true;
      await t.pump();
    }
    await binding.takeScreenshot(name);
  }

  FieldPainter painter(WidgetTester t) => t
      .widgetList<CustomPaint>(find.byType(CustomPaint))
      .map((c) => c.painter)
      .whereType<FieldPainter>()
      .first;

  Future<void> dropBall(WidgetTester t, {required bool reduce}) async {
    await SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    SharedPreferences.setMockInitialValues({
      if (reduce) 'settings.v1': jsonEncode({'reduceEffects': true}),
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
    await t.tap(find.text('ENDLESS'));
    await wait(t, 1);
    expect(find.byType(GameScreen), findsOneWidget);
    final p = painter(t), w = p.world, fx = p.fx;
    expect(fx.miss, isNull);
    final launchBy = DateTime.now().add(const Duration(seconds: 5));
    while (w.ball.attached && DateTime.now().isBefore(launchBy)) {
      await t.sendKeyEvent(LogicalKeyboardKey.space);
      await wait(t, 0.3);
    }
    // パドルをボールの反対側へ逃がして落とす
    final end = DateTime.now().add(const Duration(seconds: 60));
    while (DateTime.now().isBefore(end) && w.phase != WorldPhase.over) {
      w.input
        ..useTarget = true
        ..targetX = w.ball.x < Field.width / 2 ? Field.width - 40 : 40;
      await t.pump(const Duration(milliseconds: 16));
    }
    expect(w.overReason, 'BALL LOST');
    expect(fx.miss, isNotNull, reason: '落ちた位置に目印が出る');
    if (reduce) expect(fx.reduceEffects, isTrue);
  }

  testWidgets('エンドレスで落とすと目印が出て、結果画面の背景に残る', (t) async {
    await dropBall(t, reduce: false);
    final fx = painter(t).fx;
    await wait(t, 0.1);
    await shot(t, 'issue333_01_blink_start');
    await wait(t, 1.5);
    expect(fx.miss, isNotNull);
    await shot(t, 'issue333_02_miss_mark');
  });

  testWidgets('演出を控えめにすると目印が止まって出る', (t) async {
    converted = false;
    await dropBall(t, reduce: true);
    await wait(t, 0.1);
    await shot(t, 'issue333_03_reduce_effects');
  });
}
