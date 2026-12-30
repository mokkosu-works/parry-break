import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../audio/audio_service.dart';
import '../../core/core.dart';
import '../../game/game_screen.dart';
import '../../l10n/app_localizations.dart';
import '../../render/palette.dart';
import '../../services/achievements.dart';
import '../../services/content.dart';
import '../../services/daily.dart';
import '../../services/leaderboard.dart';
import '../../services/progress.dart';
import '../../services/quests.dart';
import '../../services/records.dart';
import '../../services/settings.dart';
import '../help_screen.dart';
import '../quest_panel.dart';
import '../boss_drill_panel.dart';
import '../dex_screen.dart';
import '../titles_screen.dart';
import '../history_screen.dart';
import '../settings_screen.dart';
import '../difficulty_picker.dart';
import '../stage_select_screen.dart';
import '../stage_text.dart';
import '../widgets.dart';
import 'attract_demo.dart';
import 'title_logo.dart';

class _MenuEntry {
  const _MenuEntry(
    this.label,
    this.action, {
    this.meta = '',
    this.primary = false,
    this.side = false,
    this.badge = '',
    this.hint,
  });
  final String label, meta;

  /// 読み上げ用の 1 行の説明 (なければ付けない)。
  final String? hint;

  /// 名前の横に出す目立つ印 (デイリーを今日まだ遊んでいないときの NEW)。空なら出さない。
  final String badge;
  final VoidCallback action;
  final bool primary;

  /// 右のメニューの窓ではなく、左のハイスコアの下の窓に置く (右の窓は背の低い画面で 7 項目までしか収まらないため)。
  /// キーボードでは右の窓の最後の項目の次に選ぶ。
  final bool side;
}

/// タイトル画面: 奥で流れるデモプレイ、ロゴ、アーケード風の縦メニュー、ハイスコア。
class TitleScreen extends ConsumerStatefulWidget {
  const TitleScreen({super.key});

  @override
  ConsumerState<TitleScreen> createState() => _TitleScreenState();
}

