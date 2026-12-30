// Issue #331: タイトルの MIRROR でエンドレスを左右反転して遊ぶ。R1 の配置がエンドレスの鏡像で、帯とフィールドに MIRROR が出る。
// ミスで結果画面 (ROUNDS・MAX CHAIN・BEST。ランクなし) が出て、RETRY で R1 から。履歴・お題には載らない。
//
//   SHOT_DIR=build/claude flutter drive -d <デバイス ID> \
//     --driver=test_driver/integration_test.dart --target=integration_test/mirror_test.dart
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:parry_break/core/core.dart';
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

  testWidgets('ミラー: R1 が左右反転 → 帯とフィールドに MIRROR → ミスで結果 → RETRY', (t) async {
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    SharedPreferences.setMockInitialValues({
      'settings.v1': jsonEncode(
        const Settings(language: 'en', timingOffsetMs: 0).toJson(),
      ),
      'records': jsonEncode(
        const Records(mirror: MirrorRecord(bestScore: 4321, bestRounds: 2))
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

    await t.ensureVisible(find.text('MIRROR'));
    await wait(t, 0.5);
    expect(find.text('BEST 4321'), findsOneWidget);
    await shot(t, 'issue331_01_title');
    await t.tap(find.text('MIRROR'));
    await wait(t, 0.6);

    var w = world(t);
    expect(w.mode, isA<MirrorMode>());
    expect(w.round.number, 1);
    expect(w.round.mirrored, isTrue);
    expect(w.difficulty, Difficulty.normal);
    expect(w.beginnerGuard, isFalse);
    expect(w.combo, 0);
    await shot(t, 'issue331_02_banner');

    // R1 のブロックの配置が、エンドレスの R1 の鏡像
    final plain = World(mode: EndlessMode(content.endless))..start();
    List<(int, int, int, int)> key(World x, {bool flip = false}) => [
      for (final b in x.blocks)
        (
          ((flip ? Field.width - b.x - b.w : b.x) * 10).round(),
          b.y.round(),
          b.hp,
          (b.fireT * 1000).round(),
        ),
    ]..sort((p, q) => p.$2 != q.$2 ? p.$2 - q.$2 : p.$1 - q.$1);
    expect(w.blocks, isNotEmpty);
    expect(key(w), key(plain, flip: true));

    await wait(t, 3);
    await shot(t, 'issue331_03_field');

    // R2 でも鏡像 (配置は左右対称なので、砲台の発射タイマーが位置ごとに入れ替わる) になっている
    w.blocks.clear();
    await wait(t, 5);
    expect(w.round.number, 2);
    expect(w.round.mirrored, isTrue);
    final plain2 = World(mode: EndlessMode(content.endless))
      ..start(fromRound: 2);
    expect(key(w), key(plain2, flip: true));
    await shot(t, 'issue331_03b_round2');

    // ミスでゲームオーバー → 結果
    w.ball
      ..attached = false
      ..vy = 500
      ..vx = 0
      ..y = Field.paddleY - 60
      ..x = 60;
    final end = DateTime.now().add(const Duration(seconds: 4));
    while (DateTime.now().isBefore(end) && w.phase != WorldPhase.over) {
      w.input
        ..useTarget = true
        ..targetX = Field.width - 40;
      await t.pump(const Duration(milliseconds: 16));
    }
    expect(w.phase, WorldPhase.over);
    await wait(t, 4);
    expect(find.text('ROUNDS'), findsOneWidget);
    expect(find.text('MAX CHAIN'), findsOneWidget);
    expect(find.text('BEST'), findsOneWidget);
    expect(find.text('MIRROR'), findsWidgets);
    expect(find.text('RETRY'), findsOneWidget);
    await shot(t, 'issue331_04_result');
    expect(prefs.getString('history.v1'), isNull);
    expect(prefs.getString('quests.v1'), isNull);

    await t.tap(find.text('RETRY'));
    await wait(t, 0.5);
    w = world(t);
    expect(w.phase, WorldPhase.playing);
    expect(w.round.number, 1);
    expect(w.round.mirrored, isTrue);
    await shot(t, 'issue331_05_retry');
  });
}
