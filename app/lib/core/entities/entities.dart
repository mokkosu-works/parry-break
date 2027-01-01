import '../blocks/block_behavior.dart';
import '../config/field.dart';

/// 盤面上のブロック。種類ごとの振る舞いは [behavior] が持つ。
///
/// 座標 [x], [y] は隊列 (Formation) の原点からの相対位置。画面上の位置は
/// `x + form.ox`, `y + form.oy` になる。
class Block {
  Block(this.behavior, this.x, this.y, this.w, this.h, int hp)
    : hp = hp,
      maxHp = hp;

  final BlockBehavior behavior;
  double x, y;
  final double w, h;
  int hp;
  final int maxHp;

  /// 盤面から取り除かれたら true (破壊・崩落・ラウンド終了)。
  bool removed = false;

  /// 被弾時の白い明滅の残り時間 (描画用)。
  double flash = 0;

  /// 共鳴ブロックに出る波紋の残り時間と、起点 (ブロックの左上からの位置)。描画用。
  double ripple = 0, rippleX = 0, rippleY = 0;

  /// 明滅ブロックの経過時間 (秒)。ラウンドが始まって進んだ時間だけ数える。
  double blinkT = 0;

  // 攻撃ブロック (砲台など)
  double fireT = 0;
  bool telegraph = false;
  int shots = 0;

  /// 狙い・回転の角度 (ラジアン)。狙撃砲台の照準線、全方位・回転砲台の向き。
  double aim = 0;

  /// 導火線ブロックの火がついてから壊れるまでの残り時間 (秒)。0 なら火がついていない。
  double fuseT = 0;

  /// 分裂の子ブロックが落ちていく残り距離。
  double fall = 0;

  /// アイテムを落とさない (ボスが後から足した増援・作り直した装甲)。
  bool noItem = false;

  // 崩落の支え
  bool supported = false;
  int depth = 0;

  String get type => behavior.id;
}

/// 隊列の原点。ブロック群全体の降下やボスの左右移動を表す。
class Formation {
  double ox = 0, oy = 0;

  /// 直前のステップの値 (描画でステップ間を補間するため)。
  double prevOx = 0, prevOy = 0;
}

class Paddle {
  double x = Field.width / 2, vx = 0, stun = 0;

  /// 被弾後の無敵の残り時間。この間は敵弾・レーザーに当たらない (パリィはできる)。
  double invuln = 0;

  /// 直前のステップの値 (描画でステップ間を補間するため)。
  double prevX = Field.width / 2;
}

class ParryState {
  bool active = false;
  double press = -9;
  bool success = false;

  /// 1 回のパリィ判定で弾いた数 (MULTI PARRY)。
  int hits = 0;

  /// クールダウンが明けるシミュレーション時刻。
  double cooldownUntil = 0;
}

class Ball {
  Ball({
    required this.x,
    required this.y,
    this.vx = 0,
    this.vy = 0,
    required this.speed,
    this.attached = false,
    this.phantom = false,
    this.life = 0,
  }) : id = _nextId++;

  static int _nextId = 0;

  /// 描画側で軌跡などを対応づけるための識別子。
  final int id;
  double x, y, vx, vy, speed;
  bool attached;

  /// 残りの貫通回数。
  int pierce = 0;

  /// JUST パリィ後、次にブロックへ当たった瞬間に衝撃波を出す。
  bool breaker = false;

  /// パドルを離れてから壊したブロック数 (跳弾ボーナス)。
  int flight = 0;

  /// FEVER TIME 中 (と MULTI のアイテム) で生まれる分身弾。落としてもミスにならない。
  /// メインのボールを落としたら、分身弾が残っていてもゲームオーバーになる (代わりにはならない)。
  bool phantom;

  /// 分身弾の残り寿命 (秒)。
  double life;

  bool lost = false;

  /// 直前のステップの位置 (描画でステップ間を補間するため)。
  late double prevX = x, prevY = y;
}

/// [shot] は SHOT (アイテム) でパドルから撃つ弾 (敵弾ではない)。
enum BulletKind { bullet, shard, shrapnel, shot }

/// アイテムの種類 (design.md 7.10)。[symbol] はカプセルに描く 1 文字、[label] は取ったときに出す名前。
enum ItemKind {
  wide('W', 'WIDE'),
  multi('M', 'MULTI'),
  shot('S', 'SHOT'),
  blast('B', 'BLAST'),
  guard('G', 'GUARD'),
  cool('C', 'COOL');

  const ItemKind(this.symbol, this.label);
  final String symbol, label;
}

/// ブロックから落ちてくるアイテム。[x], [y] はカプセルの中心。まっすぐ下に落ちる。
class Item {
  Item(this.kind, this.x, this.y);
  final ItemKind kind;
  final double x;
  double y;

