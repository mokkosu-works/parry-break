// Issue #335: 導火線ブロック。10-1 で端を壊すと火が走って全部が順に壊れてクリア、火がついたブロックが
// 赤く点滅し、10-2 では通常ブロックのところで火が止まり、10-3 では列が燃えたあと塊が崩落する。図鑑にも載る。
//
//   SHOT_DIR=build/claude flutter drive -d <デバイス ID> \
//     --driver=test_driver/integration_test.dart --target=integration_test/fuse_block_test.dart
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:parry_break/core/blocks/fuse.dart';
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

  testWidgets('導火線ブロック: 火が走って順に壊れる・通常ブロックで止まる・崩落・図鑑', (t) async {
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    SharedPreferences.setMockInitialValues({
      'settings.v1': jsonEncode(const Settings(language: 'en').toJson()),
      'dex.v1': jsonEncode({
        'version': 1,
        'seen': dexBlockIds,
        'defeated': ['N', 'D'],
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

    expect(content.campaign.stage('10-1')!.rounds.first.introKey, 'intro.fuse');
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

    // --- 10-1: 端を壊すと、火が走って全部が順に壊れ、ラウンドをクリアする
    var w = await open('10-1');
    await shot(t, 'issue335_01_intro');
    var ds = fuses(w);
    expect(ds, hasLength(8));
    await wait(t, 1.5);
    var s0 = w.score;
    final m = w.mult;
    w.destroyBlock(ds.first, DestroyCause.ball);
    await t.pump(const Duration(milliseconds: 100));
    expect(ds[1].fuseT, greaterThan(0));
    expect(ds[2].fuseT, 0);
    await shot(t, 'issue335_02_lit');
    await wait(t, 0.5);
    final left = ds.where((b) => !b.removed).length;
    expect(left, inInclusiveRange(1, 6));
    await shot(t, 'issue335_03_burning');
    await wait(t, 1.5);
    expect(ds.every((b) => b.removed), isTrue);
    expect(w.score - s0, greaterThanOrEqualTo(800 * m));
    // 残りは砲台だけ。それを壊せば全消しでクリア
    expect(w.phase, WorldPhase.playing);
    w.destroyBlock(w.blocks.single, DestroyCause.ball);
    await wait(t, 0.5);
    expect(w.phase, isNot(WorldPhase.playing));
    await shot(t, 'issue335_04_cleared');
    await close();

    // --- 10-2: 通常ブロックのところで火が止まる
    w = await open('10-2');
    await wait(t, 1.5);
    ds = fuses(w);
    final right = ds
        .where((b) => b.x > Field.gridX0 + 8 * Field.cellW)
        .toList();
    expect(right, hasLength(4));
    w.destroyBlock(right.first, DestroyCause.ball); // 右の 2 個の片方
    await wait(t, 0.8);
    expect(right[1].removed, isTrue); // 同じ側のもう 1 個
    expect(right[2].removed, isFalse); // 通常ブロックの向こうは無傷
    expect(right[3].removed, isFalse);
    await shot(t, 'issue335_05_stops_at_normal');
    final stair = ds
        .where((b) => b.x < Field.gridX0 + 4 * Field.cellW)
        .toList();
    w.destroyBlock(stair.first, DestroyCause.ball);
    await wait(t, 1.5);
    expect(stair.every((b) => b.removed), isTrue);
    await close();

    // --- 10-3: 列が燃えたあと、支えを失った塊が崩落する
    w = await open('10-3');
    await wait(t, 1.5);
    ds = fuses(w);
    final mass = w.blocks.where((b) => b.type == 'N').toList();
    expect(mass, isNotEmpty);
    expect(mass.every((b) => b.supported), isTrue);
    s0 = w.score;
    w.destroyBlock(ds.first, DestroyCause.ball);
    await wait(t, 0.5);
    await shot(t, 'issue335_06_pillar');
    await wait(t, 1.2);
    expect(ds.every((b) => b.removed), isTrue);
    expect(mass.every((b) => b.removed), isTrue);
    await shot(t, 'issue335_07_collapse');
    await close();

    // --- ブロック図鑑
    Navigator.of(t.element(find.text('ENDLESS')))
        .push(fadeRoute<void>(const DexScreen()));
    await wait(t, 1);
    expect(find.text('Fuse Block'), findsOneWidget);
    expect(find.textContaining('fire runs'), findsOneWidget);
    await shot(t, 'issue335_08_dex');
  });
}
