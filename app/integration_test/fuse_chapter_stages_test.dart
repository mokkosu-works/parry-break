// Issue #337: 第10章の 10-4〜10-6。10-4 は通常ブロックで火が止まる、10-5 は爆薬の爆風で導火線に火が点いて連鎖が数えられ、10-6 は列が燃えて塊が崩落する。
//
//   SHOT_DIR=build/claude flutter drive -d <デバイス ID> \
//     --driver=test_driver/integration_test.dart --target=integration_test/fuse_chapter_stages_test.dart
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:parry_break/core/blocks/explosive.dart';
import 'package:parry_break/core/blocks/fuse.dart';
import 'package:parry_break/core/core.dart';
import 'package:parry_break/game/game_screen.dart';
import 'package:parry_break/main.dart';
import 'package:parry_break/render/field_painter.dart';
import 'package:parry_break/services/content.dart';
import 'package:parry_break/services/leaderboard.dart';
import 'package:parry_break/services/settings.dart';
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

  testWidgets('第10章 10-4〜10-6: 開く・火の走り方・爆風からの連鎖・崩落', (t) async {
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    SharedPreferences.setMockInitialValues({
      'settings.v1': jsonEncode(const Settings(language: 'en').toJson()),
    });
    final prefs = await SharedPreferences.getInstance();
    final content = await GameContent.load(rootBundle);
    expect(content.campaign.chapters.last.stages.map((s) => s.id), [
      '10-1',
      '10-2',
      '10-3',
      '10-4',
      '10-5',
      '10-6',
    ]);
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

    List<Block> fuses(World w) =>
        w.blocks.where((b) => b.behavior is FuseBlock).toList()
          ..sort((a, b) => a.x.compareTo(b.x));

    // --- 10-4: 左の列は通常ブロックで火が止まる。右の列は別に点ける
    var w = await open('10-4');
    await shot(t, 'issue337_01_twin_sparks');
    await wait(t, 1.5);
    var ds = fuses(w);
    expect(ds, hasLength(11));
    w.destroyBlock(ds.first, DestroyCause.ball);
    await wait(t, 1.2);
    expect(ds.where((b) => b.removed), hasLength(4)); // 左の 4 個だけ
    expect(ds.where((b) => !b.removed), hasLength(7));
    await shot(t, 'issue337_02_stopped');
    w.destroyBlock(ds.last, DestroyCause.ball);
    await wait(t, 1.2);
    expect(ds.where((b) => !b.removed), hasLength(3)); // 真ん中の 3 個は残る
    await close();

    // --- 10-5: 爆薬の爆風が端の導火線ブロックを壊し、火が走って連鎖に加わる
    w = await open('10-5');
    await wait(t, 1.5);
    ds = fuses(w);
    expect(ds, hasLength(10));
    final bomb = w.blocks.firstWhere((b) => b.behavior is ExplosiveBlock);
    w.destroyBlock(bomb, DestroyCause.ball);
    await wait(t, 0.6);
    await shot(t, 'issue337_03_blast_fire');
    await wait(t, 1.8);
    expect(ds.every((b) => b.removed), isTrue);
    expect(w.stats.bestBlast, greaterThanOrEqualTo(5));
    await shot(t, 'issue337_04_chain');
    await close();

    // --- 10-6: 左右の列を燃やすと、真ん中の塊が崩落する
    w = await open('10-6');
    await wait(t, 1.5);
    ds = fuses(w);
    final mass = w.blocks.where((b) => b.type == 'N').toList();
    expect(mass.every((b) => b.supported), isTrue);
    w.destroyBlock(ds.first, DestroyCause.ball);
    await wait(t, 1.5);
    expect(mass.any((b) => b.removed), isFalse); // 片側だけではまだ支えがある
    w.destroyBlock(ds.last, DestroyCause.ball);
    await wait(t, 0.6);
    await shot(t, 'issue337_05_both_burning');
    await wait(t, 1.5);
    expect(mass.every((b) => b.removed), isTrue);
    await shot(t, 'issue337_06_collapse');
  });
}
