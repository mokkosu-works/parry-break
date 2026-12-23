import '../entities/entities.dart';
import '../world/world.dart';
import 'block_behavior.dart';

/// 明滅ブロック。2.0 秒ごとに「実体あり」と「実体なし」を入れ替える (ラウンドの進行時間で数える)。
/// 実体なしの間はボール・SHOT の弾・爆風・貫通が素通りして壊れない。撃ち返した弾だけは壊せる。
/// 崩落の支え合い・クリア条件 (全消し) は通常ブロックと同じ。
/// [BlinkBlock] (`L`) は実体ありから始まり、[shifted] (`l`) は半周期ずらして実体なしから始まる。
class BlinkBlock extends BlockBehavior {
  const BlinkBlock({this.shifted = false});

  /// 半周期ずらして、実体なしから始まるか。
  final bool shifted;

  @override
  String get id => shifted ? 'l' : 'L';

  @override
  int get hp => 1;

  @override
  int basePoints(Block b, World w) => 100;

  /// 実体ありと実体なしが入れ替わる間隔 (秒)。
  static const interval = 2.0;

  /// 入れ替わる前に、枠の点滅で知らせる時間 (秒)。
  static const warnTime = 0.5;

  /// [b] の位相 (0 以上 2 * [interval] 未満)。
  double _phase(Block b) {
    return (b.blinkT + (shifted ? interval : 0)) % (2 * interval);
  }

  /// いま実体があるか。
  bool isSolid(Block b) => _phase(b) < interval;

  /// 次の入れ替わりまで [warnTime] 秒を切ったか。
  bool isWarning(Block b) => interval - (_phase(b) % interval) <= warnTime;

  @override
  bool isCollidable(Block b) => isSolid(b);

  @override
  void update(World w, Block b, double dt) => b.blinkT += dt;

  @override
  void onBlast(World w, Block b, {required bool breaker}) {
    if (isSolid(b)) super.onBlast(w, b, breaker: breaker);
  }

  /// SHOT (アイテム) の弾は、実体なしなら素通りする。
  @override
  bool onShot(World w, Block b) => isSolid(b) && super.onShot(w, b);
}
