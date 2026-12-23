// Issue #316: 明滅ブロックが 2.0 秒ごとに実体あり/なしを入れ替え、実体なしはボールが素通りし、
// 撃ち返した弾で壊れて 200 点入る。8-1 の開始の帯に説明が出て、ブロック図鑑にも載る。
//
//   SHOT_DIR=build/claude flutter drive -d <デバイス ID> \
//     --driver=test_driver/integration_test.dart --target=integration_test/blink_block_test.dart
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:parry_break/core/blocks/blink.dart';
import 'package:parry_break/core/core.dart';
import 'package:parry_break/game/game_screen.dart';
import 'package:parry_break/main.dart';
import 'package:parry_break/render/field_painter.dart';
import 'package:parry_break/services/content.dart';
import 'package:parry_break/services/dex.dart';
import 'package:parry_break/services/leaderboard.dart';
import 'package:parry_break/services/settings.dart';
import 'package:parry_break/ui/dex_screen.dart';
import 'package:parry_break/ui/widgets.dart';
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

  testWidgets('明滅ブロック: 入れ替わり・素通り・撃ち返しで破壊・説明・図鑑', (t) async {
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    SharedPreferences.setMockInitialValues({
      'settings.v1': jsonEncode(const Settings(language: 'en').toJson()),
      'dex.v1': jsonEncode({
        'version': 1,
        'seen': dexBlockIds,
        'defeated': ['N', 'L'],
      }),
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

    // 8-1 を開く
    final stage = content.campaign.stage('8-1')!;
    Navigator.of(t.element(find.text('ENDLESS')))
        .push(fadeRoute<void>(GameScreen(stage: stage)));
    await wait(t, 1.2);
    expect(find.byType(GameScreen), findsOneWidget);
    final w = world(t);

    // 開始の帯に説明が出る
    // (帯は盤面の絵として描くので、文言は画面で見る)
    expect(stage.rounds.first.introKey, 'intro.blink');
    await shot(t, 'issue316_01_intro');

    // 明滅ブロックは 6 個
    final blinks = w.blocks.where((b) => b.behavior is BlinkBlock).toList();
    expect(blinks, hasLength(6));
    // いちばん下の段の明滅ブロック (下にほかのブロックがない)
    final b = blinks.reduce((a, c) => a.y >= c.y ? a : c);
    BlinkBlock beh() => b.behavior as BlinkBlock;

    // 実時間で進めて、実体あり/なしの両方が現れ、blinkT と一致する
    final seen = <bool>{};
    final end = DateTime.now().add(const Duration(seconds: 5));
    while (DateTime.now().isBefore(end)) {
      await t.pump(const Duration(milliseconds: 50));
      seen.add(beh().isSolid(b));
      expect(beh().isSolid(b), b.blinkT % 4 < 2);
    }
    expect(seen, {true, false}, reason: '5 秒のうちに入れ替わる');

    // 実体あり (枠がはっきり見える)
    for (final x in blinks) {
      x.blinkT = 0.5;
    }
    await t.pump(const Duration(milliseconds: 30));
    await shot(t, 'issue316_02_solid');

    // 入れ替わる 0.5 秒前の点滅
    for (final x in blinks) {
      x.blinkT = 1.7;
    }
    await t.pump(const Duration(milliseconds: 30));
    await shot(t, 'issue316_03_warning');

    // 実体なし (点線の枠)
    for (final x in blinks) {
      x.blinkT = 2.3;
    }
    await t.pump(const Duration(milliseconds: 30));
    expect(beh().isSolid(b), isFalse);
    await shot(t, 'issue316_04_ghost');

    // 消えている間は、ボールが素通りして壊れない
    final bx = b.x + w.form.ox + b.w / 2;
    w.ball
      ..attached = false
      ..x = bx
      ..y = b.y + w.form.oy + b.h + 60
      ..vx = 0
      ..vy = -w.ball.speed;
    var crossed = false;
    for (var i = 0; i < 60; i++) {
      // 実時間の揺れで入れ替わりを越えないよう、消えている間に留める
      for (final x in blinks) {
        x.blinkT = 2.3;
      }
      await t.pump(const Duration(milliseconds: 16));
      if (w.ball.y < b.y + w.form.oy + b.h - 4) crossed = true;
      if (crossed) break;
    }
    expect(crossed, isTrue, reason: 'ボールがブロックの位置を通り抜けた');
    expect(b.removed, isFalse);
    expect(b.hp, 1);

    // 撃ち返した弾なら、消えている間でも壊れて 200 点
    for (final x in blinks) {
      x.blinkT = 2.3;
    }
    w.ball
      ..attached = true
      ..vx = 0
      ..vy = 0;
    final s0 = w.score;
    w.fireBullet(bx, b.y + w.form.oy + b.h + 40, -pi / 2, 500);
    w.bullets.last.hostile = false;
    for (var i = 0; i < 30 && !b.removed; i++) {
      await t.pump(const Duration(milliseconds: 16));
    }
    expect(b.removed, isTrue, reason: '撃ち返した弾で壊れる');
    expect(w.score - s0, 200 * w.mult);
    await shot(t, 'issue316_05_returned');

    // ブロック図鑑
    Navigator.of(t.element(find.byType(GameScreen)))
        .push(fadeRoute<void>(const DexScreen()));
    await wait(t, 1);
    expect(find.text('Blink Block'), findsOneWidget);
    expect(find.textContaining('Fades every 2 seconds'), findsOneWidget);
    await shot(t, 'issue316_06_dex');
  });
}
