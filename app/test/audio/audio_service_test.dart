import 'dart:typed_data';

import 'package:flutter_soloud/flutter_soloud.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parry_break/audio/audio_service.dart';
import 'package:parry_break/core/core.dart';

/// 再生した音 1 つ分の状態。
class _Voice {
  _Voice(
    this.name, {
    required this.volume,
    required this.looping,
    required this.paused,
    this.speed = 1,
  });
  final String name;
  double volume;
  final bool looping;
  bool paused;
  final double speed;
  bool stopped = false;

  bool get playing => !stopped && !paused;
}

/// SoLoud の代わりに、呼ばれた操作を記録する。音源は名前の文字列をそのまま使う。
class _FakeBackend implements AudioBackend {
  final voices = <int, _Voice>{};
  double globalVolume = 1;
  int _next = 1;

  /// [name] の音で、止められていないもの。
  Iterable<_Voice> live(String name) =>
      voices.values.where((v) => v.name == name && !v.stopped);

  @override
  Future<void> init() async {}
  @override
  Future<Object> loadMem(String path, Uint8List bytes) async =>
      path.replaceAll('.wav', '');
  @override
  SoundHandle play(
    Object source, {
    double volume = 1,
    bool looping = false,
    bool paused = false,
    double speed = 1,
  }) {
    final id = _next++;
    voices[id] = _Voice(
      source as String,
      volume: volume,
      looping: looping,
      paused: paused,
      speed: speed,
    );
    return SoundHandle(id);
  }

  @override
  void stop(SoundHandle h) => voices[h.id]!.stopped = true;
  @override
  void setPause(SoundHandle h, bool paused) => voices[h.id]!.paused = paused;
  @override
  void setVolume(SoundHandle h, double volume) => voices[h.id]!.volume = volume;
  @override
  void fadeVolume(SoundHandle h, double to, Duration time) =>
      voices[h.id]!.volume = to;
  @override
  void seek(SoundHandle h, Duration time) {}
  @override
  Duration getPosition(SoundHandle h) => Duration.zero;
  @override
  void setGlobalVolume(double volume) => globalVolume = volume;
}

