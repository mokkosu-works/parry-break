import '../core/config/field.dart';

/// メインのボールがパドルの線に届く位置と、届くまでの時間 (秒)。
class ParryLanding {
  const ParryLanding(this.x, this.time);
  final double x, time;
}

/// 今の速度のまま下りたとき、ボールがパドルの線 (上面) に届く位置。
/// 左右の壁での反射は 1 回まで見る。上向き・2 回以上の反射が要る・ブロックは見ない。
/// 描画の目印だけに使い、判定には関わらない。上向き (vy <= 0) や届かない場合は null。
ParryLanding? parryLanding(double x, double y, double vx, double vy) {
  const r = Field.ballR;
  if (vy <= 0) return null;
  final dy = Field.paddleY - r - y;
  if (dy < 0) return null;
  final t = dy / vy;
  const lo = r, hi = Field.width - r, span = hi - lo;
  final u = x + vx * t - lo;
  final double lx;
  if (u >= 0 && u <= span) {
    lx = u + lo;
  } else if (u < 0 && u >= -span) {
    lx = lo - u;
  } else if (u > span && u <= 2 * span) {
    lx = hi - (u - span);
  } else {
    return null;
  }
  return ParryLanding(lx, t);
}
