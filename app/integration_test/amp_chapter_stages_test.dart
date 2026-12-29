// Issue #329: 第9章の 9-4〜9-6。9-3 をクリアすると 9-4 が開き、ステージ選択の右の窓に星の条件が出る。
// 9-4〜9-6 のそれぞれで、増幅ブロックを撃ち返しで壊すと AMP ×2 が出て、続けて壊した点が 2 倍になる。
//
//   SHOT_DIR=build/claude flutter drive -d <デバイス ID> \
//     --driver=test_driver/integration_test.dart --target=integration_test/amp_chapter_stages_test.dart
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
import 'package:parry_break/services/leaderboard.dart';
import 'package:parry_break/services/records.dart';
import 'package:parry_break/services/settings.dart';
import 'package:parry_break/ui/stage_select_screen.dart';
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

  testWidgets('第9章 9-4〜9-6: 開く・星の条件・増幅', (t) async {
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    final content = await GameContent.load(rootBundle);
    final campaign = content.campaign;
    expect(campaign.chapters.last.stages.map((s) => s.id), [
      '9-1',
      '9-2',
      '9-3',
      '9-4',
      '9-5',
      '9-6',
    ]);
    // 9-3 までクリア済み (9-4 より前をすべて)
    final cleared = <String, StageRecord>{};
    for (final s in campaign.stages) {
      if (s.id == '9-4') break;
      cleared[s.id] = StageRecord(
        cleared: true,
        bestScore: 10000,
        stars: [for (final _ in s.stars) true],
      );
    }
    SharedPreferences.setMockInitialValues({
      'settings.v1': jsonEncode(const Settings(language: 'ja').toJson()),
      'records': jsonEncode(Records(stages: cleared).toJson()),
    });
    final prefs = await SharedPreferences.getInstance();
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

    // ステージ選択: 9-4 が開いていて、右の窓に星の条件が出る
    await t.tap(find.text('STAGES'));
    await wait(t, 1.5);
    expect(find.byType(StageSelectScreen), findsOneWidget);
    expect(find.text('増幅の連鎖'), findsWidgets);
    expect(find.textContaining('CHAIN BLAST'), findsWidgets);
    await shot(t, 'issue329_01_stage_select_9_4');
    Navigator.of(t.element(find.byType(StageSelectScreen))).pop();
    await wait(t, 1);

    Future<World> open(String id) async {
      Navigator.of(t.element(find.text('ENDLESS')))
          .push(fadeRoute<void>(GameScreen(stage: campaign.stage(id)!)));
      await wait(t, 1.2);
      expect(find.byType(GameScreen), findsOneWidget);
      return world(t);
    }

    Future<void> close() async {
      Navigator.of(t.element(find.byType(GameScreen))).pop();
      await wait(t, 1);
    }

    var n = 2;
    for (final id in ['9-4', '9-5', '9-6']) {
      final w = await open(id);
      await wait(t, 1.5);
      final a = w.blocks.singleWhere((b) => b.behavior is AmpBlock);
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
      expect(a.removed, isTrue, reason: id);
      expect(w.amped, isTrue, reason: id);
      final next = w.blocks.firstWhere((b) => b.type == 'N');
      final s0 = w.score, m = w.mult;
      w.destroyBlock(next, DestroyCause.ball);
      expect(w.score - s0, 100 * 2 * m, reason: id);
      await t.pump(const Duration(milliseconds: 100));
      await shot(t, 'issue329_0${n++}_amp_$id');
      await close();
    }
  });
}