void main() {
  late _FakeBackend be;
  late SoLoudAudio audio;

  /// タイトル用の BGM が鳴っているか (止められておらず、一時停止もしていないものが 1 つ)。
  bool titlePlaying() =>
      be.live('musicTitle').where((v) => !v.paused).length == 1;

  /// プレイ中の BGM (music0〜4) で止められていないもの。
  Iterable<_Voice> music() => be.voices.values.where(
    (v) => v.name.startsWith('music') && v.name != 'musicTitle' && !v.stopped,
  );

  setUp(() async {
    be = _FakeBackend();
    final bank = {
      for (final n in [
        'musicTitle',
        'music0',
        'music1',
        'music2',
        'music3',
        'music4',
        'over',
        'hurt',
        'clear',
      ])
        n: Uint8List(0),
    };
    audio = SoLoudAudio(backend: be, bank: () async => bank);
    await audio.init();
  });

  test('タイトルにいるとタイトル BGM が流れ、ゲーム画面に入ると止まり、出ると戻る', () {
    expect(be.live('musicTitle'), isEmpty);
    audio.setMenuMusic(true);
    expect(titlePlaying(), isTrue);
    expect(be.live('musicTitle').single.looping, isTrue);

    audio.enterGame();
    expect(be.live('musicTitle'), isEmpty);
    audio.startMusic();
    expect(music(), hasLength(1));

    audio.leaveGame();
    expect(music(), isEmpty); // プレイ中の BGM は止める
    expect(titlePlaying(), isTrue);

    audio.setMenuMusic(false); // メニューの外 (遊び方など) では鳴らさない
    expect(be.live('musicTitle'), isEmpty);
  });

  test('新しいゲーム画面が先に開いてから前の画面が閉じても、新しい画面の BGM は止まらない', () {
    audio.setMenuMusic(true);
    audio.enterGame(); // 1 つ目のステージ
    audio.startMusic();

    // 「次のステージ」: 次の画面が先に開いて BGM を流し、そのあとで前の画面が閉じる
    audio.enterGame();
    audio.startMusic();
    final next = music().single;
    audio.leaveGame();
    expect(next.playing, isTrue);
    expect(be.live('musicTitle'), isEmpty);

    audio.leaveGame(); // 最後の画面が閉じた
    expect(next.stopped, isTrue);
    expect(titlePlaying(), isTrue);
  });

  test('leaveGame を enterGame より多く呼んでも、次の enterGame でタイトル BGM が止まる', () {
    audio.setMenuMusic(true);
    audio.leaveGame();
    audio.enterGame();
    expect(be.live('musicTitle'), isEmpty);
  });

  test('背面に回るとタイトル BGM が一時停止し、前面に戻ると再開する', () {
    audio.setMenuMusic(true);
    final title = be.live('musicTitle').single;

    audio.setAppActive(false);
    expect(title.paused, isTrue);
    expect(title.stopped, isFalse);

    audio.setAppActive(true);
    expect(title.playing, isTrue);
    expect(be.live('musicTitle'), hasLength(1)); // 新しく流し直さない
  });

  test('背面にいる間にメニューに戻っても、前面に戻るまでは鳴らさない', () {
    audio.enterGame();
    audio.setMenuMusic(true);
    audio.setAppActive(false);
    audio.leaveGame();
    expect(be.live('musicTitle').single.paused, isTrue);

    audio.setAppActive(true);
    expect(titlePlaying(), isTrue);
  });

  test('ポーズで全体の音量が 0 になり、ゲーム画面を閉じると戻る', () {
    audio.enterGame();
    audio.startMusic();
    audio.setPaused(true);
    expect(be.globalVolume, 0);
    expect(music().single.paused, isTrue);

    audio.leaveGame(); // ポーズのままタイトルへ戻る
    expect(be.globalVolume, 1);
    expect(music(), isEmpty);
  });

  test('ポーズを解くと全体の音量と BGM が戻る', () {
    audio.enterGame();
    audio.startMusic();
    audio.setPaused(true);
    audio.setPaused(false);
    expect(be.globalVolume, 1);
    expect(music().single.playing, isTrue);
  });

  test('GameOver で BGM が止まる', () {
    audio.enterGame();
    audio.startMusic();
    audio.handle(
      GameOver(reason: 'deadline', score: 0, round: 1, stats: RunStats()),
    );
    expect(music(), isEmpty);
    expect(be.voices.values.where((v) => v.name == 'over'), hasLength(1));
  });

  test('StageCompleted で BGM が止まる', () {
    audio.enterGame();
    audio.startMusic();
    audio.handle(const StageCompleted(score: 100));
    expect(music(), isEmpty);
  });

  test('BGM の音量を変えると、流れているタイトル BGM の音量も変わる', () {
    audio.setMenuMusic(true);
    audio.setVolumes(bgm: 0.3, sfx: 1);
    expect(be.live('musicTitle').single.volume, 0.3);
  });

  test('初期化に失敗したら、どの呼び出しも何もしない', () async {
    final failing = SoLoudAudio(
      backend: be,
      bank: () async => throw Exception('no audio'),
    );
    await failing.init();
    failing
      ..setMenuMusic(true)
      ..enterGame()
      ..startMusic()
      ..setPaused(true)
      ..leaveGame();
    expect(be.voices, isEmpty);
    expect(be.globalVolume, 1);
  });

  group('誘爆の音階', () {
    test('音程の段は 8 段目で頭打ちになり、段ごとに速く・小さくなる', () {
      expect(
        [for (var i = 0; i < 12; i++) blastPitchStep(i)],
        [
          0, 1, 2, 3, 4, 5, 6, 7, 7, 7, 7, 7, //
        ],
      );
      expect(blastPitchStep(100), 7);
      expect(blastPlaySpeed(0), 1);
      expect(blastPlaySpeed(1), greaterThan(1));
      expect(blastPlaySpeed(7), greaterThan(blastPlaySpeed(6)));
      expect(blastVolume(7), lessThan(blastVolume(0)));
    });

    test('爆発音は chainIndex の段で再生速度が変わり、ブレイカーは変わらない', () async {
      final be2 = _FakeBackend();
      final a = SoLoudAudio(
        backend: be2,
        bank: () async => {'blast': Uint8List(0), 'breaker': Uint8List(0)},
      );
      await a.init();
      a.handle(const BlastExploded(0, 0, 84, BlastKind.bomb, 0));
      await Future<void>.delayed(const Duration(milliseconds: 60));
      a.handle(const BlastExploded(0, 0, 84, BlastKind.bomb, 3));
      await Future<void>.delayed(const Duration(milliseconds: 60));
      a.handle(const BlastExploded(0, 0, 84, BlastKind.bomb, 20));
      a.handle(const BlastExploded(0, 0, 84, BlastKind.breaker, 5));
      final speeds = be2.live('blast').map((v) => v.speed).toList();
      expect(speeds, [1, blastPlaySpeed(3), blastPlaySpeed(7)]);
      expect(be2.live('breaker').single.speed, 1);
    });
  });

  group('パリィの音階', () {
    test('連続成功数 0〜20 で段は 0〜8 に収まり、9 回目以降は同じ', () {
      final steps = [for (var i = 0; i <= 20; i++) parryPitchStep(i)];
      expect(steps.first, 0);
      expect(steps.every((s) => s >= 0 && s <= 8), isTrue);
      expect(steps.sublist(0, 10), [0, 0, 1, 2, 3, 4, 5, 6, 7, 8]);
      expect(steps.sublist(9).toSet(), {8});
      expect(parryPlaySpeed(0), 1);
      expect(parryPlaySpeed(9 - 1), parryPlaySpeed(parryPitchStep(20)));
      expect(parryPlaySpeed(2), greaterThan(parryPlaySpeed(1)));
      expect(parryVolume(8), lessThan(parryVolume(0)));
    });

    ParrySucceeded parry(int streak, [ParryGrade g = ParryGrade.perfect]) =>
        ParrySucceeded(
          grade: g,
          target: ParryTarget.ball,
          x: 0,
          y: 0,
          paddleX: 0,
          streak: streak,
        );

    test('3 回続けると 3 回目のほうが速く、連続が戻ると元の音に戻る', () async {
      final be2 = _FakeBackend();
      final a = SoLoudAudio(
        backend: be2,
        bank: () async => {
          'just': Uint8List(0),
          'perfect': Uint8List(0),
          'good': Uint8List(0),
        },
      );
      await a.init();
      a
        ..handle(parry(1))
        ..handle(parry(2))
        ..handle(parry(3))
        ..handle(parry(1)) // 被弾で連続が戻ったあと
        ..handle(parry(2, ParryGrade.just))
        ..handle(parry(30, ParryGrade.good));
      final p = be2.live('perfect').map((v) => v.speed).toList();
      expect(p[0], 1);
      expect(p[2], greaterThan(p[0]));
      expect(p[2], parryPlaySpeed(2));
      expect(p[3], 1);
      expect(be2.live('just').single.speed, parryPlaySpeed(1));
      expect(be2.live('good').single.speed, parryPlaySpeed(8));
    });
  });
}
