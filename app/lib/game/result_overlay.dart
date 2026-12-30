import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/core.dart';
import '../l10n/app_localizations.dart';
import '../render/cosmetics.dart';
import '../render/palette.dart';
import '../render/pixel.dart';
import '../services/progress.dart';
import '../services/quests.dart';
import '../ui/arcade.dart';
import '../ui/boss_drill_panel.dart';
import '../ui/quest_text.dart';
import '../ui/stage_text.dart';
import '../ui/widgets.dart';
import '../ui/pixel_icons.dart';

/// 結果画面に出す内容。
class ResultData {
  const ResultData({
    required this.score,
    required this.round,
    required this.maxChain,
    required this.stats,
    required this.reason,
    required this.newBest,
    required this.bestScore,
    required this.bestRound,
    this.stage,
    this.difficulty = Difficulty.normal,
    this.cleared = false,
    this.achieved,
    this.rank,
    this.over,
    this.daily,
    this.bossRush,
    this.bossDrill,
    this.sprint,
    this.mirror,
    this.gain,
    this.quest,
  });

  final int score, round, maxChain, bestScore, bestRound;
  final RunStats stats;
  final String reason;
  final bool newBest, cleared;
  final StageDef? stage;
  final Difficulty difficulty;

  /// 今回達成した星 (ステージのみ)。
  final List<bool>? achieved;

  /// ランク (エンドレス・クリアしたステージ)。ステージで失敗したときは null。
  final Rank? rank;

  /// ミスの原因と、ステージで失敗したときの残り。
  final OverInfo? over;

  /// デイリーチャレンジなら、その日の記録をどうしたかと連続日数。[bestScore] はその日の最高得点。
  final DailyResult? daily;

  /// ボスラッシュなら、倒したボスの数 (ランクは出さない)。[bestScore] は最高の倒した数のときのスコア。
  final BossRushResult? bossRush;

  /// ボス稽古なら、選んだボスと最短クリア時間 (ランクは出さない)。[bestScore] は最短時間のときのスコア。
  final BossDrillResult? bossDrill;

  /// スプリントなら、クリアしたラウンドの数 (ランクは出さない)。[bestScore] は記録の最高スコア。
  final SprintResult? sprint;

  /// ミラーなら、クリアしたラウンドの数 (ランクは出さない)。[bestScore] は記録の最高スコア。
  final MirrorResult? mirror;

  /// 今回入った XP とレベルの変化 (デバッグモードのプレイでは null で、何も出さない)。
  final LevelGain? gain;

  /// 今回新しく達成した今日のお題 (その XP は [gain] に含まれる)。なければ null か空。
  final QuestResult? quest;
}

/// 結果画面に出す、ボスラッシュの成績。
class BossRushResult {
  const BossRushResult({required this.bosses, required this.total});

  /// 倒したボスの数。
  final int bosses;

  /// ボスの数 (全部)。
  final int total;
}

/// 結果画面に出す、スプリントの成績。
class SprintResult {
  const SprintResult({required this.rounds});

  /// クリアしたラウンドの数。
  final int rounds;
}

/// 結果画面に出す、ミラーの成績。
class MirrorResult {
  const MirrorResult({required this.rounds});

  /// クリアしたラウンドの数。
  final int rounds;
}

/// 結果画面に出す、ボス稽古の成績。
class BossDrillResult {
  const BossDrillResult({required this.boss, required this.best});

  /// 選んだボスの番号 (10 / 20 / 30)。
  final int boss;

  /// このボスの最短クリア時間 (秒。クリアしていなければ 0)。
  final double best;
}

/// デイリーの 1 回のプレイが、その日の記録 (その日の最高得点) をどうしたか。
enum DailyOutcome {
  /// その日の最初の 1 回。
  first,

  /// 同じ日のそれまでの記録を超えた。
  updated,

  /// 記録を超えなかった。
  kept,
}

/// 結果画面に出す、デイリーチャレンジの記録。
class DailyResult {
  const DailyResult({required this.outcome, required this.streak});

  /// 今回のプレイがその日の記録をどうしたか。
  final DailyOutcome outcome;

  /// 連続日数。
  final int streak;
}

/// ゲームオーバー / ステージの結果画面。見出し → スコアの数え上げ → 記録更新のハンコ → 成績・星 → ボタン の順に出る。
/// どこかをタップすると演出を飛ばす。キーボードでは、演出中の Enter / Space で演出を飛ばし、
/// 出きったあとは矢印キーでボタンを選んで Enter / Space で決める。
/// 成績の欄は 2 ページあり (1 ページ目: スコア・成績・星、2 ページ目: パリィの内訳・ミスの原因)、
/// 出きったあとの欄のタップか、Tab (PageUp / PageDown) で切り替える。
class ResultOverlay extends StatefulWidget {
  const ResultOverlay({
    super.key,
    required this.data,
    required this.onRetry,
    required this.onTitle,
    this.onNext,
    this.onStageSelect,
    this.onNewRecord,
    this.onLevelUp,
    this.reduceMotion = false,
  });

  final ResultData data;
  final VoidCallback onRetry, onTitle;
  final VoidCallback? onNext, onStageSelect;

  /// 記録更新のハンコが押された瞬間 (効果音用)。
  final VoidCallback? onNewRecord;

  /// レベルの棒が伸びきって LEVEL UP! が出た瞬間 (効果音用)。
  final VoidCallback? onLevelUp;
  final bool reduceMotion;

  @override
  State<ResultOverlay> createState() => _ResultOverlayState();
}

