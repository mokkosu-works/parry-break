import '../entities/entities.dart';
import '../world/world.dart';
import 'block_behavior.dart';

/// 導火線ブロック。HP 1、基本点 100。どの手段で壊れても (崩落で落ちたときも)、
/// 上下左右に隣り合う導火線ブロックに火が移り、[delay] 秒後にそれが壊れ、そこからさらに隣へ移る。
/// 火は導火線ブロックにしか移らない。壊れる順に CHAIN BLAST の数に加わる。
/// 崩落の支え合い・クリア条件 (全消し) は通常ブロックと同じ。
class FuseBlock extends BlockBehavior {
  const FuseBlock();

  @override
  String get id => 'D';

  @override
  int get hp => 1;

  @override
  int basePoints(Block b, World w) => 100;

  /// 火がついてから壊れるまでの時間 (秒)。
  static const delay = 0.2;

  @override
  void onDestroyed(World w, Block b, double cx, double cy) => w.igniteFuse(b);

  @override
  void onFell(World w, Block b, double cx, double cy) => w.igniteFuse(b);
}
