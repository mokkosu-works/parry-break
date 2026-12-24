import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:parry_break/app/providers.dart';
import 'package:parry_break/audio/audio_service.dart';
import 'package:parry_break/core/core.dart';
import 'package:parry_break/game/game_screen.dart';
import 'package:parry_break/main.dart';
import 'package:parry_break/render/field_painter.dart';
import 'package:parry_break/services/ads.dart';
import 'package:parry_break/services/content.dart';
import 'package:parry_break/services/daily.dart';
import 'package:parry_break/render/palette.dart';
import 'package:parry_break/services/dex.dart';
import 'package:parry_break/services/history.dart';
import 'package:parry_break/services/leaderboard.dart';
import 'package:parry_break/services/records.dart';
import 'package:parry_break/services/settings.dart';
import 'package:parry_break/ui/calibration_screen.dart';
import 'package:parry_break/ui/help_screen.dart';
import 'package:parry_break/ui/dex_screen.dart';
import 'package:parry_break/ui/history_screen.dart';
import 'package:parry_break/ui/pixel_icons.dart';
import 'package:parry_break/ui/settings_screen.dart';
import 'package:parry_break/ui/stage_select_screen.dart';
import 'package:parry_break/ui/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/helpers.dart';

/// アプリ全体を偽の時刻で動かすテスト。
///
/// 普段は例外が出ないことだけを確かめる。画面写真を書き出すときは:
///   flutter test test/app/app_test.dart --dart-define=screenshots=true --update-goldens
/// (test/app/screenshots/ に PNG ができる)
const _shots = bool.fromEnvironment('screenshots');

final _campaign = Campaign.fromJson(
  jsonDecode(File('assets/stages/campaign.json').readAsStringSync())
      as Map<String, Object?>,
  endlessContent,
);

Future<void> _loadFonts() async {
  await (FontLoader(
    'DotGothic16',
  )..addFont(rootBundle.load('assets/fonts/DotGothic16-subset.ttf'))).load();
  await (FontLoader('Silkscreen')
        ..addFont(rootBundle.load('assets/fonts/Silkscreen-Regular.ttf'))
        ..addFont(rootBundle.load('assets/fonts/Silkscreen-Bold.ttf')))
      .load();
  if (!_shots) return;
  // 画面写真の文字を読めるようにする (テストの標準フォントは四角で描かれる)
  for (final f in ['Roboto', 'MaterialIcons']) {
    final path = f == 'Roboto'
        ? '/System/Library/Fonts/Supplemental/Arial.ttf'
        : '${Platform.environment['FLUTTER_ROOT'] ?? '/opt/homebrew/share/flutter'}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf';
    final file = File(path);
    if (file.existsSync()) {
      await (FontLoader(f)..addFont(
            Future.value(ByteData.sublistView(file.readAsBytesSync())),
          ))
          .load();
    }
  }
}

Future<void> _pumpApp(
  WidgetTester tester, {
  Widget? home,
  Map<String, Object> prefs = const {},
  Size size = const Size(1600, 740),
  double dpr = 1,
  double textScale = 1,
  AdsService? ads,
  AudioService? audio,
  LeaderboardService? leaderboard,
  DateTime? now,
}) async {
  tester.view
    ..physicalSize = size * dpr
    ..devicePixelRatio = dpr;
  addTearDown(tester.view.reset);
  if (textScale != 1) {
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  }
  PackageInfo.setMockInitialValues(
    appName: 'PARRY BREAK',
    packageName: 'parry_break',
    version: '9.8.7',
    buildNumber: '1',
    buildSignature: '',
  );
  SharedPreferences.setMockInitialValues({
    'settings.v1': jsonEncode(const Settings(language: 'en').toJson()),
    ...prefs,
  });
  final sp = await SharedPreferences.getInstance();
  final binding = tester.binding;
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPrefsProvider.overrideWithValue(sp),
        contentProvider.overrideWithValue(
          GameContent(endless: endlessContent, campaign: _campaign),
        ),
        timeSourceProvider.overrideWithValue(
          () => binding.clock.now().microsecondsSinceEpoch / 1e6,
        ),
        if (ads != null) adsProvider.overrideWithValue(ads),
        if (audio != null) audioProvider.overrideWithValue(audio),
        if (leaderboard != null)
          leaderboardProvider.overrideWithValue(leaderboard),
        if (now != null) dailyClockProvider.overrideWithValue(() => now),
      ],
      child: ParryBreakApp(home: home),
    ),
  );
  await tester.pump();
}

Future<void> _frames(WidgetTester tester, double seconds) async {
  for (var i = 0; i < (seconds * 60).round(); i++) {
    await tester.pump(const Duration(microseconds: 16667));
  }
}

/// ボールを落としてゲームオーバーにし、結果画面が出るまで進める。
Future<void> _gameOver(WidgetTester tester) async {
  await tester.sendKeyEvent(LogicalKeyboardKey.space); // 発射
  await _frames(tester, 0.3);
  GameScreen.debugLastController!.world.effects.guardHold =
      false; // はじめの防壁を外す (落とすテスト)
  GameScreen.debugLastController!.world.ball
    ..y = Field.height - 4
    ..vy = 600;
  await _frames(tester, 3.2);
}

/// 広告を出す代わりに回数を数える。
class _FakeAds extends DisabledAds {
  int shown = 0;
  @override
  Future<void> showInterstitialIfDue() async => shown++;
}

/// 結果画面を見た回数 (広告の頻度の制限に数える) と、広告を出そうとした回数を数える。
class _CountingAds extends DisabledAds {
  int results = 0, shown = 0;
  @override
  void onResult() => results++;
  @override
  Future<void> showInterstitialIfDue() async => shown++;
}

/// 広告を出そうとすると例外を投げる。
class _ThrowingAds extends DisabledAds {
  int calls = 0;
  @override
  Future<void> showInterstitialIfDue() async {
    calls++;
    throw Exception('ads broken');
  }
}

/// ランキングを使える (タイトルに RANKING が出る)。
class _AvailableLeaderboard extends DisabledLeaderboard {
  @override
  bool get available => true;
}

/// 送ったスコアを覚える。
class _RecordingLeaderboard extends DisabledLeaderboard {
  final submitted = <(Board, int)>[];
  @override
  Future<void> submit(Board board, int value) async =>
      submitted.add((board, value));
}

/// 履歴の先頭の 1 件。
PlayEntry _latestPlay(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(MaterialApp)))
        .read(historyProvider)
        .entries
        .first;

/// 音の一時停止 (setPaused) を覚える。
class _PauseAudio extends SilentAudio {
  final paused = <bool>[];
  @override
  void setPaused(bool paused) => this.paused.add(paused);
}

/// 広告の同意が必要な地域 (設定に「広告のプライバシー設定」が出る)。
class _PrivacyAds extends DisabledAds {
  @override
  bool get privacyOptionsRequired => true;
}

/// BGM に関わる呼び出しを覚える。
class _FakeAudio extends SilentAudio {
  bool menu = false;
  int games = 0;
  bool active = true;

  /// プレイ中の BGM が鳴っているはずか (SoLoudAudio と同じく、最後のゲーム画面が閉じたら止まる)。
  bool music = false;

  /// タイトル用の BGM が鳴っているはずか (SoLoudAudio と同じ条件)。
  bool get titlePlaying => menu && games == 0 && active;

  @override
  void setMenuMusic(bool on) => menu = on;
  @override
  void enterGame() => games++;
  @override
  void leaveGame() {
    if (--games == 0) music = false;
  }

  @override
  void startMusic() => music = true;
  @override
  void cutMusic() => music = false;
  @override
  void setAppActive(bool active) => this.active = active;
}

Future<void> _shot(WidgetTester tester, String name) async {
  if (!_shots) return;
  await expectLater(
    find.byType(MaterialApp),
    matchesGoldenFile('screenshots/$name.png'),
  );
}

