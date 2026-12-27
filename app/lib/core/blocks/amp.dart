import '../entities/entities.dart';
import '../events/game_event.dart';
import '../world/world.dart';
import 'block_behavior.dart';

/// 増幅ブロック。HP 1、基本点 100。ボール・SHOT の弾・爆風で壊したときは通常ブロックと同じ。
/// パリィで撃ち返した弾で壊したときだけ「増幅」が始まり、[World.ampDuration] 秒の間、
/// 盤面のブロックを壊したときの基本点が × [World.ampFactor] になる。
/// 崩落の支え合い・クリア条件 (全消し) は通常ブロックと同じ。
class AmpBlock extends BlockBehavior {
  const AmpBlock();

  @override
  String get id => 'A';

  @override
  int get hp => 1;

  @override
  int basePoints(Block b, World w) => 100;

  /// 壊した点 (基本点 × 2) は、増幅が始まる前の倍率で数える。そのあとで増幅を始める (増幅中なら残りを戻す)。
  @override
  bool onReturnedBullet(World w, Block b, Bullet u) {
    w.destroyBlock(b, DestroyCause.bullet);
    w.startAmp();
    return true;
  }
}