  /// パドルに触れたが、まだ通常取得が確定していないアイテムの接触時刻。
  /// 接触の後の押下 (design.md 7.9) を待つ間はここで止まり、待ちきれば通常取得になる。
  double? contact;

  /// 直前のステップの位置 (描画でステップ間を補間するため)。
  late double prevY = y;
}

/// 効いているアイテムの効果。時間は残り秒数 (0 以下なら効いていない)。
class ItemEffects {
  double wide = 0, shot = 0, guard = 0, cool = 0;

  /// はじめの防壁 (design.md 7.10): 時間では消えず、メインのボールを 1 回跳ね返すまで残る。
  bool guardHold = false;

  /// 防壁が張られているか (アイテムの GUARD かはじめの防壁)。
  bool get guardUp => guard > 0 || guardHold;

  /// BLAST の残り回数と、次に出せるまでの残り時間。
  int blast = 0;
  double blastLock = 0;

  /// 効いている効果と残り (HUD 用)。時間のものは秒、BLAST は回数 (はじめの防壁も 1 回)。
  List<(ItemKind, double)> get active => [
    if (wide > 0) (ItemKind.wide, wide),
    if (shot > 0) (ItemKind.shot, shot),
    if (blast > 0) (ItemKind.blast, blast.toDouble()),
    if (guardHold)
      (ItemKind.guard, 1.0)
    else if (guard > 0)
      (ItemKind.guard, guard),
    if (cool > 0) (ItemKind.cool, cool),
  ];
}

class Bullet {
  Bullet({
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
    required this.kind,
    this.red = false,
    this.source,
  }) : r = kind == BulletKind.shard ? 7 : 6;

  double x, y, vx, vy;
  final double r;
  final BulletKind kind;

  /// 敵弾なら true、撃ち返した弾なら false。
  bool hostile = true;

  /// 赤い弾: 撃ち返すとコアへ誘導される。
  bool red;

  /// 撃った砲台・コア。
  Block? source;

  /// 撃ち返した赤い弾の誘導先。
  Block? target;

  double life = 0;
  bool dead = false;

  /// パドルの近く (グレイズ判定の範囲) を通ったか。
  bool near = false;

  /// グレイズが成立した、または無敵中にパドルの近くを通ったため、もうグレイズにならない。
  bool grazed = false;

  /// パドルに触れたが、まだ被弾が確定していない敵弾の接触時刻。
  /// 接触の後の押下 (design.md 7.9) を待つ間はここで止まり、待ちきれば被弾になる。
  double? contact;

  /// 直前のステップの位置 (描画でステップ間を補間するため)。
  late double prevX = x, prevY = y;
}

class Laser {
  Laser(this.x);
  final double x;
  final double w = 40;
  double t = 0;
  final double warn = 0.85, fire = 0.3;
  bool hit = false, fired = false;
}

enum BlastKind { bomb, breaker, phantom }

/// 起爆待ちの爆発。
class PendingBlast {
  PendingBlast(this.x, this.y, this.delay, this.r, this.shrapnel, this.kind);
  final double x, y, r;
  double delay;
  final bool shrapnel;
  final BlastKind kind;
}

/// 崩落してひびが入り、落下を待っているブロック。
class PendingFall {
  PendingFall(
    this.block,
    this.delay,
    this.originX,
    this.points, {
    this.amped = false,
  });
  final Block block;
  double delay;
  final double originX;
  final int points;

  /// 崩れると決まったとき、増幅が効いていたか (点の表示を金色にする)。
  final bool amped;
}

/// 崩落の連続 (0.9 秒途切れるまで) の集計。
class CascadeTally {
  int n = 0, notes = 0;
  double t = 0;
}

/// 連鎖爆発 (0.7 秒途切れるまで) の集計。
class BlastChainTally {
  int n = 0;
  double t = 0;
}

class RunStats {
  int just = 0,
      graze = 0,
      bestCollapse = 0,
      bestBlast = 0,
      bestRicochet = 0,
      hurt = 0;

  /// パリィの成功数 / うち PERFECT 以上の数 / 撃ち返し弾で壊したブロック数。
  int parries = 0, perfects = 0, returnKills = 0;

  /// パリィの窓が成功なしで閉じた数 (空振り) / FEVER TIME に入った回数 / ボールの速さの最高段階 (1〜4)。
  int misses = 0, fevers = 0, maxTier = 0;

  /// ラウンドを進めていた時間の合計 (カウントダウン・クリア演出を除く)。
  double playTime = 0;
}

class Bonus {
  const Bonus(this.label, this.points);
  final String label;
  final int points;
}

/// ボールがパドルに最後に触れた時刻。接触の後に押したパリィ (0.03 秒以内) の判定に使う。
class Contact {
  const Contact(this.t, {required this.used});
  final double t;
  final bool used;
}
