import '../entities/entities.dart';
import '../world/world.dart';
import 'block_behavior.dart';

/// 共鳴ブロック。ボールは効かず (HP は減らずに跳ね返り、当たった所に波紋が出る)、
/// パリィで撃ち返した弾・爆風・貫通弾・FEVER TIME で壊れる。
/// 崩落の支え合い・クリア条件 (全消し) は通常ブロックと同じ。
class ResonanceBlock extends BlockBehavior {
  const ResonanceBlock();

  @override
  String get id => 'Q';

  @override
  int get hp => 2;

  @override
  int basePoints(Block b, World w) => 300;

  /// 波紋が広がる時間 (秒)。
  static const rippleTime = 0.4;

  @override
  HitResult onBall(World w, Block b, BallHit hit) {
    if (hit.pierce) {
      w.destroyBlock(b, hit.cause);
      w.consumePierce(hit);
      return HitResult.pass;
    }
    b
      ..ripple = rippleTime
      ..rippleX = hit.ball.x - (b.x + w.form.ox)
      ..rippleY = hit.ball.y - (b.y + w.form.oy);
    w.deflect(b);
    return HitResult.bounce;
  }

  /// SHOT (アイテム) の弾は撃ち返した弾ではないので、弾かれて消える。
  @override
  bool onShot(World w, Block b) {
    w.deflect(b);
    return true;
  }
}