class _ResultOverlayState extends State<ResultOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
  );
  bool _stamped = false, _levelUpped = false;
  final FocusNode _focus = FocusNode(debugLabel: 'ResultOverlay');

  /// キーボードで選んでいるボタン (並びは [_buttons] の順)。
  int _selected = 0;

  /// 成績の欄のページ (0: スコア・成績・星、1: パリィの内訳・ミスの原因)。
  int _page = 0;

  @override
  void initState() {
    super.initState();
    // 盤面がキーボードのフォーカスを持っているので、結果画面に移す (autofocus では移らない)
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus.requestFocus();
    });
    if (widget.reduceMotion) {
      _c.value = 1;
    } else {
      _c.forward();
    }
    _c.addListener(() {
      if (!_stamped && widget.data.newBest && _c.value >= 0.56) {
        _stamped = true;
        widget.onNewRecord?.call();
      }
      if (!_levelUpped &&
          (widget.data.gain?.leveledUp ?? false) &&
          _c.value >= _levelUpAt) {
        _levelUpped = true;
        widget.onLevelUp?.call();
      }
    });
  }

  @override
  void dispose() {
    _c.dispose();
    _focus.dispose();
    super.dispose();
  }

  /// 結果画面のボタン (NEXT STAGE / RETRY / STAGES / TITLE のうち出すもの)。
  List<
    ({
      String label,
      DotSprite icon,
      VoidCallback onPressed,
      bool filled,
      Color? color,
    })
  >
  get _buttons => [
    if (widget.onNext case final next?)
      (
        label: 'NEXT STAGE',
        icon: PixelIcons.skipNext,
        onPressed: next,
        filled: true,
        color: null,
      ),
    (
      label: 'RETRY',
      icon: PixelIcons.replay,
      onPressed: widget.onRetry,
      filled: widget.onNext == null,
      color: null,
    ),
    if (widget.onStageSelect case final stages?)
      (
        label: 'STAGES',
        icon: PixelIcons.grid,
        onPressed: stages,
        filled: false,
        color: null,
      ),
    (
      label: 'TITLE',
      icon: PixelIcons.home,
      onPressed: widget.onTitle,
      filled: false,
      color: Palette.gray,
    ),
  ];

  KeyEventResult _onKey(FocusNode node, KeyEvent e) {
    if (e is! KeyDownEvent) return KeyEventResult.ignored;
    final key = e.logicalKey;
    if (_c.value < 1) {
      // 演出中は、決めるキーで演出を飛ばすだけ (見えていないボタンを押さない)
      if (!isConfirmKey(key)) return KeyEventResult.ignored;
      _c.value = 1;
      return KeyEventResult.handled;
    }
    // ← → ↑ ↓ はボタンの選択に使っているので、ページは Tab (切り替え)・PageUp / PageDown で動かす
    if (key == LogicalKeyboardKey.tab ||
        key == LogicalKeyboardKey.pageUp ||
        key == LogicalKeyboardKey.pageDown) {
      setState(
        () => _page = switch (key) {
          LogicalKeyboardKey.pageUp => 0,
          LogicalKeyboardKey.pageDown => 1,
          _ => 1 - _page,
        },
      );
      return KeyEventResult.handled;
    }
    final buttons = _buttons;
    if (arrowStep(key) case final step?) {
      setState(
        () => _selected = (_selected + step + buttons.length) % buttons.length,
      );
      return KeyEventResult.handled;
    }
    if (isConfirmKey(key)) {
      buttons[_selected.clamp(0, buttons.length - 1)].onPressed();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  /// [a]〜[b] の間に 0 → 1 になる進み具合。
  double _p(double a, double b, [Curve curve = Curves.easeOutCubic]) =>
      curve.transform(((_c.value - a) / (b - a)).clamp(0.0, 1.0));

  Widget _in(
    double a,
    double b,
    Widget child, {
    Offset from = const Offset(0, 16),
  }) {
    final t = _p(a, b);
    return Opacity(
      opacity: t,
      child: Transform.translate(offset: from * (1 - t), child: child),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final d = widget.data, stage = d.stage;
    final win =
        (stage != null ||
            d.daily != null ||
            d.bossRush != null ||
            d.bossDrill != null) &&
        d.cleared;
    final title = d.sprint != null
        ? l.sprintTimeUp
        : d.bossDrill != null
        ? (win ? l.bossDrillClear : 'GAME OVER')
        : d.bossRush != null
        ? (win ? l.bossRushClear : 'GAME OVER')
        : stage == null
        ? (win ? 'DAILY CLEAR' : 'GAME OVER')
        : (win ? 'STAGE CLEAR' : 'STAGE FAILED');
    // 勝ちはメインカラー (黄)、負けはアクセントカラー (赤)
    final color = win ? Palette.main : Palette.sub;
    return Focus(
      focusNode: _focus,
      onKeyEvent: _onKey,
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: () {
          if (_c.value < 1) _c.value = 1;
        },
        child: Stack(
          fit: StackFit.expand,
          children: [
            ColoredBox(color: withAlpha(Dot.ink, 0.88)),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: LayoutBuilder(
                  builder: (context, c) {
                    // 大きい画面は 1000×470 の箱を組んで縮める。そのまま縮めるとボタンが 44pt、
                    // 文字が 11pt を下回る画面 (スマホの横画面) では、文字を小さめにした詰めた配置にし、
                    // 縮めずに (または少しだけ縮めて) 出す。
                    // レベルの行を出す回は、その行のぶん箱を高くする (なければ今までどおり 1000×470)。
                    final boxHeight =
                        470.0 +
                        (d.gain == null ? 0 : _levelExtra) +
                        (_newUnlock(l, d) == null ? 0 : _unlockExtra) +
                        (_questLine(l, d) == null ? 0 : _questExtra);
                    final compact =
                        c.maxWidth < _wideSize.width * _minWideScale ||
                        c.maxHeight <
                            (_wideSize.height - 470 + boxHeight) *
                                _minWideScale;
                    final Widget body;
                    final EdgeInsets padding;
                    if (compact) {
                      padding = const EdgeInsets.fromLTRB(16, 12, 16, 14);
                      final w =
                          (c.maxWidth - _windowChrome - padding.horizontal)
                              .clamp(_compactMinWidth, _compactMaxWidth);
                      body = SizedBox(
                        width: w,
                        child: AnimatedBuilder(
                          animation: _c,
                          builder: (context, _) =>
                              _compact(l, d, title, color, win),
                        ),
                      );
                    } else {
                      padding = const EdgeInsets.fromLTRB(28, 22, 28, 26);
                      body = SizedBox(
                        width: 1000,
                        height: boxHeight,
                        child: AnimatedBuilder(
                          animation: _c,
                          builder: (context, _) =>
                              _wide(l, d, title, color, win),
                        ),
                      );
                    }
                    return Center(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        // 後ろの盤面が透けて読みにくくならないよう、窓の中に置く
                        child: PixelWindow(padding: padding, child: body),
                      ),
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 大きい画面の箱の大きさ (窓の枠と余白を足すと約 1074×536)。
  static const _wideSize = Size(1074, 536);

  /// 大きい画面で、レベルの行 (上の余白 4 + 行 + 下の余白 10) が入るぶん、見出しとの間を 10 詰めた残りだけ箱を高くする。
  static const _levelExtra = 4 + LevelStrip.rowHeight + 10 - 10;

  /// 大きい画面で、見た目の解放の行 (NEW: …) が入るぶん高くする。
  static const _unlockExtra = 26.0;

  /// 大きい画面で、今日のお題の達成の行 (QUEST CLEAR: …) が入るぶん高くする。
  static const _questExtra = 26.0;

  /// 大きい画面の箱をこれより縮めると、ボタン (高さ 48) が 44pt を下回る。
  static const _minWideScale = 44 / 48;

  /// 窓の枠 (外の線 3 + 隙間 4 + 内の線 2) の左右の合計。
  static const _windowChrome = 18.0;

  /// 詰めた配置の幅。これより狭い画面では、この幅で組んで縮める。広くても間延びしないよう上限を置く。
  static const _compactMinWidth = 560.0, _compactMaxWidth = 760.0;

  /// 見出し (後ろに帯) と、ステージ・難易度・ミスの理由の札。
  Widget _header(
    AppLocalizations l,
    ResultData d,
    String title,
    Color color,
    bool win, {
    required bool compact,
  }) {
    final stage = d.stage;
    final trail = _trail(l, d, compact: compact);
    final cause = d.over == null ? d.reason : _causeText(l, d.over!.cause);
    final tags = [
      if (stage != null) ...[
        PixelTag('STAGE ${stage.id}', color: Palette.sub),
        PixelTag(d.difficulty.label, color: difficultyColor(d.difficulty)),
      ],
      // エンドレスは EASY のときだけ札を出す (NORMAL は札なし。ステージの難易度の札と同じ形)
      if (stage == null &&
          d.daily == null &&
          d.bossRush == null &&
          d.bossDrill == null &&
          d.sprint == null &&
          d.mirror == null &&
          d.difficulty != Difficulty.normal)
        PixelTag(d.difficulty.label, color: difficultyColor(d.difficulty)),
      if (d.daily != null) const PixelTag('DAILY', color: Palette.accent),
      if (d.bossRush != null) PixelTag(l.bossRushName, color: Palette.accent),
      if (d.bossDrill case final drill?)
        PixelTag(bossDrillName(drill.boss), color: Palette.accent),
      if (d.sprint != null) const PixelTag('SPRINT', color: Palette.accent),
      if (d.mirror != null) const PixelTag('MIRROR', color: Palette.accent),
      if (!win && d.sprint == null) PixelTag(cause, color: Palette.sub),
    ];
    if (compact) {
      // 札は縮めると読めなくなるので、見出しの下に折り返して並べる
      final band = _in(
        0,
        0.16,
        CustomPaint(
          painter: _Backdrop(color),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 6, 8, 8),
            child: Wrap(
              spacing: 16,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                PixelTitle(title, size: 30, color: color),
                if (tags.isNotEmpty)
                  Wrap(spacing: 8, runSpacing: 6, children: tags),
              ],
            ),
          ),
        ),
        from: const Offset(-60, 0),
      );
      return trail == null
          ? band
          : Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(child: band),
                const SizedBox(width: 12),
                trail,
              ],
            );
    }
    final band = _in(
      0,
      0.16,
      CustomPaint(
        painter: _Backdrop(color),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const SizedBox(width: 16),
              PixelTitle(title, size: 64, color: color),
              const SizedBox(width: 26),
              // 難易度とミスの理由が並ぶと幅が足りないことがあるので、縮めて収める
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final (i, t) in tags.indexed) ...[
                        if (i > 0) const SizedBox(width: 10),
                        t,
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      from: const Offset(-60, 0),
    );
    return trail == null
        ? band
        : Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(child: band),
              const SizedBox(width: 20),
              trail,
            ],
          );
  }

  static String _causeText(AppLocalizations l, OverCause c) => switch (c) {
    OverCause.ballLost => l.resultCauseBall,
    OverCause.breached => l.resultCauseBreached,
    OverCause.timeOver => l.resultCauseTime,
  };

  bool _runGapShown(ResultData d) => _runGapOf(d) != null;

  RunGap? _runGapOf(ResultData d) {
    final daily = d.daily;
    if (d.stage != null ||
        d.cleared ||
        d.over == null ||
        d.bossRush != null ||
        d.bossDrill != null ||
        d.sprint != null ||
        d.mirror != null) {
      return null;
    }
    final g = runGap(
      score: d.score,
      round: d.round,
      bestScore: d.bestScore,
      beatRecord: daily != null
          ? daily.outcome != DailyOutcome.kept
          : d.newBest,
      rank: d.rank,
    );
    return g.isEmpty ? null : g;
  }

  /// エンドレスと DAILY のゲームオーバーで、記録と次のランクまでの残りを 1〜2 行。出すものがなければ null。
  /// 記録を更新したとき (新記録の表示に任せる) と、DAILY をクリアしたときは出さない。
  Widget? _runGap(AppLocalizations l, ResultData d, {required bool compact}) {
    final daily = d.daily;
    final g = _runGapOf(d);
    if (g == null) return null;
    final lines = [
      if (g.toBest case final n?)
        daily != null
            ? l.resultNearToday(formatScore(n))
            : l.resultNearBest(formatScore(n)),
      if (g.toRank case final r?) _rankGapText(l, r),
    ];
    return Padding(
      padding: EdgeInsets.only(top: compact ? 4 : 10),
      child: _in(
        0.6,
        0.72,
        _GapBox(
          title: l.resultGapTitle,
          text: lines.join('\n'),
          compact: compact,
          maxWidth: compact ? 360 : 520,
          slim: true,
        ),
      ),
    );
  }

  static String _rankGapText(AppLocalizations l, RankGap r) {
    final rank = r.next.label, score = formatScore(r.score);
    if (r.rounds > 0 && r.score > 0) {
      return l.resultNearRankBoth(rank, r.rounds, score);
    }
    return r.rounds > 0
        ? l.resultNearRankRounds(rank, r.rounds)
        : l.resultNearRankScore(rank, score);
  }

  /// 見出しの右端: ランク、またはステージで失敗したときの「あと少し」。
  Widget? _trail(AppLocalizations l, ResultData d, {required bool compact}) {
    if (d.rank case final rank?) {
      return _in(
        0.6,
        0.72,
        _RankBadge(
          rank,
          compact: compact,
          motion: _motion,
          t: _p(0.6, 0.78, Curves.easeOut),
        ),
      );
    }
    if (d.over?.gap case final gap?) {
      if (d.stage == null || d.cleared) return null;
      return _in(
        0.6,
        0.72,
        _GapBox(
          title: l.resultGapTitle,
          text: _gapText(l, gap),
          compact: compact,
        ),
      );
    }
    return null;
  }

  /// ランクの出方の演出 (大きく出て 1 段ずつ縮む) をつけるか。「演出を控えめにする」では付けない。
  bool get _motion => !widget.reduceMotion;

  static String _gapText(AppLocalizations l, ClearGap g) => switch (g.kind) {
    GapKind.annihilate => l.resultGapAnnihilate('${g.left}'),
    GapKind.score => l.resultGapScore(formatScore(g.left.toInt())),
    GapKind.survive => l.resultGapSurvive(g.left.ceil().toString()),
    GapKind.boss => l.resultGapBoss(formatScore(g.left.toInt())),
  };

  /// ボタンの並び。出きるまでは押せない (演出を飛ばすつもりのタップが、見えていないボタンに当たらないように)。
  Widget _buttonRow({
    double fontSize = 18,
    double spacing = 14,
    bool dense = false,
  }) => IgnorePointer(
    ignoring: _p(0.78, 0.95) < 1,
    child: _in(
      0.78,
      0.95,
      Wrap(
        spacing: spacing,
        runSpacing: 10,
        children: [
          for (final (i, b) in _buttons.indexed)
            PixelButton(
              label: b.label,
              filled: b.filled,
              color: b.color,
              icon: b.icon,
              fontSize: fontSize,
              dense: dense,
              selected: i == _selected,
              onPressed: b.onPressed,
            ),
        ],
      ),
    ),
  );

  /// 大きい画面の配置 (1000×470 の箱)。
  Widget _wide(
    AppLocalizations l,
    ResultData d,
    String title,
    Color color,
    bool win,
  ) {
    final stage = d.stage;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _header(l, d, title, color, win, compact: false),
        // 箱の高さは決まっているので、レベルの行が入るぶん、見出しとの間を詰める
        SizedBox(height: d.gain == null ? 26 : 16),
        Expanded(
          child: _pager(
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 11, child: _score(d)),
                Container(
                  margin: const EdgeInsets.symmetric(horizontal: 28),
                  width: 2,
                  color: withAlpha(Dot.edge, _p(0.3, 0.5)),
                ),
                Expanded(
                  flex: 9,
                  child: stage == null ? _stats(d) : _stars(l, d, stage),
                ),
              ],
            ),
            _details(l, d, compact: false),
            compact: false,
          ),
        ),
        if (d.gain != null)
          Padding(
            padding: const EdgeInsets.only(top: 4, bottom: 10),
            child: _levelAndUnlock(l, d, compact: false),
          ),
        _buttonRow(),
      ],
    );
  }

  /// スマホの横画面などの狭い画面の配置。文字は 12 以上、ボタンは高さ 48 のまま、縮めずに出す。
  Widget _compact(
    AppLocalizations l,
    ResultData d,
    String title,
    Color color,
    bool win,
  ) {
    final stage = d.stage;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _header(l, d, title, color, win, compact: true),
        SizedBox(height: _runGapShown(d) ? 8 : 12),
        _pager(
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: _runGapShown(d) ? 12 : 9,
                child: _score(d, compact: true),
              ),
              const SizedBox(width: 14),
              // 区切りの線は右の欄の左の縁に引く (欄の高さが中身で決まるので)
              Expanded(
                flex: _runGapShown(d) ? 9 : 12,
                child: Container(
                  padding: const EdgeInsets.only(left: 14),
                  decoration: BoxDecoration(
                    border: Border(
                      left: BorderSide(
                        color: withAlpha(Dot.edge, _p(0.3, 0.5)),
                        width: 2,
                      ),
                    ),
                  ),
                  child: stage == null
                      ? _stats(d, compact: true)
                      : _stars(l, d, stage, compact: true),
                ),
              ),
            ],
          ),
          _details(l, d, compact: true),
          compact: true,
          footer: d.gain == null ? null : _levelAndUnlock(l, d, compact: true),
        ),
        SizedBox(height: _runGapShown(d) ? 8 : 12),
        _buttonRow(fontSize: 14, spacing: 8, dense: true),
      ],
    );
  }

  /// レベルの棒が伸びる時間 (演出の進み具合 [a]〜[b])。全体 2.6 秒のうち 0.62 秒 (1 秒以内)。
  static const _levelFrom = 0.66, _levelTo = 0.9;

  /// 棒が伸びきって LEVEL UP! を出す時点 (上がるときは、棒が満タンになって次のレベルに替わった直後)。
  static const _levelUpAt = (_levelFrom + _levelTo) / 2;

  /// 今回のレベルアップで解放された見た目の知らせ (なければ null)。
  /// 「NEW: パドルの色 CYAN」。複数なら、最初の 1 つのあとに「ほか N」を付ける (design.md 9.9)。
  String? _newUnlock(AppLocalizations l, ResultData d) {
    final list = d.gain?.unlocked ?? const <CosmeticUnlock>[];
    if (list.isEmpty) return null;
    final first = list.first;
    final text = switch (first.kind) {
      CosmeticKind.paddle => l.cosmeticNewPaddle(first.item.name),
      CosmeticKind.trail => l.cosmeticNewTrail(first.item.name),
    };
    return list.length == 1
        ? text
        : '$text ${l.cosmeticNewMore(list.length - 1)}';
  }

  /// 今回達成した今日のお題の知らせ (なければ null)。
  /// 「QUEST CLEAR: PERFECT ×20 +100 XP」。複数なら最初の 1 つのあとに「ほか N」、
  /// 3 つ全部が終わった回は「ALL QUESTS CLEAR! +XP」 (design.md 9.10)。
  String? _questLine(AppLocalizations l, ResultData d) {
    final q = d.quest;
    if (d.gain == null || q == null || q.isEmpty) return null;
    return questClearLine(l, q);
  }

  /// レベルの行と、その下の知らせ (見た目の解放・今日のお題の達成。あれば)。知らせは LEVEL UP! が出てから見せる
  /// (場所は先に取っておく。「演出を控えめにする」では、はじめから出す)。
  Widget _levelAndUnlock(
    AppLocalizations l,
    ResultData d, {
    required bool compact,
  }) {
    final level = _level(l, d, compact: compact);
    final notes = [
      (text: _newUnlock(l, d), color: Palette.main),
      (text: _questLine(l, d), color: Dot.mint),
    ];
    if (notes.every((n) => n.text == null)) return level;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        level,
        for (final n in notes)
          if (n.text case final text?) ...[
            SizedBox(height: compact ? 2 : 4),
            MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.2,
              child: Opacity(
                opacity: _p(_levelUpAt, _levelUpAt + 0.06),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    text,
                    maxLines: 1,
                    style: pixelFont(
                      compact ? 12 : 16,
                      color: n.color,
                      letterSpacing: 1,
                    ),
                  ),
                ),
              ),
            ),
          ],
      ],
    );
  }

  /// プレイヤーレベル: 「LV 12  ▮▮▮▯▯  +180 XP」の 1 行。どちらのページでも出す。
  /// 大きい画面ではボタンの上に、スマホの横画面などの詰めた配置では、縦に場所を取らないよう
  /// ページの切り替え表示 (DETAILS ▸) の左の空きに出す。
  /// レベルが上がったときは、棒が満タンになったあとレベルが替わって LEVEL UP! が付く。
  /// 「演出を控えめにする」では、動かずに最後の状態で出す。
  Widget _level(AppLocalizations l, ResultData d, {required bool compact}) {
    final g = d.gain;
    if (g == null) return const SizedBox.shrink();
    final p = _p(_levelFrom, _levelTo, Curves.easeOut);
    // 上がったときは前半で旧レベルの棒が満タンまで、後半で新しいレベルの棒が伸びる
    final up = g.leveledUp;
    final shown = up && p < 0.5 ? g.before : g.after;
    final fill = up
        ? (p < 0.5
              ? g.before.fraction + (1 - g.before.fraction) * p * 2
              : g.after.fraction * (p - 0.5) * 2)
        : g.before.fraction + (g.after.fraction - g.before.fraction) * p;
    return _in(
      0.6,
      0.72,
      Semantics(
        label: l.resultLevelSemantics(g.toLevel, g.xp),
        excludeSemantics: true,
        child: LevelStrip(
          level: shown.level,
          fill: fill.clamp(0.0, 1.0),
          xp: g.xp,
          isMax: g.after.isMax && p >= 1,
          levelUp: up && p >= 0.5,
          compact: compact,
        ),
      ),
    );
  }

  /// 成績の欄 (1 ページ目 [first]、2 ページ目 [second])。出きったあとのタップで切り替え、
  /// 右下にページを出す。
  Widget _pager(
    Widget first,
    Widget second, {
    required bool compact,
    Widget? footer,
  }) {
    final page = _page == 0 ? first : second;
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: () {
        if (_c.value < 1) {
          _c.value = 1;
        } else {
          setState(() => _page = 1 - _page);
        }
      },
      child: compact
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                page,
                _pageHint(compact: true, lead: footer),
              ],
            )
          : Stack(
              children: [
                Positioned.fill(child: page),
                Positioned(
                  right: 0,
                  bottom: 0,
                  child: _pageHint(compact: false),
                ),
              ],
            ),
    );
  }

  /// 「いまのページ / 切り替えたときのページ」の表示。
  Widget _pageHint({required bool compact, Widget? lead}) {
    final hint = _in(
      0.7,
      0.8,
      Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < 2; i++)
            Container(
              width: 8,
              height: 8,
              margin: const EdgeInsets.only(right: 4),
              color: i == _page ? Palette.main : Dot.edge,
            ),
          const SizedBox(width: 6),
          Text(
            _page == 0 ? 'DETAILS ▸' : '◂ BACK',
            style: pixelFont(
              compact ? 12 : 14,
              color: Palette.pale,
              letterSpacing: 2,
            ),
          ),
        ],
      ),
    );
    return Semantics(
      button: true,
      label: _page == 0 ? 'Details' : 'Back',
      // 見えている表示は小さいが、押せる範囲は成績の欄ぜんたい ([_pager])
      child: Padding(
        padding: const EdgeInsets.only(top: 6),
        child: lead == null
            ? Align(alignment: Alignment.centerRight, child: hint)
            : Row(
                children: [
                  Expanded(child: lead),
                  const SizedBox(width: 10),
                  hint,
                ],
              ),
      ),
    );
  }

  /// 2 ページ目: パリィの判定の内訳・ミスの原因。1 ページ目 (エンドレスの成績) に出ているものは重ねない。
  Widget _details(AppLocalizations l, ResultData d, {required bool compact}) {
    final s = d.stats;
    final judged = s.parries + s.misses;
    final rate = judged == 0 ? '-' : '${(s.just * 100 / judged).round()}%';
    final items = <(String, String)>[
      ('JUST', '${s.just}'),
      ('PERFECT', '${s.perfects - s.just}'),
      ('GOOD', '${s.parries - s.perfects}'),
      ('MISS', '${s.misses}'),
      ('JUST RATE', rate),
      ('MAX TIER', '${s.maxTier}'),
      ('FEVER', '×${s.fevers}'),
      ('RETURN', '${s.returnKills}'),
      // エンドレスの 1 ページ目に出ている
      if (d.stage != null) ...[
        ('GRAZE', '${s.graze}'),
        ('COLLAPSE', '×${s.bestCollapse}'),
        ('BLAST', '×${s.bestBlast}'),
        ('RICOCHET', '×${s.bestRicochet}'),
      ],
    ];
    final over = d.over;
    final line = over == null || (d.stage != null && d.cleared)
        ? null
        : _causeText(l, over.cause);
    final detail = over == null || line == null ? null : _causeDetail(l, over);
    return LayoutBuilder(
      builder: (context, c) {
        final w = (c.maxWidth / 6).floorToDouble();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (line != null) ...[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 4,
                    height: compact ? 36 : 54,
                    color: Palette.sub,
                  ),
                  SizedBox(width: compact ? 8 : 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          line,
                          style: TextStyle(
                            fontSize: compact ? 16 : 24,
                            color: Palette.white,
                            height: 1.2,
                          ),
                        ),
                        if (detail != null)
                          Text(
                            detail,
                            style: TextStyle(
                              fontSize: compact ? 13 : 16,
                              color: Palette.pale,
                              height: 1.3,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
              SizedBox(height: compact ? 10 : 24),
            ],
            Wrap(
              runSpacing: compact ? 8 : 20,
              children: [
                for (final (label, value) in items)
                  SizedBox(
                    width: w,
                    child: StatReadout(
                      label: label,
                      value: value,
                      highlight: label == 'JUST RATE',
                      compact: compact,
                    ),
                  ),
              ],
            ),
          ],
        );
      },
    );
  }

  /// ミスの原因に添える 1 行 (最後のパリィからの時間とボールの速さ)。ボールを落としたときだけ。
  static String? _causeDetail(AppLocalizations l, OverInfo o) {
    if (o.cause != OverCause.ballLost) return null;
    final since = o.sinceParry;
    if (since == null) return l.resultCauseNoParry;
    final sec = since.toStringAsFixed(1);
    return o.tier >= 5
        ? l.resultCauseDetailFever(sec)
        : l.resultCauseDetail(sec, '${o.tier}');
  }

  /// スコア (数え上げ) と記録更新のハンコ。
  Widget _score(ResultData d, {bool compact = false}) {
    // 狭い画面で「あと少し」が並ぶときは、欄の高さを抑えるためにスコアを少し小さくする
    final big = _runGapShown(d)
        ? (compact ? 38.0 : (d.daily != null ? 64.0 : 72.0))
        : (compact ? 44.0 : 84.0);
    // ステージの最高記録はクリアした回だけ残るので、失敗したときは 0 などに見える理由を添える。
    // デイリーは、その日の記録 (その日の最高得点) をどうしたかと連続日数を添える
    final l = AppLocalizations.of(context);
    final daily = d.daily;
    final note = daily != null
        ? switch (daily.outcome) {
            DailyOutcome.first => l.dailyFirst(daily.streak),
            DailyOutcome.updated => l.dailyUpdated(daily.streak),
            DailyOutcome.kept => l.dailyKept(daily.streak),
          }
        : d.stage != null && !d.cleared
        ? l.bestScoreClearOnly
        : null;
    // デイリーの添え書きは長いので、HI-SCORE の横ではなく下に出す
    final noteBelow = compact || daily != null;
    final runGapBox = _runGap(l, d, compact: compact);
    final t = _p(0.12, 0.55, Curves.easeOutQuart);
    final shown = (d.score * t).round();
    final stampT = _p(0.56, 0.66, Curves.easeOutBack);
    const tab = [FontFeature.tabularFigures()];
    return _in(
      0.1,
      0.25,
      Stack(
        clipBehavior: Clip.none,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'SCORE',
                style: pixelFont(
                  compact ? 13 : 16,
                  color: Palette.pale,
                  letterSpacing: compact ? 3 : 4,
                ),
              ),
              SizedBox(height: compact ? 2 : 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  formatScore(shown),
                  style: pixelFont(big, weight: 900, letterSpacing: 2).copyWith(
                    fontFeatures: tab,
                    height: 1,
                    shadows: hardShadow(big),
                  ),
                ),
              ),
              SizedBox(
                height: _runGapShown(d)
                    ? (compact ? 6 : 10)
                    : (compact ? 10 : 14),
              ),
              Row(
                children: [
                  Container(
                    width: 4,
                    height: compact ? 22 : 30,
                    color: Palette.main,
                  ),
                  SizedBox(width: compact ? 8 : 10),
                  Text(
                    daily != null ? 'TODAY BEST' : 'HI-SCORE',
                    style: pixelFont(
                      compact ? 12 : 14,
                      color: Palette.main,
                      letterSpacing: compact ? 2 : 4,
                    ),
                  ),
                  SizedBox(width: compact ? 10 : 14),
                  if (compact)
                    // 狭い欄では、桁の多い記録を折り返さずに少し縮める
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          formatScore(d.bestScore),
                          style: pixelFont(
                            18,
                            weight: 900,
                          ).copyWith(fontFeatures: tab),
                        ),
                      ),
                    )
                  else
                    Text(
                      formatScore(d.bestScore),
                      style: pixelFont(
                        22,
                        weight: 900,
                      ).copyWith(fontFeatures: tab),
                    ),
                  if (note != null && !noteBelow) ...[
                    const SizedBox(width: 14),
                    Flexible(
                      child: Text(
                        note,
                        overflow: TextOverflow.ellipsis,
                        style: pixelFont(13, color: Palette.pale, weight: 400),
                      ),
                    ),
                  ],
                ],
              ),
              // 狭い画面では HI-SCORE の横に入らないので、下に折り返して出す
              if (note != null && noteBelow) ...[
                const SizedBox(height: 6),
                Text(
                  note,
                  style: pixelFont(
                    compact ? 12 : 14,
                    color: Palette.pale,
                    weight: 400,
                  ),
                ),
              ],
              ?runGapBox,
              if (d.newBest) ...[
                // 「あと少し」と並ぶときは、欄の高さを抑えるために詰める
                SizedBox(
                  height: compact
                      ? (runGapBox == null ? 14 : 8)
                      : (runGapBox == null ? 22 : 12),
                ),
                Opacity(
                  opacity: stampT.clamp(0.0, 1.0),
                  // 大きく出て 1 段ずつ縮む (ドット絵らしく、なめらかには縮めない)
                  child: Transform.scale(
                    scale: 1 + ((1 - stampT.clamp(0.0, 1.0)) * 3).ceil() * 0.4,
                    alignment: Alignment.centerLeft,
                    child: _Stamp('NEW RECORD', size: compact ? 16 : 22),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  /// エンドレスの成績 (計器風のタイルが順に出る)。
  Widget _stats(ResultData d, {bool compact = false}) {
    final s = d.stats;
    final rush = d.bossRush,
        drill = d.bossDrill,
        sprint = d.sprint,
        mirror = d.mirror;
    final l = AppLocalizations.of(context);
    final items = <(String, String, bool)>[
      if (mirror != null) ...[
        (l.sprintRounds, '${mirror.rounds}', d.newBest),
        ('MAX CHAIN', '${d.maxChain}', false),
        ('JUST', '${s.just}', false),
        (l.sprintBest, formatScore(d.bestScore), d.newBest),
      ] else if (sprint != null) ...[
        (l.sprintRounds, '${sprint.rounds}', d.newBest),
        ('MAX CHAIN', '${d.maxChain}', false),
        ('JUST', '${s.just}', false),
        (l.sprintBest, formatScore(d.bestScore), d.newBest),
      ] else ...[
        // ボス稽古のボスの名前は、タイトル横の札に出す (タイルには長くて入らない)
        if (rush != null)
          (l.bossRushBosses, '${rush.bosses}/${rush.total}', d.newBest)
        else if (drill == null)
          (
            'ROUND',
            '${d.round}',
            d.daily == null && d.round >= d.bestRound && d.round > 1,
          ),
        ('MAX CHAIN', '${d.maxChain}', false),
        ('JUST', '${s.just}', false),
        ('GRAZE', '${s.graze}', false),
        ('COLLAPSE', '×${s.bestCollapse}', false),
        ('BLAST', '×${s.bestBlast}', false),
        ('RICOCHET', '×${s.bestRicochet}', false),
        if (drill != null) ...[
          // 倒したときだけ最短時間を更新する。時間は 1:23.4 の形
          ('TIME', drillTime(s.playTime), d.cleared && d.newBest),
          (l.bossDrillBest, drillTime(drill.best), false),
        ] else
          ('TIME', _time(s.playTime), false),
      ],
    ];
    // 狭い画面では 3 列に並べる (2 列だと縦に入らない)
    return LayoutBuilder(
      builder: (context, c) => Wrap(
        spacing: 0,
        runSpacing: compact ? 12 : 22,
        children: [
          for (var i = 0; i < items.length; i++)
            SizedBox(
              width: compact ? (c.maxWidth / 3).floorToDouble() : 180,
              child: _in(
                0.4 + i * 0.04,
                0.55 + i * 0.04,
                StatReadout(
                  label: items[i].$1,
                  value: items[i].$2,
                  highlight: items[i].$3,
                  compact: compact,
                ),
                from: const Offset(24, 0),
              ),
            ),
        ],
      ),
    );
  }

  /// ステージの星 (1 つずつ弾けるように付く)。
  Widget _stars(
    AppLocalizations l,
    ResultData d,
    StageDef stage, {
    bool compact = false,
  }) {
    final gap = compact ? 14.0 : 36.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < stage.stars.length; i++) ...[
          _starRow(
            starText(l, stage.stars[i]),
            d.achieved?[i] ?? false,
            0.45 + i * 0.1,
            compact: compact,
          ),
          SizedBox(height: compact ? 6 : 14),
        ],
        SizedBox(height: compact ? 2 : 4),
        _in(
          0.7,
          0.8,
          Wrap(
            spacing: gap,
            runSpacing: 8,
            children: [
              StatReadout(
                label: 'TIME',
                value: _time(d.stats.playTime),
                compact: compact,
              ),
              StatReadout(
                label: 'JUST',
                value: '${d.stats.just}',
                compact: compact,
              ),
              StatReadout(
                label: 'MAX CHAIN',
                value: '${d.maxChain}',
                compact: compact,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _starRow(String text, bool got, double at, {bool compact = false}) {
    final t = _p(at, at + 0.12, Curves.easeOutBack);
    return Opacity(
      opacity: t.clamp(0.0, 1.0),
      child: Row(
        children: [
          // 取った星は大きく出て 1 段で収まる
          Transform.scale(
            scale: got && t < 0.6 ? 1.4 : 1,
            child: SizedBox(
              width: compact ? 26 : 40,
              child: Center(
                child: PixelStar(
                  got: got,
                  size: compact ? 22 : 36,
                  shadow: true,
                ),
              ),
            ),
          ),
          SizedBox(width: compact ? 10 : 14),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: compact ? 14 : 19,
                height: compact ? 1.25 : null,
                color: got ? Palette.white : withAlpha(Palette.pale, 0.5),
              ),
            ),
          ),
        ],
      ),
    );
  }

  static String _time(double s) {
    final m = s ~/ 60, sec = s - m * 60;
    return m > 0
        ? '$m:${sec.toStringAsFixed(1).padLeft(4, '0')}'
        : '${sec.toStringAsFixed(1)}s';
  }
}

/// ランクの色。
Color _rankColor(Rank r) => switch (r) {
  Rank.s => Palette.main,
  Rank.a => Palette.orange,
  Rank.b => Dot.mint,
  Rank.c => Palette.accent,
  Rank.d => Palette.gray,
};

/// 結果画面の見出しの右端に出すランク (大きな 1 文字)。[t] は出方の進み具合 (0 → 1)。
/// [motion] なら、大きく出て 1 段ずつ縮む。「演出を控えめにする」(motion なし) では、はじめから 1 倍で出す。
class _RankBadge extends StatelessWidget {
  const _RankBadge(
    this.rank, {
    required this.compact,
    required this.motion,
    required this.t,
  });
  final Rank rank;
  final bool compact, motion;
  final double t;

  @override
  Widget build(BuildContext context) {
    final color = _rankColor(rank);
    final size = compact ? 60.0 : 96.0;
    // 大きく出て 1 段ずつ縮む (ドット絵らしく、なめらかには縮めない)
    final scale = motion && t < 1 ? 1 + ((1 - t) * 3).ceil() * 0.3 : 1.0;
    return Semantics(
      label: 'RANK ${rank.label}',
      child: ExcludeSemantics(
        child: Transform.scale(
          scale: scale,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'RANK',
                style: pixelFont(
                  compact ? 12 : 14,
                  color: Palette.pale,
                  letterSpacing: 3,
                ),
              ),
              const SizedBox(height: 2),
              Container(
                width: size,
                height: size,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: withAlpha(color, 0.16),
                  border: Border.all(color: color, width: 3),
                  boxShadow: const [
                    BoxShadow(color: Colors.black, offset: Offset(4, 4)),
                  ],
                ),
                child: Text(
                  rank.label,
                  style: pixelFont(
                    size * 0.7,
                    color: color,
                    weight: 900,
                  ).copyWith(height: 1, shadows: hardShadow(size * 0.7)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// ステージで失敗したとき、ランクの代わりに出す「あと少し」の情報。
class _GapBox extends StatelessWidget {
  const _GapBox({
    required this.title,
    required this.text,
    required this.compact,
    this.maxWidth,
    this.slim = false,
  });
  final String title, text;
  final bool compact;
  final double? maxWidth;

  /// 結果の左の欄に置くときの、余白を詰めた形 (欄の高さを増やさないため)。
  final bool slim;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: BoxConstraints(maxWidth: maxWidth ?? (compact ? 200 : 300)),
    child: Container(
      padding: EdgeInsets.symmetric(
        horizontal: slim ? 10 : (compact ? 10 : 16),
        vertical: slim ? (compact ? 2 : 6) : (compact ? 6 : 12),
      ),
      decoration: BoxDecoration(
        color: withAlpha(Palette.main, 0.12),
        // 詰めた形は、高さを稼ぐために左の縁だけにする
        border: slim && compact
            ? const Border(left: BorderSide(color: Palette.main, width: 3))
            : Border.all(color: Palette.main, width: 3),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (slim)
            // 縦に積むと欄の高さが足りないので、見出しは 1 行目の頭に並べる
            Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: '$title  ',
                    style: pixelFont(
                      compact ? 12 : 16,
                      color: Palette.main,
                      weight: 900,
                      letterSpacing: 2,
                    ),
                  ),
                  TextSpan(text: text),
                ],
                style: TextStyle(
                  fontSize: compact ? 11.5 : 14,
                  color: Palette.white,
                  height: compact ? 1.15 : 1.25,
                ),
              ),
            )
          else ...[
            Text(
              title,
              style: pixelFont(
                compact ? 14 : 20,
                color: Palette.main,
                weight: 900,
                letterSpacing: 2,
              ),
            ),
            SizedBox(height: compact ? 1 : 4),
            Text(
              text,
              style: TextStyle(
                fontSize: compact ? 13 : 18,
                color: Palette.white,
                height: 1.25,
              ),
            ),
          ],
        ],
      ),
    ),
  );
}

/// 記録更新のハンコ。
/// 「LV 12  ▮▮▮▯▯  +180 XP」の 1 行 (結果画面)。棒は 1 ドットずつ角ばったドット絵風。
class LevelStrip extends StatelessWidget {
  const LevelStrip({
    super.key,
    required this.level,
    required this.fill,
    required this.xp,
    this.isMax = false,
    this.levelUp = false,
    this.compact = false,
  });

  /// 大きい画面での行の高さ (詰めた配置では中身の高さのまま)。
  static const rowHeight = 32.0;

  final int level, xp;

  /// 棒の伸び (0〜1)。
  final double fill;

  /// 上限のレベルに届いている (棒の右に MAX を出す)。
  final bool isMax;

  /// LEVEL UP! の札を出す。
  final bool levelUp;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final size = compact ? 12.0 : 20.0;
    const tab = [FontFeature.tabularFigures()];
    // 端末の文字を大きくしても、1 行に収まるよう、文字の拡大は 1.2 倍までにして、足りなければ縮める
    Widget fit(Widget child) => Flexible(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: child,
      ),
    );
    final row = Row(
      children: [
        fit(
          Text(
            'LV $level',
            style: pixelFont(
              size,
              weight: 900,
              letterSpacing: 2,
            ).copyWith(fontFeatures: tab),
          ),
        ),
        if (levelUp) ...[
          SizedBox(width: compact ? 8 : 12),
          fit(
            compact
                // 詰めた配置では行の高さを増やさないよう、縁と影のない札にする
                ? Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    color: Palette.yellow,
                    child: Text(
                      'LEVEL UP!',
                      style: pixelFont(
                        12,
                        color: Dot.ink,
                        weight: 900,
                        letterSpacing: 2,
                      ),
                    ),
                  )
                : const _Stamp('LEVEL UP!', size: 14),
          ),
        ],
        SizedBox(width: compact ? 10 : 16),
        Expanded(
          child: _LevelBar(fill: fill, height: compact ? 10 : 14),
        ),
        SizedBox(width: compact ? 10 : 16),
        fit(
          Text(
            isMax ? 'MAX' : '+$xp XP',
            style: pixelFont(
              compact ? 12 : 18,
              color: Palette.main,
              letterSpacing: 2,
            ).copyWith(fontFeatures: tab),
          ),
        ),
      ],
    );
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.2,
      // 大きい画面の箱は高さが決まっているので、行の高さを固定する ([rowHeight])
      child: compact ? row : SizedBox(height: rowHeight, child: row),
    );
  }
}

