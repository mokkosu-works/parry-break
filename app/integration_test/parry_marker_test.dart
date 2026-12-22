// Issue #314: ボールが降りてくると、パドルの線に着地位置の目印が出る (受付時間で色が変わり、設定で消せて、残る)
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:parry_break/core/core.dart';
import 'package:parry_break/main.dart';
import 'package:parry_break/render/field_painter.dart';
import 'package:parry_break/render/parry_marker.dart';
import 'package:parry_break/services/content.dart';
import 'package:parry_break/services/leaderboard.dart';
import 'package:parry_break/services/settings.dart';
import 'package:parry_break/ui/pixel_icons.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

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

  Future<ProviderContainer> open(
    WidgetTester t,
    Map<String, Object> prefs0,
  ) async {
    await SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    SharedPreferences.setMockInitialValues(prefs0);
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
    await t.pump(const Duration(seconds: 3));
    return ProviderScope.containerOf(t.element(find.byType(ParryBreakApp)));
  }

  Future<World> play(WidgetTester t) async {
    await t.tap(find.text('ENDLESS'));
    await t.pump(const Duration(seconds: 1));
    final w = painter(t).world;
    final by = DateTime.now().add(const Duration(seconds: 5));
    while (w.ball.attached && DateTime.now().isBefore(by)) {
      await t.sendKeyEvent(LogicalKeyboardKey.space);
      await t.pump(const Duration(milliseconds: 300));
    }
    expect(w.ball.attached, isFalse);
    return w;
  }

  // 条件を満たす瞬間まで、パドルをボールから離して待つ (拾わずに落とさないよう、時間を区切る)
  Future<double?> until(
    WidgetTester t,
    World w,
    bool Function(double) ok,
  ) async {
    final end = DateTime.now().add(const Duration(seconds: 25));
    while (DateTime.now().isBefore(end) && w.phase == WorldPhase.playing) {
      final b = w.ball;
      final l = parryLanding(b.x, b.y, b.vx, b.vy);
      w.input
        ..useTarget = true
        ..targetX = b.x < 600 ? 1100 : 100;
      if (l != null && ok(l.time)) return l.time;
      await t.pump(const Duration(milliseconds: 8));
    }
    return null;
  }

  testWidgets('目印が出る・受付時間で色が変わる・OFF で消える・再起動後も残る', (t) async {
    await open(t, {});
    final c = ProviderScope.containerOf(t.element(find.byType(ParryBreakApp)));
    expect(c.read(settingsProvider).showParryMarker, isTrue);
    final w = await play(t);
    expect(painter(t).showParryMarker, isTrue);

    // 撮っている間にボールが進まないよう、条件を満たした瞬間に一時停止してから撮る
    Future<void> freeze() async {
      await t.tap(
        find.byWidgetPredicate(
          (w) => w is PixelIcon && w.glyph == PixelIcons.pause,
        ),
      );
      await t.pump(const Duration(milliseconds: 300));
    }

    Future<void> resume() async {
      await t.tap(find.text('RESUME'));
      await t.pump(const Duration(milliseconds: 300));
    }

    final far = await until(t, w, (x) => x < 0.4 && x > 0.25);
    expect(far, isNotNull, reason: '0.5 秒を切って降りてくる瞬間がある');
    await freeze();
    await shot(t, 'issue314_01_marker_far');
    await resume();
    final near = await until(t, w, (x) => x < 0.09);
    expect(near, isNotNull, reason: '受付時間に入る瞬間がある');
    await freeze();
    await shot(t, 'issue314_02_marker_in_window');
    await resume();

    // OFF にする
    c
        .read(settingsProvider.notifier)
        .update((s) => s.copyWith(showParryMarker: false));
    await t.pump(const Duration(milliseconds: 100));
    expect(painter(t).showParryMarker, isFalse);
    w.input.useTarget = false;
    // ボールを落とさないよう、次の降下では拾いに行く
    final off = await until(t, w, (x) => x < 0.4 && x > 0.25);
    expect(off, isNotNull);
    await freeze();
    await shot(t, 'issue314_03_marker_off');
  });

  testWidgets('OFF の設定は、起動し直しても残る', (t) async {
    final c = await open(t, {});
    c
        .read(settingsProvider.notifier)
        .update((s) => s.copyWith(showParryMarker: false));
    final prefs = await SharedPreferences.getInstance();
    await t.pumpWidget(const SizedBox());
    // 保存した値だけを持って、もう一度起動する
    final saved = prefs.getString('settings.v1')!;
    final c2 = await open(t, {'settings.v1': saved});
    expect(c2.read(settingsProvider).showParryMarker, isFalse);
    await t.tap(find.text('ENDLESS'));
    await t.pump(const Duration(seconds: 1));
    expect(painter(t).showParryMarker, isFalse);
  });
}
