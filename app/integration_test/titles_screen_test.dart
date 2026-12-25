// Issue #320: 称号の一覧 (空 → 0/8 と ??? → ステージをクリアして開くと FIRST STEP と NEW → 開き直すと NEW が消える)
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:parry_break/core/core.dart';
import 'package:parry_break/main.dart';
import 'package:parry_break/services/content.dart';
import 'package:parry_break/services/leaderboard.dart';
import 'package:parry_break/services/records.dart';
import 'package:parry_break/services/settings.dart';
import 'package:parry_break/ui/pixel_icons.dart';
import 'package:parry_break/ui/title/title_screen.dart';
import 'package:parry_break/ui/titles_screen.dart';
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

  String countText(WidgetTester t) =>
      t.widget<Text>(find.byKey(const Key('titles-count'))).data!;

  Future<void> back(WidgetTester t) async {
    await t.tap(
      find.byWidgetPredicate(
        (w) => w is PixelIcon && w.glyph == PixelIcons.back,
      ),
    );
    await wait(t, 1);
  }

  testWidgets('称号: 空は 0/8 と ???、クリア後は FIRST STEP と NEW、開き直すと NEW が消える', (
    t,
  ) async {
    await SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    SharedPreferences.setMockInitialValues({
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

    final menu = find.text('TITLES');
    await t.ensureVisible(menu);
    await t.tap(menu);
    await wait(t, 1.5);
    expect(find.byType(TitlesScreen), findsOneWidget);
    expect(countText(t), '0/8');
    expect(find.text('???'), findsNWidgets(8));
    expect(find.text('Clear a stage'), findsOneWidget);
    await shot(t, 'issue320_01_empty');
    await back(t);
    expect(find.byType(TitlesScreen), findsNothing);
    expect(find.byType(TitleScreen), findsOneWidget);

    // ステージを 1 つクリアしたことにする
    final container = ProviderScope.containerOf(
      t.element(find.byType(TitleScreen)),
    );
    container.read(recordsProvider.notifier).submitStage(
      's1-1',
      StageResult(cleared: true, score: 100, stats: RunStats()),
      const [true],
    );
    await wait(t, 0.5);

    await t.ensureVisible(menu);
    await t.tap(menu);
    await wait(t, 1.5);
    expect(countText(t), '1/8');
    expect(find.text('FIRST STEP'), findsOneWidget);
    expect(find.byKey(const Key('title-new-firstStep')), findsOneWidget);
    expect(find.text('???'), findsNWidgets(7));
    await shot(t, 'issue320_02_first_step');
    await back(t);

    await t.ensureVisible(menu);
    await t.tap(menu);
    await wait(t, 1.5);
    expect(find.text('FIRST STEP'), findsOneWidget);
    expect(find.byKey(const Key('title-new-firstStep')), findsNothing);
    await shot(t, 'issue320_03_reopened');
  });
}
