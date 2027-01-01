import 'amp.dart';
import 'block_behavior.dart';
import 'blink.dart';
import 'core_block.dart';
import 'explosive.dart';
import 'fuse.dart';
import 'keystone.dart';
import 'mirror.dart';
import 'normal.dart';
import 'reflector.dart';
import 'resonance.dart';
import 'splitter.dart';
import 'turret.dart';
import 'wall.dart';

/// 標準のブロック一式を登録した登録簿。新しいブロックはここに追加する。
BlockRegistry standardBlocks() => BlockRegistry(const [
  NormalBlock(),
  TurretBlock(),
  SpreadTurretBlock(),
  GatlingTurretBlock(),
  RingTurretBlock(),
  SpiralTurretBlock(),
  SniperTurretBlock(),
  ReflectorBlock(),
  MagnetBlock(),
  SplitterBlock(),
  SplitChildBlock(),
  MirrorBlock(),
  WallBlock(),
  KeystoneBlock(),
  ExplosiveBlock(),
  ResonanceBlock(),
  BlinkBlock(),
  BlinkBlock(shifted: true),
  AmpBlock(),
  FuseBlock(),
  CoreBlock(),
]);
