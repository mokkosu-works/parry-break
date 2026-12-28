import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_soloud/flutter_soloud.dart';

import '../core/core.dart';
import 'sound_bank.dart';

/// 音の再生。コアのイベントを効果音にし、コンボ段階に合わせて BGM を切り替える。
abstract class AudioService {
  Future<void> init();

  void handle(GameEvent e);

  /// BGM の段階 (0〜3: コンボ段階、4: FEVER TIME)。毎フレーム呼んでよい。
  void setMusicLevel(int level);

  void startMusic();

  /// ミスしたとき: BGM を即座に止める (コアピラー4)。
  void cutMusic();

  void setPaused(bool paused);

  void setVolumes({required double bgm, required double sfx});

  void play(String name);

  /// タイトルとメニュー画面にいる間、タイトル用の BGM を流す。画面が出る・消えるときに呼ぶ。
  void setMenuMusic(bool on);

  /// ゲーム画面が開いている間はタイトル用の BGM を止める (画面の出入りで呼ぶ。入れ子でもよい)。
  ///
  /// 最後のゲーム画面が閉じたときにプレイ中の BGM を止め、ポーズの消音を戻す。
  /// 「次のステージ」では次の画面が先に始まってから前の画面が閉じるので、
  /// 前の画面の後片付けで次の画面の BGM を止めないよう、ここでまとめて扱う。
  void enterGame();
  void leaveGame();

  /// アプリが前面にあるか。背面の間はタイトル用の BGM を止める。
  void setAppActive(bool active);
}

/// 誘爆の連鎖で爆発音の音程が上がる段の数 (0〜[blastPitchSteps])。9 発目以降は頭打ち。
const blastPitchSteps = 7;

/// 連鎖の [chainIndex] 発目 (0 始まり) の音程の段。8 段目 (7) で頭打ち。
int blastPitchStep(int chainIndex) => chainIndex.clamp(0, blastPitchSteps);

/// 段ごとに 1.5 半音ずつ上げたときの再生速度。
double blastPlaySpeed(int step) => math.pow(2, step * 1.5 / 12).toDouble();

/// 高い段ほど少し小さくして、連鎖が長くても耳に刺さらないようにする。
double blastVolume(int step) => 1 - 0.04 * step;

/// パリィの連続成功で成功音の音程が上がる段の数 (0〜[parryPitchSteps])。9 回目以降は頭打ち。
const parryPitchSteps = 8;

/// 連続成功数 [streak] (1 回目が 1) のパリィ音の段。1 回目は 0 段 (元の音)、9 回目以降は 8 段。
int parryPitchStep(int streak) => (streak - 1).clamp(0, parryPitchSteps);

/// 段ごとに 1 半音ずつ上げたときの再生速度。
double parryPlaySpeed(int step) => math.pow(2, step / 12).toDouble();

/// 高い段ほど少し小さくして、連続が長くても耳に刺さらないようにする。
double parryVolume(int step) => 1 - 0.03 * step;

/// 音を出さない実装 (Web のプレビューやテスト)。
class SilentAudio implements AudioService {
  @override
  Future<void> init() async {}
  @override
  void handle(GameEvent e) {}
  @override
  void setMusicLevel(int level) {}
  @override
  void startMusic() {}
  @override
  void cutMusic() {}
  @override
  void setPaused(bool paused) {}
  @override
  void setVolumes({required double bgm, required double sfx}) {}
  @override
  void play(String name) {}
  @override
  void setMenuMusic(bool on) {}
  @override
  void enterGame() {}
  @override
  void leaveGame() {}
  @override
  void setAppActive(bool active) {}
}

/// SoLoud の呼び出し。テストで呼ばれた操作を記録する偽物に差し替えるために分けてある。
///
/// 音源は [loadMem] が返したものを、そのまま [play] に渡す。
abstract class AudioBackend {
  Future<void> init();
  Future<Object> loadMem(String path, Uint8List bytes);
  SoundHandle play(
    Object source, {
    double volume = 1,
    bool looping = false,
    bool paused = false,
    double speed = 1,
  });
  void stop(SoundHandle h);
  void setPause(SoundHandle h, bool paused);
  void setVolume(SoundHandle h, double volume);
  void fadeVolume(SoundHandle h, double to, Duration time);
  void seek(SoundHandle h, Duration time);
  Duration getPosition(SoundHandle h);
  void setGlobalVolume(double volume);
}

class SoLoudBackend implements AudioBackend {
  final SoLoud _sl = SoLoud.instance;

  @override
  Future<void> init() async {
    await _sl.init(bufferSize: 512);
    _sl.setMaxActiveVoiceCount(48);
  }