/// レベルの棒 (枠と、ドットの境目で終わる中身)。
class _LevelBar extends StatelessWidget {
  const _LevelBar({required this.fill, required this.height});
  final double fill, height;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: height,
    child: CustomPaint(painter: _LevelBarPainter(fill)),
  );
}

class _LevelBarPainter extends CustomPainter {
  _LevelBarPainter(this.fill);
  final double fill;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..isAntiAlias = false;
    canvas.drawRect(Offset.zero & size, p..color = Dot.edge);
    final inner = Rect.fromLTWH(2, 2, size.width - 4, size.height - 4);
    canvas.drawRect(inner, p..color = Dot.ink);
    // 4px のドット単位で伸ばす
    final w = fill >= 1 ? inner.width : (inner.width * fill / 4).floor() * 4.0;
    if (w > 0) {
      canvas.drawRect(
        Rect.fromLTWH(inner.left, inner.top, w, inner.height),
        p..color = Palette.main,
      );
    }
  }

  @override
  bool shouldRepaint(_LevelBarPainter old) => old.fill != fill;
}

class _Stamp extends StatelessWidget {
  const _Stamp(this.text, {this.size = 22});
  final String text;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.symmetric(
      horizontal: size * 16 / 22,
      vertical: size * 7 / 22,
    ),
    decoration: BoxDecoration(
      color: Palette.yellow,
      border: Border.all(color: Dot.light(Palette.yellow), width: 3),
      boxShadow: const [BoxShadow(color: Colors.black, offset: Offset(4, 4))],
    ),
    child: Text(
      text,
      style: pixelFont(size, color: Dot.ink, weight: 900, letterSpacing: 4),
    ),
  );
}

/// 見出しの後ろの帯 (見出しの色)。濃さは 3 段の帯で、下に 1 ドットの線。
class _Backdrop extends CustomPainter {
  _Backdrop(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final h = size.height, w = size.width * 0.75;
    final p = Paint()..isAntiAlias = false;
    for (var i = 0; i < 3; i++) {
      p.color = withAlpha(color, 0.2 - i * 0.06);
      canvas.drawRect(Rect.fromLTWH(w * i / 3, 0, w / 3, h), p);
    }
    canvas.drawRect(
      Rect.fromLTWH(0, h, w, 4),
      p..color = withAlpha(color, 0.7),
    );
  }

  @override
  bool shouldRepaint(_Backdrop old) => old.color != color;
}
