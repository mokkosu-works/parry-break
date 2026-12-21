// Issue #311: 誘爆の連鎖で爆発音の音程の段が 1 発ごとに上がり、0.7 秒途切れると 1 段目に戻る
import 'package:flutter_soloud/flutter_soloud.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:parry_break/audio/audio_service.dart';
import 'package:parry_break/core/core.dart';

class _Mode extends GameMode {
  const _Mode(this.rows);
  final List<String> rows;
  @override
  String get recordKey => 'test';
  @override
  RoundSpec? roundAt(int number) => number == 1
      ? RoundSpec(number: 1, difficulty: 1, content: LayoutContent(rows))
      : null;
}

/// 本物の SoLoud に流しつつ、爆発音の再生速度を記録する。
class _LoggingBackend extends SoLoudBackend {
  final speeds = <double>[];
  @override
  SoundHandle play(
    Object source, {
    double volume = 1,
    bool looping = false,
    bool paused = false,
    double speed = 1,
  }) {
    if (speed != 1 || source.toString().contains('blast')) speeds.add(speed);
    return super.play(
      source,
      volume: volume,
      looping: looping,
      paused: paused,
      speed: speed,
    );
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('誘爆の連鎖で爆発音の段が上がり、途切れると戻る', (t) async {
    final backend = _LoggingBackend();
    final audio = SoLoudAudio(backend: backend);
    await audio.init();
    final w = World(mode: const _Mode(['BBBB....B....N']))..start();
    w.sync.identity();
    final steps = <int>[];
    Future<void> run(double sec) async {
      for (var i = 0; i < (sec / World.dt).round(); i++) {
        w.step(World.dt);
        for (final e in w.drainEvents()) {
          if (e is BlastExploded) {
            steps.add(blastPitchStep(e.chainIndex));
            audio.handle(e);
            // 同じ音の連打を間引く時間 (0.05 秒) をあける
            await Future<void>.delayed(const Duration(milliseconds: 60));
          }
        }
      }
    }

    await run(1.1);
    Block cell(int col) => w.blocks.firstWhere(
      (b) => b.x == Field.gridX0 + col * Field.cellW && b.y == Field.gridY0,
    );
    w.destroyBlock(cell(0), DestroyCause.ball);
    await run(0.6);
    expect(steps, [0, 1, 2, 3]);
    await run(1.0);
    w.destroyBlock(cell(8), DestroyCause.ball);
    await run(0.3);
    expect(steps, [0, 1, 2, 3, 0]);
    // ignore: avoid_print
    print('blast steps=$steps speeds=${backend.speeds}');
  });
}