  @override
  Future<Object> loadMem(String path, Uint8List bytes) =>
      _sl.loadMem(path, bytes);
  @override
  SoundHandle play(
    Object source, {
    double volume = 1,
    bool looping = false,
    bool paused = false,
    double speed = 1,
  }) {
    final h = _sl.play(
      source as AudioSource,
      volume: volume,
      looping: looping,
      paused: paused,
    );
    if (speed != 1) _sl.setRelativePlaySpeed(h, speed);
    return h;
  }

  @override
  void stop(SoundHandle h) => _sl.stop(h);
  @override
  void setPause(SoundHandle h, bool paused) => _sl.setPause(h, paused);
  @override
  void setVolume(SoundHandle h, double volume) => _sl.setVolume(h, volume);
  @override
  void fadeVolume(SoundHandle h, double to, Duration time) =>
      _sl.fadeVolume(h, to, time);
  @override
  void seek(SoundHandle h, Duration time) => _sl.seek(h, time);
  @override
  Duration getPosition(SoundHandle h) => _sl.getPosition(h);
  @override
  void setGlobalVolume(double volume) => _sl.setGlobalVolume(volume);
}

class SoLoudAudio implements AudioService {
  /// [backend] と [bank] はテストで差し替える。[bank] は名前 → WAV のバイト列を返す。
  SoLoudAudio({
    AudioBackend? backend,
    Future<Map<String, Uint8List>> Function()? bank,
  }) : _sl = backend ?? SoLoudBackend(),
       _bank = bank ?? (() => compute(renderSoundBank, null));

  final AudioBackend _sl;
  final Future<Map<String, Uint8List>> Function() _bank;
  final Map<String, Object> _src = {};
  final Map<String, double> _last = {};
  final Stopwatch _clock = Stopwatch()..start();
  final math.Random _rnd = math.Random();
  bool _ready = false;
  double _bgm = 0.8, _sfx = 1;

  SoundHandle? _music;
  int _level = 0, _targetLevel = 0;
  double _musicStartedAt = 0;
  Timer? _switch;
  bool _musicOn = false;

  SoundHandle? _title;
  bool _menuOn = false, _appActive = true;
  int _games = 0;

  @override
  Future<void> init() async {
    try {
      await _sl.init();
      final bank = await _bank();
      for (final e in bank.entries) {
        _src[e.key] = await _sl.loadMem('${e.key}.wav', e.value);
      }
      _ready = true;
      _syncTitle();
    } on Object catch (e) {
      debugPrint('audio disabled: $e');
    }
  }

  double get _now => _clock.elapsedMicroseconds / 1e6;

  /// 同じ音が短い間隔で重なりすぎないようにする (ブラウザ版の throttle)。
  bool _throttle(String key, double gap) {
    final t = _now;
    if (t - (_last[key] ?? -1) < gap) return false;
    _last[key] = t;
    return true;
  }

  @override
  void play(
    String name, {
    double gap = 0,
    double speed = 1,
    double volume = 1,
  }) {
    if (!_ready || _sfx <= 0) return;
    if (gap > 0 && !_throttle(name, gap)) return;
    final s = _src[name];
    if (s != null) _sl.play(s, volume: _sfx * volume, speed: speed);
  }

  @override
  void handle(GameEvent e) {
    switch (e) {
      case WallBounced():
        play('wall', gap: 0.03);
      case PaddleBounced():
        play('paddle');
      case BlockDamaged():
        play('hit', gap: 0.025);
      case BlockDeflected():
        play('clink', gap: 0.04);
      case BlockDestroyed():
        if (_throttle('brk', 0.022)) play('brk${_rnd.nextInt(3)}');
      case ParrySucceeded(:final grade, :final streak):
        final step = parryPitchStep(streak);
        play(
          switch (grade) {
            ParryGrade.just => 'just',
            ParryGrade.perfect => 'perfect',
            ParryGrade.good => 'good',
          },
          speed: parryPlaySpeed(step),
          volume: parryVolume(step),
        );
      case ParryMissed():
        play('miss');
      case BulletFired():
        play('fire', gap: 0.03);
      case PlayerHurt():
        play('hurt');
        _duckMusic();
      case FeverTimeStarted():
        play('od');
      case FeverTimeEnded():
        play('odEnd');
      case CoreDamaged():
        play('core');
      case CoreDestroyed():
        play('coreDie');
      case BulletMirrored():
        play('mirror');
      case RoundCleared():
        play('clear');
      case BossPhaseChanged():
        play('phase');
      case RoundStarted(:final bossIndex):
        if (bossIndex != null) play('alarm');
      case BossTimeOver():
        play('alarm');
      case GameOver():
        cutMusic();
        play('over');
      case CountdownFinished():
        play('count');
      case SprintTick():
        play('count');
      case BallLaunched():
        play('launch');
      case BlockFell(:final noteIndex):
        if (_throttle('note', 0.018)) {
          play('note${math.min(noteIndex, noteCount - 1)}');
        }
      case CollapseStarted():
        play('crumble', gap: 0.1);
      case KeystoneBroken():
        play('keystone');
      case BlastExploded(:final kind, :final chainIndex):
        if (kind == BlastKind.breaker) {
          play('breaker');
        } else {
          final step = blastPitchStep(chainIndex);
          play(
            'blast',
            gap: 0.05,
            speed: blastPlaySpeed(step),
            volume: blastVolume(step),
          );
        }
      case Grazed():
        play('graze', gap: 0.04);
      case RicochetBonus():
        play('ricochet');
      case PhantomsSpawned():
        play('phantom');
      case LaserWarned():
        play('laserWarn', gap: 0.05); // 格子は同時に何本も撃つ
      case LaserFired():
        play('laser', gap: 0.05);
      case BlockRepaired():
        play('clink', gap: 0.04);
      case StageCompleted():
        cutMusic();
      case AmpStarted():
        play('item'); // 既存の音の流用
      case ItemSpawned():
        play('itemDrop', gap: 0.05);
      case ItemTaken(:final parried):
        play(parried ? 'itemParry' : 'item');
      case ShotFired():
        play('shot', gap: 0.03);
      case GuardBounced():
        play('guard');
      default:
        break;
    }
  }