class _TitleScreenState extends ConsumerState<TitleScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _intro = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1300),
  );
  final FocusNode _focus = FocusNode();
  int _selected = 0;
  int? _firing;

  @override
  void initState() {
    super.initState();
    _intro.forward();
    _audio.setMenuMusic(true);
  }

  // dispose では ref を読めないので、ここで握っておく
  late final AudioService _audio = ref.read(audioProvider);

  @override
  void dispose() {
    _audio.setMenuMusic(false);
    _intro.dispose();
    _focus.dispose();
    super.dispose();
  }

  bool get _still =>
      MediaQuery.disableAnimationsOf(context) ||
      ref.read(settingsProvider).reduceEffects;

  /// サインインして、送れていなかった実績を送ってから、ストアの実績の画面を開く。
  Future<bool> _showAchievements(AchievementService ach) async {
    final lb = ref.read(leaderboardProvider);
    await lb.signIn();
    if (!mounted) return false;
    await ach.sync(
      ref.read(recordsProvider),
      ref.read(contentProvider).campaign,
    );
    return ach.show();
  }

  List<_MenuEntry> _entries() {
    final records = ref.watch(recordsProvider);
    final content = ref.read(contentProvider);
    final lb = ref.read(leaderboardProvider);
    final nav = Navigator.of(context);
    final endlessDiff = ref.watch(
      settingsProvider.select((s) => s.endlessDifficulty),
    );
    final firstTime =
        records.endless.bestScore == 0 &&
        records.endlessEasy.bestScore == 0 &&
        records.stages.isEmpty;
    final next = firstTime ? null : records.nextStage(content.campaign);
    final stars = content.campaign.stages.fold(
      0,
      (s, st) => s + records.stage(st.id).starCount,
    );
    final totalStars = content.campaign.stages.fold(
      0,
      (s, st) => s + st.stars.length,
    );
    final bossRush = records.bossRush;
    final sprint = records.sprint;
    final mirror = records.mirror;
    final daily = ref.watch(dailyProvider);
    final today = DailyChallenge.of(ref.read(dailyClockProvider)()).day;
    final streak = daily.streakOn(today);
    void push(Widget w) => nav.push(fadeRoute<void>(w));
    return [
      if (firstTime)
        _MenuEntry(
          'START',
          () => push(GameScreen(stage: content.campaign.stages.first)),
          meta: 'TUTORIAL  1-1',
          primary: true,
        ),
      if (next != null)
        _MenuEntry(
          'CONTINUE',
          () => push(GameScreen(stage: next)),
          meta: 'STAGE  ${next.id}',
          primary: true,
        ),
      _MenuEntry(
        'ENDLESS',
        () => push(GameScreen(difficulty: endlessDiff)),
        meta: 'SCORE ATTACK',
        primary: !firstTime && next == null,
      ),
      _MenuEntry(
        'STAGES',
        () => push(const StageSelectScreen()),
        meta: '$stars / $totalStars STARS',
      ),
      _MenuEntry('HISTORY', () => push(const HistoryScreen())),
      _MenuEntry('HOW TO PLAY', () => push(const HelpScreen())),
      _MenuEntry('SETTINGS', () => push(const SettingsScreen())),
      if (lb.available)
        _MenuEntry('RANKING', () async {
          final ach = ref.read(achievementsProvider);
          // 実績がストアに作ってあれば、ランキングと実績のどちらを開くか選ぶ
          final showAchievements = ach.available
              ? await showDialog<bool>(
                  context: context,
                  builder: (c) => SimpleDialog(
                    children: [
                      SimpleDialogOption(
                        onPressed: () => Navigator.pop(c, false),
                        child: const Text('LEADERBOARDS'),
                      ),
                      SimpleDialogOption(
                        onPressed: () => Navigator.pop(c, true),
                        child: const Text('ACHIEVEMENTS'),
                      ),
                    ],
                  ),
                )
              : false;
          if (showAchievements == null || !mounted) return;
          final ok = showAchievements
              ? await _showAchievements(ach)
              : await lb.show();
          if (!ok && mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(AppLocalizations.of(context).rankingUnavailable),
              ),
            );
          }
        }),
      _MenuEntry('BLOCK DEX', () => push(const DexScreen())),
      _MenuEntry('TITLES', () => push(const TitlesScreen())),
      // 背の低い画面では BLOCK DEX と同じく入りきらず、メニューを送って開く (Issue #308)
      _MenuEntry(
        'BOSS RUSH',
        () => push(const GameScreen(bossRush: true)),
        hint: AppLocalizations.of(context).bossRushDesc,
        meta: bossRush.played
            ? 'BEST ${bossRush.bestBosses}/${BossRushMode.bosses}'
            : '',
      ),
      _MenuEntry('BOSS DRILL', () async {
        final boss = await showBossDrillPanel(
          context,
          ref.read(recordsProvider),
        );
        if (boss == null || !mounted) return;
        push(GameScreen(bossDrill: boss));
      }, hint: AppLocalizations.of(context).bossDrillDesc),
      _MenuEntry(
        'SPRINT',
        () => push(const GameScreen(sprint: true)),
        hint: AppLocalizations.of(context).sprintDesc,
        meta: sprint.played ? 'BEST ${sprint.bestScore}' : '',
      ),
      _MenuEntry(
        'MIRROR',
        () => push(const GameScreen(mirror: true)),
        hint: AppLocalizations.of(context).mirrorDesc,
        meta: mirror.played ? 'BEST ${mirror.bestScore}' : '',
      ),
      _MenuEntry(
        'DAILY',
        () => push(const GameScreen(daily: true)),
        meta: streak > 0 ? 'STREAK $streak' : '',
        badge: daily.playedOn(today) ? '' : 'NEW',
        side: true,
      ),
      _MenuEntry(
        'PRACTICE',
        () => push(const GameScreen(practice: true)),
        meta: 'JUST TIMING',
        side: true,
      ),
    ];
  }

  Future<void> _activate(List<_MenuEntry> entries, int i) async {
    if (_firing != null) return;
    ref.read(audioProvider).play('launch');
    ref.read(hapticsProvider).selection();
    setState(() {
      _selected = i;
      _firing = i;
    });
    await Future<void>.delayed(const Duration(milliseconds: 140));
    if (!mounted) return;
    setState(() => _firing = null);
    entries[i].action();
  }

  void _select(int i) {
    if (i == _selected) return;
    ref.read(audioProvider).play('count');
    setState(() => _selected = i);
  }

  KeyEventResult _onKey(List<_MenuEntry> entries, KeyEvent e) {
    if (e is! KeyDownEvent) return KeyEventResult.ignored;
    switch (e.logicalKey) {
      case LogicalKeyboardKey.arrowDown:
        _select((_selected + 1) % entries.length);
      case LogicalKeyboardKey.arrowUp:
        _select((_selected - 1 + entries.length) % entries.length);
      case LogicalKeyboardKey.enter || LogicalKeyboardKey.space:
        _activate(entries, _selected);
      default:
        return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  /// ENDLESS の下の難易度の切り替えの高さ (ボタンの 44 と、上下の余白)。
  static const _endlessPickerHeight = 44.0 + 4;

  Widget _endlessPicker(Difficulty value) => Padding(
    padding: const EdgeInsets.only(bottom: 4),
    child: Align(
      alignment: Alignment.centerLeft,
      // 端末の文字を大きくしても、ボタンが 44pt より高くなって左の列からはみ出さないよう、文字の拡大は 1.2 倍まで
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.2,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: DifficultyPicker(
            value: value,
            values: Settings.endlessDifficulties,
            label: AppLocalizations.of(context).endlessDifficulty,
            onChanged: (d) {
              ref.read(audioProvider).play('count');
              ref
                  .read(settingsProvider.notifier)
                  .update((s) => s.copyWith(endlessDifficulty: d));
            },
          ),
        ),
      ),
    ),
  );

  /// [from]〜[to] (0〜1) の間に 0 → 1 になる、登場アニメーションの進み具合。
  double _stage(double from, double to) => _still
      ? 1
      : Curves.easeOutCubic.transform(
          ((_intro.value - from) / (to - from)).clamp(0.0, 1.0),
        );

  @override
  Widget build(BuildContext context) {
    final entries = _entries();
    if (_selected >= entries.length) _selected = 0;
    final records = ref.watch(recordsProvider);
    final endlessDiff = ref.watch(
      settingsProvider.select((s) => s.endlessDifficulty),
    );
    final endlessRecord = records.endlessOf(endlessDiff);
    final level = ref.watch(progressProvider.select((p) => p.level));
    // 今日のお題 (保存してあるのが別の日なら、その日の新しいお題)
    final quests = ref
        .watch(questsProvider)
        .on(DailyChallenge.of(ref.read(dailyClockProvider)()).day);
    final still = _still;
    return Scaffold(
      backgroundColor: Palette.bg,
      body: Focus(
        focusNode: _focus,
        autofocus: true,
        onKeyEvent: (_, e) => _onKey(entries, e),
        child: Stack(
          fit: StackFit.expand,
          children: [
            // 後ろで流れるデモプレイ (ドットが歪まないよう、傾けずに暗くして置く)
            Opacity(opacity: 0.4, child: AttractDemo(animate: !still)),
            const _Shade(),
            SafeArea(
              child: LayoutBuilder(
                builder: (context, c) {
                  // 背の低い画面では、左の列 (ロゴ・難易度の切り替え・最高記録・DAILY と PRACTICE の窓) が
                  // 収まるよう、ロゴを縮める (ロゴの高さはおよそ size の 3 倍)
                  final sides = entries.where((e) => e.side).length;
                  final leftFixed =
                      28 +
                      _endlessPickerHeight +
                      44 +
                      (sides == 0 ? 0 : 14 + sides * _MenuItem.minHeight);
                  final logoSize = math.min(
                    math.min(c.maxWidth * 0.085, c.maxHeight * 0.17),
                    math.max(24.0, (c.maxHeight - leftFixed) / 3.5),
                  );
                  // 背の低い画面では、メニューが収まるよう項目の高さを詰める (押せる範囲の 44 は割らない)。
                  // 上下の余白 28 と、窓の枠と内側の余白 38 を引いた高さに収める。それでも入らなければ送れる
                  final menu = entries.where((e) => !e.side).toList();
                  final spare = menu.fold(
                    0.0,
                    (h, e) => h + _MenuItem.heightOf(e) - _MenuItem.minHeight,
                  );
                  final menuSqueeze = spare <= 0
                      ? 1.0
                      : ((c.maxHeight -
                                    28 -
                                    38 -
                                    menu.length * _MenuItem.minHeight) /
                                spare)
                            .clamp(0.0, 1.0);
                  return AnimatedBuilder(
                    animation: _intro,
                    builder: (context, _) => Padding(
                      padding: EdgeInsets.fromLTRB(
                        c.maxWidth * 0.05,
                        16,
                        c.maxWidth * 0.04,
                        12,
                      ),
                      child: Row(
                        children: [
                          // 左: ロゴとハイスコア
                          Expanded(
                            flex: 11,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Spacer(flex: 3),
                                Opacity(
                                  opacity: _stage(0, 0.45),
                                  child: Transform.translate(
                                    offset: Offset(
                                      -60 * (1 - _stage(0, 0.45)),
                                      0,
                                    ),
                                    // ロゴの右の空きに、プレイヤーレベルと今日のお題の札を小さく出す
                                    // (縦に並べても、ロゴの高さより低いので左の列の高さは増えない)
                                    child: Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.end,
                                      children: [
                                        Flexible(
                                          child: FittedBox(
                                            fit: BoxFit.scaleDown,
                                            alignment: Alignment.centerLeft,
                                            child: TitleLogo(
                                              size: logoSize,
                                              animate: !still,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 14),
                                        Column(
                                          mainAxisSize: MainAxisSize.min,
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            _PlayerLevel(level: level),
                                            _QuestTag(
                                              board: quests,
                                              onTap: () {
                                                ref
                                                    .read(audioProvider)
                                                    .play('count');
                                                showQuestPanel(context, quests);
                                              },
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                const Spacer(flex: 4),
                                // ENDLESS を始める前に、NORMAL / EASY を選ぶ (DAILY・練習場は常に NORMAL)
                                Opacity(
                                  opacity: _stage(0.5, 0.9),
                                  child: _endlessPicker(endlessDiff),
                                ),
                                if (endlessRecord.bestScore > 0)
                                  Opacity(
                                    opacity: _stage(0.5, 0.9),
                                    // 9 桁でも左の枠からはみ出さないよう、収まらないときだけ縮める
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      alignment: Alignment.centerLeft,
                                      child: _HiScore(
                                        record: endlessRecord,
                                        difficulty: endlessDiff,
                                      ),
                                    ),
                                  ),
                                if (entries.any((e) => e.side))
                                  Opacity(
                                    opacity: _stage(0.5, 0.9),
                                    child: Padding(
                                      padding: const EdgeInsets.only(top: 8),
                                      child: ConstrainedBox(
                                        constraints: const BoxConstraints(
                                          maxWidth: 300,
                                        ),
                                        // デイリーと練習場を 1 つの窓に縦に並べる (窓を分けると背の低い画面で入らない)
                                        child: PixelWindow(
                                          padding: EdgeInsets.zero,
                                          child: Column(
                                            mainAxisSize: MainAxisSize.min,
                                            crossAxisAlignment:
                                                CrossAxisAlignment.stretch,
                                            children: [
                                              for (
                                                var i = 0;
                                                i < entries.length;
                                                i++
                                              )
                                                if (entries[i].side)
                                                  _MenuItem(
                                                    entry: entries[i],
                                                    squeeze: 0,
                                                    selected: i == _selected,
                                                    firing: _firing == i,
                                                    onHover: () => _select(i),
                                                    onTap: () =>
                                                        _activate(entries, i),
                                                  ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          // 右: メニュー
                          Expanded(
                            flex: 7,
                            child: Center(
                              child: Opacity(
                                opacity: _stage(0.25, 0.6),
                                child: SingleChildScrollView(
                                  clipBehavior: Clip.none, // 窓の影を切らない
                                  child: PixelWindow(
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        for (var i = 0; i < entries.length; i++)
                                          if (!entries[i].side)
                                            Opacity(
                                              opacity: _stage(
                                                0.25 + i * 0.07,
                                                0.6 + i * 0.07,
                                              ),
                                              child: _MenuItem(
                                                entry: entries[i],
                                                squeeze: menuSqueeze,
                                                selected: i == _selected,
                                                firing: _firing == i,
                                                onHover: () => _select(i),
                                                onTap: () =>
                                                    _activate(entries, i),
                                              ),
                                            ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 文字を読みやすくするための暗幕 (デモの上に重ねる。ロゴ側を濃くする)。
class _Shade extends StatelessWidget {
  const _Shade();

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: Row(
      children: [
        Expanded(flex: 11, child: ColoredBox(color: withAlpha(Dot.ink, 0.7))),
        Expanded(flex: 7, child: ColoredBox(color: withAlpha(Dot.ink, 0.45))),
      ],
    ),
  );
}

/// メニューの 1 項目。選ぶと ▶ が点滅し、決めた瞬間は項目が反転する。
class _MenuItem extends StatelessWidget {
  const _MenuItem({
    required this.entry,
    this.squeeze = 1,
    required this.selected,
    required this.firing,
    required this.onHover,
    required this.onTap,
  });

  final _MenuEntry entry;

  /// 項目の高さをどれだけ残すか。1 なら [heightOf] のまま、0 なら [minHeight] (背の低い画面で詰める)。
  final double squeeze;
  final bool selected, firing;

  static double heightOf(_MenuEntry e) => e.primary ? 58 : 46;

  /// 詰めても割らない高さ (押せる範囲の 44pt)。
  static const minHeight = 44.0;
  final VoidCallback onHover, onTap;

  @override
  Widget build(BuildContext context) {
    final size = entry.primary ? 24.0 : 18.0;
    final color = firing
        ? Dot.ink
        : selected
        ? Palette.white
        : Palette.gray;
    return Semantics(
      button: true,
      label: entry.label,
      hint: entry.hint,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => onHover(),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => onHover(),
          onTap: onTap,
          child: SizedBox(
            height: minHeight + (heightOf(entry) - minHeight) * squeeze,
            child: Stack(
              alignment: Alignment.centerLeft,
              children: [
                if (firing)
                  const Positioned.fill(
                    child: ColoredBox(color: Palette.yellow),
                  ),
                if (selected && !firing)
                  const Positioned(left: 10, child: BlinkCursor()),
                Padding(
                  padding: const EdgeInsets.only(left: 34, right: 16),
                  child: Row(
                    children: [
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            entry.label,
                            style:
                                pixelFont(
                                  size,
                                  color: color,
                                  weight: 800,
                                  letterSpacing: 2,
                                ).copyWith(
                                  shadows: selected && !firing
                                      ? hardShadow(size)
                                      : null,
                                ),
                          ),
                        ),
                      ),
                      if (entry.badge.isNotEmpty) ...[
                        const SizedBox(width: 10),
                        Container(
                          padding: const EdgeInsets.fromLTRB(5, 2, 5, 2),
                          color: firing ? Dot.ink : Palette.yellow,
                          child: Text(
                            entry.badge,
                            style: pixelFont(
                              10,
                              color: firing ? Palette.yellow : Dot.ink,
                              weight: 800,
                              letterSpacing: 1,
                            ),
                          ),
                        ),
                      ],
                      if (entry.meta.isNotEmpty) ...[
                        const SizedBox(width: 12),
                        // 端末の文字サイズが大きいときは、名前と同じく縮めて収める (#142)
                        Flexible(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerRight,
                            child: Text(
                              entry.meta,
                              style:
                                  pixelFont(
                                    10,
                                    color: firing
                                        ? Dot.ink
                                        : selected
                                        ? Palette.yellow
                                        : Palette.gray,
                                    letterSpacing: 2,
                                  ).copyWith(
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// ロゴの右下の、プレイヤーレベル (`LV 12`)。
class _PlayerLevel extends StatelessWidget {
  const _PlayerLevel({required this.level});
  final int level;

  @override
  Widget build(BuildContext context) => Semantics(
    label: AppLocalizations.of(context).titleLevelSemantics(level),
    excludeSemantics: true,
    child: Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Text(
        'LV $level',
        style: pixelFont(
          12,
          color: withAlpha(Palette.pale, 0.85),
          letterSpacing: 3,
        ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
      ),
    ),
  );
}

/// ロゴの右下の、今日のお題の札 (`TODAY 1/3`)。タップするとお題のパネルを開く。
/// 見た目は小さい札だが、押せる範囲は高さ 44 を確保する。
class _QuestTag extends StatelessWidget {
  const _QuestTag({required this.board, required this.onTap});
  final QuestBoard board;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final done = board.allDone;
    final color = done ? Dot.mint : Palette.main;
    return Semantics(
      button: true,
      label: AppLocalizations.of(context)
          .questTagSemantics(board.doneCount, board.quests.length),
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
          child: Align(
            alignment: Alignment.centerLeft,
            widthFactor: 1,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                border: Border.all(color: color, width: 2),
              ),
              child: Text(
                'TODAY ${board.doneCount}/${board.quests.length}',
                style: pixelFont(
                  11,
                  color: color,
                  letterSpacing: 2,
                ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 左下のハイスコア表示 (アーケードの計器風)。
class _HiScore extends StatelessWidget {
  const _HiScore({required this.record, required this.difficulty});
  final EndlessRecord record;
  final Difficulty difficulty;

  @override
  Widget build(BuildContext context) {
    const tab = [FontFeature.tabularFigures()];
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Container(
          width: 4,
          height: 44,
          color: Palette.main,
          margin: const EdgeInsets.only(right: 12),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text.rich(
              TextSpan(
                text: 'HI-SCORE',
                children: [
                  // EASY の記録を見ているときだけ、難易度を添える
                  if (difficulty != Difficulty.normal)
                    TextSpan(
                      text: '  ${difficulty.label}',
                      style: TextStyle(color: difficultyColor(difficulty)),
                    ),
                ],
              ),
              style: pixelFont(12, color: Palette.main, letterSpacing: 3),
            ),
            const SizedBox(height: 2),
            Text(
              formatScore(record.bestScore),
              style: pixelFont(
                28,
                weight: 900,
                letterSpacing: 2,
              ).copyWith(fontFeatures: tab),
            ),
          ],
        ),
        const SizedBox(width: 22),
        Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Text(
            'MAX ROUND ${record.bestRound.toString().padLeft(2, '0')}',
            style: pixelFont(
              11,
              color: withAlpha(Palette.pale, 0.7),
              letterSpacing: 3,
            ).copyWith(fontFeatures: tab),
          ),
        ),
      ],
    );
  }
}
