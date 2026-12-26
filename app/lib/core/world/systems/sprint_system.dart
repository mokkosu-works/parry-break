part of '../world.dart';

/// スプリント ([SprintMode]): 残り時間の減り方と、ミス・ラウンドクリアでの増減。
extension _SprintSystem on World {
  /// 残り時間を [dt] 減らす。残り [SprintMode.warnSeconds] 秒からは、1 秒を切るたびに [SprintTick] を出す。
  /// 0 になったら終わり。ヒットストップ・ポーズ・ラウンドの開始の帯のあいだは、この関数が呼ばれない。
  void _updateSprint(double dt) {
    final before = sprintTime.ceil();
    sprintTime = math.max(0.0, sprintTime - dt);
    final after = sprintTime.ceil();
    if (after < before && after < SprintMode.warnSeconds && after > 0) {
      emit(SprintTick(after));
    }
    if (sprintTime <= 0) _gameOver('TIME UP');
  }

  /// ボールを落とした。ゲームオーバーにせず、残り時間を減らして、短い間のあとパドルの上から出し直す。
  void _loseSprintBall() {
    if (practiceRespawn > 0) return; // 出し直しを待っている間は、もう 1 度は数えない
    streak = 0;
    sprintTime = math.max(0.0, sprintTime - SprintMode.missPenalty);
    if (sprintTime <= 0) {
      _gameOver('TIME UP');
      return;
    }
    practiceRespawn = tuning.practiceRespawn;
    parry.active = false;
    emit(const SprintBallLost());
  }

  /// ボールの出し直しを待つ時間を進める。
  void _updateSprintRespawn(double dt) {
    if (practiceRespawn <= 0) return;
    practiceRespawn -= dt;
    if (practiceRespawn <= 0) {
      practiceRespawn = 0;
      _resetPracticeBall();
    }
  }
}