  @override
  void startMusic() {
    if (!_ready) return;
    _stopMusic();
    _musicOn = true;
    _startLoop(_targetLevel, 0);
  }

  void _startLoop(int level, int bar) {
    final s = _src['music$level'];
    if (s == null) return;
    final h = _sl.play(s, volume: _bgm, looping: true);
    final offset = bar * barSeconds(level);
    if (offset > 0) _sl.seek(h, Duration(microseconds: (offset * 1e6).round()));
    _music = h;
    _level = level;
    _musicStartedAt = _now - offset;
  }

  void _stopMusic() {
    _switch?.cancel();
    _switch = null;
    final h = _music;
    if (h != null) _sl.stop(h);
    _music = null;
  }

  @override
  void setMusicLevel(int level) {
    _targetLevel = level;
    if (!_musicOn || _music == null || level == _level || _switch != null) {
      return;
    }
    // 次の小節の頭で切り替える (ベースの進行の位置は保つ)
    final bar = barSeconds(_level), loop = bar * 4;
    final pos = (_now - _musicStartedAt) % loop;
    final next = (pos / bar).floor() + 1;
    final wait = next * bar - pos;
    _switch = Timer(Duration(microseconds: (wait * 1e6).round()), () {
      _switch = null;
      if (!_musicOn) return;
      final old = _music;
      _startLoop(_targetLevel, next % 4);
      if (old != null) _sl.stop(old);
    });
  }

  void _duckMusic() {
    final h = _music;
    if (h == null) return;
    _sl.setVolume(h, 0);
    _sl.fadeVolume(h, _bgm, const Duration(milliseconds: 900));
  }

  @override
  void cutMusic() {
    _musicOn = false;
    _stopMusic();
  }

  @override
  void setPaused(bool paused) {
    if (!_ready) return;
    final h = _music;
    if (h != null) _sl.setPause(h, paused);
    _sl.setGlobalVolume(paused ? 0 : 1);
    if (!paused && h != null) {
      _musicStartedAt = _now - _sl.getPosition(h).inMicroseconds / 1e6;
    }
  }

  @override
  void setVolumes({required double bgm, required double sfx}) {
    _bgm = bgm;
    _sfx = sfx;
    final h = _music;
    if (_ready && h != null) _sl.setVolume(h, bgm);
    final t = _title;
    if (_ready && t != null) _sl.setVolume(t, bgm);
  }

  @override
  void setMenuMusic(bool on) {
    _menuOn = on;
    _syncTitle();
  }

  @override
  void enterGame() {
    _games++;
    _syncTitle();
  }

  @override
  void leaveGame() {
    _games = math.max(0, _games - 1);
    if (_games == 0) {
      cutMusic();
      setPaused(false);
    }
    _syncTitle();
  }

  @override
  void setAppActive(bool active) {
    _appActive = active;
    _syncTitle();
  }

  /// タイトル用の BGM を、メニューにいてゲームが開いていなければ流し、そうでなければ止める。
  void _syncTitle() {
    if (!_ready) return;
    final h = _title;
    if (!_menuOn || _games > 0) {
      if (h != null) _sl.stop(h);
      _title = null;
      return;
    }
    if (h == null) {
      final s = _src['musicTitle'];
      if (s == null) return;
      _title = _sl.play(s, volume: _bgm, looping: true, paused: !_appActive);
    } else {
      _sl.setPause(h, !_appActive);
    }
  }
}

AudioService createAudioService() => kIsWeb ? SilentAudio() : SoLoudAudio();
