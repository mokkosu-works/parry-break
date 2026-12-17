import 'package:flutter/foundation.dart';

import '../audio/audio_service.dart';
import '../core/core.dart';
import '../haptics/haptics_service.dart';
import '../input/input_clock.dart';
import '../render/fx.dart';
import '../services/achievements.dart';
import 'autoplay_bot.dart';

/// 1 回のプレイの進行役。シミュレーションを実時間で進め、イベントを演出・音・振動へ配る。
///
/// 画面の再描画は [frame] (毎フレーム通知)、オーバーレイの切り替えは [ChangeNotifier] で知らせる。
class GameController extends ChangeNotifier {
  GameController({
    required this.mode,
    required this.audio,
    required this.haptics,
    required double inputLag,
    Difficulty difficulty = Difficulty.normal,
    bool reduceEffects = false,
    bool showTiming = true,
    double Function()? timeSource,
    this.achievements,
    this.onBlocksSeen,
    this.onBlockDefeated,
  }) : world = World(mode: mode, difficulty: difficulty, inputLag: inputLag),
       clock = InputClock(source: timeSource) {
    fx = FxState(world, reduceEffects: reduceEffects, showTiming: showTiming);
    session = Session(world, onStep: _onStep);
    if (kPromoAutoplay) {
      _bot = Bot(
        world,
        seed: DateTime.now().millisecondsSinceEpoch & 0xffff,
        sigma: kPromoSigma,
        speed: kPromoSpeed,
        bias: kPromoBias,
        lagComp: kPromoLagComp,
      );
    }
  }

  /// 撮影用の自動プレイ (PROMO_AUTOPLAY=true のビルドだけ)。
  Bot? _bot;

  final GameMode mode;
  final World world;
  final AudioService audio;
  final HapticsService haptics;
  late final FxState fx;
  late final Session session;
  final InputClock clock;

  /// 実績の判定 (練習場など、解除しないプレイでは null)。
  final AchievementTracker? achievements;

  /// ラウンドが始まって盤面に置かれたブロックの種類 (ブロック図鑑の「見つけた」)。
  final void Function(Set<String> types)? onBlocksSeen;

  /// ブロックを壊した (破壊不可はボールが当たった) ときの種類 (ブロック図鑑の「撃破」)。
  final void Function(String type)? onBlockDefeated;

  /// 毎フレーム増える (盤面の再描画の合図)。
  final ValueNotifier<int> frame = ValueNotifier(0);

  /// プレイが終わった (ゲームオーバー / ステージ完了) ときに 1 回呼ばれる。
  void Function(World world)? onFinished;

  bool _finished = false;
  bool get finished => _finished;

  bool get paused => session.paused;

  /// 再開前のカウントダウンの残り (秒)。null なら再開待ちではない。
  double? resumeCountdown;

  double _lastFrame = 0;

  void start() {
    world.start();
    achievements?.reset();
    fx.reset();
    _finished = false;
    resumeCountdown = null;
    if (session.paused) session.resume();
    audio.setPaused(false);
    audio.startMusic();
    notifyListeners();
  }

  void _onStep(double dt) {
    _bot?.call();
    world.drainEvents().forEach(_dispatch);
    achievements?.observeWorld(world);
    fx.step(dt);
  }

  void _dispatch(GameEvent e) {
    fx.handle(e);
    audio.handle(e);
    haptics.handle(e);
    achievements?.observe(e);
    switch (e) {
      case RoundStarted():
        onBlocksSeen?.call({for (final b in world.blocks) b.type});
      case BlockDestroyed(:final block):
        onBlockDefeated?.call(block.type);
      case BlockDeflected(:final block) when block.type == '#':
        onBlockDefeated?.call(block.type);
      default:
    }
    if (e is GameOver || e is StageCompleted) _finish();
  }

  void _finish() {
    if (_finished) return;
    _finished = true;
    onFinished?.call(world);
    notifyListeners();
  }

  /// 毎フレーム呼ぶ。
  void tick() {
    final now = clock.now;
    final rdt = (now - _lastFrame).clamp(0.0, 0.1);
    _lastFrame = now;
    final rc = resumeCountdown;
    if (rc != null) {
      final left = rc - rdt;
      if (left <= 0) {
        resumeCountdown = null;
        session.resume();
        audio.setPaused(false);
      } else {
        resumeCountdown = left;
      }
      notifyListeners();
    }
    if (!session.paused) {
      // ステップの外で起きたイベント (ラウンド開始など) もここで配る
      session.advance(now).forEach(_dispatch);
      // ボットはシミュレーション時刻で入力を積むので、時刻の換算を恒等にしておく
      if (_bot != null) {
        world.sync.identity();
      }
      fx.frame(rdt);
      // 終わったプレイが、次のステージの画面の BGM を切り替えないようにする
      if (!_finished) audio.setMusicLevel(world.od ? 4 : world.stage);
    }
    frame.value++;
  }

  /// 発射 / パリィ。[timeStamp] は入力イベントの時刻。
  void press(Duration timeStamp) {
    if (session.paused || _finished) return;
    world.pressAction(clock.eventTime(timeStamp));
  }

  void pressNow() {
    if (session.paused || _finished) return;
    world.pressAction(clock.now);
  }

  void pause() {
    if (_finished || session.paused) {
      resumeCountdown = null;
      return;
    }
    session.pause();
    resumeCountdown = null;
    audio.setPaused(true);
    notifyListeners();
  }

  /// 「タップで再開 → 1 秒のカウントダウン」で再開する。
  void requestResume() {
    if (!session.paused || resumeCountdown != null) return;
    resumeCountdown = 1.0;
    notifyListeners();
  }

  void setInputLag(double seconds) => world.inputLag = seconds;

  /// BGM は止めない (次のステージの画面が先に鳴らし始めているため)。止めるのは [AudioService.leaveGame]。
  @override
  void dispose() {
    frame.dispose();
    super.dispose();
  }
}