void main() {
  setUpAll(_loadFonts);

  testWidgets('タイトル → エンドレスを始めて遊び、ポーズして再開できる', (tester) async {
    await _pumpApp(
      tester,
      prefs: {
        'records': jsonEncode(
          const Records(endless: EndlessRecord(bestScore: 123456, bestRound: 7))
              .toJson(),
        ),
      },
    );
    await _frames(tester, 2.4);
    await _shot(tester, '01_title');

    await tester.tap(find.text('ENDLESS'));
    await _frames(tester, 0.8);
    expect(find.byType(GameScreen), findsOneWidget);
    await _shot(tester, '02_round_start');
    await _frames(tester, 0.4);

    await tester.sendKeyEvent(LogicalKeyboardKey.space); // 発射
    await _frames(tester, 1.2);
    expect(find.byType(GameScreen), findsOneWidget); // Space がタイトルのボタンを押していない
    await _shot(tester, '03_playing');

    await tester.tap(
      find.byWidgetPredicate(
        (w) => w is PixelIcon && w.glyph == PixelIcons.pause,
      ),
    );
    await _frames(tester, 0.2);
    expect(find.text('PAUSED'), findsWidgets);
    await _shot(tester, '04_paused');
    await tester.tap(find.text('RESUME'));
    await _frames(tester, 1.3); // 1 秒のカウントダウン
    expect(find.text('PAUSED'), findsNothing);
    await _frames(tester, 3);
    expect(tester.takeException(), isNull);
  });

  testWidgets('ポーズ中に設定で言語・画質を変えると、盤面にすぐ反映される (#98)', (tester) async {
    await _pumpApp(tester);
    await tester.tap(find.text('ENDLESS'));
    await _frames(tester, 0.8);
    FieldPainter painter() => tester
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .map((w) => w.painter)
        .whereType<FieldPainter>()
        .single;
    expect(painter().l10n.localeName, 'en');
    expect(painter().highQuality, isTrue);

    Future<void> changeSettings(Settings Function(Settings) f) async {
      await tester.tap(
        find.byWidgetPredicate(
          (w) => w is PixelIcon && w.glyph == PixelIcons.pause,
        ),
      );
      await _frames(tester, 0.2);
      await tester.tap(find.text('SETTINGS'));
      await _frames(tester, 0.5);
      ProviderScope.containerOf(tester.element(find.byType(MaterialApp)))
          .read(settingsProvider.notifier)
          .update(f);
      await tester.tap(
        find.byWidgetPredicate(
          (w) => w is PixelIcon && w.glyph == PixelIcons.back,
        ),
      );
      await _frames(tester, 0.5);
      expect(find.byType(GameScreen), findsOneWidget);
    }

    await changeSettings(
      (s) => s.copyWith(language: () => 'ja', quality: GraphicsQuality.low),
    );
    expect(painter().l10n.localeName, 'ja'); // 帯の説明は新しい言語で出る
    expect(painter().highQuality, isFalse); // 床のディザを描かない

    await tester.tap(find.text('RESUME'));
    await _frames(tester, 1.3);
    await changeSettings((s) => s.copyWith(quality: GraphicsQuality.high));
    expect(painter().highQuality, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('タイトル: スマホの大きさ・初回起動 (チュートリアルへ案内)', (tester) async {
    await _pumpApp(tester, size: const Size(852, 393), dpr: 2);
    await _frames(tester, 2.4);
    expect(find.text('START'), findsOneWidget);
    expect(find.text('TUTORIAL  1-1'), findsOneWidget);
    await _shot(tester, '09_title_phone_first');
    expect(tester.takeException(), isNull);
  });

  testWidgets('タイトル: 2 回目からは CONTINUE で次のステージを遊べ、全部クリアしたら出ない', (tester) async {
    await _pumpApp(
      tester,
      prefs: {
        'records': jsonEncode(
          const Records(stages: {'1-1': StageRecord(cleared: true)}).toJson(),
        ),
      },
    );
    await _frames(tester, 2.4);
    expect(find.text('START'), findsNothing);
    expect(find.text('STAGE  1-2'), findsOneWidget);
    await tester.tap(find.text('CONTINUE'));
    await _frames(tester, 0.8);
    expect(
      find.byWidgetPredicate((w) => w is GameScreen && w.stage?.id == '1-2'),
      findsOneWidget,
    );
    await _frames(tester, 1);

    await _pumpApp(
      tester,
      prefs: {
        'records': jsonEncode(
          Records(
            stages: {
              for (final st in _campaign.stages)
                st.id: const StageRecord(cleared: true),
            },
          ).toJson(),
        ),
      },
    );
    await _frames(tester, 2.4);
    expect(find.text('CONTINUE'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('練習場 (#253): タイトルから開き、ボールを落としても出直し、キーボードで切り替えて TITLE で戻る', (
    tester,
  ) async {
    final ads = _CountingAds();
    await _pumpApp(tester, ads: ads);
    await _frames(tester, 2.4);
    await tester.tap(find.text('PRACTICE'));
    await _frames(tester, 0.8);
    expect(
      find.byWidgetPredicate((w) => w is GameScreen && w.practice),
      findsOneWidget,
    );
    final ctl = GameScreen.debugLastController!;
    final w = ctl.world;
    final mode = w.practice!;
    expect(w.blocks, isEmpty);
    await _frames(tester, 0.6);

    // ボールを 3 回落としても、ゲームオーバーにならず 1 秒後に出直す
    for (var i = 0; i < 3; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.space); // 発射
      await _frames(tester, 0.3);
      expect(w.ball.attached, isFalse);
      w.effects.guardHold = false; // はじめの防壁を外す (落とすテスト)
      w.ball
        ..y = Field.height - 4
        ..vy = 600;
      await _frames(tester, 1.4);
      expect(ctl.finished, isFalse);
      expect(w.phase, WorldPhase.playing);
      expect(w.ball.attached, isTrue);
    }
    // 空振りは直近の判定に入る
    await tester.sendKeyEvent(LogicalKeyboardKey.space); // 発射
    await _frames(tester, 0.2);
    w.ball
      ..y = Field.topY + 40
      ..vy = -300;
    await tester.sendKeyEvent(LogicalKeyboardKey.space); // 空振り
    await _frames(tester, 0.3);
    expect(mode.log.count(null), 1);

    // ポーズ: RESUME / SPEED / MODE / SETTINGS / TITLE をキーボードで
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await _frames(tester, 0.1);
    expect(find.text('SPEED LV1'), findsOneWidget);
    expect(find.text('RETRY'), findsNothing);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await _frames(tester, 0.1);
    expect(mode.speed, PracticeSpeed.stage3);
    expect(mode.log.length, 0);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await _frames(tester, 0.1);
    expect(mode.speed, PracticeSpeed.fever);
    expect(find.text('SPEED FEVER'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await _frames(tester, 0.1);
    expect(mode.bullets, isTrue);
    expect(find.text('MODE BULLETS'), findsOneWidget);
    expect(ctl.paused, isTrue); // 切り替えてもポーズのまま

    // 再開すると、敵弾が落ちてくる
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await _frames(tester, 1.2 + 2 * w.tuning.practiceBulletInterval);
    expect(w.bullets, isNotEmpty);
    expect(ctl.finished, isFalse);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await _frames(tester, 0.1);
    for (var i = 0; i < 4; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    }
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await _frames(tester, 0.8);
    expect(find.byType(GameScreen), findsNothing);
    expect(find.text('PRACTICE'), findsOneWidget);

    // 記録・履歴・ランキング・広告の回数・評価の依頼のどれにも数えない
    final sp = await SharedPreferences.getInstance();
    expect(
      sp.getKeys().where(
        (k) =>
            k.startsWith('records') ||
            k.startsWith('history') ||
            k.startsWith('progress') ||
            k.startsWith('leaderboard') ||
            k.startsWith('ads.') ||
            k.startsWith('review.'),
      ),
      isEmpty,
    );
    expect(ads.results, 0);
    expect(ads.shown, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('タッチ操作: 左半分のドラッグで移動、右半分のタップで発射', (tester) async {
    await _pumpApp(tester, home: const GameScreen());
    await _frames(tester, 1.2);
    final w = GameScreen.debugLastController!.world;
    final x0 = w.paddle.x;
    final g = await tester.startGesture(const Offset(150, 600));
    for (var i = 0; i < 10; i++) {
      await g.moveBy(const Offset(-10, 0));
      await _frames(tester, 1 / 60);
    }
    await g.up();
    await _frames(tester, 0.1);
    // 指を 100px 動かすと、感度 ×2 なので盤面上で約 200 / 拡大率 動く
    expect(x0 - w.paddle.x, closeTo(200 / (740 / 720), 20));
    expect(w.ball.attached, isTrue);
    await tester.tapAt(const Offset(1450, 400));
    await _frames(tester, 0.1);
    expect(w.ball.attached, isFalse);
  });

  testWidgets('はじめの防壁: 最初の 3 回のエンドレスに付き、遊び終えるたびに数え、4 回目からは付かない。記録は今までどおり', (
    tester,
  ) async {
    await _pumpApp(tester, home: const GameScreen());
    await _frames(tester, 1.2);
    var ctl = GameScreen.debugLastController!;
    expect(ctl.world.beginnerGuard, isTrue);
    expect(ctl.world.effects.guardHold, isTrue);
    final c = ProviderScope.containerOf(
      tester.element(find.byType(GameScreen)),
    );
    for (var play = 1; play <= 3; play++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await _frames(tester, 0.3);
      ctl = GameScreen.debugLastController!;
      final w = ctl.world;
      w.addScore(100 * play);
      w.ball
        ..y = Field.height - 4
        ..vy = 600;
      await _frames(tester, 0.3);
      expect(w.effects.guardUp, isFalse, reason: '$play 回目: 1 回跳ね返して消える');
      expect(w.phase, WorldPhase.playing);
      w.ball
        ..y = Field.height - 4
        ..vy = 600;
      await _frames(tester, 3.2);
      expect(ctl.finished, isTrue);
      final e = c.read(recordsProvider).endless;
      expect(e.plays, play);
      expect(e.bestScore, 100 * play, reason: '防壁つきでも自己ベストを数える');
      await tester.tap(find.text('RETRY'));
      await _frames(tester, 1.2);
      expect(ctl.world.beginnerGuard, play < 3, reason: '$play 回遊んだあと');
    }
    expect(ctl.world.effects.guardUp, isFalse);
  });

  // (難易度, GameScreen の引数, 渡るはずの難易度)
  for (final (name, screen, expected) in <(String, GameScreen, Difficulty)>[
    (
      'エンドレスで EASY を選ぶと',
      const GameScreen(difficulty: Difficulty.easy),
      Difficulty.easy,
    ),
    ('エンドレスの既定は', const GameScreen(), Difficulty.normal),
    (
      'エンドレスに HARD を渡しても',
      const GameScreen(difficulty: Difficulty.hard),
      Difficulty.normal,
    ),
    (
      'DAILY は EASY を渡しても',
      const GameScreen(daily: true, difficulty: Difficulty.easy),
      Difficulty.normal,
    ),
    (
      '練習場は EASY を渡しても',
      const GameScreen(practice: true, difficulty: Difficulty.easy),
      Difficulty.normal,
    ),
  ]) {
    testWidgets('World に渡る難易度: $name ${expected.label}', (tester) async {
      await _pumpApp(tester, home: screen);
      await _frames(tester, 0.5);
      expect(GameScreen.debugLastController!.world.difficulty, expected);
    });
  }

  testWidgets('EASY のエンドレス: ランキングに送らず、EASY の記録・履歴に残し、結果に EASY を出す', (
    tester,
  ) async {
    final lb = _RecordingLeaderboard();
    await _pumpApp(
      tester,
      home: const GameScreen(difficulty: Difficulty.easy),
      leaderboard: lb,
    );
    await _frames(tester, 1.2);
    final w = GameScreen.debugLastController!.world;
    expect(w.beginnerGuard, isTrue, reason: 'EASY でもはじめの防壁は付く');
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await _frames(tester, 0.3);
    w.addScore(4321);
    w.effects.guardHold = false;
    w.ball
      ..y = Field.height - 4
      ..vy = 600;
    await _frames(tester, 3.2);
    expect(find.text('RETRY'), findsOneWidget);
    expect(find.text('EASY'), findsOneWidget, reason: '結果画面の札');
    final c = ProviderScope.containerOf(
      tester.element(find.byType(GameScreen)),
    );
    final r = c.read(recordsProvider);
    expect(r.endlessEasy.bestScore, 4321);
    expect(r.endlessEasy.plays, 1);
    expect(r.endless.bestScore, 0, reason: 'NORMAL の記録は触らない');
    expect(r.endless.plays, 0);
    expect(lb.submitted, isEmpty);
    expect(c.read(historyProvider).entries.first.difficulty, Difficulty.easy);
  });

  testWidgets('NORMAL のエンドレスは今までどおりランキングに送り、EASY の札は出ない', (tester) async {
    final lb = _RecordingLeaderboard();
    await _pumpApp(tester, home: const GameScreen(), leaderboard: lb);
    await _frames(tester, 1.2);
    GameScreen.debugLastController!.world.addScore(777);
    await _gameOver(tester);
    expect(find.text('EASY'), findsNothing);
    expect(lb.submitted.map((e) => e.$1), [
      Board.endlessScore,
      Board.endlessRound,
    ]);
  });

  testWidgets('はじめの防壁: DAILY には 0 回でも付かない', (tester) async {
    await _pumpApp(tester, home: const GameScreen(daily: true));
    await _frames(tester, 1.2);
    final w = GameScreen.debugLastController!.world;
    expect(w.mode, isA<DailyMode>());
    expect(w.beginnerGuard, isFalse);
    expect(w.effects.guardUp, isFalse);
  });

  testWidgets('結果画面: エンドレスのゲームオーバー (記録更新)', (tester) async {
    final ads = _FakeAds();
    await _pumpApp(tester, home: const GameScreen(), ads: ads);
    await _frames(tester, 1.2);
    final w = GameScreen.debugLastController!.world;
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await _frames(tester, 0.3);
    w
      ..addScore(1234560)
      ..maxStreak = 17;
    w.stats
      ..just = 9
      ..graze = 23
      ..bestCollapse = 31
      ..bestBlast = 4
      ..bestRicochet = 12;
    w.effects.guardHold = false; // はじめの防壁を外す (落とすテスト)
    w.ball
      ..y = Field.height - 4
      ..vy = 600;
    await _frames(tester, 3.2);
    expect(find.text('RETRY'), findsOneWidget);
    await _shot(tester, '10_result_endless');
    await tester.tap(find.text('RETRY'));
    await _frames(tester, 0.5);
    expect(find.text('RETRY'), findsNothing);
    expect(ads.shown, 0); // すぐ次を遊ぶときは広告を出さない
  });

  testWidgets('結果画面: TITLE で戻るときは広告を出す', (tester) async {
    final ads = _FakeAds();
    await _pumpApp(tester, home: const GameScreen(), ads: ads);
    await _frames(tester, 1.2);
    await _gameOver(tester);
    await tester.tap(find.text('TITLE'));
    await _frames(tester, 0.1);
    expect(ads.shown, 1);
  });

  // Issue #92: Android の戻るボタンで、確認なしにプレイが終わっていた
  testWidgets('戻るボタン: プレイ中はポーズ、ポーズ中は再開のカウントダウン、カウントダウン中は何もしない', (tester) async {
    await _pumpApp(tester);
    await _frames(tester, 2.4);
    await tester.tap(find.text('ENDLESS'));
    await _frames(tester, 1.2);
    final ctl = GameScreen.debugLastController!;
    await tester.sendKeyEvent(LogicalKeyboardKey.space); // 発射
    await _frames(tester, 0.5);

    // プレイ中: ポーズになり、画面は閉じない
    await tester.binding.handlePopRoute();
    await _frames(tester, 0.2);
    expect(find.byType(GameScreen), findsOneWidget);
    expect(ctl.paused, isTrue);
    expect(ctl.resumeCountdown, isNull);
    expect(find.text('PAUSED'), findsWidgets);

    // ポーズ中: 再開のカウントダウンが始まる (RESUME と同じ)
    await tester.binding.handlePopRoute();
    await tester.pump(const Duration(microseconds: 16667));
    expect(find.byType(GameScreen), findsOneWidget);
    expect(ctl.resumeCountdown, isNotNull);

    // カウントダウン中: 何もしない (カウントダウンは続き、画面も閉じない)
    await tester.binding.handlePopRoute();
    await tester.pump(const Duration(microseconds: 16667));
    expect(find.byType(GameScreen), findsOneWidget);
    expect(ctl.resumeCountdown, isNotNull);
    await _frames(tester, 1.3);
    expect(ctl.paused, isFalse);
    expect(find.text('PAUSED'), findsNothing);
    expect(ctl.finished, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('戻るボタン: エンドレスの結果画面では TITLE と同じく広告の判定を通ってタイトルへ戻る', (tester) async {
    final ads = _FakeAds();
    await _pumpApp(tester, ads: ads);
    await _frames(tester, 2.4);
    await tester.tap(find.text('ENDLESS'));
    await _frames(tester, 1.2);
    await _gameOver(tester);
    expect(find.text('RETRY'), findsOneWidget);
    expect(ads.shown, 0);

    await tester.binding.handlePopRoute();
    await _frames(tester, 1);
    expect(ads.shown, 1);
    expect(find.byType(GameScreen), findsNothing);
    expect(find.text('ENDLESS'), findsOneWidget); // タイトル
    expect(tester.takeException(), isNull);
  });

  testWidgets('戻るボタン: ステージの結果画面では STAGES と同じく広告の判定を通ってステージ選択へ戻る', (
    tester,
  ) async {
    final ads = _FakeAds();
    await _pumpApp(tester, ads: ads);
    await _frames(tester, 2.4);
    await tester.tap(find.text('STAGES'));
    await _frames(tester, 0.5);
    await tester.tap(find.text('1-1'));
    await _frames(tester, 0.5);
    await tester.tap(find.text('START'));
    await _frames(tester, 1.2);
    expect(find.byType(GameScreen), findsOneWidget);
    await _gameOver(tester);
    expect(find.text('RETRY'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await _frames(tester, 1);
    expect(ads.shown, 1);
    expect(find.byType(GameScreen), findsNothing);
    expect(find.text('1-1'), findsOneWidget); // ステージ選択
    expect(tester.takeException(), isNull);
  });

  testWidgets('結果画面: 広告で例外が出ても、音を戻してタイトルへ戻る', (tester) async {
    final ads = _ThrowingAds();
    final audio = _PauseAudio();
    await _pumpApp(tester, ads: ads, audio: audio);
    await _frames(tester, 1);
    await tester.tap(find.text('ENDLESS'));
    await _frames(tester, 1.4);
    await _gameOver(tester);
    audio.paused.clear();
    await tester.tap(find.text('TITLE'));
    await _frames(tester, 1);
    expect(ads.calls, 1);
    expect(audio.paused, [true, false]);
    expect(find.byType(GameScreen), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('タイトル用の BGM: メニューでは鳴り、ゲーム中は止まり、戻ると鳴る', (tester) async {
    final audio = _FakeAudio();
    await _pumpApp(tester, audio: audio);
    await _frames(tester, 1);
    expect(audio.titlePlaying, isTrue);

    await tester.tap(find.text('SETTINGS'));
    await _frames(tester, 0.5);
    expect(audio.titlePlaying, isTrue); // メニュー画面でも続く
    await tester.tap(
      find.byWidgetPredicate(
        (w) => w is PixelIcon && w.glyph == PixelIcons.back,
      ),
    );
    await _frames(tester, 0.5);

    await tester.tap(find.text('ENDLESS'));
    await _frames(tester, 0.8);
    expect(find.byType(GameScreen), findsOneWidget);
    expect(audio.titlePlaying, isFalse);

    await _frames(tester, 0.6);
    await _gameOver(tester);
    expect(audio.titlePlaying, isFalse); // 結果画面の間は鳴らさない
    await tester.tap(find.text('TITLE'));
    await _frames(tester, 1);
    expect(find.byType(GameScreen), findsNothing);
    expect(audio.titlePlaying, isTrue);
  });

  testWidgets('結果画面: デバッグモードのプレイでは広告を出さない', (tester) async {
    final debugAds = _FakeAds();
    await _pumpApp(
      tester,
      home: const GameScreen(),
      ads: debugAds,
      prefs: {
        'settings.v1': jsonEncode(
          const Settings(language: 'en', debugMode: true).toJson(),
        ),
      },
    );
    await _frames(tester, 1.2);
    await _gameOver(tester);
    await tester.tap(find.text('TITLE'));
    await _frames(tester, 0.1);
    expect(debugAds.shown, 0);
  });

  testWidgets('結果画面: ステージクリア (星 3 つ)', (tester) async {
    await _pumpApp(tester, home: GameScreen(stage: _campaign.stage('1-4')));
    await _frames(tester, 1.2);
    final w = GameScreen.debugLastController!.world;
    w.stats.returnKills = 3;
    for (final b in w.blocks.where((b) => b.behavior.clearable).toList()) {
      w.destroyBlock(b, DestroyCause.pierce);
    }
    await _frames(tester, 6.5);
    expect(find.text('NEXT STAGE'), findsOneWidget);
    await _shot(tester, '11_result_stage_clear');
  });

  testWidgets('結果画面: 次のステージへ進んでも BGM が止まらない', (tester) async {
    final audio = _FakeAudio();
    await _pumpApp(
      tester,
      home: GameScreen(stage: _campaign.stage('1-4')),
      audio: audio,
    );
    for (var round = 0; round < 2; round++) {
      await _frames(tester, 1.2);
      final w = GameScreen.debugLastController!.world;
      for (final b in w.blocks.where((b) => b.behavior.clearable).toList()) {
        w.destroyBlock(b, DestroyCause.pierce);
      }
      await _frames(tester, 6.5);
      await tester.tap(find.text('NEXT STAGE'));
      await _frames(tester, 1); // 前の画面が閉じるまで
      expect(audio.games, 1);
      expect(audio.music, isTrue);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('ボスのステージ (要塞・コア・HP バー) を描ける', (tester) async {
    await _pumpApp(tester, home: GameScreen(stage: _campaign.stage('1-10')));
    await _frames(tester, 1.2);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await _frames(tester, 3.5);
    await _shot(tester, '05_boss');
    expect(tester.takeException(), isNull);
  });

  testWidgets('ステージ選択と設定の画面', (tester) async {
    await _pumpApp(
      tester,
      prefs: {
        'records': jsonEncode(
          const Records(
            stages: {
              '1-1': StageRecord(
                cleared: true,
                bestScore: 50000,
                stars: [true, true, false],
              ),
              '1-2': StageRecord(
                cleared: true,
                bestScore: 80000,
                stars: [true, false, false],
              ),
            },
          ).toJson(),
        ),
      },
    );
    await tester.tap(find.text('STAGES'));
    await _frames(tester, 0.5);
    await _shot(tester, '06_stage_select');
    await tester.tap(find.text('1-3'));
    await _frames(tester, 0.5);
    expect(find.text('START'), findsOneWidget);
    await _shot(tester, '07_stage_detail');
    await tester.tap(
      find.byWidgetPredicate(
        (w) => w is PixelIcon && w.glyph == PixelIcons.back,
      ),
    );
    await _frames(tester, 0.5);
    await tester.tap(find.text('SETTINGS'));
    await _frames(tester, 0.5);
    await _shot(tester, '08_settings');
    expect(tester.takeException(), isNull);
  });

  testWidgets('デバッグモード: 設定の版番号を 3 回タップで入り、未クリアのステージを遊べ、記録は残さない', (
    tester,
  ) async {
    await _pumpApp(tester);
    await _frames(tester, 2.4);
    // 版番号はタイトルには出さず、設定に出す (アプリの版 = pubspec.yaml の version)
    expect(find.text('VER 9.8.7'), findsNothing);
    await tester.tap(find.text('SETTINGS'));
    await _frames(tester, 0.5);
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.text('VER 9.8.7'));
      await _frames(tester, 0.1);
    }
    expect(find.text('Debug mode ON'), findsOneWidget);
    await _frames(tester, 5); // SnackBar が消えるまで待つ
    await tester.pageBack();
    await _frames(tester, 0.5);
    await tester.tap(find.text('STAGES'));
    await _frames(tester, 0.5);
    await tester.tap(find.text('1-6'));
    await _frames(tester, 0.5);
    await tester.tap(find.text('START'));
    await _frames(tester, 1.2);
    final w = GameScreen.debugLastController!.world;
    for (final b in w.blocks.where((b) => b.behavior.clearable).toList()) {
      w.destroyBlock(b, DestroyCause.pierce);
    }
    await _frames(tester, 6.5);
    expect(find.text('NEXT STAGE'), findsOneWidget); // 1-7 も未クリアのまま開いている
    final sp = await SharedPreferences.getInstance();
    expect(sp.getString('records'), isNull);
    expect(sp.getString(PlayHistoryNotifier.key), isNull, reason: '履歴にも残さない');
  });

  testWidgets('遊び方の画面', (tester) async {
    await _pumpApp(tester);
    await tester.tap(find.text('HOW TO PLAY'));
    await _frames(tester, 0.5);
    expect(find.byType(HelpScreen), findsOneWidget);
    await _shot(tester, '12_help');
    expect(tester.takeException(), isNull);
  });

  // Issue #111: 遊び方の「移動」「発射・パリィ」「一時停止」にキーボードの操作を書く
  for (final language in ['en', 'ja']) {
    testWidgets('遊び方にキーボードの操作が出る ($language)', (tester) async {
      await _pumpApp(
        tester,
        home: const HelpScreen(),
        size: const Size(667, 375),
        prefs: {
          'settings.v1': jsonEncode(Settings(language: language).toJson()),
        },
      );
      await _frames(tester, 0.5);
      final ja = language == 'ja';
      final keys = {
        0: ja ? 'キーボード:←→ か A / D で移動' : 'Keyboard: ←→ or A / D to move',
        1: ja
            ? 'キーボード:Space か Enter で発射・パリィ'
            : 'Keyboard: Space or Enter to launch / parry',
        8: ja ? 'キーボード:Esc か P で一時停止' : 'Keyboard: Esc or P to pause',
      };
      for (var page = 0; page < 9; page++) {
        if (keys[page] case final text?) {
          expect(find.text(text), findsOneWidget, reason: 'page ${page + 1}');
        }
        expect(
          tester.takeException(),
          isNull,
          reason: 'page ${page + 1} がはみ出さない',
        );
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await _frames(tester, 0.5);
      }
    });
  }

  // Issue #69: 狭い画面でタイルの番号が折り返して切れていた
  for (final size in const [Size(667, 375), Size(1280, 800)]) {
    for (final cleared in [false, true]) {
      testWidgets(
        'ステージ選択: ${size.width.toInt()}x${size.height.toInt()} ${cleared ? 'クリア済み' : '選択中・未クリア'}のタイルの番号が 1 行で収まる',
        (tester) async {
          await _pumpApp(
            tester,
            size: size,
            prefs: {
              'settings.v1': jsonEncode(
                const Settings(language: 'en', debugMode: true).toJson(),
              ),
              if (cleared)
                'records': jsonEncode(
                  const Records(
                    stages: {
                      '1-1': StageRecord(cleared: true),
                      '1-10': StageRecord(cleared: true),
                    },
                  ).toJson(),
                ),
            },
          );
          await tester.tap(find.text('STAGES'));
          await _frames(tester, 0.5);
          final heights = <double>[];
          for (final id in ['1-1', '1-10']) {
            final label = find.text(id);
            expect(label, findsOneWidget);
            final tile = find
                .ancestor(of: label, matching: find.byType(GestureDetector))
                .first;
            final l = tester.getRect(label), t = tester.getRect(tile);
            expect(l.left, greaterThanOrEqualTo(t.left), reason: id);
            expect(l.right, lessThanOrEqualTo(t.right), reason: id);
            heights.add(l.height);
          }
          // 1 行のまま縮んでいる (折り返すと、文字の多い 1-10 のほうが高くなる)
          expect(heights[1], lessThanOrEqualTo(heights[0]));
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  // Issue #117: 読み上げで、ボタンに何をするかの名前があり、ステージのタイルが状態と星の数を読む
  testWidgets('読み上げ: ステージ選択の章の矢印とタイル', (tester) async {
    final handle = tester.ensureSemantics();
    await _pumpApp(
      tester,
      prefs: {
        'records': jsonEncode(
          const Records(
            stages: {
              '1-1': StageRecord(cleared: true, stars: [true, true, false]),
              '1-2': StageRecord(cleared: true, stars: [true, false, false]),
            },
          ).toJson(),
        ),
      },
    );
    await tester.tap(find.text('STAGES'));
    await _frames(tester, 0.5);
    expect(find.bySemanticsLabel('Previous chapter'), findsOneWidget);
    expect(find.bySemanticsLabel('Next chapter'), findsOneWidget);
    // 名前と、ボタンとしての役割・押せるかが 1 つにまとまっている (最初の章では「前の章」は押せない)
    expect(
      tester.getSemantics(find.bySemanticsLabel('Next chapter')),
      isSemantics(isButton: true, isEnabled: true, hasTapAction: true),
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel('Previous chapter')),
      isSemantics(isButton: true, isEnabled: false),
    );
    String title(String id) => _campaign.stage(id)!.title.of('en');
    int stars(String id) => _campaign.stage(id)!.stars.length;
    expect(
      find.bySemanticsLabel(
        '1-1 ${title('1-1')}, cleared, 2 of ${stars('1-1')} stars',
      ),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel(
        '1-3 ${title('1-3')}, not cleared, 0 of ${stars('1-3')} stars',
      ),
      findsOneWidget,
    );
    expect(find.bySemanticsLabel('1-4, locked'), findsOneWidget);
    // 番号の文字を重ねて読まず、タイルとして押せる
    expect(find.bySemanticsLabel('1-1'), findsNothing);
    expect(
      tester.getSemantics(find.bySemanticsLabel(RegExp(r'^1-3 '))),
      isSemantics(isButton: true, hasTapAction: true),
    );
    handle.dispose();
  });

  testWidgets('読み上げ: 設定の − / +・使えない項目・広告のプライバシー設定', (tester) async {
    final handle = tester.ensureSemantics();
    await _pumpApp(tester, ads: _PrivacyAds());
    await tester.tap(find.text('SETTINGS'));
    await _frames(tester, 0.5);
    // 操作のタブ: 移動感度・タイミングの 2 つの目盛り
    expect(find.bySemanticsLabel('Decrease'), findsNWidgets(2));
    expect(find.bySemanticsLabel('Increase'), findsNWidgets(2));
    expect(
      tester.getSemantics(find.bySemanticsLabel('Increase').first),
      isSemantics(isButton: true, isEnabled: true, hasTapAction: true),
    );
    // 移動感度は、どの操作方法でも使える (項目名と今の値が読まれる)
    expect(find.bySemanticsLabel(RegExp(r'^Rail sensitivity')), findsNothing);
    expect(find.bySemanticsLabel(RegExp(r'^Move sensitivity')), findsOneWidget);
    final slider = tester.getSemantics(
      find
          .byWidgetPredicate(
            (w) => w is Semantics && w.properties.slider == true,
          )
          .first,
    );
    expect(slider.value, '×2.0');
    expect(
      tester.getSemantics(find.bySemanticsLabel(RegExp(r'^Move sensitivity'))),
      isNot(isSemantics(hasEnabledState: true, isEnabled: false)),
    );
    await tester.tap(find.text('OTHER'));
    await _frames(tester, 0.5);
    expect(find.bySemanticsLabel('Open'), findsOneWidget);
    expect(find.bySemanticsLabel('›'), findsNothing);
    expect(
      tester.getSemantics(find.bySemanticsLabel('Open')),
      isSemantics(isButton: true, hasTapAction: true),
    );
    handle.dispose();
  });

  testWidgets('読み上げ: ゲーム画面のポーズボタンは「Pause」', (tester) async {
    final handle = tester.ensureSemantics();
    await _pumpApp(tester, home: GameScreen(stage: _campaign.stage('1-1')));
    await _frames(tester, 1.2);
    expect(find.bySemanticsLabel('Pause'), findsOneWidget);
    expect(find.bySemanticsLabel('PAUSED'), findsNothing);
    handle.dispose();
  });

  for (final size in const [Size(667, 375), Size(1280, 720)]) {
    testWidgets(
      '遊び方の COMBO / GRAZE のページが ${size.width.toInt()}×${size.height.toInt()} ではみ出さない',
      (tester) async {
        await _pumpApp(tester, home: const HelpScreen(), size: size);
        await _frames(tester, 0.5);
        for (final title in [
          'MOVE',
          'LAUNCH / PARRY',
          'TIMING',
          'CHAIN',
          'COMBO / FEVER TIME',
          'GRAZE / RICOCHET',
        ]) {
          expect(find.text(title), findsOneWidget, reason: title);
          expect(tester.takeException(), isNull, reason: '$title がはみ出さない');
          await tester.tap(find.text('NEXT'));
          await _frames(tester, 0.5);
        }
      },
    );
  }
  // Issue #252: 遊び方に ITEM のページ (6 種の記号・名前・効果と、パリィで取ると強くなること)
  for (final language in ['en', 'ja']) {
    for (final size in const [Size(667, 375), Size(1280, 720)]) {
      testWidgets(
        '遊び方の ITEM のページが $language・${size.width.toInt()}×${size.height.toInt()} ではみ出さない',
        (tester) async {
          await _pumpApp(
            tester,
            home: const HelpScreen(),
            size: size,
            prefs: {
              'settings.v1': jsonEncode(Settings(language: language).toJson()),
            },
          );
          await _frames(tester, 0.5);
          for (var i = 0; i < 6; i++) {
            await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
            await _frames(tester, 0.5);
          }
          expect(find.text('ITEM'), findsOneWidget);
          expect(find.text('07'), findsOneWidget);
          final ja = language == 'ja';
          for (final s
              in ja
                  ? ['W:パドルが広がる', 'C:ボールが遅くなる', 'パリィで受けると']
                  : ['W: wider paddle', 'C: slower ball', 'with a parry']) {
            expect(find.textContaining(s), findsOneWidget, reason: s);
          }
          expect(tester.takeException(), isNull, reason: 'はみ出さない');
          await _frames(tester, 2);
          expect(tester.takeException(), isNull, reason: '図を動かしても落ちない');
        },
      );
    }
  }

  // Issue #122: 押せる範囲が 44pt より小さいボタンがあった
  group('押せる範囲が 44pt 以上', () {
    Size hitSize(WidgetTester tester, Finder f) => tester.getSize(
      find.ancestor(of: f, matching: find.byType(GestureDetector)).first,
    );

    testWidgets('ステージ選択の難易度の切り替え', (tester) async {
      await _pumpApp(tester, size: const Size(667, 375));
      await tester.tap(find.text('STAGES'));
      await _frames(tester, 0.5);
      for (final d in ['EASY', 'NORMAL', 'HARD']) {
        // 先に見つかるのが右上の切り替え (右の窓にも難易度の名前が出る)
        expect(
          hitSize(tester, find.text(d).first).height,
          greaterThanOrEqualTo(44),
          reason: d,
        );
      }
      // 押した位置が枠の上下の外 (広げた範囲) でも切り替わる
      final easy = find
          .ancestor(
            of: find.text('EASY').first,
            matching: find.byType(GestureDetector),
          )
          .first;
      await tester.tapAt(tester.getRect(easy).topCenter + const Offset(0, 2));
      await _frames(tester, 0.2);
      final sp = await SharedPreferences.getInstance();
      expect(
        Settings.fromJson(
          jsonDecode(sp.getString('settings.v1')!) as Map<String, Object?>,
        ).difficulty,
        Difficulty.easy,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('設定の − / + と、測定する・広告のプライバシー設定', (tester) async {
      await _pumpApp(tester, size: const Size(667, 375), ads: _PrivacyAds());
      await tester.tap(find.text('SETTINGS'));
      await _frames(tester, 0.5);
      for (final icon in [PixelIcons.minus, PixelIcons.plus]) {
        final buttons = find.ancestor(
          of: find.byWidgetPredicate((w) => w is PixelIcon && w.glyph == icon),
          matching: find.byType(IconButton),
        );
        expect(buttons, findsWidgets);
        for (final b in buttons.evaluate()) {
          final size = tester.getSize(find.byWidget(b.widget));
          expect(size.width, greaterThanOrEqualTo(44));
          expect(size.height, greaterThanOrEqualTo(44));
        }
      }
      // 狭い画面では下のほうにあるので、項目の枠を送って出す
      await tester.scrollUntilVisible(
        find.text('Calibrate'),
        80,
        scrollable: find.descendant(
          of: find.byType(ListView),
          matching: find.byType(Scrollable),
        ),
      );
      await _frames(tester, 0.1);
      expect(
        hitSize(tester, find.text('Calibrate')).height,
        greaterThanOrEqualTo(44),
      );
      await tester.tap(find.text('OTHER'));
      await _frames(tester, 0.3);
      expect(hitSize(tester, find.text('›')).height, greaterThanOrEqualTo(44));
      expect(tester.takeException(), isNull);
    });

    testWidgets('遊び方のページの点は押せない飾り', (tester) async {
      await _pumpApp(
        tester,
        home: const HelpScreen(),
        size: const Size(667, 375),
      );
      await _frames(tester, 0.5);
      final dots = find.byType(AnimatedContainer);
      expect(dots, findsNWidgets(9));
      expect(
        find.ancestor(of: dots, matching: find.byType(GestureDetector)),
        findsNothing,
      );
      expect(
        find.ancestor(of: dots, matching: find.byType(ExcludeSemantics)),
        findsWidgets,
      );
    });
  });

  // Issue #147: 鍵のかかったステージは LOCKED と出るだけで、どうすれば開くかが分からなかった
  testWidgets('ステージ選択: 鍵のかかったステージに、開くためにクリアするステージが出る', (tester) async {
    await _pumpApp(
      tester,
      prefs: {
        'records': jsonEncode(
          const Records(stages: {'1-1': StageRecord(cleared: true)}).toJson(),
        ),
      },
    );
    await tester.tap(find.text('STAGES'));
    await _frames(tester, 0.5);
    expect(find.text('START'), findsOneWidget); // 開いている 1-2 を選んでいる
    expect(find.textContaining('to unlock'), findsNothing);
    await tester.tap(find.text('1-3'));
    await _frames(tester, 0.3);
    expect(find.text('LOCKED'), findsOneWidget);
    expect(find.text('Clear 1-2 to unlock'), findsOneWidget);
    // 次の章へめくると 2-1 (鍵) を選び、前の章の最後が出る
    await tester.tap(
      find
          .ancestor(
            of: find.byWidgetPredicate(
              (w) => w is PixelIcon && w.glyph == PixelIcons.chevronLeft,
            ),
            matching: find.byType(IconButton),
          )
          .last,
    );
    await _frames(tester, 0.3);
    expect(find.text('STAGE 2-1'), findsOneWidget);
    expect(find.text('Clear 1-10 to unlock'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('ステージ選択: 開くためのステージの案内は日本語でも出る', (tester) async {
    await _pumpApp(
      tester,
      home: const StageSelectScreen(),
      size: const Size(667, 375),
      prefs: {
        'settings.v1': jsonEncode(const Settings(language: 'ja').toJson()),
      },
    );
    await _frames(tester, 0.5);
    await tester.tap(find.text('1-2'));
    await _frames(tester, 0.3);
    expect(find.text('1-1 をクリアすると開く'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  // Issue #109: ポーズ・結果・ステージ選択・設定をキーボードで操作する
  group('キーボード操作', () {
    bool selected(WidgetTester tester, String label) => tester
        .widget<PixelButton>(find.widgetWithText(PixelButton, label))
        .selected;

    testWidgets('ポーズ: 矢印キーで選び、Enter で決め、Esc で再開する', (tester) async {
      await _pumpApp(tester, home: const GameScreen());
      await _frames(tester, 1.2);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await _frames(tester, 0.2);
      expect(find.text('PAUSED'), findsWidgets);
      expect(selected(tester, 'RESUME'), isTrue);

      // → で RETRY → SETTINGS、← で戻る。端から先は反対の端へ回る
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(selected(tester, 'RETRY'), isTrue);
      expect(selected(tester, 'RESUME'), isFalse);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      expect(selected(tester, 'SETTINGS'), isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(selected(tester, 'TITLE'), isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(selected(tester, 'RESUME'), isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pump();
      expect(selected(tester, 'SETTINGS'), isTrue);

      // Enter で設定を開き、Esc で閉じるとポーズに戻る
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await _frames(tester, 0.5);
      expect(find.byType(SettingsScreen), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await _frames(tester, 0.5);
      expect(find.byType(SettingsScreen), findsNothing);
      expect(find.text('PAUSED'), findsWidgets);

      // RETRY を Enter で決めると、最初からやり直す
      final ctl = GameScreen.debugLastController!;
      ctl.world.addScore(500);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pump();
      expect(selected(tester, 'RETRY'), isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await _frames(tester, 0.2);
      expect(find.text('PAUSED'), findsNothing);
      expect(ctl.world.score, 0);

      // ポーズし直すと RESUME から。Esc でも Enter でも再開のカウントダウンに入る
      await tester.sendKeyEvent(LogicalKeyboardKey.keyP);
      await _frames(tester, 0.2);
      expect(selected(tester, 'RESUME'), isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await _frames(tester, 1.3);
      expect(find.text('PAUSED'), findsNothing);
      expect(ctl.paused, isFalse);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await _frames(tester, 0.2);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await _frames(tester, 1.3);
      expect(ctl.paused, isFalse);
      expect(tester.takeException(), isNull);
    });

    testWidgets('結果画面: 演出中の Enter は演出を飛ばし、そのあと矢印キーで選んで Enter で決める', (
      tester,
    ) async {
      final ads = _FakeAds();
      await _pumpApp(
        tester,
        home: GameScreen(stage: _campaign.stage('1-4')),
        ads: ads,
        prefs: {
          'settings.v1': jsonEncode(
            const Settings(language: 'en', debugMode: true).toJson(),
          ),
        },
      );
      await _frames(tester, 1.2);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await _frames(tester, 0.3);
      final ctl = GameScreen.debugLastController!;
      ctl.world.effects.guardHold = false; // はじめの防壁を外す (落とすテスト)
      ctl.world.ball
        ..y = Field.height - 4
        ..vy = 600;
      for (var i = 0; i < 300 && !ctl.finished; i++) {
        await tester.pump(const Duration(microseconds: 16667));
      }
      expect(ctl.finished, isTrue);
      await _frames(tester, 0.2);
      // 演出中: ボタンはまだ押せない。Enter で演出が終わり、押せるようになる (ボタンは押さない)
      bool ignoring() => tester
          .widgetList<IgnorePointer>(
            find.ancestor(
              of: find.text('RETRY'),
              matching: find.byType(IgnorePointer),
            ),
          )
          .any((w) => w.ignoring);
      expect(ignoring(), isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(ignoring(), isFalse);
      expect(ctl.finished, isTrue);

      // RETRY / STAGES / TITLE (失敗なので NEXT STAGE はない)
      expect(selected(tester, 'RETRY'), isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(selected(tester, 'STAGES'), isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(selected(tester, 'TITLE'), isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(selected(tester, 'RETRY'), isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pump();
      expect(selected(tester, 'TITLE'), isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pump();

      // RETRY を Enter で決めると、もう一度遊べ、盤面のキー (Space で発射) が効く
      expect(selected(tester, 'RETRY'), isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await _frames(tester, 1.2);
      expect(ctl.finished, isFalse);
      expect(find.text('RETRY'), findsNothing);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await _frames(tester, 0.3);
      expect(ctl.world.ball.attached, isFalse);
      expect(ads.shown, 0);
      expect(tester.takeException(), isNull);
    });

    testWidgets('結果画面: TITLE を Enter で決めると、広告の判定を通ってタイトルへ戻る', (tester) async {
      final ads = _FakeAds();
      await _pumpApp(tester, ads: ads);
      await tester.tap(find.text('ENDLESS'));
      await _frames(tester, 1.2);
      await _gameOver(tester);
      await _frames(tester, 3); // 演出が終わるまで
      expect(selected(tester, 'RETRY'), isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await _frames(tester, 1);
      expect(ads.shown, 1);
      expect(find.byType(GameScreen), findsNothing);
      expect(find.text('ENDLESS'), findsOneWidget);
    });

    testWidgets('ステージ選択: 矢印キーでステージを選び、Enter で START、Esc で戻る', (tester) async {
      await _pumpApp(
        tester,
        prefs: {
          'records': jsonEncode(
            const Records(
              stages: {
                '1-1': StageRecord(cleared: true),
                '1-2': StageRecord(cleared: true),
              },
            ).toJson(),
          ),
        },
      );
      await tester.tap(find.text('STAGES'));
      await _frames(tester, 0.5);
      expect(find.text('STAGE 1-3'), findsOneWidget); // 開いていて未クリアの最初のステージ

      Future<void> key(LogicalKeyboardKey k) async {
        await tester.sendKeyEvent(k);
        await tester.pump();
      }

      await key(LogicalKeyboardKey.arrowLeft);
      expect(find.text('STAGE 1-2'), findsOneWidget);
      await key(LogicalKeyboardKey.arrowRight);
      await key(LogicalKeyboardKey.arrowRight);
      expect(find.text('STAGE 1-4'), findsOneWidget);
      // 下の段はジグザグ (右から左へ) なので、1-4 の真下は 1-7
      await key(LogicalKeyboardKey.arrowDown);
      expect(find.text('STAGE 1-7'), findsOneWidget);
      // 開いていないステージは Enter で始まらない
      await key(LogicalKeyboardKey.enter);
      await _frames(tester, 0.5);
      expect(find.byType(GameScreen), findsNothing);
      await key(LogicalKeyboardKey.arrowUp);
      expect(find.text('STAGE 1-4'), findsOneWidget);
      // 段の右端から先は次の章へ
      await key(LogicalKeyboardKey.arrowRight);
      expect(find.text('STAGE 1-5'), findsOneWidget);
      await key(LogicalKeyboardKey.arrowRight);
      expect(find.text('STAGE 2-1'), findsOneWidget);
      await key(LogicalKeyboardKey.arrowLeft);
      expect(find.text('STAGE 1-5'), findsOneWidget);

      // 開いているステージは Enter で始まる
      for (var i = 0; i < 2; i++) {
        await key(LogicalKeyboardKey.arrowLeft);
      }
      expect(find.text('STAGE 1-3'), findsOneWidget);
      await key(LogicalKeyboardKey.enter);
      await _frames(tester, 0.8);
      final game = find.byType(GameScreen);
      expect(game, findsOneWidget);
      expect(tester.widget<GameScreen>(game).stage?.id, '1-3');

      // ゲームから戻ると、またキーで選べる。Esc でタイトルへ戻る
      tester.state<NavigatorState>(find.byType(Navigator)).pop();
      await _frames(tester, 0.8);
      await key(LogicalKeyboardKey.arrowRight);
      expect(find.text('STAGE 1-4'), findsOneWidget);
      await key(LogicalKeyboardKey.escape);
      await _frames(tester, 0.5);
      expect(find.byType(StageSelectScreen), findsNothing);
      expect(find.text('STAGES'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('設定: 矢印キーで分類・項目・値を選び、Esc で戻る', (tester) async {
      await _pumpApp(tester);
      await tester.tap(find.text('SETTINGS'));
      await _frames(tester, 0.5);
      expect(find.byType(SettingsScreen), findsOneWidget);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(SettingsScreen)),
      );
      Settings s() => container.read(settingsProvider);

      Future<void> key(LogicalKeyboardKey k) async {
        await tester.sendKeyEvent(k);
        await tester.pump();
      }

      // 左の見出し: ↓ で SOUND
      await key(LogicalKeyboardKey.arrowDown);
      expect(find.text('Music volume'), findsOneWidget);
      // → で項目へ入り、→ で BGM の音量を 1 段 (5%) 上げる
      final bgm = s().bgmVolume;
      await key(LogicalKeyboardKey.arrowRight);
      await key(LogicalKeyboardKey.arrowRight);
      expect(s().bgmVolume, closeTo(bgm + 0.05, 1e-9));
      // ↓ で効果音、← で 1 段下げる
      final sfx = s().sfxVolume;
      await key(LogicalKeyboardKey.arrowDown);
      await key(LogicalKeyboardKey.arrowLeft);
      expect(s().sfxVolume, closeTo(sfx - 0.05, 1e-9));
      expect(s().bgmVolume, closeTo(bgm + 0.05, 1e-9));

      // Esc で見出しへ戻り、↓ で DISPLAY。Enter で項目へ入り、↓↓ で言語、← で日本語
      await key(LogicalKeyboardKey.escape);
      expect(find.byType(SettingsScreen), findsOneWidget);
      await key(LogicalKeyboardKey.arrowDown);
      await key(LogicalKeyboardKey.enter);
      // 画質: → で LOW、Enter で次 (最後なら最初) の HIGH へ
      await key(LogicalKeyboardKey.arrowRight);
      expect(s().quality, GraphicsQuality.low);
      await key(LogicalKeyboardKey.enter);
      expect(s().quality, GraphicsQuality.high);
      // 動きを減らす: → で ON、← で OFF
      await key(LogicalKeyboardKey.arrowDown);
      await key(LogicalKeyboardKey.arrowRight);
      expect(s().reduceEffects, isTrue);
      await key(LogicalKeyboardKey.arrowLeft);
      expect(s().reduceEffects, isFalse);
      // タイミングの表示 (#253): 既定は ON、← で OFF、→ で ON
      await key(LogicalKeyboardKey.arrowDown);
      expect(s().showTiming, isTrue);
      await key(LogicalKeyboardKey.arrowLeft);
      expect(s().showTiming, isFalse);
      await key(LogicalKeyboardKey.arrowRight);
      expect(s().showTiming, isTrue);
      // パリィの目印 (#314): 既定は ON、← で OFF、→ で ON
      await key(LogicalKeyboardKey.arrowDown);
      expect(s().showParryMarker, isTrue);
      await key(LogicalKeyboardKey.arrowLeft);
      expect(s().showParryMarker, isFalse);
      await key(LogicalKeyboardKey.arrowRight);
      expect(s().showParryMarker, isTrue);
      await key(LogicalKeyboardKey.arrowDown);
      await key(LogicalKeyboardKey.arrowLeft);
      expect(s().language, 'ja');
      await key(LogicalKeyboardKey.arrowRight);
      expect(s().language, 'en');

      // 操作の分類: 「測定する」は Enter で開き、Esc で閉じる
      await key(LogicalKeyboardKey.escape);
      await key(LogicalKeyboardKey.arrowUp);
      await key(LogicalKeyboardKey.arrowUp);
      await key(LogicalKeyboardKey.arrowRight);
      for (var i = 0; i < 2; i++) {
        await key(LogicalKeyboardKey.arrowDown);
      }
      await key(LogicalKeyboardKey.enter);
      await _frames(tester, 0.5);
      expect(find.byType(CalibrationScreen), findsOneWidget);
      await key(LogicalKeyboardKey.escape);
      await _frames(tester, 0.5);
      expect(find.byType(CalibrationScreen), findsNothing);
      // 補正の目盛りも ←→ で動く (戻ったあともキーが効く)
      final timing = s().timingOffsetMs;
      await key(LogicalKeyboardKey.arrowRight);
      expect(s().timingOffsetMs, timing + 1);

      // Esc で見出しへ、もう一度 Esc で設定を閉じる
      await key(LogicalKeyboardKey.escape);
      await key(LogicalKeyboardKey.escape);
      await _frames(tester, 0.5);
      expect(find.byType(SettingsScreen), findsNothing);
      expect(find.text('SETTINGS'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  // Issue #265: 感度は「移動感度」1 つ。いま選んでいる操作方法の値を変える
  group('設定: 移動感度は操作方法の値を変える', () {
    Future<ProviderContainer> open(
      WidgetTester tester, {
      ControlScheme controls = ControlScheme.zones,
      String language = 'en',
    }) async {
      await _pumpApp(
        tester,
        home: const SettingsScreen(),
        size: const Size(667, 375),
        prefs: {
          'settings.v1': jsonEncode(
            Settings(
              language: language,
              controls: controls,
              sensitivity: 3,
              railSensitivity: 1.5,
            ).toJson(),
          ),
        },
      );
      await _frames(tester, 0.5);
      return ProviderScope.containerOf(
        tester.element(find.byType(SettingsScreen)),
      );
    }

    testWidgets('「レール感度」の行も、使えない理由の文もない', (tester) async {
      await open(tester, controls: ControlScheme.railHorizontal);
      expect(find.text('Move sensitivity'), findsOneWidget);
      expect(find.text('Rail sensitivity'), findsNothing);
      expect(find.textContaining('Used when Controls'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    for (final scheme in [
      ControlScheme.railHorizontal,
      ControlScheme.railVertical,
    ]) {
      testWidgets('${scheme.name}: 移動感度を動かすと railSensitivity が変わる', (
        tester,
      ) async {
        final c = await open(tester, controls: scheme);
        expect(find.text('×1.5'), findsOneWidget);
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight); // 項目へ
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown); // 移動感度
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.pump();
        final s = c.read(settingsProvider);
        expect(s.railSensitivity, closeTo(1.6, 1e-9));
        expect(s.sensitivity, 3, reason: '領域方式の値は変わらない');
      });
    }

    testWidgets('領域方式: 移動感度を動かすと sensitivity が変わる', (tester) async {
      final c = await open(tester);
      expect(find.text('×3.0'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      final s = c.read(settingsProvider);
      expect(s.sensitivity, greaterThan(3));
      expect(s.railSensitivity, 1.5, reason: 'レールの値は変わらない');
    });

    testWidgets('操作方法を切り替えると、スライダーの値と範囲がその方式のものになる', (tester) async {
      final c = await open(tester);
      expect(find.text('×3.0'), findsOneWidget);
      await tester.tap(find.text('Rail (horizontal)'));
      await _frames(tester, 0.3);
      expect(find.text('×1.5'), findsOneWidget);
      // レールの範囲は ×0.5〜×2.0: 上限まで上げても ×2.0 で止まる
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      for (var i = 0; i < 20; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.pump();
      }
      await tester.pump();
      expect(c.read(settingsProvider).railSensitivity, 2.0);
      expect(c.read(settingsProvider).sensitivity, 3);
      await tester.tap(find.text('Screen halves'));
      await _frames(tester, 0.3);
      expect(find.text('×3.0'), findsOneWidget);
    });

    testWidgets('日本語でも「移動感度」だけが出る', (tester) async {
      await open(tester, controls: ControlScheme.railVertical, language: 'ja');
      expect(find.text('移動感度'), findsOneWidget);
      expect(find.text('レール感度'), findsNothing);
      expect(find.textContaining('のときに使います'), findsNothing);
    });
  });

  // Issue #13: スコア履歴
  testWidgets('HISTORY: タイトルから開き、遊んでいなければ記録がないと出て、戻るとタイトル', (tester) async {
    await _pumpApp(tester);
    await _frames(tester, 2.4);
    await tester.tap(find.text('HISTORY'));
    await _frames(tester, 0.5);
    expect(find.byType(HistoryScreen), findsOneWidget);
    expect(
      find.text('No plays yet. Your results appear here after each game'),
      findsOneWidget,
    );
    expect(find.byType(HistoryRow), findsNothing);
    await tester.tap(
      find.byWidgetPredicate(
        (w) => w is PixelIcon && w.glyph == PixelIcons.back,
      ),
    );
    await _frames(tester, 0.5);
    expect(find.byType(HistoryScreen), findsNothing);
    expect(find.text('HISTORY'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('HISTORY: エンドレスのゲームオーバーが一番上に、日時・ENDLESS・スコア・到達ラウンドで出る', (
    tester,
  ) async {
    await _pumpApp(
      tester,
      ads: _FakeAds(),
      prefs: {
        PlayHistoryNotifier.key: jsonEncode(
          PlayHistory([
            PlayEntry(
              at: DateTime(2026, 1, 2, 3, 4),
              stageId: '1-1',
              score: 777,
              cleared: true,
            ),
          ]).toJson(),
        ),
      },
    );
    await _frames(tester, 2.4);
    await tester.tap(find.text('ENDLESS'));
    await _frames(tester, 1.2);
    GameScreen.debugLastController!.world.addScore(4321);
    await _gameOver(tester);
    final round = GameScreen.debugLastController!.world.round.number;
    await tester.tap(find.text('TITLE'));
    await _frames(tester, 0.8);
    await tester.tap(find.text('HISTORY'));
    await _frames(tester, 0.5);
    final rows = tester
        .widgetList<HistoryRow>(find.byType(HistoryRow))
        .toList();
    expect(rows, hasLength(2));
    final top = rows.first.entry;
    expect(top.endless, isTrue);
    expect(top.score, 4321);
    expect(top.round, round);
    final row = find.byType(HistoryRow).first;
    expect(
      find.descendant(of: row, matching: find.text('ENDLESS')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: row, matching: find.text(formatScore(4321))),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: row,
        matching: find.text('ROUND ${round.toString().padLeft(2, '0')}'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(of: row, matching: find.text(formatPlayedAt(top.at))),
      findsOneWidget,
    );
    expect(find.text('2026/01/02 03:04'), findsOneWidget); // 前の記録は 2 行目に残る
    await _shot(tester, '12_history');
    expect(tester.takeException(), isNull);
  });

  testWidgets('HISTORY: ステージの結果 (クリアも失敗も) が、番号・難易度・スコア・クリアしたかで一番上に出る', (
    tester,
  ) async {
    await _pumpApp(
      tester,
      home: GameScreen(
        stage: _campaign.stage('1-4'),
        difficulty: Difficulty.hard,
      ),
    );
    await _frames(tester, 1.2);
    var w = GameScreen.debugLastController!.world;
    for (final b in w.blocks.where((b) => b.behavior.clearable).toList()) {
      w.destroyBlock(b, DestroyCause.pierce);
    }
    await _frames(tester, 6.5);
    expect(find.text('NEXT STAGE'), findsOneWidget);
    var top = _latestPlay(tester);
    expect(top.stageId, '1-4');
    expect(top.difficulty, Difficulty.hard);
    expect(top.cleared, isTrue);
    expect(top.score, w.score);

    await tester.tap(find.text('RETRY'));
    await _frames(tester, 1.2);
    w = GameScreen.debugLastController!.world;
    for (
      var i = 0;
      i < 10 && find.text('STAGE FAILED').evaluate().isEmpty;
      i++
    ) {
      await _gameOver(tester);
    }
    expect(find.text('STAGE FAILED'), findsWidgets);
    top = _latestPlay(tester);
    expect(top.stageId, '1-4');
    expect(top.cleared, isFalse);
    expect(top.score, w.score);
    expect(
      ProviderScope.containerOf(tester.element(find.byType(MaterialApp)))
          .read(historyProvider)
          .entries,
      hasLength(2),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('HISTORY: ステージの行に番号・難易度・クリアしたかが出る', (tester) async {
    await _pumpApp(
      tester,
      home: const HistoryScreen(),
      prefs: {
        PlayHistoryNotifier.key: jsonEncode(
          PlayHistory([
            PlayEntry(
              at: DateTime(2026, 11, 8, 9, 30),
              stageId: '1-4',
              difficulty: Difficulty.hard,
              score: 1500,
            ),
            PlayEntry(
              at: DateTime(2026, 11, 8, 9, 0),
              stageId: '1-3',
              score: 9000,
              cleared: true,
            ),
          ]).toJson(),
        ),
      },
    );
    await _frames(tester, 0.5);
    final rows = find.byType(HistoryRow);
    Finder inRow(int i, String text) =>
        find.descendant(of: rows.at(i), matching: find.text(text));
    expect(inRow(0, '2026/11/08 09:30'), findsOneWidget);
    expect(inRow(0, 'STAGE 1-4  HARD'), findsOneWidget);
    expect(inRow(0, 'FAILED'), findsOneWidget);
    expect(inRow(0, formatScore(1500)), findsOneWidget);
    expect(inRow(1, 'STAGE 1-3  NORMAL'), findsOneWidget);
    expect(inRow(1, 'CLEAR'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('HISTORY: 日本語の文言が出る', (tester) async {
    await _pumpApp(
      tester,
      home: const HistoryScreen(),
      prefs: {
        'settings.v1': jsonEncode(const Settings(language: 'ja').toJson()),
      },
    );
    await _frames(tester, 0.5);
    expect(find.text('プレイ記録'), findsOneWidget);
    expect(find.text('まだ記録がありません。結果画面まで遊ぶと、ここに残ります'), findsOneWidget);
  });

  for (final size in const [Size(667, 375), Size(852, 393)]) {
    testWidgets(
      'タイトル: HISTORY を足しても ${size.width.toInt()}x${size.height.toInt()} でメニューがはみ出さない',
      (tester) async {
        await _pumpApp(
          tester,
          size: size,
          leaderboard: _AvailableLeaderboard(),
          prefs: {
            'records': jsonEncode(
              const Records(stages: {'1-1': StageRecord(cleared: true)})
                  .toJson(),
            ),
          },
        );
        await _frames(tester, 2.4);
        for (final label in [
          'CONTINUE',
          'ENDLESS',
          'STAGES',
          'HISTORY',
          'HOW TO PLAY',
          'SETTINGS',
          'RANKING',
          // BLOCK DEX は最後。667x375 では入りきらず、メニューを送って開く (Issue #301)
          if (size.height >= 393) 'BLOCK DEX',
          // BOSS RUSH はその次 (Issue #308)。393 では入りきらず、メニューを送って開く
          if (size.height >= 440) 'BOSS RUSH',
          // BOSS DRILL は BOSS RUSH の下 (Issue #318)
          if (size.height >= 480) 'BOSS DRILL',
          'DAILY',
          'PRACTICE',
        ]) {
          final r = tester.getRect(find.text(label));
          expect(r.top, greaterThanOrEqualTo(0), reason: label);
          expect(r.bottom, lessThanOrEqualTo(size.height), reason: label);
          final hit = find
              .ancestor(
                of: find.text(label),
                matching: find.byType(GestureDetector),
              )
              .first;
          expect(
            tester.getSize(hit).height,
            greaterThanOrEqualTo(44),
            reason: '$label を押せる範囲 (#122)',
          );
        }
        expect(tester.takeException(), isNull);
      },
    );
  }

  // Issue #301: ブロック図鑑
  group('ブロック図鑑', () {
    Future<void> openDex(
      WidgetTester tester, [
      Map<String, Object> p = const {},
    ]) async {
      await _pumpApp(tester, prefs: p);
      await _frames(tester, 2.4);
      await tester.tap(find.text('BLOCK DEX'));
      await _frames(tester, 0.5);
      expect(find.byType(DexScreen), findsOneWidget);
    }

    testWidgets('保存データが空なら、16 枠すべてが ??? で、件数は 0/16', (tester) async {
      await openDex(tester);
      expect(find.text('???'), findsNWidgets(16));
      expect(
        tester.widget<Text>(find.byKey(const Key('dex-count'))).data,
        'FOUND 0/16 ・ BROKEN 0/16',
      );
      expect(find.text('NORMAL'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('見つけたブロックだけ名前が出て、壊したものに印、NEW は開き直すと消える', (tester) async {
      await openDex(tester, {
        'dex.v1': jsonEncode({
          'version': 1,
          'seen': ['N', 'T'],
          'defeated': ['N'],
          'viewed': ['T'],
        }),
      });
      expect(find.text('NORMAL'), findsOneWidget);
      expect(find.text('TURRET'), findsOneWidget);
      expect(find.text('???'), findsNWidgets(14));
      expect(find.byKey(const Key('dex-defeated-N')), findsOneWidget);
      expect(find.byKey(const Key('dex-defeated-T')), findsNothing);
      expect(find.byKey(const Key('dex-new-N')), findsOneWidget);
      expect(find.byKey(const Key('dex-new-T')), findsNothing);
      expect(
        tester.widget<Text>(find.byKey(const Key('dex-count'))).data,
        'FOUND 2/16 ・ BROKEN 1/16',
      );
      // 戻ってもう一度開くと NEW は消えている
      await tester.tap(
        find.byWidgetPredicate(
          (w) => w is PixelIcon && w.glyph == PixelIcons.back,
        ),
      );
      await _frames(tester, 0.5);
      await tester.tap(find.text('BLOCK DEX'));
      await _frames(tester, 0.5);
      expect(find.byKey(const Key('dex-new-N')), findsNothing);
      expect(find.text('NORMAL'), findsOneWidget);
    });

    testWidgets('全部見つけたら件数がメインカラーになる', (tester) async {
      await openDex(tester, {
        'dex.v1': jsonEncode({'version': 1, 'seen': dexBlockIds}),
      });
      final t = tester.widget<Text>(find.byKey(const Key('dex-count')));
      expect(t.style!.color, Palette.main);
      expect(t.data, 'FOUND 16/16 ・ BROKEN 0/16');
    });
  });

  // Issue #255: デイリーチャレンジ
  for (final size in const [Size(667, 375), Size(852, 393)]) {
    for (final lang in ['en', 'ja']) {
      testWidgets(
        'タイトル ($lang): DAILY の印と連続日数が ${size.width.toInt()}x${size.height.toInt()} ではみ出さない',
        (tester) async {
          final today = DailyChallenge.of(DateTime.utc(2026, 11, 13)).day;
          await _pumpApp(
            tester,
            size: size,
            now: DateTime.utc(2026, 11, 13, 9),
            leaderboard: _AvailableLeaderboard(),
            prefs: {
              'settings.v1': jsonEncode(Settings(language: lang).toJson()),
              'records': jsonEncode(
                const Records(
                  endless: EndlessRecord(bestScore: 123456, bestRound: 45),
                  stages: {'1-1': StageRecord(cleared: true)},
                ).toJson(),
              ),
              // 昨日まで 12 日続けて遊んだ (今日はまだ)
              DailyNotifier.key: jsonEncode(
                DailyRecord(
                  lastDay: today - 1,
                  lastScore: 10,
                  bestScore: 99999999,
                  streak: 12,
                ).toJson(),
              ),
            },
          );
          await _frames(tester, 2.4);
          for (final label in ['DAILY', 'NEW', 'STREAK 12', 'PRACTICE']) {
            final r = tester.getRect(find.text(label));
            expect(r.top, greaterThanOrEqualTo(0), reason: label);
            expect(r.bottom, lessThanOrEqualTo(size.height), reason: label);
            expect(r.left, greaterThanOrEqualTo(0), reason: label);
            expect(r.right, lessThanOrEqualTo(size.width), reason: label);
          }
          for (final label in ['DAILY', 'PRACTICE']) {
            final hit = find
                .ancestor(
                  of: find.text(label),
                  matching: find.byType(GestureDetector),
                )
                .first;
            expect(tester.getSize(hit).height, greaterThanOrEqualTo(44));
          }
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  testWidgets('デイリー: タイトルから遊び、何回遊んでもその日の最高得点を記録にし、ランキングには毎回送る', (tester) async {
    final ads = _CountingAds();
    final lb = _RecordingLeaderboard();
    final now = DateTime.utc(2026, 11, 13, 9);
    final day = DailyChallenge.of(now);
    await _pumpApp(tester, now: now, ads: ads, leaderboard: lb);
    await _frames(tester, 2.4);
    expect(find.text('NEW'), findsOneWidget);
    expect(find.textContaining('STREAK'), findsNothing);

    await tester.tap(find.text('DAILY'));
    await _frames(tester, 1.2);
    final w = GameScreen.debugLastController!.world;
    expect(w.mode, isA<DailyMode>());
    expect(w.round.number, day.startRound);

    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await _frames(tester, 0.3);
    w.addScore(5000);
    w.effects.guardHold = false; // はじめの防壁を外す (落とすテスト)
    w.ball
      ..y = Field.height - 4
      ..vy = 600;
    await _frames(tester, 3.2);
    final c = ProviderScope.containerOf(
      tester.element(find.byType(MaterialApp)),
    );
    final first = w.score;
    expect(c.read(dailyProvider).lastDay, day.day);
    expect(c.read(dailyProvider).bestScore, first);
    expect(c.read(dailyProvider).streak, 1);
    expect(lb.submitted, [(Board.dailyScore, first)]);
    expect(find.text("Saved as today's record · 1-day streak"), findsOneWidget);
    expect(_latestPlay(tester).daily, isTrue);
    expect(ads.results, 1);
    // エンドレスの記録は変えない
    expect(c.read(recordsProvider).endless.bestScore, 0);

    // 2 回目も数える: 超えればその日の記録を更新し、ランキングにも送る (連続日数は増えない)
    await tester.tap(find.text('RETRY'));
    await _frames(tester, 1.2);
    expect(w.round.number, day.startRound);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await _frames(tester, 0.3);
    w.addScore(900000);
    w.effects.guardHold = false; // はじめの防壁を外す (落とすテスト)
    w.ball
      ..y = Field.height - 4
      ..vy = 600;
    await _frames(tester, 3.2);
    final second = w.score;
    expect(second, greaterThan(first));
    expect(c.read(dailyProvider).lastScore, second);
    expect(c.read(dailyProvider).streak, 1);
    expect(lb.submitted, [
      (Board.dailyScore, first),
      (Board.dailyScore, second),
    ]);
    expect(find.text('New record for today · 1-day streak'), findsOneWidget);
    expect(find.text('TODAY BEST'), findsOneWidget);
    expect(c.read(historyProvider).entries.where((e) => e.daily), hasLength(2));
    expect(ads.results, 2);

    // タイトルに戻ると、今日の印は消え、連続日数が出る
    await tester.tap(find.text('TITLE'));
    await _frames(tester, 1);
    expect(find.text('NEW'), findsNothing);
    expect(find.text('STREAK 1'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('HISTORY: デイリーは DAILY として出る', (tester) async {
    await _pumpApp(
      tester,
      home: const HistoryScreen(),
      prefs: {
        PlayHistoryNotifier.key: jsonEncode(
          PlayHistory([
            PlayEntry(
              at: DateTime(2026, 11, 13, 9),
              score: 4200,
              round: 46,
              daily: true,
            ),
          ]).toJson(),
        ),
      },
    );
    await _frames(tester, 0.5);
    expect(find.text('DAILY'), findsOneWidget);
    expect(find.text('ENDLESS'), findsNothing);
    expect(find.text('ROUND 46'), findsOneWidget);
  });

  group('端末の動きを減らす設定 (#105)', () {
    // 端末の設定 (iOS の「視差効果を減らす」、Android の「アニメーションを削除」) は、
    // MaterialApp の MediaQuery に disableAnimations として届く
    void setDisableAnimations(WidgetTester tester, bool on) {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          FakeAccessibilityFeatures(disableAnimations: on);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
    }

    testWidgets('アプリの「演出を控えめにする」が OFF でも、盤面のフラッシュ・揺れを控えめにする', (tester) async {
      setDisableAnimations(tester, true);
      await _pumpApp(tester, home: const GameScreen());
      await _frames(tester, 0.2);
      final fx = GameScreen.debugLastController!.fx;
      expect(fx.reduceEffects, isTrue);
      fx.handle(const FeverTimeStarted()); // 画面全体のフラッシュ (0.5) と同じ
      expect(fx.flash, lessThanOrEqualTo(0.08));
    });

    testWidgets('遊んでいる途中で端末の設定を変えても反映される', (tester) async {
      await _pumpApp(tester, home: const GameScreen());
      await _frames(tester, 0.2);
      final fx = GameScreen.debugLastController!.fx;
      expect(fx.reduceEffects, isFalse);

      setDisableAnimations(tester, true);
      await _frames(tester, 0.1);
      expect(fx.reduceEffects, isTrue);

      setDisableAnimations(tester, false);
      await _frames(tester, 0.1);
      expect(fx.reduceEffects, isFalse);
    });

    testWidgets('端末の設定が OFF でも、アプリの設定が ON なら控えめのまま', (tester) async {
      setDisableAnimations(tester, false);
      await _pumpApp(
        tester,
        home: const GameScreen(),
        prefs: {
          'settings.v1': jsonEncode(
            const Settings(language: 'en', reduceEffects: true).toJson(),
          ),
        },
      );
      await _frames(tester, 0.2);
      expect(GameScreen.debugLastController!.fx.reduceEffects, isTrue);
    });
  });

  // Issue #142: 端末の文字サイズを大きくしても、盤面の外の画面がはみ出さない
  for (final scale in const [1.3, 2.0]) {
    group('文字サイズ $scale・667x375', () {
      const size = Size(667, 375);
      Future<void> open(
        WidgetTester tester, {
        Widget? home,
        Map<String, Object> prefs = const {},
      }) async {
        await _pumpApp(
          tester,
          size: size,
          dpr: 2,
          textScale: scale,
          home: home,
          prefs: prefs,
        );
        await _frames(tester, home == null ? 2.4 : 1.2);
      }

      testWidgets('タイトル', (tester) async {
        await open(
          tester,
          prefs: {
            'records': jsonEncode(
              const Records(stages: {'1-1': StageRecord(cleared: true)})
                  .toJson(),
            ),
          },
        );
        expect(find.text('ENDLESS'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('ステージ選択 (タイルと右の窓)', (tester) async {
        await open(
          tester,
          prefs: {
            'records': jsonEncode(
              const Records(
                stages: {
                  '1-1': StageRecord(
                    cleared: true,
                    bestScore: 50000,
                    stars: [true, true, false],
                  ),
                },
              ).toJson(),
            ),
          },
        );
        await tester.tap(find.text('STAGES'));
        await _frames(tester, 0.5);
        expect(find.byType(StageSelectScreen), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.tap(find.text('1-2'));
        await _frames(tester, 0.5);
        expect(tester.takeException(), isNull);
      });

      testWidgets('設定', (tester) async {
        await open(tester);
        await tester.tap(find.text('SETTINGS'));
        await _frames(tester, 0.5);
        expect(find.byType(SettingsScreen), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('ブロック図鑑 (全部見つけた状態)', (tester) async {
        await open(
          tester,
          prefs: {
            'dex.v1': jsonEncode({
              'version': 1,
              'seen': dexBlockIds,
              'defeated': dexBlockIds,
            }),
          },
        );
        await tester.tap(find.text('BLOCK DEX'));
        await _frames(tester, 0.5);
        expect(find.byType(DexScreen), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.drag(
          find.byType(SingleChildScrollView),
          const Offset(0, -600),
        );
        await _frames(tester, 0.3);
        expect(tester.takeException(), isNull);
      });

      testWidgets('ブロック図鑑 (何も見つけていない状態)', (tester) async {
        await open(tester);
        await tester.tap(find.text('BLOCK DEX'));
        await _frames(tester, 0.5);
        expect(find.byType(DexScreen), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('遊び方', (tester) async {
        await open(tester);
        await tester.tap(find.text('HOW TO PLAY'));
        await _frames(tester, 0.5);
        expect(find.byType(HelpScreen), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('ポーズ', (tester) async {
        await open(tester, home: const GameScreen());
        await tester.tap(
          find.byWidgetPredicate(
            (w) => w is PixelIcon && w.glyph == PixelIcons.pause,
          ),
        );
        await _frames(tester, 0.2);
        expect(find.text('RESUME'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('結果画面: エンドレス', (tester) async {
        await open(tester, home: const GameScreen());
        await _gameOver(tester);
        expect(find.text('RETRY'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('結果画面: ステージ (クリア)', (tester) async {
        await open(tester, home: GameScreen(stage: _campaign.stage('1-4')));
        final w = GameScreen.debugLastController!.world;
        for (final b in w.blocks.where((b) => b.behavior.clearable).toList()) {
          w.destroyBlock(b, DestroyCause.pierce);
        }
        await _frames(tester, 6.5);
        expect(find.text('NEXT STAGE'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('結果画面: ステージ (失敗)', (tester) async {
        await open(tester, home: GameScreen(stage: _campaign.stage('1-4')));
        await _gameOver(tester);
        expect(find.text('RETRY'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    });
  }
}
