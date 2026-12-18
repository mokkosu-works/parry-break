// Issue #304: 共鳴ブロック (7-1 で、ボールは効かず波紋が出る。砲台の弾を撃ち返すと壊れる。図鑑に載る)
import 'dart:async';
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
import 'package:parry_break/services/dex.dart';
import 'package:parry_break/services/leaderboard.dart';
import 'package:parry_break/services/records.dart';
import 'package:parry_break/services/settings.dart';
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

  testWidgets('7-1: ボールは共鳴ブロックに効かず、撃ち返した弾で壊れる', (t) async {
    await SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    SharedPreferences.setMockInitialValues({
      'settings.v1': '{"language":"en"}',
      // 第 6 章までクリア済みにして、7-1 を開ける
      'records': jsonEncode(
        Records(
          stages: {
            for (var c = 1; c <= 6; c++)
              for (var i = 1; i <= 10; i++)
                '$c-$i': const StageRecord(
                  cleared: true,
                  stars: [true, false, false],
                ),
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

    await t.tap(find.text('STAGES'));
    await wait(t, 1.5);
    expect(find.byType(StageSelectScreen), findsOneWidget);
    await shot(t, 'issue304_01_stages');
    await t.tap(find.text('7-1').first);
    await wait(t, 0.5);
    await t.tap(find.text('START'));
    await wait(t, 0.5);
    expect(find.byType(GameScreen), findsOneWidget);
    final w = world(t);
    // 説明の帯
    expect(
      w.blocks.where((b) => b.type == 'Q'),
      hasLength(2),
      reason: '共鳴ブロック 2 個',
    );
    expect(w.blocks.where((b) => b.type == 'T'), hasLength(1));
    expect(w.blocks, hasLength(3));
    await wait(t, 0.6);
    await shot(t, 'issue304_02_intro');

    // 始まるまで待つ
    final start = DateTime.now().add(const Duration(seconds: 8));
    while (w.phase != WorldPhase.playing && DateTime.now().isBefore(start)) {
      await wait(t, 0.1);
    }
    w.paddle.invuln = 1000;
    final qs = w.blocks.where((b) => b.type == 'Q').toList()
      ..sort((a, b) => b.y.compareTo(a.y));
    final low = qs.first;
    final turret = w.blocks.firstWhere((b) => b.type == 'T');

    // ボールを下から当てる: HP は減らず、壊れず、波紋が出て、跳ね返る
    w.ball
      ..attached = false
      ..x = low.x + w.form.ox + low.w / 2
      ..y = low.y + w.form.oy + low.h + Field.ballR + 30
      ..vx = 0
      ..vy = -w.ball.speed;
    var rippled = false;
    for (var i = 0; i < 60 && !rippled; i++) {
      await t.pump(const Duration(milliseconds: 8));
      rippled = low.ripple > 0;
    }
    expect(rippled, isTrue, reason: 'ボールが当たって波紋が出る');
    expect(low.hp, 2);
    expect(low.removed, isFalse);
    // 撮影の間だけ、波紋を途中の大きさに留める (実際の波紋は 0.4 秒で消える)
    final hold = Timer.periodic(
      const Duration(milliseconds: 5),
      (_) => low.ripple = 0.25,
    );
    await t.pump(const Duration(milliseconds: 100));
    await shot(t, 'issue304_03_ripple');
    hold.cancel();
    expect(low.removed, isFalse);
    expect(low.hp, 2);

    // 砲台の弾をパドルで撃ち返す。砲台の真下にパドルを置いて、弾が近づいたら Space (パリィ)
    final end = DateTime.now().add(const Duration(seconds: 30));
    var parried = 0;
    while (!low.removed && DateTime.now().isBefore(end)) {
      w.paddle.invuln = 1000;
      w.input
        ..useTarget = true
        ..targetX = turret.x + w.form.ox + turret.w / 2;
      if (w.ball.attached || w.ball.y > Field.paddleY + 40) {
        w.ball
          ..attached = false
          ..x = 100
          ..y = 500
          ..vx = 100
          ..vy = -300;
      }
      for (final u in w.bullets) {
        if (u.hostile && u.vy > 0 && Field.paddleY - u.y < 36 && parried < 40) {
          parried++;
          await t.sendKeyEvent(LogicalKeyboardKey.space);
          break;
        }
      }
      await t.pump(const Duration(milliseconds: 4));
    }
    expect(low.removed, isTrue, reason: '撃ち返した弾で共鳴ブロックが壊れる');
    await wait(t, 0.5);
    expect(w.blocks.where((b) => b.type == 'Q'), hasLength(1));
    await shot(t, 'issue304_04_broken');

    // 図鑑に載る
    expect(Dex.decode(prefs.getString(DexNotifier.key)!).seen, contains('Q'));
  });
}
