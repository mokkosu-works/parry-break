// Issue #324: 増幅ブロック。ボールで壊しても 100 点で増幅なし、撃ち返した弾で壊すと 200 点で
// 4 秒間「AMP ×2」が出て基本点が 2 倍になり、4 秒後に消える。9-1 の帯と図鑑にも載る。
//
//   SHOT_DIR=build/claude flutter drive -d <デバイス ID> \
//     --driver=test_driver/integration_test.dart --target=integration_test/amp_block_test.dart
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:parry_break/core/blocks/amp.dart';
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

  testWidgets('増幅ブロック: ボールでは増幅なし・撃ち返しで 4 秒の × 2・図鑑', (t) async {
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    SharedPreferences.setMockInitialValues({
      'settings.v1': jsonEncode(const Settings(language: 'en').toJson()),
      'dex.v1': jsonEncode({
        'version': 1,
        'seen': dexBlockIds,
        'defeated': ['N', 'A'],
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

    final stage = content.campaign.stage('9-1')!;
    expect(stage.rounds.first.introKey, 'intro.amp');
    Future<World> open(String id) async {
      Navigator.of(
        t.element(find.text('ENDLESS')),
      ).push(fadeRoute<void>(GameScreen(stage: content.campaign.stage(id)!)));
      await wait(t, 1.2);
      expect(find.byType(GameScreen), findsOneWidget);
      return world(t);
    }

    Future<void> close() async {
      Navigator.of(t.element(find.byType(GameScreen))).pop();
      await wait(t, 1);
    }

    // --- ボールで壊す: 100 点のまま、増幅は出ない
    var w = await open('9-1');
    await shot(t, 'issue324_01_intro');
    var a = w.blocks.singleWhere((b) => b.behavior is AmpBlock);
    await wait(t, 1.5); // カウントダウン
    var s0 = w.score;
    w.ball
      ..attached = false
      ..x = a.x + w.form.ox + a.w / 2
      ..y = a.y + w.form.oy + a.h + 60
      ..vx = 0
      ..vy = -w.ball.speed;
    for (var i = 0; i < 60 && !a.removed; i++) {
      await t.pump(const Duration(milliseconds: 16));
    }
    expect(a.removed, isTrue);
    expect(w.score - s0, 100 * w.mult);
    expect(w.amped, isFalse);
    await shot(t, 'issue324_02_ball_no_amp');
    await close();

    // --- 撃ち返した弾で壊す: 200 点、AMP ×2
    w = await open('9-1');
    a = w.blocks.singleWhere((b) => b.behavior is AmpBlock);
    await wait(t, 1.5);
    s0 = w.score;
    var m = w.mult;
    w.fireBullet(
      a.x + w.form.ox + a.w / 2,
      a.y + w.form.oy + a.h + 40,
      -pi / 2,
      500,
    );
    w.bullets.last.hostile = false;
    for (var i = 0; i < 40 && !a.removed; i++) {
      await t.pump(const Duration(milliseconds: 16));
    }
    expect(a.removed, isTrue);
    expect(w.score - s0, 200 * m);
    expect(w.amped, isTrue);
    expect(w.ampTime, inInclusiveRange(3.0, 4.0));
    await shot(t, 'issue324_03_amp_started');

    // 増幅中に通常ブロックを壊すと基本点が 2 倍 (金色の表示)
    final n = w.blocks.firstWhere((b) => b.type == 'N');
    s0 = w.score;
    m = w.mult;
    w.destroyBlock(n, DestroyCause.ball);
    expect(w.score - s0, 100 * 2 * m);
    await t.pump(const Duration(milliseconds: 100));
    await shot(t, 'issue324_04_amp_double');

    // 4 秒後に消える
    await wait(t, 4.2);
    expect(w.amped, isFalse);
    await shot(t, 'issue324_05_amp_ended');
    final n2 = w.blocks.firstWhere((b) => b.type == 'N');
    s0 = w.score;
    m = w.mult;
    w.destroyBlock(n2, DestroyCause.ball);
    expect(w.score - s0, 100 * m);
    await close();

    // --- 9-3 の盤面
    await open('9-3');
    await shot(t, 'issue324_06_stage_9_3');
    await close();

    // --- ブロック図鑑
    Navigator.of(t.element(find.text('ENDLESS')))
        .push(fadeRoute<void>(const DexScreen()));
    await wait(t, 1);
    expect(find.text('Amp Block'), findsOneWidget);
    expect(find.textContaining('double the base points'), findsOneWidget);
    await shot(t, 'issue324_07_dex');
  });
}
