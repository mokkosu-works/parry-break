// Issue #301: ブロック図鑑 (空 → エンドレスで通常ブロックを見つけて壊す → 図鑑に反映され、NEW は 2 回目に消える)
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
import 'package:parry_break/services/settings.dart';
import 'package:parry_break/ui/dex_screen.dart';
import 'package:parry_break/ui/pixel_icons.dart';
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

  String countText(WidgetTester t) =>
      t.widget<Text>(find.byKey(const Key('dex-count'))).data!;

  Future<void> back(WidgetTester t) async {
    await t.tap(
      find.byWidgetPredicate(
        (w) => w is PixelIcon && w.glyph == PixelIcons.back,
      ),
    );
    await wait(t, 1);
  }

  testWidgets('図鑑: 空 → 通常ブロックを見つけて壊す → 絵と撃破と NEW → 開き直すと NEW が消える', (t) async {
    await SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    SharedPreferences.setMockInitialValues({
      // 英語で確かめる
      'settings.v1': '{"language":"en"}',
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

    // 保存データが空: 14 枠すべて ???、0/14
    final menu = find.text('BLOCK DEX');
    await t.ensureVisible(menu);
    await t.tap(menu);
    await wait(t, 1.5);
    expect(find.byType(DexScreen), findsOneWidget);
    expect(find.text('???'), findsNWidgets(14));
    expect(countText(t), 'FOUND 0/14 ・ BROKEN 0/14');
    await shot(t, 'issue301_01_empty');
    await back(t);

    // エンドレスを R1 から始めて、盤面の通常ブロックを 1 つ壊す
    await t.tap(find.text('ENDLESS'));
    await wait(t, 1);
    expect(find.byType(GameScreen), findsOneWidget);
    final w = world(t);
    expect(w.blocks.any((b) => b.type == 'N'), isTrue);
    expect(prefs.getString(DexNotifier.key), isNotNull);
    final target = w.blocks.firstWhere((b) => b.type == 'N');
    w.destroyBlock(target, DestroyCause.ball);
    await wait(t, 0.5);
    await t.tap(
      find.byWidgetPredicate(
        (w) => w is PixelIcon && w.glyph == PixelIcons.pause,
      ),
    );
    await wait(t, 0.5);
    await t.tap(find.text('TITLE'));
    await wait(t, 1.5);

    // 図鑑: 通常ブロックだけが絵と名前で見え、撃破と NEW が付く
    await t.ensureVisible(menu);
    await t.tap(menu);
    await wait(t, 1.5);
    expect(find.text('NORMAL'), findsOneWidget);
    expect(find.byKey(const Key('dex-defeated-N')), findsOneWidget);
    expect(find.byKey(const Key('dex-new-N')), findsOneWidget);
    expect(countText(t), startsWith('FOUND '));
    expect(find.text('???'), findsWidgets);
    await shot(t, 'issue301_02_found');
    await back(t);

    // もう一度開くと NEW は消える
    await t.ensureVisible(menu);
    await t.tap(menu);
    await wait(t, 1.5);
    expect(find.text('NORMAL'), findsOneWidget);
    expect(find.byKey(const Key('dex-new-N')), findsNothing);
    await shot(t, 'issue301_03_reopened');
  });
}
